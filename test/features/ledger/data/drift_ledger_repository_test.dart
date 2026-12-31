import 'package:coinpouch/core/database/app_database.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/exchange_rate_repository.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/features/ledger/data/drift_ledger_repository.dart';
import 'package:coinpouch/features/ledger/data/ledger_providers.dart';
import 'package:coinpouch/features/ledger/domain/ledger_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DriftLedgerRepository (LDG-01..LDG-05 & LDG-12 budget CRUD)', () {
    late AppDatabase db;
    late DriftExchangeRateRepository fxRepo;
    late DriftLedgerRepository repo;
    late DateTime fakeNowUtc;

    setUp(() {
      db = AppDatabase.inMemory();
      fxRepo = DriftExchangeRateRepository(db);
      fakeNowUtc = DateTime.utc(2026, 12, 28, 10, 30);
      repo = DriftLedgerRepository(
        db: db,
        exchangeRateRepository: fxRepo,
        clockUtc: () => fakeNowUtc,
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('LDG-01: full CRUD lifecycle normalizes occurredAtUtc to UTC midnight and throws EntityNotFoundException on missing IDs', () async {
      final created = await repo.addTransaction(
        LedgerTransactionDraft(
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amount: Money(amountMinor: 4250, currencyCode: 'CNY'),
          account: PaymentAccount.wechat,
          occurredAtUtc: DateTime.utc(2026, 12, 15, 18, 45, 30),
          merchant: '  Blue Bottle Coffee  ',
          notes: 'Latte',
        ),
      );

      expect(created.id, hasLength(36));
      expect(created.occurredAtUtc, equals(DateTime.utc(2026, 12, 15)));
      expect(created.merchant, equals('Blue Bottle Coffee'));
      expect(created.convertedAmount, equals(Money(amountMinor: 4250, currencyCode: 'CNY')));
      expect(created.exchangeRate, equals(ExchangeRate.identity('CNY')));
      expect(created.createdAtUtc, equals(fakeNowUtc));

      final fetched = await repo.getTransactionById(created.id);
      expect(fetched, equals(created));

      final watched = await repo.watchTransactionById(created.id).first;
      expect(watched, equals(created));

      fakeNowUtc = DateTime.utc(2026, 12, 28, 12, 0);
      final updated = await repo.updateTransaction(
        created.copyWith(
          amount: Money(amountMinor: 5500, currencyCode: 'CNY'),
          account: PaymentAccount.alipay,
          notes: 'Latte + croissant',
        ),
      );
      expect(updated.amount, equals(Money(amountMinor: 5500, currencyCode: 'CNY')));
      expect(updated.convertedAmount, equals(Money(amountMinor: 5500, currencyCode: 'CNY')));
      expect(updated.account, equals(PaymentAccount.alipay));
      expect(updated.updatedAtUtc, equals(fakeNowUtc));

      await repo.deleteTransaction(created.id);
      expect(await repo.getTransactionById(created.id), isNull);

      await expectLater(
        () => repo.updateTransaction(updated),
        throwsA(isA<EntityNotFoundException>()),
      );
      await expectLater(
        () => repo.deleteTransaction('00000000-0000-4000-8000-000000000000'),
        throwsA(isA<EntityNotFoundException>()),
      );
    });

    test('LDG-02: persists exact BigInt multi-currency convertedAmount for USD and JPY into CNY', () async {
      await fxRepo.upsertUserRate(
        ExchangeRate(fromCurrency: 'USD', toCurrency: 'CNY', rateMicros: 7250000),
        nowUtc: fakeNowUtc,
      );
      await fxRepo.upsertUserRate(
        ExchangeRate(fromCurrency: 'JPY', toCurrency: 'CNY', rateMicros: 48333),
        nowUtc: fakeNowUtc,
      );

      final usdTx = await repo.addTransaction(
        LedgerTransactionDraft(
          type: LedgerTransactionType.expense,
          category: LedgerCategory.shopping,
          amount: Money(amountMinor: 1000, currencyCode: 'USD'),
          occurredAtUtc: DateTime.utc(2026, 12, 10),
          baseCurrency: 'CNY',
        ),
      );
      expect(usdTx.exchangeRate.rateMicros, equals(7250000));
      expect(usdTx.convertedAmount, equals(Money(amountMinor: 7250, currencyCode: 'CNY')));

      final jpyTx = await repo.addTransaction(
        LedgerTransactionDraft(
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amount: Money(amountMinor: 1500, currencyCode: 'JPY'),
          occurredAtUtc: DateTime.utc(2026, 12, 11),
          baseCurrency: 'CNY',
        ),
      );
      // 1500 JPY * 48333 / 1_000_000 * 100 = 7249.95 -> halfUp = 7250 CNY minor units
      expect(jpyTx.convertedAmount, equals(Money(amountMinor: 7250, currencyCode: 'CNY')));
    });

    test('LDG-03: enforces category/type match, positive amount, and expense-only reimbursable constraint', () async {
      // income + expense category -> ArgumentError
      await expectLater(
        () => repo.addTransaction(
          LedgerTransactionDraft(
            type: LedgerTransactionType.income,
            category: LedgerCategory.food,
            amount: Money(amountMinor: 1000, currencyCode: 'CNY'),
            occurredAtUtc: DateTime.utc(2026, 12, 1),
          ),
        ),
        throwsArgumentError,
      );

      // income + isReimbursable: true -> ArgumentError
      await expectLater(
        () => repo.addTransaction(
          LedgerTransactionDraft(
            type: LedgerTransactionType.income,
            category: LedgerCategory.salary,
            amount: Money(amountMinor: 1000, currencyCode: 'CNY'),
            occurredAtUtc: DateTime.utc(2026, 12, 1),
            isReimbursable: true,
          ),
        ),
        throwsArgumentError,
      );

      // amountMinor == 0 -> ArgumentError
      await expectLater(
        () => repo.addTransaction(
          LedgerTransactionDraft(
            type: LedgerTransactionType.expense,
            category: LedgerCategory.food,
            amount: Money.zero('CNY'),
            occurredAtUtc: DateTime.utc(2026, 12, 1),
          ),
        ),
        throwsArgumentError,
      );
    });

    test('LDG-04: watchTransactionsForMonth enforces left-closed right-open UTC month boundaries and DESC ordering', () async {
      await repo.addTransaction(
        LedgerTransactionDraft(
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amount: Money(amountMinor: 1000, currencyCode: 'CNY'),
          occurredAtUtc: DateTime.utc(2026, 11, 30),
          merchant: 'Nov30',
        ),
      );
      await repo.addTransaction(
        LedgerTransactionDraft(
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amount: Money(amountMinor: 2000, currencyCode: 'CNY'),
          occurredAtUtc: DateTime.utc(2026, 12, 1),
          merchant: 'Dec01',
        ),
      );
      await repo.addTransaction(
        LedgerTransactionDraft(
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amount: Money(amountMinor: 3000, currencyCode: 'CNY'),
          occurredAtUtc: DateTime.utc(2026, 12, 31),
          merchant: 'Dec31',
        ),
      );
      await repo.addTransaction(
        LedgerTransactionDraft(
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amount: Money(amountMinor: 4000, currencyCode: 'CNY'),
          occurredAtUtc: DateTime.utc(2027, 1, 1),
          merchant: 'Jan01',
        ),
      );

      final decStream = await repo.watchTransactionsForMonth(2026, 12).first;
      expect(decStream.map((t) => t.merchant).toList(), equals(['Dec31', 'Dec01']));

      final decList = await repo.getTransactionsForMonth(2026, 12);
      expect(decList.map((t) => t.merchant).toList(), equals(['Dec31', 'Dec01']));
    });

    test('LDG-05: LedgerFilter accurately filters by type, category, account, reimbursable, unlinked, subscription & search', () async {
      await repo.addTransaction(
        LedgerTransactionDraft(
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amount: Money(amountMinor: 3500, currencyCode: 'CNY'),
          account: PaymentAccount.wechat,
          occurredAtUtc: DateTime.utc(2026, 12, 1),
          merchant: 'Starbucks',
          notes: 'Morning coffee',
        ),
      );
      await repo.addTransaction(
        LedgerTransactionDraft(
          type: LedgerTransactionType.expense,
          category: LedgerCategory.travel,
          amount: Money(amountMinor: 85000, currencyCode: 'CNY'),
          account: PaymentAccount.creditCard,
          occurredAtUtc: DateTime.utc(2026, 12, 2),
          merchant: 'Marriott Hotel',
          isReimbursable: true,
        ),
      );
      await repo.addTransaction(
        LedgerTransactionDraft(
          type: LedgerTransactionType.expense,
          category: LedgerCategory.subscription,
          amount: Money(amountMinor: 1500, currencyCode: 'CNY'),
          account: PaymentAccount.alipay,
          occurredAtUtc: DateTime.utc(2026, 12, 3),
          merchant: 'iCloud+',
        ),
      );
      await repo.addTransaction(
        LedgerTransactionDraft(
          type: LedgerTransactionType.income,
          category: LedgerCategory.salary,
          amount: Money(amountMinor: 1500000, currencyCode: 'CNY'),
          account: PaymentAccount.bankCard,
          occurredAtUtc: DateTime.utc(2026, 12, 4),
          merchant: 'Acme Corp',
        ),
      );

      final incomes = await repo
          .watchTransactions(filter: const LedgerFilter(type: LedgerTransactionType.income))
          .first;
      expect(incomes.map((t) => t.merchant), equals(['Acme Corp']));

      final wechat = await repo
          .watchTransactions(filter: const LedgerFilter(account: PaymentAccount.wechat))
          .first;
      expect(wechat.map((t) => t.merchant), equals(['Starbucks']));

      final reimb = await repo
          .watchTransactions(
            filter: const LedgerFilter(
              isReimbursableOnly: true,
              unlinkedReimbursableOnly: true,
            ),
          )
          .first;
      expect(reimb.map((t) => t.merchant), equals(['Marriott Hotel']));

      final subs = await repo
          .watchTransactions(filter: const LedgerFilter(subscriptionOnly: true))
          .first;
      expect(subs.map((t) => t.merchant), equals(['iCloud+']));

      final search = await repo
          .watchTransactions(filter: const LedgerFilter(searchQuery: 'COFFEE'))
          .first;
      expect(search.map((t) => t.merchant), equals(['Starbucks']));
    });

    test('LDG-12 (repository): MonthlyBudget upsert, watch, update, and delete roundtrip', () async {
      final b1 = await repo.upsertMonthlyBudget(
        yearMonth: '2026-12',
        budget: Money(amountMinor: 500000, currencyCode: 'CNY'),
        excludeReimbursable: true,
      );
      expect(b1.isTotalBudget, isTrue);
      expect(b1.budget, equals(Money(amountMinor: 500000, currencyCode: 'CNY')));
      expect(b1.excludeReimbursable, isTrue);

      await repo.upsertMonthlyBudget(
        yearMonth: '2026-12',
        categoryKey: LedgerCategory.food.dbValue,
        budget: Money(amountMinor: 120000, currencyCode: 'CNY'),
      );

      final list = await repo.watchBudgetsForMonth('2026-12').first;
      expect(list, hasLength(2));

      // Upsert overwrite preserves createdAtUtc and updates amount & flag
      fakeNowUtc = DateTime.utc(2026, 12, 29, 9, 0);
      final updated = await repo.upsertMonthlyBudget(
        yearMonth: '2026-12',
        budget: Money(amountMinor: 600000, currencyCode: 'CNY'),
        excludeReimbursable: false,
      );
      expect(updated.budget, equals(Money(amountMinor: 600000, currencyCode: 'CNY')));
      expect(updated.excludeReimbursable, isFalse);
      expect(updated.createdAtUtc, equals(b1.createdAtUtc));
      expect(updated.updatedAtUtc, equals(fakeNowUtc));

      final single = await repo.getMonthlyBudget('2026-12');
      expect(single, equals(updated));

      await repo.deleteMonthlyBudget('2026-12');
      expect(await repo.getMonthlyBudget('2026-12'), isNull);

      // Invalid yearMonth or income categoryKey rejected
      await expectLater(
        () => repo.upsertMonthlyBudget(
          yearMonth: '2026-13',
          budget: Money(amountMinor: 1000, currencyCode: 'CNY'),
        ),
        throwsArgumentError,
      );
      await expectLater(
        () => repo.upsertMonthlyBudget(
          yearMonth: '2026-12',
          categoryKey: LedgerCategory.salary.dbValue,
          budget: Money(amountMinor: 1000, currencyCode: 'CNY'),
        ),
        throwsArgumentError,
      );
    });

    test('Riverpod ledger providers wire repository, analytics summary, and month streams cleanly', () async {
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          ledgerClockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 22)),
          ledgerBaseCurrencyProvider.overrideWithValue('CNY'),
        ],
      );
      addTearDown(container.dispose);

      final ledgerRepo = container.read(ledgerRepositoryProvider);
      await ledgerRepo.addTransaction(
        LedgerTransactionDraft(
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amount: Money(amountMinor: 4000, currencyCode: 'CNY'),
          occurredAtUtc: DateTime.utc(2026, 12, 10),
          merchant: 'Noodle House',
        ),
      );
      await ledgerRepo.upsertMonthlyBudget(
        yearMonth: '2026-12',
        budget: Money(amountMinor: 100000, currencyCode: 'CNY'),
      );

      final monthProvider = monthTransactionsStreamProvider((year: 2026, month: 12));
      final monthSub = container.listen(monthProvider, (_, _) {});
      addTearDown(monthSub.close);
      final monthTxs = await container.read(monthProvider.future);
      expect(monthTxs, hasLength(1));

      final allSub = container.listen(allLedgerTransactionsStreamProvider, (_, _) {});
      addTearDown(allSub.close);
      final allTxs = await container.read(allLedgerTransactionsStreamProvider.future);
      expect(allTxs, hasLength(1));

      final budgetsProvider = monthBudgetsStreamProvider('2026-12');
      final budgetsSub = container.listen(budgetsProvider, (_, _) {});
      addTearDown(budgetsSub.close);
      final budgets = await container.read(budgetsProvider.future);
      expect(budgets, hasLength(1));

      final ratesProvider = ledgerExchangeRatesProvider('CNY');
      final ratesSub = container.listen(ratesProvider, (_, _) {});
      addTearDown(ratesSub.close);
      await container.read(ratesProvider.future);

      final summaryAsync = container.read(
        ledgerMonthSummaryProvider((year: 2026, month: 12)),
      );
      expect(summaryAsync.hasValue, isTrue);
      expect(
        summaryAsync.requireValue.personalNetExpense,
        equals(Money(amountMinor: 4000, currencyCode: 'CNY')),
      );
      expect(summaryAsync.requireValue.budgetHealth, isNotNull);

      // Verify LedgerSelectedMonthNotifier & LastUsedPaymentAccountNotifier
      expect(container.read(ledgerSelectedMonthProvider), equals((year: 2026, month: 12)));
      container.read(ledgerSelectedMonthProvider.notifier).nextMonth();
      expect(container.read(ledgerSelectedMonthProvider), equals((year: 2027, month: 1)));
      container.read(ledgerSelectedMonthProvider.notifier).previousMonth();
      expect(container.read(ledgerSelectedMonthProvider), equals((year: 2026, month: 12)));

      expect(container.read(lastUsedPaymentAccountProvider), equals(PaymentAccount.wechat));
      container.read(lastUsedPaymentAccountProvider.notifier).setAccount(PaymentAccount.alipay);
      expect(container.read(lastUsedPaymentAccountProvider), equals(PaymentAccount.alipay));
    });
  });
}
