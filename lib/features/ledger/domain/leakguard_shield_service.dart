import 'dart:convert';

import 'package:flutter/foundation.dart' show immutable, listEquals;

import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';
import '../../claims/domain/claims_repository.dart';
import '../../settlements/settlement_models.dart';
import '../../subscriptions/domain/renewal_scheduler.dart';
import 'ledger_analytics_service.dart';
import 'radar_calendar_service.dart';

/// Convenience aliases matching Wave 2 brief terminology.
typedef ShieldBadgeId = GuardBadgeId;
typedef ShieldGuardGrade = GuardRatingGrade;
typedef ShieldBadgeStatus = GuardBadgeStatus;
typedef LeakGuardShieldSnapshot = LeakGuardShieldSummary;

/// Canonical collectible offline badges derived purely from local user data.
enum GuardBadgeId {
  trialSlayer,
  ghostHunter,
  onTimeClaimer,
  sevenDayGuardian,
  billDetective,
  ledgerStarter,
}

/// Overall offline Guard Shield rating aligned with bilingual `shieldGrade*` keys.
enum GuardRatingGrade {
  /// S · Vault Guardian
  master,

  /// A · Steady Saver
  steady,

  /// B · Watchful
  alert,

  /// C · Getting Started
  starter,
}

/// Immutable unlock & progress state for a single collectible [GuardBadgeId].
@immutable
final class GuardBadgeStatus {
  const GuardBadgeStatus({
    required this.id,
    required this.unlocked,
    required this.currentProgress,
    required this.targetProgress,
  });

  final GuardBadgeId id;
  final bool unlocked;
  final int currentProgress;
  final int targetProgress;

  /// Convenience aliases matching Wave 2 brief terminology.
  int get progressCurrent => currentProgress;
  int get progressTarget => targetProgress;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GuardBadgeStatus &&
          other.id == id &&
          other.unlocked == unlocked &&
          other.currentProgress == currentProgress &&
          other.targetProgress == targetProgress;

  @override
  int get hashCode => Object.hash(id, unlocked, currentProgress, targetProgress);

  @override
  String toString() =>
      'GuardBadgeStatus(${id.name}: $currentProgress/$targetProgress, unlocked: $unlocked)';
}

/// Immutable snapshot powering the offline retro Monthly Thermal Receipt card
/// (`docs/UI_V3_SPEC.md` §5.2 & §5.5). Strictly integer [Money], ZERO floats.
@immutable
final class ThermalReceiptSnapshot {
  const ThermalReceiptSnapshot({
    required this.year,
    required this.month,
    required this.displayCurrency,
    required this.personalNetExpense,
    required this.totalIncome,
    required this.monthClaimsRecovered,
    required this.annualizedSubsSaved,
    required this.safeDaysCount,
    required this.elapsedDaysCount,
    required this.topCategory,
    required this.topCategoryAmount,
    required this.totalValueRescued,
    required this.grade,
    required this.transactionCount,
    this.receiptSerial = '',
    this.monthReimbursedCount = 0,
    this.topCategories = const <CategorySpendSlice>[],
  });

  final int year;
  final int month;
  final String displayCurrency;
  final Money personalNetExpense;
  final Money totalIncome;
  final Money monthClaimsRecovered;
  final Money annualizedSubsSaved;
  final int safeDaysCount;
  final int elapsedDaysCount;
  final LedgerCategory? topCategory;
  final Money? topCategoryAmount;
  final Money totalValueRescued;
  final GuardRatingGrade grade;
  final int transactionCount;

  /// Deterministic offline archival receipt identifier (e.g. `LG-202612-0042`).
  final String receiptSerial;

  /// Count of claim projects reimbursed inside `(year, month)`.
  final int monthReimbursedCount;

  /// Top 3 personal spending categories sorted descending by amount.
  final List<CategorySpendSlice> topCategories;

  /// Convenience aliases matching Wave 2 brief terminology.
  String get baseCurrency => displayCurrency;
  int get personalNetExpenseMinor => personalNetExpense.amountMinor;
  int get totalIncomeMinor => totalIncome.amountMinor;
  int get reimbursedRecoveredMinor => monthClaimsRecovered.amountMinor;
  int get reimbursedCount => monthReimbursedCount;
  int get cancelledSubsSavedMinor => annualizedSubsSaved.amountMinor;
  GuardRatingGrade get guardGrade => grade;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ThermalReceiptSnapshot &&
          other.year == year &&
          other.month == month &&
          other.displayCurrency == displayCurrency &&
          other.personalNetExpense == personalNetExpense &&
          other.totalIncome == totalIncome &&
          other.monthClaimsRecovered == monthClaimsRecovered &&
          other.annualizedSubsSaved == annualizedSubsSaved &&
          other.safeDaysCount == safeDaysCount &&
          other.elapsedDaysCount == elapsedDaysCount &&
          other.topCategory == topCategory &&
          other.topCategoryAmount == topCategoryAmount &&
          other.totalValueRescued == totalValueRescued &&
          other.grade == grade &&
          other.transactionCount == transactionCount &&
          other.receiptSerial == receiptSerial &&
          other.monthReimbursedCount == monthReimbursedCount &&
          listEquals(other.topCategories, topCategories);

  @override
  int get hashCode => Object.hashAll([
    year,
    month,
    displayCurrency,
    personalNetExpense,
    totalIncome,
    monthClaimsRecovered,
    annualizedSubsSaved,
    safeDaysCount,
    elapsedDaysCount,
    topCategory,
    topCategoryAmount,
    totalValueRescued,
    grade,
    transactionCount,
    receiptSerial,
    monthReimbursedCount,
    Object.hashAll(topCategories),
  ]);

  @override
  String toString() =>
      'ThermalReceiptSnapshot($receiptSerial $year-$month $displayCurrency, rescued: $totalValueRescued, grade: ${grade.name})';
}

/// Complete offline Money-Saved Shield summary derived without any DB schema
/// changes (`docs/UI_V3_SPEC.md` §5.2).
@immutable
final class LeakGuardShieldSummary {
  const LeakGuardShieldSummary({
    required this.displayCurrency,
    required this.claimsRecoveredTotal,
    required this.reimbursedProjectCount,
    required this.cancelledSubsAnnualSaved,
    required this.cancelledSubCount,
    required this.cancelledTrialCount,
    required this.currentMonthBudgetRemaining,
    required this.totalValueRescued,
    required this.currentSafeStreakDays,
    required this.longestSafeStreakDays,
    required this.badges,
    required this.unlockedBadgeCount,
    required this.grade,
    required this.monthlyReceipt,
  });

  final String displayCurrency;

  /// Sum of `detail.totalConverted` across all `ProjectStatus.reimbursed` projects.
  final Money claimsRecoveredTotal;
  final int reimbursedProjectCount;

  /// Sum of `scheduler.normalizedYearlyCost(sub)` across all `SubscriptionStatus.cancelled` subs.
  final Money cancelledSubsAnnualSaved;
  final int cancelledSubCount;
  final int cancelledTrialCount;

  /// Positive remaining monthly budget for `(receiptYear, receiptMonth)` (clamped >= 0).
  final Money currentMonthBudgetRemaining;

  /// Exact integer sum: `claimsRecoveredTotal + cancelledSubsAnnualSaved + currentMonthBudgetRemaining`.
  final Money totalValueRescued;

  final int currentSafeStreakDays;
  final int longestSafeStreakDays;

  /// Canonical 6-badge list in [GuardBadgeId.values] order.
  final List<GuardBadgeStatus> badges;
  final int unlockedBadgeCount;
  final GuardRatingGrade grade;
  final ThermalReceiptSnapshot monthlyReceipt;

  /// Convenience aliases matching Wave 2 brief terminology.
  String get baseCurrency => displayCurrency;
  int get reimbursedRecoveredMinor => claimsRecoveredTotal.amountMinor;
  int get cancelledSubAnnualizedSavedMinor => cancelledSubsAnnualSaved.amountMinor;
  int get budgetRemainingSavedMinor => currentMonthBudgetRemaining.amountMinor;
  int get totalRescuedMinor => totalValueRescued.amountMinor;
  int get cancelledSubscriptionsCount => cancelledSubCount;
  int get reimbursedProjectsCount => reimbursedProjectCount;
  int get unlockedBadgesCount => unlockedBadgeCount;
  GuardRatingGrade get guardGrade => grade;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LeakGuardShieldSummary &&
          other.displayCurrency == displayCurrency &&
          other.claimsRecoveredTotal == claimsRecoveredTotal &&
          other.reimbursedProjectCount == reimbursedProjectCount &&
          other.cancelledSubsAnnualSaved == cancelledSubsAnnualSaved &&
          other.cancelledSubCount == cancelledSubCount &&
          other.cancelledTrialCount == cancelledTrialCount &&
          other.currentMonthBudgetRemaining == currentMonthBudgetRemaining &&
          other.totalValueRescued == totalValueRescued &&
          other.currentSafeStreakDays == currentSafeStreakDays &&
          other.longestSafeStreakDays == longestSafeStreakDays &&
          listEquals(other.badges, badges) &&
          other.unlockedBadgeCount == unlockedBadgeCount &&
          other.grade == grade &&
          other.monthlyReceipt == monthlyReceipt;

  @override
  int get hashCode => Object.hashAll([
    displayCurrency,
    claimsRecoveredTotal,
    reimbursedProjectCount,
    cancelledSubsAnnualSaved,
    cancelledSubCount,
    cancelledTrialCount,
    currentMonthBudgetRemaining,
    totalValueRescued,
    currentSafeStreakDays,
    longestSafeStreakDays,
    Object.hashAll(badges),
    unlockedBadgeCount,
    grade,
    monthlyReceipt,
  ]);

  @override
  String toString() =>
      'LeakGuardShieldSummary($displayCurrency rescued: $totalValueRescued, badges: $unlockedBadgeCount/${badges.length}, grade: ${grade.name})';
}

/// Pure-Dart integer Money-Saved Shield & Monthly Thermal Receipt engine
/// (`docs/UI_V3_SPEC.md` §5). Strictly ZERO floats, ZERO DB mutations,
/// and explicit UTC clock injection.
final class LeakGuardShieldService {
  const LeakGuardShieldService({
    RenewalScheduler? scheduler,
    this.analytics,
    this.calendarService,
  }) : _scheduler = scheduler ?? const DefaultRenewalScheduler();

  final RenewalScheduler _scheduler;
  final LedgerAnalyticsService? analytics;
  final RadarCalendarService? calendarService;

  static const int _fnv1a32OffsetBasis = 0x811c9dc5;
  static const int _sevenDayTarget = 7;
  static const int _ledgerStarterTarget = 10;

  /// Computes complete [LeakGuardShieldSummary] + [ThermalReceiptSnapshot] for
  /// `(receiptYear, receiptMonth)` strictly via integer [Money] arithmetic.
  LeakGuardShieldSummary compute({
    required int receiptYear,
    required int receiptMonth,
    required Iterable<LedgerTransaction> allTransactions,
    required Iterable<Subscription> subscriptions,
    required Iterable<ProjectDetail> projectDetails,
    required Iterable<ImportBatch> importBatches,
    required String displayCurrency,
    required ExchangeRateLookup rateLookup,
    required DateTime todayUtc,
    MonthlyBudget? receiptMonthBudget,
    Iterable<SettlementRecord> settlements = const <SettlementRecord>[],
  }) {
    RangeError.checkValueInInterval(receiptMonth, 1, 12, 'receiptMonth');
    final currency = CurrencyRegistry.of(displayCurrency).code;
    final today = toUtcCalendarDate(todayUtc);
    final monthStart = DateTime.utc(receiptYear, receiptMonth, 1);
    final nextMonthStart = DateTime.utc(receiptYear, receiptMonth + 1, 1);

    final effectiveAnalytics = analytics ?? LedgerAnalyticsService(scheduler: _scheduler);
    final effectiveCalendarService =
        calendarService ?? RadarCalendarService(scheduler: _scheduler);

    final txList = allTransactions.toList(growable: false);
    final subList = subscriptions.toList(growable: false);
    final detailList = projectDetails.toList(growable: false);
    final batchList = importBatches.toList(growable: false);

    // 1. Reimbursed claims recovered (all-time & receipt month).
    final allRecovered = <Money>[];
    final monthRecovered = <Money>[];
    var reimbursedProjectCount = 0;
    var monthReimbursedCount = 0;

    final projects = <ReimbursementProject>[];
    final knownProjectIds = <String>{};
    final projectTotalsById = <String, Money>{};

    for (final detail in detailList) {
      final project = detail.project;
      final totalConverted = detail.totalConverted;
      projects.add(project);
      knownProjectIds.add(project.id);
      projectTotalsById[project.id] = totalConverted;

      if (project.status != ProjectStatus.reimbursed) {
        continue;
      }

      reimbursedProjectCount++;
      final converted = _convertMoneyToDisplayCurrency(
        totalConverted,
        displayCurrency: currency,
        rateLookup: rateLookup,
      );
      allRecovered.add(converted);

      final reimbursedDate = toUtcCalendarDate(
        project.reimbursedAtUtc ?? project.updatedAtUtc,
      );
      if (!reimbursedDate.isBefore(monthStart) && reimbursedDate.isBefore(nextMonthStart)) {
        monthRecovered.add(converted);
        monthReimbursedCount++;
      }
    }

    // 1b. Include settled/partially-settled lightweight reimbursement records
    // not already linked to any known claim project to avoid double-counting.
    for (final record in settlements) {
      if (record.kind != SettlementKind.reimburse ||
          !record.settledAmount.isPositive) {
        continue;
      }
      if (record.linkedProjectId != null &&
          knownProjectIds.contains(record.linkedProjectId)) {
        continue;
      }
      reimbursedProjectCount++;
      final converted = _convertMoneyToDisplayCurrency(
        record.settledAmount,
        displayCurrency: currency,
        rateLookup: rateLookup,
      );
      allRecovered.add(converted);

      final settledDate = toUtcCalendarDate(
        record.settledAtUtc ?? record.updatedAtUtc,
      );
      if (!settledDate.isBefore(monthStart) && settledDate.isBefore(nextMonthStart)) {
        monthRecovered.add(converted);
        monthReimbursedCount++;
      }
    }

    final claimsRecoveredTotal = Money.sum(allRecovered, currencyCode: currency);
    final monthClaimsRecovered = Money.sum(monthRecovered, currencyCode: currency);

    // 2. Cancelled subscriptions annualized integer savings.
    final cancelledYearlySavings = <Money>[];
    var cancelledSubCount = 0;
    var cancelledTrialCount = 0;

    for (final sub in subList) {
      if (sub.status != SubscriptionStatus.cancelled) {
        continue;
      }
      cancelledSubCount++;
      if (sub.isTrial) {
        cancelledTrialCount++;
      }
      final annualized = _scheduler.normalizedYearlyCost(sub);
      final converted = _convertMoneyToDisplayCurrency(
        annualized,
        displayCurrency: currency,
        rateLookup: rateLookup,
      );
      cancelledYearlySavings.add(converted);
    }

    final cancelledSubsAnnualSaved = Money.sum(
      cancelledYearlySavings,
      currencyCode: currency,
    );

    // 3. Receipt month ledger analytics & clamped positive budget remaining.
    final monthlySummary = effectiveAnalytics.summarizeMonth(
      year: receiptYear,
      month: receiptMonth,
      transactions: txList,
      displayCurrency: currency,
      rateLookup: rateLookup,
      todayUtc: today,
      totalMonthlyBudget: receiptMonthBudget,
    );

    final budgetHealth = monthlySummary.budgetHealth;
    final currentMonthBudgetRemaining =
        (budgetHealth != null && budgetHealth.remaining.isPositive)
            ? budgetHealth.remaining
            : Money.zero(currency);

    // 4. Total Value Rescued = claimsRecoveredTotal + cancelledSubsAnnualSaved + budgetRemaining.
    final totalValueRescued =
        claimsRecoveredTotal + cancelledSubsAnnualSaved + currentMonthBudgetRemaining;

    // 5. Safe-day stats & streaks via RadarCalendarService.
    final calendarMonth = effectiveCalendarService.buildMonth(
      year: receiptYear,
      month: receiptMonth,
      transactions: txList,
      subscriptions: subList,
      projects: projects,
      displayCurrency: currency,
      rateLookup: rateLookup,
      todayUtc: today,
      totalMonthlyBudget: receiptMonthBudget,
      projectTotalsById: projectTotalsById,
    );

    // 6. Canonical 6-badge collection in GuardBadgeId.values order.
    final badges = List<GuardBadgeStatus>.unmodifiable([
      _badge(
        id: GuardBadgeId.trialSlayer,
        rawCount: cancelledTrialCount,
        target: 1,
      ),
      _badge(
        id: GuardBadgeId.ghostHunter,
        rawCount: cancelledSubCount,
        target: 1,
      ),
      _badge(
        id: GuardBadgeId.onTimeClaimer,
        rawCount: reimbursedProjectCount,
        target: 1,
      ),
      _badge(
        id: GuardBadgeId.sevenDayGuardian,
        rawCount: calendarMonth.longestSafeStreakDays,
        target: _sevenDayTarget,
      ),
      _badge(
        id: GuardBadgeId.billDetective,
        rawCount: batchList.length,
        target: 1,
      ),
      _badge(
        id: GuardBadgeId.ledgerStarter,
        rawCount: txList.length,
        target: _ledgerStarterTarget,
      ),
    ]);

    final unlockedBadgeCount = badges.where((b) => b.unlocked).length;

    // 7. Guard Rating Grade (pure integer/boolean criteria).
    final GuardRatingGrade grade;
    if (unlockedBadgeCount >= 4 ||
        (totalValueRescued.isPositive &&
            calendarMonth.longestSafeStreakDays >= _sevenDayTarget)) {
      grade = GuardRatingGrade.master;
    } else if (unlockedBadgeCount >= 2 || totalValueRescued.isPositive) {
      grade = GuardRatingGrade.steady;
    } else if (txList.isNotEmpty || subList.isNotEmpty || detailList.isNotEmpty) {
      grade = GuardRatingGrade.alert;
    } else {
      grade = GuardRatingGrade.starter;
    }

    // 8. Monthly Thermal Receipt snapshot.
    final topCategories = List<CategorySpendSlice>.unmodifiable(
      monthlySummary.categoryBreakdown.take(3),
    );
    final topSlice = topCategories.isEmpty ? null : topCategories.first;

    final receiptSerial = _computeDeterministicSerial(
      year: receiptYear,
      month: receiptMonth,
      currency: currency,
      personalNetMinor: monthlySummary.personalNetExpense.amountMinor,
      totalIncomeMinor: monthlySummary.totalIncome.amountMinor,
      monthClaimsMinor: monthClaimsRecovered.amountMinor,
      cancelledSubsMinor: cancelledSubsAnnualSaved.amountMinor,
      totalRescuedMinor: totalValueRescued.amountMinor,
      safeDaysCount: calendarMonth.safeDaysCount,
      transactionCount: monthlySummary.transactionCount,
    );

    final monthlyReceipt = ThermalReceiptSnapshot(
      year: receiptYear,
      month: receiptMonth,
      displayCurrency: currency,
      personalNetExpense: monthlySummary.personalNetExpense,
      totalIncome: monthlySummary.totalIncome,
      monthClaimsRecovered: monthClaimsRecovered,
      annualizedSubsSaved: cancelledSubsAnnualSaved,
      safeDaysCount: calendarMonth.safeDaysCount,
      elapsedDaysCount: calendarMonth.elapsedDaysCount,
      topCategory: topSlice?.category,
      topCategoryAmount: topSlice?.total,
      totalValueRescued: totalValueRescued,
      grade: grade,
      transactionCount: monthlySummary.transactionCount,
      receiptSerial: receiptSerial,
      monthReimbursedCount: monthReimbursedCount,
      topCategories: topCategories,
    );

    return LeakGuardShieldSummary(
      displayCurrency: currency,
      claimsRecoveredTotal: claimsRecoveredTotal,
      reimbursedProjectCount: reimbursedProjectCount,
      cancelledSubsAnnualSaved: cancelledSubsAnnualSaved,
      cancelledSubCount: cancelledSubCount,
      cancelledTrialCount: cancelledTrialCount,
      currentMonthBudgetRemaining: currentMonthBudgetRemaining,
      totalValueRescued: totalValueRescued,
      currentSafeStreakDays: calendarMonth.currentSafeStreakDays,
      longestSafeStreakDays: calendarMonth.longestSafeStreakDays,
      badges: badges,
      unlockedBadgeCount: unlockedBadgeCount,
      grade: grade,
      monthlyReceipt: monthlyReceipt,
    );
  }

  GuardBadgeStatus _badge({
    required GuardBadgeId id,
    required int rawCount,
    required int target,
  }) {
    final safeRaw = rawCount < 0 ? 0 : rawCount;
    final capped = safeRaw > target ? target : safeRaw;
    return GuardBadgeStatus(
      id: id,
      unlocked: safeRaw >= target,
      currentProgress: capped,
      targetProgress: target,
    );
  }

  String _computeDeterministicSerial({
    required int year,
    required int month,
    required String currency,
    required int personalNetMinor,
    required int totalIncomeMinor,
    required int monthClaimsMinor,
    required int cancelledSubsMinor,
    required int totalRescuedMinor,
    required int safeDaysCount,
    required int transactionCount,
  }) {
    final period =
        '${year.toString().padLeft(4, '0')}${month.toString().padLeft(2, '0')}';
    final payload =
        'LG|$period|$currency|$personalNetMinor|$totalIncomeMinor|$monthClaimsMinor|$cancelledSubsMinor|$totalRescuedMinor|$safeDaysCount|$transactionCount';
    final bytes = utf8.encode(payload);

    var hash = _fnv1a32OffsetBasis;
    for (final byte in bytes) {
      hash ^= byte;
      hash =
          (hash + ((hash << 1) + (hash << 4) + (hash << 7) + (hash << 8) + (hash << 24))) &
          0xFFFFFFFF;
    }

    final suffix = (hash % 10000).toString().padLeft(4, '0');
    return 'LG-$period-$suffix';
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
