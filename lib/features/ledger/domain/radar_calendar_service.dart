import 'package:flutter/foundation.dart' show immutable, listEquals;

import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';
import '../../subscriptions/domain/renewal_scheduler.dart';

/// Convenience alias matching Wave 2 brief terminology.
typedef RadarDayHeatLevel = CalendarHeatLevel;

/// Convenience alias matching Wave 2 brief terminology.
typedef RadarCalendarMonthSnapshot = RadarCalendarMonth;

/// Heat-tint classification for a single calendar day cell, evaluated strictly
/// via integer [Money] and [BigInt] comparisons (ZERO floating-point math).
enum CalendarHeatLevel {
  /// Calendar day strictly after `todayUtc`.
  future,

  /// Elapsed/today day with zero personal net expense (`personalNetExpense.isZero`).
  noSpend,

  /// Elapsed/today day with positive personal net spend <= `dailyBaseline`.
  safe,

  /// Elapsed/today day with `dailyBaseline < spend <= 1.5x dailyBaseline`
  /// (exact integer check: `spend * 100 <= baseline * 150`).
  caution,

  /// Elapsed/today day with `spend > 1.5x dailyBaseline`.
  overPace,
}

/// Classification of a subscription marker displayed on a calendar day cell.
enum CalendarSubMarkerKind { logged, scheduled, trialEnd }

/// Classification of a reimbursement claim milestone displayed on a calendar day cell.
enum CalendarClaimMarkerKind { deadline, reimbursed }

/// Immutable subscription event anchored to a single UTC calendar day.
@immutable
final class CalendarSubEvent {
  const CalendarSubEvent({
    required this.subscriptionId,
    required this.name,
    required this.originalAmount,
    required this.convertedAmount,
    required this.dateUtc,
    required this.kind,
    this.isPendingCancel = false,
  });

  final String subscriptionId;
  final String name;
  final Money originalAmount;
  final Money convertedAmount;
  final DateTime dateUtc; // UTC midnight
  final CalendarSubMarkerKind kind;
  final bool isPendingCancel;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CalendarSubEvent &&
          other.subscriptionId == subscriptionId &&
          other.name == name &&
          other.originalAmount == originalAmount &&
          other.convertedAmount == convertedAmount &&
          other.dateUtc == dateUtc &&
          other.kind == kind &&
          other.isPendingCancel == isPendingCancel;

  @override
  int get hashCode => Object.hash(
    subscriptionId,
    name,
    originalAmount,
    convertedAmount,
    dateUtc,
    kind,
    isPendingCancel,
  );

  @override
  String toString() =>
      'CalendarSubEvent(sub: $subscriptionId, name: $name, date: $dateUtc, kind: ${kind.name}, amount: $convertedAmount)';
}

/// Immutable reimbursement claim milestone anchored to a single UTC calendar day.
@immutable
final class CalendarClaimEvent {
  const CalendarClaimEvent({
    required this.projectId,
    required this.title,
    required this.dateUtc,
    required this.kind,
    required this.status,
    this.amount,
  });

  final String projectId;
  final String title;
  final DateTime dateUtc; // UTC midnight
  final CalendarClaimMarkerKind kind;
  final ProjectStatus status;
  final Money? amount; // converted to displayCurrency when available

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CalendarClaimEvent &&
          other.projectId == projectId &&
          other.title == title &&
          other.dateUtc == dateUtc &&
          other.kind == kind &&
          other.status == status &&
          other.amount == amount;

  @override
  int get hashCode => Object.hash(
    projectId,
    title,
    dateUtc,
    kind,
    status,
    amount,
  );

  @override
  String toString() =>
      'CalendarClaimEvent(project: $projectId, title: $title, date: $dateUtc, kind: ${kind.name}, status: ${status.dbValue})';
}

/// Aggregated intelligence for a single calendar day in a Radar Calendar month grid.
@immutable
final class RadarCalendarDayCell {
  const RadarCalendarDayCell({
    required this.dateUtc,
    required this.dayOfMonth,
    required this.isToday,
    required this.isFuture,
    required this.grossExpense,
    required this.personalNetExpense,
    required this.income,
    required this.transactions,
    required this.subEvents,
    required this.claimEvents,
    required this.heatLevel,
  });

  final DateTime dateUtc; // UTC midnight
  final int dayOfMonth; // 1..daysInMonth
  final bool isToday;
  final bool isFuture;
  final Money grossExpense;
  final Money personalNetExpense;
  final Money income;
  final List<LedgerTransaction> transactions;
  final List<CalendarSubEvent> subEvents;
  final List<CalendarClaimEvent> claimEvents;
  final CalendarHeatLevel heatLevel;

  int get transactionCount => transactions.length;
  bool get hasSubscriptionMarker => subEvents.isNotEmpty;
  bool get hasClaimMarker => claimEvents.isNotEmpty;
  bool get hasAnyActivity =>
      transactions.isNotEmpty || subEvents.isNotEmpty || claimEvents.isNotEmpty;

  /// Reimbursable portion of day's expenses (`grossExpense - personalNetExpense`).
  Money get reimbursableExpense => grossExpense - personalNetExpense;

  /// Convenience aliases matching Wave 2 brief terminology.
  bool get inCurrentMonth => true;
  int get personalExpenseMinor => personalNetExpense.amountMinor;
  int get reimbursableExpenseMinor => reimbursableExpense.amountMinor;
  int get incomeMinor => income.amountMinor;
  List<CalendarSubEvent> get dueSubscriptions => subEvents;
  List<CalendarClaimEvent> get claimMilestones => claimEvents;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RadarCalendarDayCell &&
          other.dateUtc == dateUtc &&
          other.dayOfMonth == dayOfMonth &&
          other.isToday == isToday &&
          other.isFuture == isFuture &&
          other.grossExpense == grossExpense &&
          other.personalNetExpense == personalNetExpense &&
          other.income == income &&
          listEquals(other.transactions, transactions) &&
          listEquals(other.subEvents, subEvents) &&
          listEquals(other.claimEvents, claimEvents) &&
          other.heatLevel == heatLevel;

  @override
  int get hashCode => Object.hash(
    dateUtc,
    dayOfMonth,
    isToday,
    isFuture,
    grossExpense,
    personalNetExpense,
    income,
    Object.hashAll(transactions),
    Object.hashAll(subEvents),
    Object.hashAll(claimEvents),
    heatLevel,
  );

  @override
  String toString() =>
      'RadarCalendarDayCell($dateUtc, net: $personalNetExpense, income: $income, heat: ${heatLevel.name})';
}

/// Complete immutable Radar Calendar snapshot for a single UTC calendar month.
@immutable
final class RadarCalendarMonth {
  const RadarCalendarMonth({
    required this.year,
    required this.month,
    required this.displayCurrency,
    required this.leadingEmptySlots,
    required this.days,
    required this.dailyBaseline,
    required this.hasBudgetBaseline,
    required this.elapsedDaysCount,
    required this.noSpendDaysCount,
    required this.safeDaysCount,
    required this.overPaceDaysCount,
    required this.currentSafeStreakDays,
    required this.longestSafeStreakDays,
    required this.subscriptionEventCount,
    required this.claimEventCount,
  });

  final int year;
  final int month;
  final String displayCurrency;

  /// Number of leading empty cells before Day 1 in a Monday-first 7-column grid:
  /// `DateTime.utc(year, month, 1).weekday - 1` (`0` for Monday .. `6` for Sunday).
  final int leadingEmptySlots;

  /// Exactly `daysInMonth(year, month)` ordered day cells (`1..daysInMonth`).
  final List<RadarCalendarDayCell> days;

  /// Exact integer per-day spending baseline used for heat-tinting:
  /// - If `totalMonthlyBudget != null`: `budgetInDisplay.amountMinor ~/ daysInMonth`
  /// - Else: month elapsed `dailyAverage` (`totalPersonalNetMinor ~/ elapsedDays`)
  final Money dailyBaseline;
  final bool hasBudgetBaseline;

  final int elapsedDaysCount;
  final int noSpendDaysCount;

  /// Count of elapsed days whose [CalendarHeatLevel] is `noSpend` or `safe`.
  final int safeDaysCount;
  final int overPaceDaysCount;

  /// Consecutive `noSpend`/`safe` days counting backwards from active reference day
  /// (`todayUtc` in current month, last day in past month, `0` in future month).
  final int currentSafeStreakDays;

  /// Longest consecutive `noSpend`/`safe` streak across elapsed days in this month.
  final int longestSafeStreakDays;
  final int subscriptionEventCount;
  final int claimEventCount;

  /// Count of elapsed days classified as [CalendarHeatLevel.caution].
  int get cautionDaysCount => days
      .where((d) => !d.isFuture && d.heatLevel == CalendarHeatLevel.caution)
      .length;

  /// Highest single-day personal net expense in the month (zero if no spend).
  Money get maxPersonalNetExpense {
    var maxMinor = 0;
    for (final day in days) {
      if (day.personalNetExpense.amountMinor > maxMinor) {
        maxMinor = day.personalNetExpense.amountMinor;
      }
    }
    return Money(amountMinor: maxMinor, currencyCode: displayCurrency);
  }

  /// Convenience aliases matching Wave 2 brief terminology.
  String get baseCurrency => displayCurrency;
  int get leadingPadDays => leadingEmptySlots;
  int get dailySafeTargetMinor => dailyBaseline.amountMinor;
  int get safeBudgetDaysCount => safeDaysCount;
  int get overBudgetDaysCount => overPaceDaysCount;
  int get maxExpenseMinor => maxPersonalNetExpense.amountMinor;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RadarCalendarMonth &&
          other.year == year &&
          other.month == month &&
          other.displayCurrency == displayCurrency &&
          other.leadingEmptySlots == leadingEmptySlots &&
          listEquals(other.days, days) &&
          other.dailyBaseline == dailyBaseline &&
          other.hasBudgetBaseline == hasBudgetBaseline &&
          other.elapsedDaysCount == elapsedDaysCount &&
          other.noSpendDaysCount == noSpendDaysCount &&
          other.safeDaysCount == safeDaysCount &&
          other.overPaceDaysCount == overPaceDaysCount &&
          other.currentSafeStreakDays == currentSafeStreakDays &&
          other.longestSafeStreakDays == longestSafeStreakDays &&
          other.subscriptionEventCount == subscriptionEventCount &&
          other.claimEventCount == claimEventCount;

  @override
  int get hashCode => Object.hashAll([
    year,
    month,
    displayCurrency,
    leadingEmptySlots,
    Object.hashAll(days),
    dailyBaseline,
    hasBudgetBaseline,
    elapsedDaysCount,
    noSpendDaysCount,
    safeDaysCount,
    overPaceDaysCount,
    currentSafeStreakDays,
    longestSafeStreakDays,
    subscriptionEventCount,
    claimEventCount,
  ]);

  @override
  String toString() =>
      'RadarCalendarMonth($year-$month $displayCurrency, safeDays: $safeDaysCount/$elapsedDaysCount, streak: $currentSafeStreakDays)';
}

/// Pure-Dart integer calendar intelligence engine unifying Ledger cashflow,
/// Subscription billing/trial markers, and Reimbursement Claim milestones
/// (`docs/UI_V3_SPEC.md` §4). Strictly ZERO floating-point math & explicit UTC clock.
final class RadarCalendarService {
  const RadarCalendarService({
    RenewalScheduler? scheduler,
  }) : _scheduler = scheduler ?? const DefaultRenewalScheduler();

  final RenewalScheduler _scheduler;

  static final BigInt _percentBase = BigInt.from(100);
  static final BigInt _cautionMaxPercent = BigInt.from(150);

  /// Builds a deterministic Monday-first [RadarCalendarMonth] for `(year, month)`
  /// strictly via integer [Money] and [BigInt] comparisons.
  RadarCalendarMonth buildMonth({
    required int year,
    required int month,
    required Iterable<LedgerTransaction> transactions,
    required Iterable<Subscription> subscriptions,
    required Iterable<ReimbursementProject> projects,
    required String displayCurrency,
    required ExchangeRateLookup rateLookup,
    required DateTime todayUtc,
    MonthlyBudget? totalMonthlyBudget,
    Map<String, Money> projectTotalsById = const <String, Money>{},
  }) {
    RangeError.checkValueInInterval(month, 1, 12, 'month');
    final currency = CurrencyRegistry.of(displayCurrency).code;
    final today = toUtcCalendarDate(todayUtc);
    final monthStart = DateTime.utc(year, month, 1);
    final nextMonthStart = DateTime.utc(year, month + 1, 1);
    final daysInMonth = _scheduler.daysInMonth(year, month);
    final leadingEmptySlots = monthStart.weekday - 1;

    final subsById = <String, Subscription>{
      for (final sub in subscriptions) sub.id: sub,
    };

    final dayTransactions = List<List<LedgerTransaction>>.generate(
      daysInMonth,
      (_) => <LedgerTransaction>[],
    );
    final dayGross = List<List<Money>>.generate(daysInMonth, (_) => <Money>[]);
    final dayPersonalNet = List<List<Money>>.generate(daysInMonth, (_) => <Money>[]);
    final dayIncome = List<List<Money>>.generate(daysInMonth, (_) => <Money>[]);
    final daySubEvents = List<List<CalendarSubEvent>>.generate(
      daysInMonth,
      (_) => <CalendarSubEvent>[],
    );
    final dayClaimEvents = List<List<CalendarClaimEvent>>.generate(
      daysInMonth,
      (_) => <CalendarClaimEvent>[],
    );

    final allMonthPersonalNet = <Money>[];
    final coveredSubDates = <(String, DateTime)>{};

    // 1. Bucket ledger transactions & logged subscription charges.
    for (final tx in transactions) {
      final date = toUtcCalendarDate(tx.occurredAtUtc);
      if (date.isBefore(monthStart) || !date.isBefore(nextMonthStart)) {
        continue;
      }

      final dayIndex = date.day - 1;
      dayTransactions[dayIndex].add(tx);

      final converted = _convertTransactionToDisplayCurrency(
        tx,
        displayCurrency: currency,
        rateLookup: rateLookup,
      );

      if (tx.type == LedgerTransactionType.expense) {
        dayGross[dayIndex].add(converted);
        if (!tx.isReimbursable) {
          dayPersonalNet[dayIndex].add(converted);
          allMonthPersonalNet.add(converted);
        }

        final linkedSubId = tx.linkedSubscriptionId;
        if (linkedSubId != null) {
          final linkedSub = subsById[linkedSubId];
          final fallbackName = tx.merchant.trim().isNotEmpty
              ? tx.merchant.trim()
              : tx.notes.trim();
          daySubEvents[dayIndex].add(
            CalendarSubEvent(
              subscriptionId: linkedSubId,
              name: linkedSub?.name ?? fallbackName,
              originalAmount: tx.amount,
              convertedAmount: converted,
              dateUtc: date,
              kind: CalendarSubMarkerKind.logged,
              isPendingCancel: linkedSub?.status == SubscriptionStatus.pendingCancel,
            ),
          );
          coveredSubDates.add((linkedSubId, date));
        }
      } else {
        dayIncome[dayIndex].add(converted);
      }
    }

    // 2. Trial-end markers for non-cancelled trials falling inside target month.
    for (final sub in subscriptions) {
      if (sub.status == SubscriptionStatus.cancelled ||
          !sub.isTrial ||
          sub.trialEndsAtUtc == null) {
        continue;
      }
      final trialDate = toUtcCalendarDate(sub.trialEndsAtUtc!);
      if (trialDate.isBefore(monthStart) || !trialDate.isBefore(nextMonthStart)) {
        continue;
      }
      if (coveredSubDates.contains((sub.id, trialDate))) {
        continue;
      }
      final converted = _convertMoneyToDisplayCurrency(
        sub.amount,
        displayCurrency: currency,
        rateLookup: rateLookup,
      );
      daySubEvents[trialDate.day - 1].add(
        CalendarSubEvent(
          subscriptionId: sub.id,
          name: sub.name,
          originalAmount: sub.amount,
          convertedAmount: converted,
          dateUtc: trialDate,
          kind: CalendarSubMarkerKind.trialEnd,
          isPendingCancel: sub.status == SubscriptionStatus.pendingCancel,
        ),
      );
      coveredSubDates.add((sub.id, trialDate));
    }

    // 3. Scheduled subscription billing projections across [monthStart, nextMonthStart).
    final forecast = _scheduler.forecastWindow(
      subscriptions: subscriptions,
      windowStartUtc: monthStart,
      days: daysInMonth,
      targetCurrency: currency,
      rateLookup: rateLookup,
    );
    for (final event in forecast.upcomingEvents) {
      final eventDate = toUtcCalendarDate(event.billingDateUtc);
      if (eventDate.isBefore(monthStart) || !eventDate.isBefore(nextMonthStart)) {
        continue;
      }
      if (coveredSubDates.contains((event.subscriptionId, eventDate))) {
        continue;
      }
      final sub = subsById[event.subscriptionId];
      daySubEvents[eventDate.day - 1].add(
        CalendarSubEvent(
          subscriptionId: event.subscriptionId,
          name: event.subscriptionName,
          originalAmount: event.originalAmount,
          convertedAmount: event.convertedAmount,
          dateUtc: eventDate,
          kind: event.isTrialConversion
              ? CalendarSubMarkerKind.trialEnd
              : CalendarSubMarkerKind.scheduled,
          isPendingCancel: sub?.status == SubscriptionStatus.pendingCancel,
        ),
      );
      coveredSubDates.add((event.subscriptionId, eventDate));
    }

    // 4. Reimbursement claim deadline (draft/pending) and reimbursed milestones.
    for (final project in projects) {
      if (project.status == ProjectStatus.draft ||
          project.status == ProjectStatus.pending) {
        final deadline = project.deadlineAtUtc;
        if (deadline == null) {
          continue;
        }
        final deadlineDate = toUtcCalendarDate(deadline);
        if (deadlineDate.isBefore(monthStart) || !deadlineDate.isBefore(nextMonthStart)) {
          continue;
        }
        final rawTotal = projectTotalsById[project.id];
        final convertedTotal = rawTotal == null
            ? null
            : _convertMoneyToDisplayCurrency(
                rawTotal,
                displayCurrency: currency,
                rateLookup: rateLookup,
              );
        dayClaimEvents[deadlineDate.day - 1].add(
          CalendarClaimEvent(
            projectId: project.id,
            title: project.title,
            dateUtc: deadlineDate,
            kind: CalendarClaimMarkerKind.deadline,
            status: project.status,
            amount: convertedTotal,
          ),
        );
      } else if (project.status == ProjectStatus.reimbursed) {
        final reimbursedAt = project.reimbursedAtUtc;
        if (reimbursedAt == null) {
          continue;
        }
        final reimbursedDate = toUtcCalendarDate(reimbursedAt);
        if (reimbursedDate.isBefore(monthStart) || !reimbursedDate.isBefore(nextMonthStart)) {
          continue;
        }
        final rawTotal = projectTotalsById[project.id];
        final convertedTotal = rawTotal == null
            ? null
            : _convertMoneyToDisplayCurrency(
                rawTotal,
                displayCurrency: currency,
                rateLookup: rateLookup,
              );
        dayClaimEvents[reimbursedDate.day - 1].add(
          CalendarClaimEvent(
            projectId: project.id,
            title: project.title,
            dateUtc: reimbursedDate,
            kind: CalendarClaimMarkerKind.reimbursed,
            status: project.status,
            amount: convertedTotal,
          ),
        );
      }
    }

    // 5. Compute elapsed days & exact integer daily baseline.
    final int elapsedDaysCount;
    if (year < today.year || (year == today.year && month < today.month)) {
      elapsedDaysCount = daysInMonth;
    } else if (year == today.year && month == today.month) {
      elapsedDaysCount = today.day;
    } else {
      elapsedDaysCount = 0;
    }

    final Money dailyBaseline;
    final bool hasBudgetBaseline;
    if (totalMonthlyBudget != null) {
      final budgetInDisplay = _convertMoneyToDisplayCurrency(
        totalMonthlyBudget.budget,
        displayCurrency: currency,
        rateLookup: rateLookup,
      );
      dailyBaseline = Money(
        amountMinor: budgetInDisplay.amountMinor ~/ daysInMonth,
        currencyCode: currency,
      );
      hasBudgetBaseline = true;
    } else {
      final totalPersonalNet = Money.sum(allMonthPersonalNet, currencyCode: currency);
      dailyBaseline = elapsedDaysCount > 0
          ? Money(
              amountMinor: totalPersonalNet.amountMinor ~/ elapsedDaysCount,
              currencyCode: currency,
            )
          : Money.zero(currency);
      hasBudgetBaseline = false;
    }

    // 6. Build immutable day cells & deterministic summary stats.
    var noSpendDaysCount = 0;
    var safeDaysCount = 0;
    var overPaceDaysCount = 0;
    var subscriptionEventCount = 0;
    var claimEventCount = 0;

    final cells = <RadarCalendarDayCell>[];
    for (var i = 0; i < daysInMonth; i++) {
      final date = DateTime.utc(year, month, i + 1);
      final isFuture = date.isAfter(today);
      final isToday = date == today;

      final gross = Money.sum(dayGross[i], currencyCode: currency);
      final personalNet = Money.sum(dayPersonalNet[i], currencyCode: currency);
      final income = Money.sum(dayIncome[i], currencyCode: currency);

      daySubEvents[i].sort((a, b) {
        final byKind = a.kind.index.compareTo(b.kind.index);
        if (byKind != 0) return byKind;
        final byName = a.name.compareTo(b.name);
        if (byName != 0) return byName;
        return a.subscriptionId.compareTo(b.subscriptionId);
      });

      dayClaimEvents[i].sort((a, b) {
        final byKind = a.kind.index.compareTo(b.kind.index);
        if (byKind != 0) return byKind;
        final byTitle = a.title.compareTo(b.title);
        if (byTitle != 0) return byTitle;
        return a.projectId.compareTo(b.projectId);
      });

      final heatLevel = _classifyHeatLevel(
        isFuture: isFuture,
        personalNetExpense: personalNet,
        dailyBaseline: dailyBaseline,
      );

      if (!isFuture) {
        if (heatLevel == CalendarHeatLevel.noSpend) {
          noSpendDaysCount++;
          safeDaysCount++;
        } else if (heatLevel == CalendarHeatLevel.safe) {
          safeDaysCount++;
        } else if (heatLevel == CalendarHeatLevel.overPace) {
          overPaceDaysCount++;
        }
      }

      subscriptionEventCount += daySubEvents[i].length;
      claimEventCount += dayClaimEvents[i].length;

      cells.add(
        RadarCalendarDayCell(
          dateUtc: date,
          dayOfMonth: i + 1,
          isToday: isToday,
          isFuture: isFuture,
          grossExpense: gross,
          personalNetExpense: personalNet,
          income: income,
          transactions: List<LedgerTransaction>.unmodifiable(dayTransactions[i]),
          subEvents: List<CalendarSubEvent>.unmodifiable(daySubEvents[i]),
          claimEvents: List<CalendarClaimEvent>.unmodifiable(dayClaimEvents[i]),
          heatLevel: heatLevel,
        ),
      );
    }

    // 7. Compute longest & current safe-day streaks strictly over elapsed days.
    var longestSafeStreakDays = 0;
    var runningStreak = 0;
    for (var i = 0; i < elapsedDaysCount; i++) {
      if (_isSafeHeat(cells[i].heatLevel)) {
        runningStreak++;
        if (runningStreak > longestSafeStreakDays) {
          longestSafeStreakDays = runningStreak;
        }
      } else {
        runningStreak = 0;
      }
    }

    var currentSafeStreakDays = 0;
    for (var i = elapsedDaysCount - 1; i >= 0; i--) {
      if (_isSafeHeat(cells[i].heatLevel)) {
        currentSafeStreakDays++;
      } else {
        break;
      }
    }

    return RadarCalendarMonth(
      year: year,
      month: month,
      displayCurrency: currency,
      leadingEmptySlots: leadingEmptySlots,
      days: List<RadarCalendarDayCell>.unmodifiable(cells),
      dailyBaseline: dailyBaseline,
      hasBudgetBaseline: hasBudgetBaseline,
      elapsedDaysCount: elapsedDaysCount,
      noSpendDaysCount: noSpendDaysCount,
      safeDaysCount: safeDaysCount,
      overPaceDaysCount: overPaceDaysCount,
      currentSafeStreakDays: currentSafeStreakDays,
      longestSafeStreakDays: longestSafeStreakDays,
      subscriptionEventCount: subscriptionEventCount,
      claimEventCount: claimEventCount,
    );
  }

  CalendarHeatLevel _classifyHeatLevel({
    required bool isFuture,
    required Money personalNetExpense,
    required Money dailyBaseline,
  }) {
    if (isFuture) {
      return CalendarHeatLevel.future;
    }
    if (personalNetExpense.amountMinor <= 0) {
      return CalendarHeatLevel.noSpend;
    }
    if (!dailyBaseline.isPositive) {
      return CalendarHeatLevel.safe;
    }
    if (personalNetExpense.amountMinor <= dailyBaseline.amountMinor) {
      return CalendarHeatLevel.safe;
    }
    final scaledSpend = BigInt.from(personalNetExpense.amountMinor) * _percentBase;
    final scaledCautionMax = BigInt.from(dailyBaseline.amountMinor) * _cautionMaxPercent;
    if (scaledSpend <= scaledCautionMax) {
      return CalendarHeatLevel.caution;
    }
    return CalendarHeatLevel.overPace;
  }

  bool _isSafeHeat(CalendarHeatLevel level) =>
      level == CalendarHeatLevel.noSpend || level == CalendarHeatLevel.safe;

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
