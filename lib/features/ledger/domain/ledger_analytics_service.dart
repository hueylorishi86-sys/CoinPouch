import 'package:flutter/foundation.dart' show immutable, listEquals;

import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';
import '../../subscriptions/domain/renewal_scheduler.dart';

/// Semantic budget consumption health band.
enum BudgetHealthStatus { safe, caution, overBudget }

/// Type alias matching brief terminology for category breakdown slices.
typedef CategoryBreakdownSlice = CategorySpendSlice;

/// Type alias matching brief terminology for daily spending buckets.
typedef DailySpendingBucket = DailyTrendBucket;

/// Type alias matching brief terminology for monthly budget progress snapshots.
typedef BudgetProgress = BudgetHealthSnapshot;

@immutable
final class CategorySpendSlice {
  const CategorySpendSlice({
    required this.category,
    required this.total,
    required this.transactionCount,
    required this.shareBps,
  });

  final LedgerCategory category;
  final Money total;
  final int transactionCount;

  /// Integer basis points (`0..10000` where `10000 == 100.00%`).
  /// Non-empty slices apportioned via largest-remainder sum strictly to `10000`.
  final int shareBps;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CategorySpendSlice &&
          other.category == category &&
          other.total == total &&
          other.transactionCount == transactionCount &&
          other.shareBps == shareBps;

  @override
  int get hashCode => Object.hash(category, total, transactionCount, shareBps);

  @override
  String toString() =>
      'CategorySpendSlice(${category.dbValue}: $total, count: $transactionCount, shareBps: $shareBps)';
}

@immutable
final class DailyTrendBucket {
  const DailyTrendBucket({
    required this.dateUtc,
    required this.dayOfMonth,
    required this.grossExpense,
    required this.personalNetExpense,
    required this.income,
  });

  final DateTime dateUtc; // UTC midnight
  final int dayOfMonth; // 1..daysInMonth
  final Money grossExpense;
  final Money personalNetExpense;
  final Money income;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DailyTrendBucket &&
          other.dateUtc == dateUtc &&
          other.dayOfMonth == dayOfMonth &&
          other.grossExpense == grossExpense &&
          other.personalNetExpense == personalNetExpense &&
          other.income == income;

  @override
  int get hashCode => Object.hash(
    dateUtc,
    dayOfMonth,
    grossExpense,
    personalNetExpense,
    income,
  );

  @override
  String toString() =>
      'DailyTrendBucket($dateUtc: gross=$grossExpense, net=$personalNetExpense, income=$income)';
}

@immutable
final class BudgetHealthSnapshot {
  const BudgetHealthSnapshot({
    required this.budget,
    required this.effectiveSpent,
    required this.remaining,
    required this.consumedBps,
    required this.remainingDaysInclusive,
    required this.dailySafeSpend,
    required this.status,
    required this.excludeReimbursable,
    required this.excludedReimbursableAmount,
  });

  final Money budget;
  final Money effectiveSpent;

  /// `budget - effectiveSpent` (negative when over budget).
  final Money remaining;

  /// Exact integer basis points: `floor((effectiveSpent * 10000) / budget)` when `budget > 0`.
  final int consumedBps;

  /// Remaining calendar days in target month inclusive of today:
  /// - Past month -> `0`
  /// - Current month -> `daysInMonth(year, month) - todayUtc.day + 1` (`>= 1`)
  /// - Future month -> `daysInMonth(year, month)`
  final int remainingDaysInclusive;

  /// Conservative integer floor allowance:
  /// - `Money.zero` if `remaining <= 0` or `remainingDaysInclusive == 0`
  /// - Else `Money(amountMinor: remaining.amountMinor ~/ remainingDaysInclusive, currencyCode: ...)`
  final Money dailySafeSpend;

  /// `overBudget` if `effectiveSpent > budget`, `caution` if `consumedBps >= 8000`, else `safe`.
  final BudgetHealthStatus status;

  final bool excludeReimbursable;
  final Money excludedReimbursableAmount;

  /// Convenience aliases matching brief terminology.
  Money get budgetLimit => budget;
  Money get spentPersonalNet => effectiveSpent;
  BudgetHealthStatus get band => status;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BudgetHealthSnapshot &&
          other.budget == budget &&
          other.effectiveSpent == effectiveSpent &&
          other.remaining == remaining &&
          other.consumedBps == consumedBps &&
          other.remainingDaysInclusive == remainingDaysInclusive &&
          other.dailySafeSpend == dailySafeSpend &&
          other.status == status &&
          other.excludeReimbursable == excludeReimbursable &&
          other.excludedReimbursableAmount == excludedReimbursableAmount;

  @override
  int get hashCode => Object.hash(
    budget,
    effectiveSpent,
    remaining,
    consumedBps,
    remainingDaysInclusive,
    dailySafeSpend,
    status,
    excludeReimbursable,
    excludedReimbursableAmount,
  );

  @override
  String toString() =>
      'BudgetHealthSnapshot(budget: $budget, spent: $effectiveSpent, remaining: $remaining, dailySafe: $dailySafeSpend, status: ${status.name})';
}

@immutable
final class MonthlyLedgerSummary {
  const MonthlyLedgerSummary({
    required this.year,
    required this.month,
    required this.displayCurrency,
    required this.grossExpense,
    required this.reimbursableExpense,
    required this.unlinkedReimbursableExpense,
    required this.unlinkedReimbursableCount,
    required this.personalNetExpense,
    required this.totalIncome,
    required this.netBalance,
    required this.personalNetBalance,
    required this.fixedSubscriptionExpense,
    required this.discretionaryExpense,
    required this.fixedSubscriptionShareBps,
    required this.categoryBreakdown,
    required this.grossCategoryBreakdown,
    required this.dailyTrend,
    required this.dailyAverage,
    required this.rolling7DayBuckets,
    required this.transactionCount,
    this.budgetHealth,
  });

  final int year;
  final int month;
  final String displayCurrency;

  /// Sum of all expense rows in month (converted to [displayCurrency]).
  final Money grossExpense;

  /// Sum of expense rows with `isReimbursable == true`.
  final Money reimbursableExpense;

  /// Reimbursable expenses with `linkedExpenseId == null` (actionable reminder).
  final Money unlinkedReimbursableExpense;
  final int unlinkedReimbursableCount;

  /// Exact `grossExpense - reimbursableExpense`.
  final Money personalNetExpense;

  /// Sum of all income rows in month.
  final Money totalIncome;

  /// `totalIncome - grossExpense`.
  final Money netBalance;

  /// `totalIncome - personalNetExpense`.
  final Money personalNetBalance;

  /// Personal (non-reimbursable) expense rows where
  /// `linkedSubscriptionId != null || category == LedgerCategory.subscription`.
  final Money fixedSubscriptionExpense;

  /// `personalNetExpense - fixedSubscriptionExpense` (all non-subscription
  /// personal spending; satisfies `fixedSubscriptionExpense + discretionaryExpense == personalNetExpense`).
  final Money discretionaryExpense;

  /// Integer basis points `0..10000` of `fixedSubscriptionExpense / personalNetExpense`
  /// (`0` when `personalNetExpense == 0`).
  final int fixedSubscriptionShareBps;

  /// Personal category breakdown (excludes reimbursable expenses) sorted DESC.
  final List<CategorySpendSlice> categoryBreakdown;

  /// Gross category breakdown (includes reimbursable expenses) sorted DESC.
  final List<CategorySpendSlice> grossCategoryBreakdown;

  /// Full calendar-month zero-filled daily buckets (`1..daysInMonth`).
  final List<DailyTrendBucket> dailyTrend;

  /// Conservative integer daily average personal net expense across elapsed days in month.
  final Money dailyAverage;

  /// Zero-filled 7-day rolling daily buckets ending at target month's active reference day.
  final List<DailyTrendBucket> rolling7DayBuckets;

  final int transactionCount;
  final BudgetHealthSnapshot? budgetHealth;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MonthlyLedgerSummary &&
          other.year == year &&
          other.month == month &&
          other.displayCurrency == displayCurrency &&
          other.grossExpense == grossExpense &&
          other.reimbursableExpense == reimbursableExpense &&
          other.unlinkedReimbursableExpense == unlinkedReimbursableExpense &&
          other.unlinkedReimbursableCount == unlinkedReimbursableCount &&
          other.personalNetExpense == personalNetExpense &&
          other.totalIncome == totalIncome &&
          other.netBalance == netBalance &&
          other.personalNetBalance == personalNetBalance &&
          other.fixedSubscriptionExpense == fixedSubscriptionExpense &&
          other.discretionaryExpense == discretionaryExpense &&
          other.fixedSubscriptionShareBps == fixedSubscriptionShareBps &&
          listEquals(other.categoryBreakdown, categoryBreakdown) &&
          listEquals(other.grossCategoryBreakdown, grossCategoryBreakdown) &&
          listEquals(other.dailyTrend, dailyTrend) &&
          other.dailyAverage == dailyAverage &&
          listEquals(other.rolling7DayBuckets, rolling7DayBuckets) &&
          other.transactionCount == transactionCount &&
          other.budgetHealth == budgetHealth;

  @override
  int get hashCode => Object.hashAll([
    year,
    month,
    displayCurrency,
    grossExpense,
    reimbursableExpense,
    unlinkedReimbursableExpense,
    unlinkedReimbursableCount,
    personalNetExpense,
    totalIncome,
    netBalance,
    personalNetBalance,
    fixedSubscriptionExpense,
    discretionaryExpense,
    fixedSubscriptionShareBps,
    Object.hashAll(categoryBreakdown),
    Object.hashAll(grossCategoryBreakdown),
    Object.hashAll(dailyTrend),
    dailyAverage,
    Object.hashAll(rolling7DayBuckets),
    transactionCount,
    budgetHealth,
  ]);
}

/// Pure-Dart integer analytics engine for monthly ledger summaries, fixed
/// subscription share, category breakdown apportionment, rolling trends,
/// and Daily Safe-Spend budget health (strictly zero floating-point math).
final class LedgerAnalyticsService {
  const LedgerAnalyticsService({
    RenewalScheduler? scheduler,
  }) : _scheduler = scheduler ?? const DefaultRenewalScheduler();

  final RenewalScheduler _scheduler;

  static const int _bpsTotal = 10000;
  static const int _cautionThresholdBps = 8000;

  /// Aggregates all transactions falling within UTC calendar month `[year]-[month]`
  /// strictly via integer [Money] and [BigInt] FX/apportionment (ZERO floats).
  MonthlyLedgerSummary summarizeMonth({
    required int year,
    required int month,
    required Iterable<LedgerTransaction> transactions,
    required String displayCurrency,
    required ExchangeRateLookup rateLookup,
    required DateTime todayUtc,
    MonthlyBudget? totalMonthlyBudget,
  }) {
    RangeError.checkValueInInterval(month, 1, 12, 'month');
    final currency = CurrencyRegistry.of(displayCurrency).code;
    final today = toUtcCalendarDate(todayUtc);
    final monthStart = DateTime.utc(year, month, 1);
    final nextMonthStart = DateTime.utc(year, month + 1, 1);
    final daysInMonth = _scheduler.daysInMonth(year, month);

    final grossExpenses = <Money>[];
    final reimbursableExpenses = <Money>[];
    final unlinkedReimbursableExpenses = <Money>[];
    var unlinkedReimbursableCount = 0;
    final incomes = <Money>[];
    final fixedSubExpenses = <Money>[];

    final personalCatTotals = <LedgerCategory, List<Money>>{};
    final grossCatTotals = <LedgerCategory, List<Money>>{};

    final dayGross = List<List<Money>>.generate(daysInMonth, (_) => <Money>[]);
    final dayPersonalNet = List<List<Money>>.generate(daysInMonth, (_) => <Money>[]);
    final dayIncome = List<List<Money>>.generate(daysInMonth, (_) => <Money>[]);

    var txCount = 0;

    for (final tx in transactions) {
      final date = toUtcCalendarDate(tx.occurredAtUtc);
      if (date.isBefore(monthStart) || !date.isBefore(nextMonthStart)) {
        continue;
      }

      txCount++;
      final converted = _convertTransactionToDisplayCurrency(
        tx,
        displayCurrency: currency,
        rateLookup: rateLookup,
      );
      final dayIndex = date.day - 1;

      if (tx.type == LedgerTransactionType.expense) {
        grossExpenses.add(converted);
        dayGross[dayIndex].add(converted);
        grossCatTotals.putIfAbsent(tx.category, () => <Money>[]).add(converted);

        if (tx.isReimbursable) {
          reimbursableExpenses.add(converted);
          if (tx.linkedExpenseId == null) {
            unlinkedReimbursableExpenses.add(converted);
            unlinkedReimbursableCount++;
          }
        } else {
          dayPersonalNet[dayIndex].add(converted);
          personalCatTotals.putIfAbsent(tx.category, () => <Money>[]).add(converted);
          if (tx.isFixedSubscriptionSpend) {
            fixedSubExpenses.add(converted);
          }
        }
      } else {
        incomes.add(converted);
        dayIncome[dayIndex].add(converted);
      }
    }

    final grossExpense = Money.sum(grossExpenses, currencyCode: currency);
    final reimbursableExpense = Money.sum(reimbursableExpenses, currencyCode: currency);
    final unlinkedReimbursableExpense = Money.sum(
      unlinkedReimbursableExpenses,
      currencyCode: currency,
    );
    final personalNetExpense = grossExpense - reimbursableExpense;
    final totalIncome = Money.sum(incomes, currencyCode: currency);
    final netBalance = totalIncome - grossExpense;
    final personalNetBalance = totalIncome - personalNetExpense;
    final fixedSubscriptionExpense = Money.sum(fixedSubExpenses, currencyCode: currency);
    final discretionaryExpense = personalNetExpense - fixedSubscriptionExpense;
    final fixedSubscriptionShareBps = personalNetExpense.isPositive
        ? allocateBasisPoints([
            fixedSubscriptionExpense.amountMinor,
            discretionaryExpense.amountMinor,
          ])[0]
        : 0;

    final categoryBreakdown = _buildCategorySlices(
      personalCatTotals,
      currency: currency,
    );
    final grossCategoryBreakdown = _buildCategorySlices(
      grossCatTotals,
      currency: currency,
    );

    final dailyTrend = List<DailyTrendBucket>.unmodifiable([
      for (var i = 0; i < daysInMonth; i++)
        DailyTrendBucket(
          dateUtc: DateTime.utc(year, month, i + 1),
          dayOfMonth: i + 1,
          grossExpense: Money.sum(dayGross[i], currencyCode: currency),
          personalNetExpense: Money.sum(dayPersonalNet[i], currencyCode: currency),
          income: Money.sum(dayIncome[i], currencyCode: currency),
        ),
    ]);

    final int elapsedDays;
    final DateTime rollingEndUtc;
    if (year < today.year || (year == today.year && month < today.month)) {
      elapsedDays = daysInMonth;
      rollingEndUtc = DateTime.utc(year, month, daysInMonth);
    } else if (year == today.year && month == today.month) {
      elapsedDays = today.day;
      rollingEndUtc = today;
    } else {
      elapsedDays = 0;
      rollingEndUtc = DateTime.utc(year, month, 7);
    }

    final dailyAverage = elapsedDays > 0
        ? Money(
            amountMinor: personalNetExpense.amountMinor ~/ elapsedDays,
            currencyCode: currency,
          )
        : Money.zero(currency);

    final rolling7DayBuckets = computeRollingDailyTrend(
      transactions: transactions,
      endDateUtc: rollingEndUtc,
      days: 7,
      displayCurrency: currency,
      rateLookup: rateLookup,
    );

    BudgetHealthSnapshot? budgetHealth;
    if (totalMonthlyBudget != null) {
      final budgetInDisplay = _convertMoneyToDisplayCurrency(
        totalMonthlyBudget.budget,
        displayCurrency: currency,
        rateLookup: rateLookup,
      );
      budgetHealth = computeBudgetHealth(
        year: year,
        month: month,
        budgetInDisplayCurrency: budgetInDisplay,
        grossExpense: grossExpense,
        reimbursableExpense: reimbursableExpense,
        excludeReimbursable: totalMonthlyBudget.excludeReimbursable,
        todayUtc: today,
      );
    }

    return MonthlyLedgerSummary(
      year: year,
      month: month,
      displayCurrency: currency,
      grossExpense: grossExpense,
      reimbursableExpense: reimbursableExpense,
      unlinkedReimbursableExpense: unlinkedReimbursableExpense,
      unlinkedReimbursableCount: unlinkedReimbursableCount,
      personalNetExpense: personalNetExpense,
      totalIncome: totalIncome,
      netBalance: netBalance,
      personalNetBalance: personalNetBalance,
      fixedSubscriptionExpense: fixedSubscriptionExpense,
      discretionaryExpense: discretionaryExpense,
      fixedSubscriptionShareBps: fixedSubscriptionShareBps,
      categoryBreakdown: categoryBreakdown,
      grossCategoryBreakdown: grossCategoryBreakdown,
      dailyTrend: dailyTrend,
      dailyAverage: dailyAverage,
      rolling7DayBuckets: rolling7DayBuckets,
      transactionCount: txCount,
      budgetHealth: budgetHealth,
    );
  }

  /// Computes a zero-filled rolling window of [days] calendar days ending
  /// inclusively on [endDateUtc] strictly via integer [Money].
  List<DailyTrendBucket> computeRollingDailyTrend({
    required Iterable<LedgerTransaction> transactions,
    required DateTime endDateUtc,
    int days = 7,
    required String displayCurrency,
    required ExchangeRateLookup rateLookup,
  }) {
    if (days < 1) {
      throw ArgumentError.value(days, 'days', 'Rolling trend window must be >= 1.');
    }
    final currency = CurrencyRegistry.of(displayCurrency).code;
    final end = toUtcCalendarDate(endDateUtc);
    final start = DateTime.utc(end.year, end.month, end.day - (days - 1));
    final endExclusive = DateTime.utc(end.year, end.month, end.day + 1);

    final grossByIdx = List<List<Money>>.generate(days, (_) => <Money>[]);
    final netByIdx = List<List<Money>>.generate(days, (_) => <Money>[]);
    final incomeByIdx = List<List<Money>>.generate(days, (_) => <Money>[]);

    for (final tx in transactions) {
      final date = toUtcCalendarDate(tx.occurredAtUtc);
      if (date.isBefore(start) || !date.isBefore(endExclusive)) {
        continue;
      }
      final idx = date.difference(start).inDays;
      if (idx < 0 || idx >= days) {
        continue;
      }
      final converted = _convertTransactionToDisplayCurrency(
        tx,
        displayCurrency: currency,
        rateLookup: rateLookup,
      );
      if (tx.type == LedgerTransactionType.expense) {
        grossByIdx[idx].add(converted);
        if (!tx.isReimbursable) {
          netByIdx[idx].add(converted);
        }
      } else {
        incomeByIdx[idx].add(converted);
      }
    }

    return List<DailyTrendBucket>.unmodifiable([
      for (var i = 0; i < days; i++)
        () {
          final bucketDate = DateTime.utc(start.year, start.month, start.day + i);
          return DailyTrendBucket(
            dateUtc: bucketDate,
            dayOfMonth: bucketDate.day,
            grossExpense: Money.sum(grossByIdx[i], currencyCode: currency),
            personalNetExpense: Money.sum(netByIdx[i], currencyCode: currency),
            income: Money.sum(incomeByIdx[i], currencyCode: currency),
          );
        }(),
    ]);
  }

  /// Pure Hamilton / largest-remainder integer apportionment into basis points
  /// summing strictly to `10000` whenever `sum(weights) > 0` (all zeros if sum == 0).
  /// Ties are broken deterministically by smallest list index. ZERO doubles.
  List<int> allocateBasisPoints(List<int> weights) {
    if (weights.isEmpty) {
      return const [];
    }

    var total = BigInt.zero;
    for (final w in weights) {
      if (w < 0) {
        throw ArgumentError.value(w, 'weights', 'Basis-point weights must be >= 0.');
      }
      total += BigInt.from(w);
    }

    if (total == BigInt.zero) {
      return List<int>.unmodifiable(List<int>.filled(weights.length, 0));
    }

    final bpsTotalBig = BigInt.from(_bpsTotal);
    final floors = List<int>.filled(weights.length, 0);
    final remainders = List<BigInt>.filled(weights.length, BigInt.zero);
    var allocated = 0;

    for (var i = 0; i < weights.length; i++) {
      final scaled = BigInt.from(weights[i]) * bpsTotalBig;
      final floorVal = (scaled ~/ total).toInt();
      floors[i] = floorVal;
      remainders[i] = scaled % total;
      allocated += floorVal;
    }

    final leftover = _bpsTotal - allocated;
    if (leftover > 0) {
      final indices = List<int>.generate(weights.length, (i) => i);
      indices.sort((a, b) {
        final cmp = remainders[b].compareTo(remainders[a]);
        return cmp != 0 ? cmp : a.compareTo(b);
      });
      for (var k = 0; k < leftover; k++) {
        floors[indices[k]] += 1;
      }
    }

    return List<int>.unmodifiable(floors);
  }

  /// Pure Daily Safe-Spend Meter calculator (ZERO floats).
  BudgetHealthSnapshot computeBudgetHealth({
    required int year,
    required int month,
    required Money budgetInDisplayCurrency,
    required Money grossExpense,
    required Money reimbursableExpense,
    required bool excludeReimbursable,
    required DateTime todayUtc,
  }) {
    RangeError.checkValueInInterval(month, 1, 12, 'month');
    final currency = budgetInDisplayCurrency.currencyCode;
    if (grossExpense.currencyCode != currency) {
      throw CurrencyMismatchException(
        expectedCurrency: currency,
        actualCurrency: grossExpense.currencyCode,
      );
    }
    if (reimbursableExpense.currencyCode != currency) {
      throw CurrencyMismatchException(
        expectedCurrency: currency,
        actualCurrency: reimbursableExpense.currencyCode,
      );
    }

    final excludedReimbursableAmount = excludeReimbursable
        ? reimbursableExpense
        : Money.zero(currency);
    final effectiveSpent = excludeReimbursable
        ? grossExpense - reimbursableExpense
        : grossExpense;
    final remaining = budgetInDisplayCurrency - effectiveSpent;

    final int consumedBps;
    if (budgetInDisplayCurrency.amountMinor > 0) {
      consumedBps = ((BigInt.from(effectiveSpent.amountMinor) * BigInt.from(_bpsTotal)) ~/
              BigInt.from(budgetInDisplayCurrency.amountMinor))
          .toInt();
    } else {
      consumedBps = effectiveSpent.amountMinor > 0 ? _bpsTotal : 0;
    }

    final today = toUtcCalendarDate(todayUtc);
    final totalDaysInMonth = _scheduler.daysInMonth(year, month);
    final int remainingDaysInclusive;
    if (year < today.year || (year == today.year && month < today.month)) {
      remainingDaysInclusive = 0;
    } else if (year == today.year && month == today.month) {
      remainingDaysInclusive = totalDaysInMonth - today.day + 1;
    } else {
      remainingDaysInclusive = totalDaysInMonth;
    }

    final dailySafeSpend = (remaining.amountMinor <= 0 || remainingDaysInclusive <= 0)
        ? Money.zero(currency)
        : Money(
            amountMinor: remaining.amountMinor ~/ remainingDaysInclusive,
            currencyCode: currency,
          );

    final BudgetHealthStatus status;
    if (effectiveSpent.amountMinor > budgetInDisplayCurrency.amountMinor) {
      status = BudgetHealthStatus.overBudget;
    } else if (consumedBps >= _cautionThresholdBps) {
      status = BudgetHealthStatus.caution;
    } else {
      status = BudgetHealthStatus.safe;
    }

    return BudgetHealthSnapshot(
      budget: budgetInDisplayCurrency,
      effectiveSpent: effectiveSpent,
      remaining: remaining,
      consumedBps: consumedBps,
      remainingDaysInclusive: remainingDaysInclusive,
      dailySafeSpend: dailySafeSpend,
      status: status,
      excludeReimbursable: excludeReimbursable,
      excludedReimbursableAmount: excludedReimbursableAmount,
    );
  }

  List<CategorySpendSlice> _buildCategorySlices(
    Map<LedgerCategory, List<Money>> grouped, {
    required String currency,
  }) {
    if (grouped.isEmpty) {
      return const [];
    }

    final totals = <({LedgerCategory category, Money total, int count})>[
      for (final entry in grouped.entries)
        (
          category: entry.key,
          total: Money.sum(entry.value, currencyCode: currency),
          count: entry.value.length,
        ),
    ];

    totals.sort((a, b) {
      final byAmount = b.total.amountMinor.compareTo(a.total.amountMinor);
      if (byAmount != 0) return byAmount;
      return a.category.index.compareTo(b.category.index);
    });

    final shares = allocateBasisPoints(
      totals.map((e) => e.total.amountMinor).toList(growable: false),
    );

    return List<CategorySpendSlice>.unmodifiable([
      for (var i = 0; i < totals.length; i++)
        CategorySpendSlice(
          category: totals[i].category,
          total: totals[i].total,
          transactionCount: totals[i].count,
          shareBps: shares[i],
        ),
    ]);
  }

  Money _convertTransactionToDisplayCurrency(
    LedgerTransaction tx, {
    required String displayCurrency,
    required ExchangeRateLookup rateLookup,
  }) {
    if (tx.amount.currencyCode == displayCurrency) {
      return tx.amount;
    }
    if (tx.convertedAmount.currencyCode == displayCurrency) {
      return tx.convertedAmount;
    }
    return _convertMoneyToDisplayCurrency(
      tx.amount,
      displayCurrency: displayCurrency,
      rateLookup: rateLookup,
    );
  }

  Money _convertMoneyToDisplayCurrency(
    Money money, {
    required String displayCurrency,
    required ExchangeRateLookup rateLookup,
  }) {
    if (money.currencyCode == displayCurrency) {
      return money;
    }
    final rate = rateLookup(money.currencyCode, displayCurrency);
    if (rate == null) {
      throw MissingExchangeRateException(
        fromCurrency: money.currencyCode,
        toCurrency: displayCurrency,
      );
    }
    return money.convertTo(displayCurrency, rate);
  }
}
