import 'package:coinpouch/core/database/app_database.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/exchange_rate_repository.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/features/ledger/data/ledger_providers.dart';
import 'package:coinpouch/features/ledger/domain/quick_note_parser.dart';
import 'package:coinpouch/features/piggy_bank/piggy_bank.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('PiggyBankRepositoryImpl & Riverpod providers', () {
    late AppDatabase db;
    late DriftExchangeRateRepository exchangeRates;
    late PiggyBankRepositoryImpl service;
    final fixedNowUtc = DateTime.utc(2026, 12, 29, 10, 0);
    final dayUtc = DateTime.utc(2026, 12, 29);

    setUp(() {
      db = AppDatabase.inMemory();
      exchangeRates = DriftExchangeRateRepository(db);
      service = PiggyBankRepositoryImpl(
        db: db,
        exchangeRateRepository: exchangeRates,
        defaultBaseCurrency: 'CNY',
        clockUtc: () => fixedNowUtc,
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('supports full jar CRUD, deposit/withdraw math, BigInt progressPermille, and cascade delete', () async {
      final jar = await service.createJar(
        name: '攒钱去旅行',
        iconKey: 'plane',
        colorKey: 'sky',
        targetAmountMinor: 100000, // ¥1,000.00
        currency: 'CNY',
      );

      expect(jar.name, equals('攒钱去旅行'));
      expect(jar.iconKey, equals('plane'));
      expect(jar.colorKey, equals('sky'));
      expect(jar.targetAmountMinor, equals(100000));
      expect(jar.currency, equals('CNY'));

      // Deposit ¥333.33 -> 33333 / 100000 = 333 permille (exact BigInt floor)
      await service.depositToJar(
        jarId: jar.id,
        amountMinor: 33333,
        currency: 'CNY',
        occurredAtUtc: dayUtc,
        title: '工资定投',
      );
      var overview = await service.getOverview();
      expect(overview.totalJarCount, equals(1));
      expect(overview.jars.single.balanceMinor, equals(33333));
      expect(overview.jars.single.totalDepositedMinor, equals(33333));
      expect(overview.jars.single.totalOutflowMinor, equals(0));
      expect(overview.jars.single.progressPermille, equals(333));
      expect(overview.jars.single.isGoalReached, isFalse);
      expect(overview.totalSavedIn('CNY'), equals(Money(amountMinor: 33333, currencyCode: 'CNY')));

      // Withdraw ¥33.33 -> balance ¥300.00 (30000 minor) -> 300 permille
      await service.withdrawFromJar(
        jarId: jar.id,
        amountMinor: 3333,
        currency: 'CNY',
        occurredAtUtc: dayUtc,
        title: '临时转出',
      );
      overview = await service.getOverview();
      expect(overview.jars.single.balanceMinor, equals(30000));
      expect(overview.jars.single.totalDepositedMinor, equals(33333));
      expect(overview.jars.single.totalOutflowMinor, equals(3333));
      expect(overview.jars.single.progressPermille, equals(300));

      // Deposit another ¥800.00 -> balance ¥1,100.00 -> capped at 1000 permille!
      await service.depositToJar(
        jarId: jar.id,
        amountMinor: 80000,
        currency: 'CNY',
        occurredAtUtc: dayUtc,
      );
      overview = await service.getOverview();
      expect(overview.jars.single.balanceMinor, equals(110000));
      expect(overview.jars.single.progressPermille, equals(1000));
      expect(overview.jars.single.isGoalReached, isTrue);
      expect(
        overview.jars.single.remainingToTarget,
        equals(Money.zero('CNY')),
      );

      // Update jar metadata & clear target
      final updated = await service.updateJar(
        jarId: jar.id,
        name: '日本关西旅行基金',
        clearTargetAmount: true,
      );
      expect(updated.name, equals('日本关西旅行基金'));
      expect(updated.targetAmountMinor, isNull);

      // Delete jar cascades entries
      await service.deleteJar(jar.id);
      expect(await service.getJarById(jar.id), isNull);
      expect(await service.getEntriesForJar(jar.id), isEmpty);
    });

    test('enforces exact integer insufficient balance guard on withdrawFromJar and spendFromJar', () async {
      final jar = await service.createJar(name: '私房钱', currency: 'CNY');
      await service.depositToJar(
        jarId: jar.id,
        amountMinor: 5000, // ¥50.00
        currency: 'CNY',
        occurredAtUtc: dayUtc,
      );

      // Withdraw ¥50.01 (5001) -> rejected
      await expectLater(
        () => service.withdrawFromJar(
          jarId: jar.id,
          amountMinor: 5001,
          currency: 'CNY',
          occurredAtUtc: dayUtc,
        ),
        throwsA(
          isA<InsufficientJarBalanceException>()
              .having((e) => e.availableMinor, 'availableMinor', 5000)
              .having((e) => e.requestedMinor, 'requestedMinor', 5001),
        ),
      );

      // Spend ¥50.01 (5001) -> rejected AND creates zero ledger transactions!
      await expectLater(
        () => service.spendFromJar(
          jarId: jar.id,
          amountMinor: 5001,
          currency: 'CNY',
          occurredAtUtc: dayUtc,
          category: LedgerCategory.food,
          merchant: '淘宝闪购',
          alsoLogExpense: true,
        ),
        throwsA(isA<InsufficientJarBalanceException>()),
      );
      expect(await db.ledgerDao.getAllTransactions(), isEmpty);
    });

    test('spendFromJar atomically links LedgerTransaction when alsoLogExpense=true and skips ledger when false', () async {
      final jar = await service.createJar(name: '私房钱', currency: 'CNY');
      await service.depositToJar(
        jarId: jar.id,
        amountMinor: 10000, // ¥100.00
        currency: 'CNY',
        occurredAtUtc: dayUtc,
      );

      // 1. alsoLogExpense = true -> deducts ¥27.26 AND inserts linked LedgerTransaction
      final linked = await service.spendFromJar(
        jarId: jar.id,
        amountMinor: 2726,
        currency: 'CNY',
        occurredAtUtc: dayUtc,
        category: LedgerCategory.food,
        merchant: '淘宝闪购',
        notes: '外卖',
        alsoLogExpense: true,
      );
      expect(linked.entry.kind, equals(SavingsJarKind.spend));
      expect(linked.entry.amountMinor, equals(2726));
      expect(linked.ledgerTransaction, isNotNull);
      expect(linked.entry.linkedLedgerTxId, equals(linked.ledgerTransaction!.id));
      expect(linked.ledgerTransaction!.category, equals(LedgerCategory.food));
      expect(linked.ledgerTransaction!.merchant, equals('淘宝闪购'));
      expect(linked.ledgerTransaction!.amount.amountMinor, equals(2726));

      // 2. alsoLogExpense = false -> deducts ¥10.00 without adding ledger row
      final unlinked = await service.spendFromJar(
        jarId: jar.id,
        amountMinor: 1000,
        currency: 'CNY',
        occurredAtUtc: dayUtc,
        category: LedgerCategory.shopping,
        merchant: '小礼物',
        alsoLogExpense: false,
      );
      expect(unlinked.entry.linkedLedgerTxId, isNull);
      expect(unlinked.ledgerTransaction, isNull);

      final allLedgerTxs = await db.ledgerDao.getAllTransactions();
      expect(allLedgerTxs, hasLength(1));
      final overview = await service.getOverview();
      expect(overview.jars.single.balanceMinor, equals(10000 - 2726 - 1000));
    });

    test('Riverpod piggyBankOverviewProvider and jarEntriesStreamProvider emit reactive updates', () async {
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          ledgerClockProvider.overrideWithValue(() => fixedNowUtc),
        ],
      );
      addTearDown(container.dispose);

      final overviewSub = container.listen(piggyBankOverviewProvider, (_, _) {});
      addTearDown(overviewSub.close);
      final initialOverview = await container.read(piggyBankOverviewProvider.future);
      expect(initialOverview.jars, isEmpty);

      final svc = container.read(piggyBankServiceProvider);
      final jar = await svc.createJar(name: '旅行基金', targetAmountMinor: 50000);
      await svc.depositToJar(
        jarId: jar.id,
        amountMinor: 12500,
        currency: 'CNY',
        occurredAtUtc: dayUtc,
        title: '第一笔攒钱',
      );

      final entriesProvider = jarEntriesStreamProvider(jar.id);
      final entriesSub = container.listen(entriesProvider, (_, _) {});
      addTearDown(entriesSub.close);
      final entries = await container.read(entriesProvider.future);
      expect(entries, hasLength(1));
      expect(entries.single.amountMinor, equals(12500));

      final overview = await svc.watchOverview().firstWhere(
        (o) => o.jars.isNotEmpty && o.jars.single.balanceMinor == 12500,
      );
      expect(overview.jars.single.progressPermille, equals(250));
    });
  });

  group('QuickNoteParser (「随心记」 pure-integer smart parser)', () {
    const parser = QuickNoteParser();

    test('parses all core Chinese and mixed 1-line patterns with exact integer minor units', () {
      // "午饭 25"
      final r1 = parser.parse('午饭 25');
      expect(r1, isNotNull);
      expect(r1!.amountMinor, equals(2500));
      expect(r1.type, equals(LedgerTransactionType.expense));
      expect(r1.merchant, equals('午饭'));
      expect(r1.category, equals(LedgerCategory.food));
      expect(r1.account, isNull);

      // "25 午饭"
      final r2 = parser.parse('25 午饭');
      expect(r2, isNotNull);
      expect(r2!.amountMinor, equals(2500));
      expect(r2.type, equals(LedgerTransactionType.expense));
      expect(r2.merchant, equals('午饭'));
      expect(r2.category, equals(LedgerCategory.food));

      // "咖啡 18.5"
      final r3 = parser.parse('咖啡 18.5');
      expect(r3, isNotNull);
      expect(r3!.amountMinor, equals(1850));
      expect(r3.type, equals(LedgerTransactionType.expense));
      expect(r3.merchant, equals('咖啡'));
      expect(r3.category, equals(LedgerCategory.food));

      // "收入 工资 8500"
      final r4 = parser.parse('收入 工资 8500');
      expect(r4, isNotNull);
      expect(r4!.amountMinor, equals(850000));
      expect(r4.type, equals(LedgerTransactionType.income));
      expect(r4.merchant, equals('工资'));
      expect(r4.category, equals(LedgerCategory.salary));
      expect(r4.account, isNull);

      // "+200 红包"
      final r5 = parser.parse('+200 红包');
      expect(r5, isNotNull);
      expect(r5!.amountMinor, equals(20000));
      expect(r5.type, equals(LedgerTransactionType.income));
      expect(r5.merchant, equals('红包'));
      expect(r5.category.isIncome, isTrue);

      // "打车 14.8 微信"
      final r6 = parser.parse('打车 14.8 微信');
      expect(r6, isNotNull);
      expect(r6!.amountMinor, equals(1480));
      expect(r6.type, equals(LedgerTransactionType.expense));
      expect(r6.merchant, equals('打车'));
      expect(r6.category, equals(LedgerCategory.transport));
      expect(r6.account, equals(PaymentAccount.wechat));

      // "28.5" (amount-only)
      final r7 = parser.parse('28.5');
      expect(r7, isNotNull);
      expect(r7!.amountMinor, equals(2850));
      expect(r7.type, equals(LedgerTransactionType.expense));
      expect(r7.merchant, isEmpty);
      expect(r7.category, equals(LedgerCategory.otherExpense));
      expect(r7.account, isNull);

      // Compact attached input "午饭25元 支付宝"
      final r8 = parser.parse('午饭25元 支付宝');
      expect(r8, isNotNull);
      expect(r8!.amountMinor, equals(2500));
      expect(r8.merchant, equals('午饭'));
      expect(r8.category, equals(LedgerCategory.food));
      expect(r8.account, equals(PaymentAccount.alipay));
    });

    test('returns null for empty, non-numeric, zero, or excess-decimal inputs', () {
      expect(parser.parse(''), isNull);
      expect(parser.parse('   '), isNull);
      expect(parser.parse('只有文字没有数字'), isNull);
      expect(parser.parse('午饭 0'), isNull);
      expect(parser.parse('午饭 12.345'), isNull);
    });
  });
}
