import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/features/ledger/domain/ledger_analytics_service.dart';
import 'package:flutter_test/flutter_test.dart';

LedgerTransaction _tx({
  required String id,
  required LedgerTransactionType type,
  required LedgerCategory category,
  required int amountMinor,
  String currency = 'CNY',
  String? baseCurrency,
  int? convertedMinor,
  int rateMicros = 1000000,
  required DateTime occurredAtUtc,
  bool isReimbursable = false,
  String? linkedExpenseId,
  String? linkedSubscriptionId,
  DateTime? subscriptionCycleDateUtc,
}) {
  final effectiveBase = baseCurrency ?? currency;
  final effectiveConverted = convertedMinor ?? amountMinor;
  final now = DateTime.utc(2026, 12, 1, 10, 0);
  return LedgerTransaction(
    id: id,
    type: type,
    category: category,
    amount: Money(amountMinor: amountMinor, currencyCode: currency),
    exchangeRate: ExchangeRate(
      fromCurrency: currency,
      toCurrency: effectiveBase,
      rateMicros: rateMicros,
    ),
    convertedAmount: Money(
      amountMinor: effectiveConverted,
      currencyCode: effectiveBase,
    ),
    account: PaymentAccount.wechat,
    occurredAtUtc: toUtcCalendarDate(occurredAtUtc),
    isReimbursable: isReimbursable,
    linkedExpenseId: linkedExpenseId,
    linkedSubscriptionId: linkedSubscriptionId,
    subscriptionCycleDateUtc: subscriptionCycleDateUtc,
    createdAtUtc: now,
    updatedAtUtc: now,
  );
}

ExchangeRate? _fixedRates(String from, String to) {
  if (from == to) return ExchangeRate.identity(from);
  if (from == 'USD' && to == 'CNY') {
    return ExchangeRate(fromCurrency: 'USD', toCurrency: 'CNY', rateMicros: 7250000);
  }
  if (from == 'JPY' && to == 'CNY') {
    return ExchangeRate(fromCurrency: 'JPY', toCurrency: 'CNY', rateMicros: 48333);
  }
  return null;
}

void main() {
  const analytics = LedgerAnalyticsService();

  group('LedgerAnalyticsService (LDG-06..LDG-12)', () {
    test('LDG-06: separates grossExpense, reimbursableExpense, personalNetExpense, and balances', () {
      final txs = [
        _tx(
          id: 'tx-1',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amountMinor: 30000, // ¥300.00 personal
          occurredAtUtc: DateTime.utc(2026, 12, 5),
        ),
        _tx(
          id: 'tx-2',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.travel,
          amountMinor: 12000, // ¥120.00 reimbursable, unlinked
          occurredAtUtc: DateTime.utc(2026, 12, 8),
          isReimbursable: true,
        ),
        _tx(
          id: 'tx-3',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.transport,
          amountMinor: 8000, // ¥80.00 reimbursable, already linked
          occurredAtUtc: DateTime.utc(2026, 12, 9),
          isReimbursable: true,
          linkedExpenseId: 'exp-1',
        ),
        _tx(
          id: 'tx-4',
          type: LedgerTransactionType.income,
          category: LedgerCategory.salary,
          amountMinor: 80000, // ¥800.00 income
          occurredAtUtc: DateTime.utc(2026, 12, 10),
        ),
        // Out-of-month transaction should be ignored
        _tx(
          id: 'tx-prev',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amountMinor: 99900,
          occurredAtUtc: DateTime.utc(2026, 11, 30),
        ),
      ];

      final summary = analytics.summarizeMonth(
        year: 2026,
        month: 12,
        transactions: txs,
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 15),
      );

      expect(summary.grossExpense, equals(Money(amountMinor: 50000, currencyCode: 'CNY')));
      expect(summary.reimbursableExpense, equals(Money(amountMinor: 20000, currencyCode: 'CNY')));
      expect(summary.personalNetExpense, equals(Money(amountMinor: 30000, currencyCode: 'CNY')));
      expect(summary.totalIncome, equals(Money(amountMinor: 80000, currencyCode: 'CNY')));
      expect(summary.netBalance, equals(Money(amountMinor: 30000, currencyCode: 'CNY')));
      expect(summary.personalNetBalance, equals(Money(amountMinor: 50000, currencyCode: 'CNY')));
      expect(
        summary.unlinkedReimbursableExpense,
        equals(Money(amountMinor: 12000, currencyCode: 'CNY')),
      );
      expect(summary.unlinkedReimbursableCount, equals(1));
      expect(summary.transactionCount, equals(4));
      // Integer daily average for 15 elapsed days: 30000 ~/ 15 == 2000
      expect(summary.dailyAverage, equals(Money(amountMinor: 2000, currencyCode: 'CNY')));
    });

    test('LDG-07: computes fixedSubscriptionExpense, discretionaryExpense, and basis points share', () {
      final txs = [
        _tx(
          id: 'tx-sub-linked-food',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food, // special case: linkedSubscriptionId != null
          amountMinor: 3000, // ¥30.00
          occurredAtUtc: DateTime.utc(2026, 12, 2),
          linkedSubscriptionId: 'sub-1',
          subscriptionCycleDateUtc: DateTime.utc(2026, 12, 2),
        ),
        _tx(
          id: 'tx-sub-cat',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.subscription,
          amountMinor: 7000, // ¥70.00
          occurredAtUtc: DateTime.utc(2026, 12, 3),
        ),
        _tx(
          id: 'tx-other',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.shopping,
          amountMinor: 30000, // ¥300.00
          occurredAtUtc: DateTime.utc(2026, 12, 4),
        ),
      ];

      final summary = analytics.summarizeMonth(
        year: 2026,
        month: 12,
        transactions: txs,
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 10),
      );

      expect(
        summary.fixedSubscriptionExpense,
        equals(Money(amountMinor: 10000, currencyCode: 'CNY')),
      );
      expect(
        summary.discretionaryExpense,
        equals(Money(amountMinor: 30000, currencyCode: 'CNY')),
      );
      expect(summary.fixedSubscriptionShareBps, equals(2500));

      // Empty month -> 0 bps
      final empty = analytics.summarizeMonth(
        year: 2026,
        month: 12,
        transactions: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 10),
      );
      expect(empty.fixedSubscriptionShareBps, equals(0));
    });

    test('LDG-07b: fixedSubscriptionShareBps excludes reimbursable advances from numerator and denominator', () {
      final txs = [
        _tx(
          id: 'tx-personal-sub',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.subscription,
          amountMinor: 10000, // ¥100.00 personal subscription
          occurredAtUtc: DateTime.utc(2026, 12, 2),
        ),
        _tx(
          id: 'tx-personal-other',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.shopping,
          amountMinor: 30000, // ¥300.00 personal discretionary
          occurredAtUtc: DateTime.utc(2026, 12, 3),
        ),
        _tx(
          id: 'tx-reimb-travel',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.travel,
          amountMinor: 500000, // ¥5,000.00 company advance
          occurredAtUtc: DateTime.utc(2026, 12, 4),
          isReimbursable: true,
        ),
        _tx(
          id: 'tx-reimb-sub',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.subscription,
          amountMinor: 20000, // ¥200.00 reimbursable SaaS subscription
          occurredAtUtc: DateTime.utc(2026, 12, 5),
          isReimbursable: true,
          linkedSubscriptionId: 'sub-work',
        ),
      ];

      final summary = analytics.summarizeMonth(
        year: 2026,
        month: 12,
        transactions: txs,
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 10),
      );

      expect(summary.grossExpense, equals(Money(amountMinor: 560000, currencyCode: 'CNY')));
      expect(summary.reimbursableExpense, equals(Money(amountMinor: 520000, currencyCode: 'CNY')));
      expect(summary.personalNetExpense, equals(Money(amountMinor: 40000, currencyCode: 'CNY')));
      expect(
        summary.fixedSubscriptionExpense,
        equals(Money(amountMinor: 10000, currencyCode: 'CNY')),
      );
      expect(
        summary.discretionaryExpense,
        equals(Money(amountMinor: 30000, currencyCode: 'CNY')),
      );
      expect(
        summary.fixedSubscriptionExpense + summary.discretionaryExpense,
        equals(summary.personalNetExpense),
      );
      // 10000 / 40000 = 2500 bps (not diluted by company advances)
      expect(summary.fixedSubscriptionShareBps, equals(2500));

      // Reimbursable-only month -> personalNetExpense == 0 -> 0 bps
      final reimbOnly = analytics.summarizeMonth(
        year: 2026,
        month: 12,
        transactions: [txs[2], txs[3]],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 10),
      );
      expect(reimbOnly.personalNetExpense, equals(Money.zero('CNY')));
      expect(reimbOnly.fixedSubscriptionExpense, equals(Money.zero('CNY')));
      expect(reimbOnly.discretionaryExpense, equals(Money.zero('CNY')));
      expect(reimbOnly.fixedSubscriptionShareBps, equals(0));
    });

    test('LDG-08: allocateBasisPoints uses Hamilton largest-remainder summing strictly to 10000', () {
      expect(
        analytics.allocateBasisPoints([100, 100, 100]),
        equals([3334, 3333, 3333]),
      );
      final sixWay = analytics.allocateBasisPoints([1, 1, 1, 1, 1, 1]);
      expect(sixWay, equals([1667, 1667, 1667, 1667, 1666, 1666]));
      expect(sixWay.fold<int>(0, (a, b) => a + b), equals(10000));
      expect(analytics.allocateBasisPoints([0, 0, 0]), equals([0, 0, 0]));
      expect(analytics.allocateBasisPoints(const []), isEmpty);

      // Category breakdown integrates largest-remainder and excludes reimbursable from personal slice
      final txs = [
        _tx(
          id: 'c1',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amountMinor: 10000,
          occurredAtUtc: DateTime.utc(2026, 12, 1),
        ),
        _tx(
          id: 'c2',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.transport,
          amountMinor: 10000,
          occurredAtUtc: DateTime.utc(2026, 12, 2),
        ),
        _tx(
          id: 'c3',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.shopping,
          amountMinor: 10000,
          occurredAtUtc: DateTime.utc(2026, 12, 3),
        ),
        _tx(
          id: 'c4-reimb',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.travel,
          amountMinor: 50000,
          occurredAtUtc: DateTime.utc(2026, 12, 4),
          isReimbursable: true,
        ),
      ];

      final summary = analytics.summarizeMonth(
        year: 2026,
        month: 12,
        transactions: txs,
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 10),
      );

      expect(summary.categoryBreakdown, hasLength(3));
      expect(
        summary.categoryBreakdown.map((s) => s.shareBps).toList(),
        equals([3334, 3333, 3333]),
      );
      expect(summary.grossCategoryBreakdown, hasLength(4));
      expect(summary.grossCategoryBreakdown.first.category, equals(LedgerCategory.travel));
      expect(
        summary.grossCategoryBreakdown.fold<int>(0, (sum, s) => sum + s.shareBps),
        equals(10000),
      );
    });

    test('LDG-09: dailyTrend zero-fills leap Feb (29), common Feb (28), Dec (31) and 7-day rolling buckets', () {
      final febLeap = analytics.summarizeMonth(
        year: 2024,
        month: 2,
        transactions: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2024, 2, 15),
      );
      expect(febLeap.dailyTrend, hasLength(29));
      expect(febLeap.dailyTrend.last.dateUtc, equals(DateTime.utc(2024, 2, 29)));

      final febCommon = analytics.summarizeMonth(
        year: 2026,
        month: 2,
        transactions: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 2, 15),
      );
      expect(febCommon.dailyTrend, hasLength(28));
      expect(febCommon.dailyTrend.last.dateUtc, equals(DateTime.utc(2026, 2, 28)));

      final dec = analytics.summarizeMonth(
        year: 2026,
        month: 12,
        transactions: [
          _tx(
            id: 'd-10-p',
            type: LedgerTransactionType.expense,
            category: LedgerCategory.food,
            amountMinor: 4500,
            occurredAtUtc: DateTime.utc(2026, 12, 10),
          ),
          _tx(
            id: 'd-10-r',
            type: LedgerTransactionType.expense,
            category: LedgerCategory.travel,
            amountMinor: 10000,
            occurredAtUtc: DateTime.utc(2026, 12, 10),
            isReimbursable: true,
          ),
          _tx(
            id: 'd-10-inc',
            type: LedgerTransactionType.income,
            category: LedgerCategory.bonus,
            amountMinor: 20000,
            occurredAtUtc: DateTime.utc(2026, 12, 10),
          ),
        ],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 12),
      );
      expect(dec.dailyTrend, hasLength(31));
      final day10 = dec.dailyTrend[9];
      expect(day10.dayOfMonth, equals(10));
      expect(day10.grossExpense, equals(Money(amountMinor: 14500, currencyCode: 'CNY')));
      expect(day10.personalNetExpense, equals(Money(amountMinor: 4500, currencyCode: 'CNY')));
      expect(day10.income, equals(Money(amountMinor: 20000, currencyCode: 'CNY')));
      // Day 1 zero-filled
      expect(dec.dailyTrend.first.grossExpense, equals(Money.zero('CNY')));
      // Rolling 7-day buckets end at todayUtc (Dec 6 .. Dec 12)
      expect(dec.rolling7DayBuckets, hasLength(7));
      expect(dec.rolling7DayBuckets.first.dateUtc, equals(DateTime.utc(2026, 12, 6)));
      expect(dec.rolling7DayBuckets.last.dateUtc, equals(DateTime.utc(2026, 12, 12)));
      expect(
        dec.rolling7DayBuckets[4].personalNetExpense,
        equals(Money(amountMinor: 4500, currencyCode: 'CNY')),
      );
    });

    test('LDG-10: Daily Safe-Spend Meter computes conservative integer floor allowance for current month', () {
      final health = analytics.computeBudgetHealth(
        year: 2026,
        month: 12,
        budgetInDisplayCurrency: Money(amountMinor: 300000, currencyCode: 'CNY'), // ¥3,000.00
        grossExpense: Money(amountMinor: 199995, currencyCode: 'CNY'), // ¥1,999.95
        reimbursableExpense: Money.zero('CNY'),
        excludeReimbursable: true,
        todayUtc: DateTime.utc(2026, 12, 22), // 31 - 22 + 1 = 10 days left inclusive
      );

      expect(health.remaining, equals(Money(amountMinor: 100005, currencyCode: 'CNY')));
      expect(health.remainingDaysInclusive, equals(10));
      // 100005 ~/ 10 = 10000 (¥100.00), guaranteeing 10 * 10000 <= 100005
      expect(health.dailySafeSpend, equals(Money(amountMinor: 10000, currencyCode: 'CNY')));
      expect(health.consumedBps, equals(6666));
      expect(health.status, equals(BudgetHealthStatus.safe));
      expect(health.band, equals(BudgetHealthStatus.safe));
    });

    test('LDG-11: Daily Safe-Spend Meter handles caution, overBudget, past month, and future month', () {
      // 85% consumed -> caution
      final caution = analytics.computeBudgetHealth(
        year: 2026,
        month: 12,
        budgetInDisplayCurrency: Money(amountMinor: 100000, currencyCode: 'CNY'),
        grossExpense: Money(amountMinor: 85000, currencyCode: 'CNY'),
        reimbursableExpense: Money.zero('CNY'),
        excludeReimbursable: true,
        todayUtc: DateTime.utc(2026, 12, 22),
      );
      expect(caution.consumedBps, equals(8500));
      expect(caution.status, equals(BudgetHealthStatus.caution));
      expect(caution.dailySafeSpend, equals(Money(amountMinor: 1500, currencyCode: 'CNY')));

      // 120% consumed -> overBudget, dailySafeSpend == 0
      final over = analytics.computeBudgetHealth(
        year: 2026,
        month: 12,
        budgetInDisplayCurrency: Money(amountMinor: 100000, currencyCode: 'CNY'),
        grossExpense: Money(amountMinor: 120000, currencyCode: 'CNY'),
        reimbursableExpense: Money.zero('CNY'),
        excludeReimbursable: true,
        todayUtc: DateTime.utc(2026, 12, 22),
      );
      expect(over.consumedBps, equals(12000));
      expect(over.remaining, equals(Money(amountMinor: -20000, currencyCode: 'CNY')));
      expect(over.dailySafeSpend, equals(Money.zero('CNY')));
      expect(over.status, equals(BudgetHealthStatus.overBudget));

      // Past month -> remainingDaysInclusive == 0, dailySafeSpend == 0
      final past = analytics.computeBudgetHealth(
        year: 2026,
        month: 11,
        budgetInDisplayCurrency: Money(amountMinor: 100000, currencyCode: 'CNY'),
        grossExpense: Money(amountMinor: 40000, currencyCode: 'CNY'),
        reimbursableExpense: Money.zero('CNY'),
        excludeReimbursable: true,
        todayUtc: DateTime.utc(2026, 12, 22),
      );
      expect(past.remainingDaysInclusive, equals(0));
      expect(past.dailySafeSpend, equals(Money.zero('CNY')));
      expect(past.status, equals(BudgetHealthStatus.safe));

      // Future month -> remainingDaysInclusive == daysInMonth (31 for Jan 2027)
      final future = analytics.computeBudgetHealth(
        year: 2027,
        month: 1,
        budgetInDisplayCurrency: Money(amountMinor: 310000, currencyCode: 'CNY'),
        grossExpense: Money.zero('CNY'),
        reimbursableExpense: Money.zero('CNY'),
        excludeReimbursable: true,
        todayUtc: DateTime.utc(2026, 12, 22),
      );
      expect(future.remainingDaysInclusive, equals(31));
      expect(future.dailySafeSpend, equals(Money(amountMinor: 10000, currencyCode: 'CNY')));
    });

    test('LDG-12 (analytics): excludeReimbursable toggle isolates company advances from budget & FX conversion works', () {
      final txs = [
        _tx(
          id: 'usd-personal',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amountMinor: 1000, // USD 10.00 -> CNY 72.50
          currency: 'USD',
          baseCurrency: 'CNY',
          convertedMinor: 7250,
          rateMicros: 7250000,
          occurredAtUtc: DateTime.utc(2026, 12, 5),
        ),
        _tx(
          id: 'reimb-trip',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.travel,
          amountMinor: 50000, // CNY 500.00 reimbursable
          occurredAtUtc: DateTime.utc(2026, 12, 6),
          isReimbursable: true,
        ),
      ];

      final now = DateTime.utc(2026, 12, 1);
      final budgetExcl = MonthlyBudget(
        yearMonth: '2026-12',
        budget: Money(amountMinor: 10000, currencyCode: 'CNY'), // ¥100.00
        excludeReimbursable: true,
        createdAtUtc: now,
        updatedAtUtc: now,
      );

      final summaryExcl = analytics.summarizeMonth(
        year: 2026,
        month: 12,
        transactions: txs,
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 22),
        totalMonthlyBudget: budgetExcl,
      );

      expect(summaryExcl.budgetHealth, isNotNull);
      expect(
        summaryExcl.budgetHealth!.effectiveSpent,
        equals(Money(amountMinor: 7250, currencyCode: 'CNY')),
      );
      expect(
        summaryExcl.budgetHealth!.excludedReimbursableAmount,
        equals(Money(amountMinor: 50000, currencyCode: 'CNY')),
      );
      expect(summaryExcl.budgetHealth!.status, equals(BudgetHealthStatus.safe));

      // Now include reimbursable -> overBudget!
      final budgetIncl = budgetExcl.copyWith(excludeReimbursable: false);
      final summaryIncl = analytics.summarizeMonth(
        year: 2026,
        month: 12,
        transactions: txs,
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 22),
        totalMonthlyBudget: budgetIncl,
      );
      expect(
        summaryIncl.budgetHealth!.effectiveSpent,
        equals(Money(amountMinor: 57250, currencyCode: 'CNY')),
      );
      expect(summaryIncl.budgetHealth!.excludedReimbursableAmount, equals(Money.zero('CNY')));
      expect(summaryIncl.budgetHealth!.status, equals(BudgetHealthStatus.overBudget));
    });
  });
}
