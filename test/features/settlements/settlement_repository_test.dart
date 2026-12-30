import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leakguard/core/database/app_database.dart';
import 'package:leakguard/core/domain/domain.dart';
import 'package:leakguard/core/money/money.dart';
import 'package:leakguard/core/security/app_lock_service.dart';
import 'package:leakguard/features/ledger/data/ledger_providers.dart';
import 'package:leakguard/features/settlements/settlements.dart';

final class _FakeSecureStore implements SecureKeyValueStore {
  final Map<String, String> data = <String, String>{};

  @override
  Future<void> delete(String key) async => data.remove(key);

  @override
  Future<String?> read(String key) async => data[key];

  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('DriftSettlementRepository & SettlementTotals', () {
    late AppDatabase db;
    late DriftSettlementRepository repo;
    final fixedNow = DateTime.utc(2026, 12, 30, 10, 0);

    setUp(() {
      db = AppDatabase.inMemory();
      repo = DriftSettlementRepository(
        db: db,
        clockUtc: () => fixedNow,
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('supports full CRUD, markSettled, reopen, and filtered watching', () async {
      final r1 = await repo.add(
        SettlementDraft(
          kind: SettlementKind.reimburse,
          title: '  上海出差打车  ',
          counterparty: '  公司财务  ',
          amount: Money(amountMinor: 12850, currencyCode: 'CNY'),
          occurredAtUtc: DateTime.utc(2026, 12, 28, 16, 45),
          dueAtUtc: DateTime.utc(2027, 1, 10, 12, 0),
          notes: '含过路费',
        ),
      );
      expect(r1.title, equals('上海出差打车'));
      expect(r1.counterparty, equals('公司财务'));
      expect(r1.status, equals(SettlementStatus.open));
      expect(r1.isOpen, isTrue);
      expect(r1.occurredAtUtc, equals(DateTime.utc(2026, 12, 28)));
      expect(r1.dueAtUtc, equals(DateTime.utc(2027, 1, 10)));
      expect(r1.settledAtUtc, isNull);

      final r2 = await repo.add(
        SettlementDraft(
          kind: SettlementKind.lend,
          title: '借给好友垫付门票',
          counterparty: '张三',
          amount: Money(amountMinor: 30000, currencyCode: 'CNY'),
          occurredAtUtc: DateTime.utc(2026, 12, 29),
        ),
      );
      final r3 = await repo.add(
        SettlementDraft(
          kind: SettlementKind.borrow,
          title: '团建AA代付',
          counterparty: '李四',
          amount: Money(amountMinor: 9500, currencyCode: 'CNY'),
          occurredAtUtc: DateTime.utc(2026, 12, 30),
        ),
      );

      final all = await repo.getAll();
      expect(all.map((e) => e.id).toList(), equals([r3.id, r2.id, r1.id]));

      // Filter by kind
      final onlyLend = await repo
          .watchFiltered(kind: SettlementKind.lend)
          .first;
      expect(onlyLend.map((e) => e.id).toList(), equals([r2.id]));

      // Update amount & title
      final updated = await repo.update(
        r1.copyWith(
          title: '上海出差机场打车',
          amount: Money(amountMinor: 15000, currencyCode: 'CNY'),
        ),
        nowUtc: DateTime.utc(2026, 12, 30, 11, 0),
      );
      expect(updated.title, equals('上海出差机场打车'));
      expect(updated.amount.amountMinor, equals(15000));

      // Mark settled
      final settled = await repo.markSettled(
        r2.id,
        settledAtUtc: DateTime.utc(2026, 12, 30, 12, 30),
        nowUtc: DateTime.utc(2026, 12, 30, 12, 30),
      );
      expect(settled.isSettled, isTrue);
      expect(settled.settledAtUtc, equals(DateTime.utc(2026, 12, 30, 12, 30)));

      final openOnly = await repo
          .watchFiltered(status: SettlementStatus.open)
          .first;
      expect(openOnly.map((e) => e.id).toList(), equals([r3.id, r1.id]));

      final settledOnly = await repo
          .watchFiltered(status: SettlementStatus.settled)
          .first;
      expect(settledOnly.map((e) => e.id).toList(), equals([r2.id]));

      // Compute exact integer totals
      final totals = SettlementTotals.compute(await repo.getAll());
      expect(totals.pendingReimburse.amountMinor, equals(15000));
      expect(totals.pendingLend.amountMinor, equals(0));
      expect(totals.pendingBorrow.amountMinor, equals(9500));
      expect(totals.settledTotal.amountMinor, equals(30000));
      expect(totals.netReceivable.amountMinor, equals(5500));
      expect(totals.openCount, equals(2));
      expect(totals.settledCount, equals(1));

      // Reopen
      final reopened = await repo.reopen(r2.id);
      expect(reopened.isOpen, isTrue);
      expect(reopened.settledAtUtc, isNull);

      // Delete
      await repo.delete(r3.id);
      expect(await repo.getById(r3.id), isNull);
    });

    test('validates inputs and throws EntityNotFoundException on missing IDs', () async {
      await expectLater(
        () => repo.add(
          SettlementDraft(
            kind: SettlementKind.lend,
            title: '   ',
            amount: Money(amountMinor: 100, currencyCode: 'CNY'),
            occurredAtUtc: DateTime.utc(2026, 12, 30),
          ),
        ),
        throwsA(isA<ArgumentError>()),
      );

      await expectLater(
        () => repo.add(
          SettlementDraft(
            kind: SettlementKind.borrow,
            title: 'Zero amount',
            amount: Money(amountMinor: 0, currencyCode: 'CNY'),
            occurredAtUtc: DateTime.utc(2026, 12, 30),
          ),
        ),
        throwsA(isA<ArgumentError>()),
      );

      const missingId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
      await expectLater(
        () => repo.markSettled(missingId),
        throwsA(isA<EntityNotFoundException>()),
      );
      await expectLater(
        () => repo.reopen(missingId),
        throwsA(isA<EntityNotFoundException>()),
      );
      await expectLater(
        () => repo.delete(missingId),
        throwsA(isA<EntityNotFoundException>()),
      );
    });

    test('sets linkedProjectId to null when parent ReimbursementProject is deleted', () async {
      const projectId = '11111111-1111-4111-8111-111111111111';
      await db.claimsDao.insertProject(
        ReimbursementProjectsCompanion.insert(
          id: projectId,
          title: 'Q4 Trip',
          baseCurrency: 'CNY',
          createdAt: fixedNow.millisecondsSinceEpoch,
          updatedAt: fixedNow.millisecondsSinceEpoch,
        ),
      );

      final created = await repo.add(
        SettlementDraft(
          kind: SettlementKind.reimburse,
          title: '高铁票',
          amount: Money(amountMinor: 55300, currencyCode: 'CNY'),
          occurredAtUtc: DateTime.utc(2026, 12, 29),
          linkedProjectId: projectId,
        ),
      );
      expect(created.linkedProjectId, equals(projectId));

      await (db.delete(db.reimbursementProjects)
            ..where((t) => t.id.equals(projectId)))
          .go();

      final reloaded = await repo.getById(created.id);
      expect(reloaded, isNotNull);
      expect(reloaded!.linkedProjectId, isNull);
    });

    test('wires settlementsStreamProvider, customSubCategoriesStreamProvider, and persisted lastUsedPaymentAccountProvider', () async {
      final fakeStore = _FakeSecureStore();
      fakeStore.data[LastUsedPaymentAccountNotifier.storageKey] =
          PaymentAccount.alipay.dbValue;

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          paymentAccountStorageProvider.overrideWithValue(fakeStore),
        ],
      );
      addTearDown(container.dispose);

      // Hydrates persisted payment account asynchronously without blocking/throwing
      expect(
        container.read(lastUsedPaymentAccountProvider),
        equals(PaymentAccount.wechat),
      );
      await Future<void>.delayed(Duration.zero);
      expect(
        container.read(lastUsedPaymentAccountProvider),
        equals(PaymentAccount.alipay),
      );

      // Updating persists to store immediately
      container
          .read(lastUsedPaymentAccountProvider.notifier)
          .setAccount(PaymentAccount.creditCard);
      expect(
        container.read(lastUsedPaymentAccountProvider),
        equals(PaymentAccount.creditCard),
      );
      await Future<void>.delayed(Duration.zero);
      expect(
        fakeStore.data[LastUsedPaymentAccountNotifier.storageKey],
        equals(PaymentAccount.creditCard.dbValue),
      );

      // Settlements Riverpod provider reacts to additions
      // (Riverpod 3 pauses unlistened StreamProviders; attach active listeners).
      final settlementsSub = container.listen(
        settlementsStreamProvider,
        (_, _) {},
      );
      addTearDown(settlementsSub.close);

      final settlementRepo = container.read(settlementRepositoryProvider);
      await settlementRepo.add(
        SettlementDraft(
          kind: SettlementKind.lend,
          title: '帮买咖啡',
          amount: Money(amountMinor: 3500, currencyCode: 'CNY'),
          occurredAtUtc: DateTime.utc(2026, 12, 30),
        ),
      );
      final streamed = await container.read(settlementsStreamProvider.future);
      expect(streamed, hasLength(1));
      expect(streamed.single.title, equals('帮买咖啡'));

      final totalsAsync = container.read(settlementTotalsProvider);
      expect(totalsAsync.requireValue.pendingLend.amountMinor, equals(3500));

      // Custom sub-category provider & helpers
      final foodSubsProvider = customSubCategoriesStreamProvider(
        LedgerCategory.food,
      );
      final foodSubsListener = container.listen(foodSubsProvider, (_, _) {});
      addTearDown(foodSubsListener.close);

      final ledgerRepo = container.read(ledgerRepositoryProvider);
      final sub = await addCustomSubCategory(
        ledgerRepo,
        category: LedgerCategory.food,
        name: '宵夜',
      );
      final foodSubs = await container.read(foodSubsProvider.future);
      expect(foodSubs.map((e) => e.name).toList(), equals(['宵夜']));
      await deleteCustomSubCategory(ledgerRepo, sub.id);
      expect(
        await db.ledgerDao.getCustomSubCategories(category: LedgerCategory.food),
        isEmpty,
      );
    });

    test('supports partial payments until auto-settled, deleting payment auto-reopens, and watching payments', () async {
      final loan = await repo.add(
        SettlementDraft(
          kind: SettlementKind.lend,
          title: '分期借给同事',
          counterparty: '王五',
          amount: Money(amountMinor: 10000, currencyCode: 'CNY'),
          occurredAtUtc: DateTime.utc(2026, 12, 1),
        ),
      );
      expect(loan.settledAmount.amountMinor, equals(0));
      expect(loan.remainingAmount.amountMinor, equals(10000));
      expect(loan.isPartiallySettled, isFalse);
      expect(loan.settledProgressBps, equals(0));

      // Reject overpayment, zero, and currency mismatch
      await expectLater(
        () => repo.recordPayment(
          settlementId: loan.id,
          amount: Money(amountMinor: 10001, currencyCode: 'CNY'),
        ),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        () => repo.recordPayment(
          settlementId: loan.id,
          amount: Money(amountMinor: 0, currencyCode: 'CNY'),
        ),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        () => repo.recordPayment(
          settlementId: loan.id,
          amount: Money(amountMinor: 100, currencyCode: 'USD'),
        ),
        throwsA(isA<CurrencyMismatchException>()),
      );

      // First partial payment
      final afterP1 = await repo.recordPayment(
        settlementId: loan.id,
        amount: Money(amountMinor: 3500, currencyCode: 'CNY'),
        occurredAtUtc: DateTime.utc(2026, 12, 5, 14, 0),
        notes: ' 第一笔 ',
        nowUtc: DateTime.utc(2026, 12, 5, 14, 0),
      );
      expect(afterP1.isOpen, isTrue);
      expect(afterP1.isPartiallySettled, isTrue);
      expect(afterP1.settledAmount.amountMinor, equals(3500));
      expect(afterP1.remainingAmount.amountMinor, equals(6500));
      expect(afterP1.settledProgressBps, equals(3500));
      expect(afterP1.settledAtUtc, isNull);

      // Second payment settles the record automatically
      final settleTime = DateTime.utc(2026, 12, 10, 9, 30);
      final afterP2 = await repo.recordPayment(
        settlementId: loan.id,
        amount: Money(amountMinor: 6500, currencyCode: 'CNY'),
        occurredAtUtc: settleTime,
        notes: '尾款',
        nowUtc: settleTime,
      );
      expect(afterP2.isSettled, isTrue);
      expect(afterP2.isPartiallySettled, isFalse);
      expect(afterP2.settledAmount.amountMinor, equals(10000));
      expect(afterP2.remainingAmount.amountMinor, equals(0));
      expect(afterP2.settledProgressBps, equals(10000));
      expect(afterP2.settledAtUtc, equals(settleTime));

      final payments = await repo.getPayments(loan.id);
      expect(payments, hasLength(2));
      expect(payments.first.amount.amountMinor, equals(6500));
      expect(payments.first.notes, equals('尾款'));
      expect(payments.last.amount.amountMinor, equals(3500));
      expect(payments.last.notes, equals('第一笔'));

      // Riverpod payment stream provider
      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);
      final sub = container.listen(
        settlementPaymentsStreamProvider(loan.id),
        (_, _) {},
      );
      addTearDown(sub.close);
      final streamedPayments = await container.read(
        settlementPaymentsStreamProvider(loan.id).future,
      );
      expect(streamedPayments, hasLength(2));

      // Deleting the final payment automatically reopens the record
      final reopened = await repo.deletePayment(
        payments.first.id,
        nowUtc: DateTime.utc(2026, 12, 11),
      );
      expect(reopened.isOpen, isTrue);
      expect(reopened.isPartiallySettled, isTrue);
      expect(reopened.settledAmount.amountMinor, equals(3500));
      expect(reopened.remainingAmount.amountMinor, equals(6500));
      expect(reopened.settledAtUtc, isNull);
    });

    test('setSettledAmount reconciles payments up and down, auto-settles and reopens', () async {
      final claim = await repo.add(
        SettlementDraft(
          kind: SettlementKind.reimburse,
          title: '项目报销分批到账',
          amount: Money(amountMinor: 20000, currencyCode: 'CNY'),
          occurredAtUtc: DateTime.utc(2026, 12, 1),
        ),
      );

      // Increase from 0 -> 6000 (adds payment 6000)
      final s1 = await repo.setSettledAmount(
        settlementId: claim.id,
        settledAmount: Money(amountMinor: 6000, currencyCode: 'CNY'),
        notes: '批次1',
        nowUtc: DateTime.utc(2026, 12, 2, 10, 0),
      );
      expect(s1.settledAmount.amountMinor, equals(6000));
      expect(s1.isOpen, isTrue);
      expect(await repo.getPayments(claim.id), hasLength(1));

      // Increase from 6000 -> 14000 (adds delta payment 8000)
      final s2 = await repo.setSettledAmount(
        settlementId: claim.id,
        settledAmount: Money(amountMinor: 14000, currencyCode: 'CNY'),
        notes: '批次2',
        nowUtc: DateTime.utc(2026, 12, 3, 10, 0),
      );
      expect(s2.settledAmount.amountMinor, equals(14000));
      final pAfterInc = await repo.getPayments(claim.id);
      expect(pAfterInc.map((p) => p.amount.amountMinor).toList(), equals([8000, 6000]));

      // Decrease from 14000 -> 10000 (shrinks newest 8000 -> 4000)
      final s3 = await repo.setSettledAmount(
        settlementId: claim.id,
        settledAmount: Money(amountMinor: 10000, currencyCode: 'CNY'),
        nowUtc: DateTime.utc(2026, 12, 4, 10, 0),
      );
      expect(s3.settledAmount.amountMinor, equals(10000));
      expect(s3.isOpen, isTrue);
      final pAfterDec1 = await repo.getPayments(claim.id);
      expect(pAfterDec1.map((p) => p.amount.amountMinor).toList(), equals([4000, 6000]));

      // Decrease from 10000 -> 3000 (deletes newest 4000, shrinks 6000 -> 3000)
      final s4 = await repo.setSettledAmount(
        settlementId: claim.id,
        settledAmount: Money(amountMinor: 3000, currencyCode: 'CNY'),
        nowUtc: DateTime.utc(2026, 12, 5, 10, 0),
      );
      expect(s4.settledAmount.amountMinor, equals(3000));
      final pAfterDec2 = await repo.getPayments(claim.id);
      expect(pAfterDec2.map((p) => p.amount.amountMinor).toList(), equals([3000]));

      // Set to full amount -> auto-settles
      final s5 = await repo.setSettledAmount(
        settlementId: claim.id,
        settledAmount: Money(amountMinor: 20000, currencyCode: 'CNY'),
        nowUtc: DateTime.utc(2026, 12, 6, 10, 0),
      );
      expect(s5.isSettled, isTrue);
      expect(s5.settledAtUtc, isNotNull);

      // Set to 0 -> clears payments and reopens
      final s6 = await repo.setSettledAmount(
        settlementId: claim.id,
        settledAmount: Money.zero('CNY'),
        nowUtc: DateTime.utc(2026, 12, 7, 10, 0),
      );
      expect(s6.isOpen, isTrue);
      expect(s6.settledAtUtc, isNull);
      expect(await repo.getPayments(claim.id), isEmpty);

      // Out of range & mismatch rejected
      await expectLater(
        () => repo.setSettledAmount(
          settlementId: claim.id,
          settledAmount: Money(amountMinor: -1, currencyCode: 'CNY'),
        ),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        () => repo.setSettledAmount(
          settlementId: claim.id,
          settledAmount: Money(amountMinor: 20001, currencyCode: 'CNY'),
        ),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        () => repo.setSettledAmount(
          settlementId: claim.id,
          settledAmount: Money(amountMinor: 100, currencyCode: 'USD'),
        ),
        throwsA(isA<CurrencyMismatchException>()),
      );
    });

    test('markSettled adds remaining payment, reopen reverts latest, and update clamps settledAmount when total changes', () async {
      final borrow = await repo.add(
        SettlementDraft(
          kind: SettlementKind.borrow,
          title: '欠朋友饭钱',
          amount: Money(amountMinor: 10000, currencyCode: 'CNY'),
          occurredAtUtc: DateTime.utc(2026, 12, 1),
        ),
      );
      await repo.recordPayment(
        settlementId: borrow.id,
        amount: Money(amountMinor: 4000, currencyCode: 'CNY'),
        nowUtc: DateTime.utc(2026, 12, 2, 10, 0),
      );

      // markSettled inserts only the remaining 6000
      final settled = await repo.markSettled(
        borrow.id,
        settledAtUtc: DateTime.utc(2026, 12, 3, 10, 0),
        nowUtc: DateTime.utc(2026, 12, 3, 10, 0),
      );
      expect(settled.isSettled, isTrue);
      expect(settled.settledAmount.amountMinor, equals(10000));
      expect(
        (await repo.getPayments(borrow.id)).map((p) => p.amount.amountMinor).toList(),
        equals([6000, 4000]),
      );

      // reopen removes latest payment (6000), leaving partial 4000 settled
      final reopened = await repo.reopen(
        borrow.id,
        nowUtc: DateTime.utc(2026, 12, 4, 10, 0),
      );
      expect(reopened.isOpen, isTrue);
      expect(reopened.settledAmount.amountMinor, equals(4000));
      expect(reopened.remainingAmount.amountMinor, equals(6000));
      expect(reopened.settledAtUtc, isNull);

      // update lowering total below settledAmount clamps settledAmount and auto-settles
      final lowered = await repo.update(
        reopened.copyWith(
          amount: Money(amountMinor: 3500, currencyCode: 'CNY'),
        ),
        nowUtc: DateTime.utc(2026, 12, 5, 10, 0),
      );
      expect(lowered.amount.amountMinor, equals(3500));
      expect(lowered.settledAmount.amountMinor, equals(3500));
      expect(lowered.remainingAmount.amountMinor, equals(0));
      expect(lowered.isSettled, isTrue);

      // update raising total above settledAmount reopens
      final raised = await repo.update(
        lowered.copyWith(
          amount: Money(amountMinor: 5000, currencyCode: 'CNY'),
        ),
        nowUtc: DateTime.utc(2026, 12, 6, 10, 0),
      );
      expect(raised.amount.amountMinor, equals(5000));
      expect(raised.settledAmount.amountMinor, equals(3500));
      expect(raised.remainingAmount.amountMinor, equals(1500));
      expect(raised.isOpen, isTrue);
      expect(raised.settledAtUtc, isNull);

      // legacy settled record without payment rows: reopen resets settledAmount to 0
      const legacyId = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
      await db.settlementsDao.insertRecord(
        SettlementRecordsCompanion.insert(
          id: legacyId,
          kind: SettlementKind.reimburse,
          status: const Value(SettlementStatus.settled),
          title: 'Legacy Settled',
          amountMinor: 8000,
          settledAmountMinor: const Value(8000),
          currency: 'CNY',
          occurredAt: DateTime.utc(2026, 11, 1).millisecondsSinceEpoch,
          settledAt: Value(DateTime.utc(2026, 11, 2).millisecondsSinceEpoch),
          createdAt: DateTime.utc(2026, 11, 1).millisecondsSinceEpoch,
          updatedAt: DateTime.utc(2026, 11, 2).millisecondsSinceEpoch,
        ),
      );
      final legacyReopened = await repo.reopen(legacyId);
      expect(legacyReopened.isOpen, isTrue);
      expect(legacyReopened.settledAmount.amountMinor, equals(0));
      expect(legacyReopened.remainingAmount.amountMinor, equals(8000));
    });

    test('SettlementTotals uses remainingAmount for pending and includes partial settledAmount in settledTotal', () {
      final now = DateTime.utc(2026, 12, 30);
      final rPartialReimburse = SettlementRecord(
        id: '1',
        kind: SettlementKind.reimburse,
        status: SettlementStatus.open,
        title: 'Partial Reimburse',
        amount: Money(amountMinor: 10000, currencyCode: 'CNY'),
        settledAmount: Money(amountMinor: 3000, currencyCode: 'CNY'),
        occurredAtUtc: now,
        createdAtUtc: now,
        updatedAtUtc: now,
      );
      final rPartialLend = SettlementRecord(
        id: '2',
        kind: SettlementKind.lend,
        status: SettlementStatus.open,
        title: 'Partial Lend',
        amount: Money(amountMinor: 20000, currencyCode: 'CNY'),
        settledAmount: Money(amountMinor: 5000, currencyCode: 'CNY'),
        occurredAtUtc: now,
        createdAtUtc: now,
        updatedAtUtc: now,
      );
      final rOpenBorrow = SettlementRecord(
        id: '3',
        kind: SettlementKind.borrow,
        status: SettlementStatus.open,
        title: 'Open Borrow (default settled=0)',
        amount: Money(amountMinor: 4000, currencyCode: 'CNY'),
        occurredAtUtc: now,
        createdAtUtc: now,
        updatedAtUtc: now,
      );
      final rFullSettled = SettlementRecord(
        id: '4',
        kind: SettlementKind.lend,
        status: SettlementStatus.settled,
        title: 'Full Settled (default settled=amount)',
        amount: Money(amountMinor: 9000, currencyCode: 'CNY'),
        occurredAtUtc: now,
        settledAtUtc: now,
        createdAtUtc: now,
        updatedAtUtc: now,
      );

      // Verify backward-compat default settledAmount
      expect(rOpenBorrow.settledAmount.amountMinor, equals(0));
      expect(rFullSettled.settledAmount.amountMinor, equals(9000));
      expect(rPartialReimburse.settledProgressBps, equals(3000));
      expect(rPartialLend.settledProgressBps, equals(2500));

      final totals = SettlementTotals.compute([
        rPartialReimburse,
        rPartialLend,
        rOpenBorrow,
        rFullSettled,
      ]);
      expect(totals.pendingReimburse.amountMinor, equals(7000));
      expect(totals.pendingLend.amountMinor, equals(15000));
      expect(totals.pendingInflowTotal.amountMinor, equals(22000));
      expect(totals.pendingBorrow.amountMinor, equals(4000));
      expect(totals.netReceivable.amountMinor, equals(18000));
      // 3000 + 5000 + 0 + 9000 = 17000
      expect(totals.settledTotal.amountMinor, equals(17000));
      expect(totals.openCount, equals(3));
      expect(totals.settledCount, equals(1));
      expect(totals.openReimburseCount, equals(1));
      expect(totals.openLendCount, equals(1));
      expect(totals.openBorrowCount, equals(1));
    });
  });
}
