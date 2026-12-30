import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leakguard/core/database/app_database.dart';
import 'package:leakguard/core/domain/domain.dart';
import 'package:leakguard/core/money/exchange_rate_repository.dart';
import 'package:leakguard/core/money/money.dart';
import 'package:leakguard/features/claims/data/claims_repository_impl.dart';
import 'package:leakguard/features/ledger/data/drift_ledger_repository.dart';
import 'package:leakguard/features/ledger/data/ledger_providers.dart';
import 'package:leakguard/features/ledger/data/ledger_subscription_bridge_impl.dart';
import 'package:leakguard/features/ledger/domain/ledger_repository.dart';
import 'package:leakguard/features/ledger/domain/ledger_subscription_bridge.dart';
import 'package:leakguard/features/subscriptions/data/drift_subscription_repository.dart';
import 'package:leakguard/features/subscriptions/domain/renewal_scheduler.dart';
import 'package:leakguard/features/subscriptions/domain/subscription_repository.dart';

void main() {
  group('LedgerSubscriptionBridgeService (BRIDGE-01..BRIDGE-08)', () {
    late AppDatabase db;
    late DriftExchangeRateRepository fxRepo;
    late DriftSubscriptionRepository subRepo;
    late ClaimsRepositoryImpl claimsRepo;
    late DriftLedgerRepository ledgerRepo;
    late LedgerSubscriptionBridgeServiceImpl bridge;
    late DateTime fakeNowUtc;

    setUp(() {
      db = AppDatabase.inMemory();
      fxRepo = DriftExchangeRateRepository(db);
      fakeNowUtc = DateTime.utc(2026, 12, 28, 10, 0);
      subRepo = DriftSubscriptionRepository(
        db,
        scheduler: const DefaultRenewalScheduler(),
        clockUtc: () => fakeNowUtc,
      );
      claimsRepo = ClaimsRepositoryImpl(
        db: db,
        exchangeRateRepository: fxRepo,
      );
      ledgerRepo = DriftLedgerRepository(
        db: db,
        exchangeRateRepository: fxRepo,
        clockUtc: () => fakeNowUtc,
      );
      bridge = LedgerSubscriptionBridgeServiceImpl(
        db: db,
        exchangeRateRepository: fxRepo,
        scheduler: const DefaultRenewalScheduler(),
        clockUtc: () => fakeNowUtc,
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('BRIDGE-01: advanceAndLogSubscriptionBilling atomically logs expense and advances month-end anchor without drift', () async {
      final sub = await subRepo.createSubscription(
        SubscriptionDraft(
          name: 'iCloud+ 2TB',
          providerChannel: BillingChannel.alipay,
          category: SubscriptionCategory.cloud,
          amount: Money(amountMinor: 6800, currencyCode: 'CNY'),
          billingCycle: BillingCycle.monthly,
          anchorDayOfMonth: 31,
          nextBillingAtUtc: DateTime.utc(2026, 1, 31),
        ),
      );

      final result = await bridge.advanceAndLogSubscriptionBilling(
        subscriptionId: sub.id,
        baseCurrency: 'CNY',
        nowUtc: fakeNowUtc,
      );

      expect(result.wasAlreadyLogged, isFalse);
      expect(result.alreadyLogged, isFalse);
      expect(result.ledgerTransaction.type, equals(LedgerTransactionType.expense));
      expect(result.ledgerTransaction.category, equals(LedgerCategory.subscription));
      expect(result.ledgerTransaction.account, equals(PaymentAccount.alipay));
      expect(result.ledgerTransaction.amount, equals(Money(amountMinor: 6800, currencyCode: 'CNY')));
      expect(
        result.ledgerTransaction.convertedAmount,
        equals(Money(amountMinor: 6800, currencyCode: 'CNY')),
      );
      expect(result.ledgerTransaction.linkedSubscriptionId, equals(sub.id));
      expect(
        result.ledgerTransaction.subscriptionCycleDateUtc,
        equals(DateTime.utc(2026, 1, 31)),
      );
      expect(result.ledgerTransaction.merchant, equals('iCloud+ 2TB'));

      expect(result.updatedSubscription.nextBillingAtUtc, equals(DateTime.utc(2026, 2, 28)));
      expect(result.updatedSubscription.anchorDayOfMonth, equals(31));

      // Verify persisted subscription & ledger row
      final persistedSub = await subRepo.getSubscription(sub.id);
      expect(persistedSub!.nextBillingAtUtc, equals(DateTime.utc(2026, 2, 28)));
      expect(persistedSub.anchorDayOfMonth, equals(31));
    });

    test('BRIDGE-02: cycle-level idempotency prevents duplicate charges via ux_ledger_sub_cycle', () async {
      final sub = await subRepo.createSubscription(
        SubscriptionDraft(
          name: 'Netflix',
          providerChannel: BillingChannel.creditCard,
          category: SubscriptionCategory.streaming,
          amount: Money(amountMinor: 4500, currencyCode: 'CNY'),
          billingCycle: BillingCycle.monthly,
          anchorDayOfMonth: 15,
          nextBillingAtUtc: DateTime.utc(2026, 12, 15),
        ),
      );

      final first = await bridge.advanceAndLogSubscriptionBilling(
        subscriptionId: sub.id,
        baseCurrency: 'CNY',
        cycleDateUtc: DateTime.utc(2026, 12, 15),
        nowUtc: fakeNowUtc,
      );
      expect(first.wasAlreadyLogged, isFalse);
      expect(first.updatedSubscription.nextBillingAtUtc, equals(DateTime.utc(2027, 1, 15)));

      // Second call for the exact same cycle is idempotent (no duplicate row, no double advance)
      final second = await bridge.advanceAndLogSubscriptionBilling(
        subscriptionId: sub.id,
        baseCurrency: 'CNY',
        cycleDateUtc: DateTime.utc(2026, 12, 15),
        nowUtc: fakeNowUtc,
      );
      expect(second.wasAlreadyLogged, isTrue);
      expect(second.ledgerTransaction.id, equals(first.ledgerTransaction.id));
      expect(second.updatedSubscription.nextBillingAtUtc, equals(DateTime.utc(2027, 1, 15)));

      final history = await bridge.watchLoggedHistoryForSubscription(sub.id).first;
      expect(history, hasLength(1));

      // Direct SQL duplicate insert for same (subId, cycleDate) must fail with unique index violation
      await expectLater(
        () => db.ledgerDao.insertTransaction(
          LedgerTransactionsCompanion.insert(
            id: '11111111-1111-4111-8111-111111111111',
            type: LedgerTransactionType.expense,
            category: LedgerCategory.subscription,
            amountMinor: 4500,
            currency: 'CNY',
            baseCurrency: 'CNY',
            convertedAmountMinor: 4500,
            occurredAt: DateTime.utc(2026, 12, 15).millisecondsSinceEpoch,
            linkedSubscriptionId: Value(sub.id),
            subscriptionCycleDateUtc: Value(DateTime.utc(2026, 12, 15).millisecondsSinceEpoch),
            createdAt: fakeNowUtc.millisecondsSinceEpoch,
            updatedAt: fakeNowUtc.millisecondsSinceEpoch,
          ),
        ),
        throwsA(anything),
      );
    });

    test('BRIDGE-03: trial conversion logs cycle anchored on trialEndsAtUtc and clears isTrial', () async {
      final sub = await subRepo.createSubscription(
        SubscriptionDraft(
          name: 'Claude Pro',
          providerChannel: BillingChannel.wechatPay,
          category: SubscriptionCategory.ai,
          amount: Money(amountMinor: 14500, currencyCode: 'CNY'),
          billingCycle: BillingCycle.monthly,
          anchorDayOfMonth: 28,
          nextBillingAtUtc: DateTime.utc(2026, 12, 28),
          isTrial: true,
          trialEndsAtUtc: DateTime.utc(2026, 12, 28),
        ),
      );

      final result = await bridge.advanceAndLogSubscriptionBilling(
        subscriptionId: sub.id,
        baseCurrency: 'CNY',
        nowUtc: fakeNowUtc,
      );

      expect(result.wasAlreadyLogged, isFalse);
      expect(
        result.ledgerTransaction.subscriptionCycleDateUtc,
        equals(DateTime.utc(2026, 12, 28)),
      );
      expect(result.ledgerTransaction.account, equals(PaymentAccount.wechat));
      expect(result.updatedSubscription.isTrial, isFalse);
      expect(result.updatedSubscription.trialEndsAtUtc, isNull);
      expect(result.updatedSubscription.nextBillingAtUtc, equals(DateTime.utc(2027, 1, 28)));
    });

    test('BRIDGE-04: logs foreign-currency subscription with exact fixed-point FX and guards cancelled/zero-price', () async {
      await fxRepo.upsertUserRate(
        ExchangeRate(fromCurrency: 'USD', toCurrency: 'CNY', rateMicros: 7250000),
        nowUtc: fakeNowUtc,
      );

      final usdSub = await subRepo.createSubscription(
        SubscriptionDraft(
          name: 'ChatGPT Plus',
          providerChannel: BillingChannel.webStripe,
          category: SubscriptionCategory.ai,
          amount: Money(amountMinor: 2000, currencyCode: 'USD'),
          billingCycle: BillingCycle.monthly,
          nextBillingAtUtc: DateTime.utc(2026, 12, 20),
        ),
      );

      final res = await bridge.advanceAndLogSubscriptionBilling(
        subscriptionId: usdSub.id,
        baseCurrency: 'CNY',
        nowUtc: fakeNowUtc,
      );
      expect(res.ledgerTransaction.amount, equals(Money(amountMinor: 2000, currencyCode: 'USD')));
      expect(res.ledgerTransaction.exchangeRate.rateMicros, equals(7250000));
      expect(
        res.ledgerTransaction.convertedAmount,
        equals(Money(amountMinor: 14500, currencyCode: 'CNY')),
      );
      expect(res.ledgerTransaction.account, equals(PaymentAccount.other));

      final cancelled = await subRepo.createSubscription(
        SubscriptionDraft(
          name: 'Cancelled Sub',
          amount: Money(amountMinor: 1000, currencyCode: 'CNY'),
          billingCycle: BillingCycle.monthly,
          nextBillingAtUtc: DateTime.utc(2026, 12, 10),
          status: SubscriptionStatus.cancelled,
        ),
      );
      await expectLater(
        () => bridge.advanceAndLogSubscriptionBilling(
          subscriptionId: cancelled.id,
          baseCurrency: 'CNY',
        ),
        throwsA(isA<InvalidSubscriptionSyncException>()),
      );

      final freeTier = await subRepo.createSubscription(
        SubscriptionDraft(
          name: 'Free Plan',
          amount: Money.zero('CNY'),
          billingCycle: BillingCycle.monthly,
          nextBillingAtUtc: DateTime.utc(2026, 12, 10),
        ),
      );
      await expectLater(
        () => bridge.advanceAndLogSubscriptionBilling(
          subscriptionId: freeTier.id,
          baseCurrency: 'CNY',
        ),
        throwsA(isA<InvalidSubscriptionSyncException>()),
      );
    });

    test('BRIDGE-05: findPendingDueSubscriptionsForSync & syncAllDueSubscriptions filter accurately and run idempotently', () async {
      final today = DateTime.utc(2026, 12, 28);

      final overdueActive = await subRepo.createSubscription(
        SubscriptionDraft(
          name: 'Spotify',
          providerChannel: BillingChannel.wechatPay,
          amount: Money(amountMinor: 1500, currencyCode: 'CNY'),
          billingCycle: BillingCycle.monthly,
          nextBillingAtUtc: DateTime.utc(2026, 12, 25),
          status: SubscriptionStatus.active,
        ),
      );
      final dueTodayPendingCancel = await subRepo.createSubscription(
        SubscriptionDraft(
          name: 'Adobe CC',
          providerChannel: BillingChannel.creditCard,
          amount: Money(amountMinor: 8800, currencyCode: 'CNY'),
          billingCycle: BillingCycle.monthly,
          nextBillingAtUtc: DateTime.utc(2026, 12, 28),
          status: SubscriptionStatus.pendingCancel,
        ),
      );
      await subRepo.createSubscription(
        SubscriptionDraft(
          name: 'Old Cancelled',
          amount: Money(amountMinor: 3000, currencyCode: 'CNY'),
          billingCycle: BillingCycle.monthly,
          nextBillingAtUtc: DateTime.utc(2026, 12, 1),
          status: SubscriptionStatus.cancelled,
        ),
      );
      final alreadyLoggedSub = await subRepo.createSubscription(
        SubscriptionDraft(
          name: 'Already Synced',
          amount: Money(amountMinor: 2000, currencyCode: 'CNY'),
          billingCycle: BillingCycle.monthly,
          nextBillingAtUtc: DateTime.utc(2026, 12, 28),
          status: SubscriptionStatus.active,
        ),
      );
      // Pre-insert a ledger entry for alreadyLoggedSub's 2026-12-28 cycle (without advancing sub)
      await ledgerRepo.addTransaction(
        LedgerTransactionDraft(
          type: LedgerTransactionType.expense,
          category: LedgerCategory.subscription,
          amount: Money(amountMinor: 2000, currencyCode: 'CNY'),
          occurredAtUtc: DateTime.utc(2026, 12, 28),
          linkedSubscriptionId: alreadyLoggedSub.id,
          subscriptionCycleDateUtc: DateTime.utc(2026, 12, 28),
        ),
      );

      final pending = await bridge.findPendingDueSubscriptionsForSync(todayUtc: today);
      expect(
        pending.map((c) => c.subscription.id).toList(),
        equals([overdueActive.id, dueTodayPendingCancel.id]),
      );
      expect(pending.first.daysOverdue, equals(3));
      expect(pending.first.suggestedAccount, equals(PaymentAccount.wechat));
      expect(pending.last.daysOverdue, equals(0));
      expect(pending.last.suggestedAccount, equals(PaymentAccount.creditCard));

      // Reactive stream agrees
      final watchedPending = await bridge.watchPendingDueSubscriptionsForSync(todayUtc: today).first;
      expect(watchedPending.map((c) => c.subscription.id).toList(), equals([overdueActive.id, dueTodayPendingCancel.id]));

      // Batch 1-tap sync logs both pending subs
      final batch = await bridge.syncAllDueSubscriptions(
        todayUtc: today,
        baseCurrency: 'CNY',
        nowUtc: fakeNowUtc,
      );
      expect(batch.newlyLoggedCount, equals(2));
      expect(batch.alreadyLoggedCount, equals(0));
      expect(batch.totalConvertedLogged, equals(Money(amountMinor: 10300, currencyCode: 'CNY')));

      // Re-running batch sync is idempotent -> 0 pending
      final secondBatch = await bridge.syncAllDueSubscriptions(
        todayUtc: today,
        baseCurrency: 'CNY',
        nowUtc: fakeNowUtc,
      );
      expect(secondBatch.newlyLoggedCount, equals(0));
      expect(secondBatch.results, isEmpty);
      expect(secondBatch.totalConvertedLogged, equals(Money.zero('CNY')));
    });

    test('BRIDGE-06: promoteExpenseToClaim atomically creates ExpenseItem with FX, idempotently handles retry, and rejects income / cross-project double-promotion', () async {
      await fxRepo.upsertUserRate(
        ExchangeRate(fromCurrency: 'USD', toCurrency: 'CNY', rateMicros: 7250000),
        nowUtc: fakeNowUtc,
      );

      final project = await claimsRepo.createProject(
        title: 'Q4 Client Summit',
        baseCurrency: 'CNY',
        nowUtc: fakeNowUtc,
      );
      final otherProject = await claimsRepo.createProject(
        title: 'Other Trip',
        baseCurrency: 'CNY',
        nowUtc: fakeNowUtc,
      );

      final ledgerExpense = await ledgerRepo.addTransaction(
        LedgerTransactionDraft(
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amount: Money(amountMinor: 5000, currencyCode: 'USD'),
          occurredAtUtc: DateTime.utc(2026, 12, 18),
          merchant: 'Client Dinner',
          notes: 'Team dinner',
          baseCurrency: 'CNY',
        ),
      );

      final promoted = await bridge.promoteExpenseToClaim(
        ledgerTransactionId: ledgerExpense.id,
        targetProjectId: project.id,
        nowUtc: fakeNowUtc,
      );
      expect(promoted.wasAlreadyLinked, isFalse);
      expect(promoted.expenseItem.projectId, equals(project.id));
      expect(promoted.expenseItem.category, equals(ExpenseCategory.meal));
      expect(promoted.expenseItem.amount, equals(Money(amountMinor: 5000, currencyCode: 'USD')));
      expect(
        promoted.expenseItem.convertedAmount,
        equals(Money(amountMinor: 36250, currencyCode: 'CNY')),
      );
      expect(promoted.updatedLedgerTransaction.isReimbursable, isTrue);
      expect(promoted.updatedLedgerTransaction.linkedExpenseId, equals(promoted.expenseItem.id));

      // Idempotent repeat on same project returns same ExpenseItem with wasAlreadyLinked == true
      final retry = await bridge.promoteTransactionToClaim(
        transactionId: ledgerExpense.id,
        projectId: project.id,
        nowUtc: fakeNowUtc,
      );
      expect(retry.wasAlreadyLinked, isTrue);
      expect(retry.expenseItem.id, equals(promoted.expenseItem.id));

      // Attempting to promote the already-linked transaction to a DIFFERENT project throws InvalidLedgerPromotionException
      await expectLater(
        () => bridge.promoteTransactionToClaim(
          transactionId: ledgerExpense.id,
          projectId: otherProject.id,
          nowUtc: fakeNowUtc,
        ),
        throwsA(isA<InvalidLedgerPromotionException>()),
      );

      // Promoting an income transaction throws InvalidLedgerPromotionException
      final income = await ledgerRepo.addTransaction(
        LedgerTransactionDraft(
          type: LedgerTransactionType.income,
          category: LedgerCategory.salary,
          amount: Money(amountMinor: 500000, currencyCode: 'CNY'),
          occurredAtUtc: DateTime.utc(2026, 12, 18),
        ),
      );
      await expectLater(
        () => bridge.promoteExpenseToClaim(
          ledgerTransactionId: income.id,
          targetProjectId: project.id,
        ),
        throwsA(isA<InvalidLedgerPromotionException>()),
      );
    });

    test('BRIDGE-07: ON DELETE SET NULL preserves historical ledger transactions when Subscription or ExpenseItem is deleted', () async {
      final sub = await subRepo.createSubscription(
        SubscriptionDraft(
          name: 'YouTube Premium',
          providerChannel: BillingChannel.googlePlay,
          amount: Money(amountMinor: 3500, currencyCode: 'CNY'),
          billingCycle: BillingCycle.monthly,
          nextBillingAtUtc: DateTime.utc(2026, 12, 10),
        ),
      );
      final logged = await bridge.advanceAndLogSubscriptionBilling(
        subscriptionId: sub.id,
        baseCurrency: 'CNY',
        nowUtc: fakeNowUtc,
      );

      final project = await claimsRepo.createProject(
        title: 'Work Trip',
        baseCurrency: 'CNY',
        nowUtc: fakeNowUtc,
      );
      final claimTx = await ledgerRepo.addTransaction(
        LedgerTransactionDraft(
          type: LedgerTransactionType.expense,
          category: LedgerCategory.transport,
          amount: Money(amountMinor: 12000, currencyCode: 'CNY'),
          occurredAtUtc: DateTime.utc(2026, 12, 12),
          merchant: 'Didi Taxi',
        ),
      );
      final promoted = await bridge.promoteExpenseToClaim(
        ledgerTransactionId: claimTx.id,
        targetProjectId: project.id,
        nowUtc: fakeNowUtc,
      );

      // Delete both parent Subscription and parent ExpenseItem
      await subRepo.deleteSubscription(sub.id);
      await claimsRepo.deleteExpense(promoted.expenseItem.id);

      // Historical ledger transactions remain completely intact with nulled FKs
      final preservedSubTx = await ledgerRepo.getTransactionById(logged.ledgerTransaction.id);
      expect(preservedSubTx, isNotNull);
      expect(preservedSubTx!.amount, equals(Money(amountMinor: 3500, currencyCode: 'CNY')));
      expect(preservedSubTx.merchant, equals('YouTube Premium'));
      expect(preservedSubTx.linkedSubscriptionId, isNull);

      final preservedClaimTx = await ledgerRepo.getTransactionById(claimTx.id);
      expect(preservedClaimTx, isNotNull);
      expect(preservedClaimTx!.amount, equals(Money(amountMinor: 12000, currencyCode: 'CNY')));
      expect(preservedClaimTx.merchant, equals('Didi Taxi'));
      expect(preservedClaimTx.linkedExpenseId, isNull);

      final fkViolations = await db.customSelect('PRAGMA foreign_key_check;').get();
      expect(fkViolations, isEmpty);
    });

    test('BRIDGE-08: watchLoggedHistoryForSubscription streams ordered history + cumulative total; prefill & back-link work end-to-end', () async {
      final sub = await subRepo.createSubscription(
        SubscriptionDraft(
          name: 'Notion Plus',
          providerChannel: BillingChannel.bankDebit,
          category: SubscriptionCategory.productivity,
          amount: Money(amountMinor: 7200, currencyCode: 'CNY'),
          billingCycle: BillingCycle.monthly,
          anchorDayOfMonth: 10,
          nextBillingAtUtc: DateTime.utc(2026, 11, 10),
        ),
      );

      // Sync 2 sequential cycles (Nov 10 -> Dec 10 -> Jan 10)
      await bridge.advanceAndLogSubscriptionBilling(
        subscriptionId: sub.id,
        baseCurrency: 'CNY',
        nowUtc: DateTime.utc(2026, 11, 10, 9, 0),
      );
      await bridge.advanceAndLogSubscriptionBilling(
        subscriptionId: sub.id,
        baseCurrency: 'CNY',
        nowUtc: DateTime.utc(2026, 12, 10, 9, 0),
      );

      final history = await bridge.watchLoggedHistoryForSubscription(sub.id).first;
      expect(history, hasLength(2));
      expect(history[0].occurredAtUtc, equals(DateTime.utc(2026, 12, 10)));
      expect(history[1].occurredAtUtc, equals(DateTime.utc(2026, 11, 10)));

      final summary = await bridge
          .watchLoggedHistorySummaryForSubscription(sub.id, baseCurrency: 'CNY')
          .first;
      expect(summary.count, equals(2));
      expect(summary.cumulativeTotal, equals(Money(amountMinor: 14400, currencyCode: 'CNY')));

      // Prefill from normal ledger expense ("设为固定订阅") + back-link
      final gymTx = await ledgerRepo.addTransaction(
        LedgerTransactionDraft(
          type: LedgerTransactionType.expense,
          category: LedgerCategory.health,
          amount: Money(amountMinor: 19900, currencyCode: 'CNY'),
          account: PaymentAccount.wechat,
          occurredAtUtc: DateTime.utc(2026, 1, 31),
          merchant: 'Keep Gym',
          notes: 'Monthly pass',
        ),
      );

      final prefill = bridge.buildSubscriptionPrefill(gymTx);
      expect(prefill.name, equals('Keep Gym'));
      expect(prefill.amount, equals(Money(amountMinor: 19900, currencyCode: 'CNY')));
      expect(prefill.category, equals(SubscriptionCategory.fitness));
      expect(prefill.providerChannel, equals(BillingChannel.wechatPay));
      expect(prefill.anchorDayOfMonth, equals(31));
      expect(prefill.nextBillingAtUtc, equals(DateTime.utc(2026, 2, 28)));

      final draft = bridge.buildSubscriptionDraftFromTransaction(gymTx);
      final newSub = await subRepo.createSubscription(draft);

      await bridge.linkExistingTransactionToSubscription(
        ledgerTransactionId: gymTx.id,
        subscriptionId: newSub.id,
        cycleDateUtc: gymTx.occurredAtUtc,
        nowUtc: fakeNowUtc,
      );

      final newSubHistory = await bridge.watchLoggedHistoryForSubscription(newSub.id).first;
      expect(newSubHistory, hasLength(1));
      expect(newSubHistory.single.id, equals(gymTx.id));
      expect(newSubHistory.single.subscriptionCycleDateUtc, equals(DateTime.utc(2026, 1, 31)));

      // Verify pure enum mappers directly
      expect(
        mapBillingChannelToPaymentAccount(BillingChannel.bankDebit),
        equals(PaymentAccount.bankCard),
      );
      expect(
        mapPaymentAccountToBillingChannel(PaymentAccount.creditCard),
        equals(BillingChannel.creditCard),
      );
      expect(
        mapLedgerCategoryToExpenseCategory(LedgerCategory.travel),
        equals(ExpenseCategory.lodging),
      );
      expect(
        mapLedgerCategoryToSubscriptionCategory(LedgerCategory.entertainment),
        equals(SubscriptionCategory.streaming),
      );
      expect(
        mapSubscriptionCategoryToLedgerCategory(SubscriptionCategory.ai),
        equals(LedgerCategory.subscription),
      );

      // Verify Riverpod bridge providers work cleanly (Riverpod 3 pauses unlistened StreamProviders)
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          ledgerClockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 28)),
          ledgerBaseCurrencyProvider.overrideWithValue('CNY'),
        ],
      );
      addTearDown(container.dispose);

      expect(
        container.read(ledgerBridgeProvider),
        same(container.read(ledgerSubscriptionBridgeProvider)),
      );

      final historyProvider = subscriptionLoggedHistoryProvider(sub.id);
      final historySub = container.listen(historyProvider, (_, _) {});
      addTearDown(historySub.close);
      final providerHistory = await container.read(historyProvider.future);
      expect(providerHistory.count, equals(2));
      expect(providerHistory.cumulativeTotal, equals(Money(amountMinor: 14400, currencyCode: 'CNY')));

      final billingListProvider = subscriptionBillingHistoryProvider(sub.id);
      final billingListSub = container.listen(billingListProvider, (_, _) {});
      addTearDown(billingListSub.close);
      final billingList = await container.read(billingListProvider.future);
      expect(billingList, hasLength(2));

      final pendingSub = container.listen(pendingDueSubscriptionsProvider, (_, _) {});
      addTearDown(pendingSub.close);
      final providerPending = await container.read(pendingDueSubscriptionsProvider.future);
      // `sub` (Notion Plus) was advanced to 2027-01-10 (> 2026-12-28), whereas
      // `newSub` (Keep Gym) has nextBillingAtUtc = 2026-02-28 (<= 2026-12-28).
      expect(providerPending, hasLength(1));
      expect(providerPending.single.subscription.id, equals(newSub.id));
      expect(providerPending.single.cycleDateUtc, equals(DateTime.utc(2026, 2, 28)));
    });
  });
}
