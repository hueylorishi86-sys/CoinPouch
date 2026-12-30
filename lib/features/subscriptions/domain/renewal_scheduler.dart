import 'package:flutter/foundation.dart' show immutable, listEquals;

import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';

export 'default_renewal_scheduler.dart';

/// Looks up a fixed-point [ExchangeRate] converting [fromCurrency] into
/// [toCurrency], or returns `null` if unavailable.
typedef ExchangeRateLookup = ExchangeRate? Function(
  String fromCurrency,
  String toCurrency,
);

/// Single forecasted subscription billing occurrence inside a forecast window.
@immutable
final class UpcomingBillingEvent {
  const UpcomingBillingEvent({
    required this.subscriptionId,
    required this.subscriptionName,
    required this.billingDateUtc,
    required this.originalAmount,
    required this.convertedAmount,
    required this.isTrialConversion,
    required this.daysUntil,
  });

  final String subscriptionId;
  final String subscriptionName;
  final DateTime billingDateUtc;
  final Money originalAmount;
  final Money convertedAmount;
  final bool isTrialConversion;
  final int daysUntil;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UpcomingBillingEvent &&
          other.subscriptionId == subscriptionId &&
          other.subscriptionName == subscriptionName &&
          other.billingDateUtc == billingDateUtc &&
          other.originalAmount == originalAmount &&
          other.convertedAmount == convertedAmount &&
          other.isTrialConversion == isTrialConversion &&
          other.daysUntil == daysUntil;

  @override
  int get hashCode => Object.hash(
    subscriptionId,
    subscriptionName,
    billingDateUtc,
    originalAmount,
    convertedAmount,
    isTrialConversion,
    daysUntil,
  );

  @override
  String toString() =>
      'UpcomingBillingEvent(sub: $subscriptionId, date: $billingDateUtc, amount: $convertedAmount, trial: $isTrialConversion, daysUntil: $daysUntil)';
}

/// Aggregated cash-outflow forecast over a time window in [targetCurrency].
@immutable
final class SubscriptionForecast {
  const SubscriptionForecast({
    required this.targetCurrency,
    required this.windowTotal,
    required this.occurrenceCount,
    required this.upcomingEvents,
  });

  final String targetCurrency;
  final Money windowTotal;
  final int occurrenceCount;
  final List<UpcomingBillingEvent> upcomingEvents;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SubscriptionForecast &&
          other.targetCurrency == targetCurrency &&
          other.windowTotal == windowTotal &&
          other.occurrenceCount == occurrenceCount &&
          listEquals(other.upcomingEvents, upcomingEvents);

  @override
  int get hashCode => Object.hash(
    targetCurrency,
    windowTotal,
    occurrenceCount,
    Object.hashAll(upcomingEvents),
  );

  @override
  String toString() =>
      'SubscriptionForecast($targetCurrency: $windowTotal, count: $occurrenceCount)';
}

/// Pure Dart subscription billing cycle scheduler, reminder planner,
/// cost normalizer, and cash-outflow forecaster.
///
/// Matches `docs/DOMAIN_CONTRACTS.md` §3.4 strictly:
/// - Zero floating-point monetary arithmetic.
/// - No implicit `DateTime.now()` calls (all time inputs injected explicitly).
abstract interface class RenewalScheduler {
  /// Default reminder offsets: `[3, 1, 0]` for free trials, `[3, 1]` for
  /// standard renewals.
  List<int> defaultRemindDays({required bool isTrial});

  /// Leap year rule: `(y % 4 == 0 && y % 100 != 0) || (y % 400 == 0)`.
  bool isLeapYear(int year);

  /// Exact calendar days in given `(year, month)` where `month` is in `1..12`.
  int daysInMonth(int year, int month);

  /// Advances one billing cycle from [currentBillingDateUtc] (normalized to
  /// UTC midnight), preserving [anchorDayOfMonth] (`1..31`) without drift.
  DateTime calculateNextBillingDate({
    required DateTime currentBillingDateUtc,
    required BillingCycle cycle,
    required int anchorDayOfMonth,
    int? customCycleDays,
  });

  /// Advances cycle-by-cycle until returned UTC midnight date `>= todayUtc`,
  /// guaranteeing [anchorDayOfMonth] never drifts across missed cycles.
  DateTime rollForwardToOnOrAfter({
    required DateTime nextBillingDateUtc,
    required DateTime todayUtc,
    required BillingCycle cycle,
    required int anchorDayOfMonth,
    int? customCycleDays,
  });

  /// Generates all future OS reminder plans for [subscription] relative to
  /// [nowLocal].
  ///
  /// - `cancelled` -> returns `[]`.
  /// - `pendingCancel` -> still generates reminders (anti-leak safeguard).
  /// - `isTrial == true` -> anchors on `trialEndsAtUtc` with
  ///   [ReminderKind.subscriptionTrialEnd].
  /// - Deduplicates & sorts `remindDays` descending; skips `fireAtLocal <= nowLocal`.
  List<ScheduledReminderPlan> buildSubscriptionReminders(
    Subscription subscription, {
    required LocalWallTime nowLocal,
  });

  /// Generates deadline (`draft`/`pending`) or unpaid follow-up (`submitted`)
  /// reminders for a reimbursement project; returns `[]` for `reimbursed`.
  List<ScheduledReminderPlan> buildProjectReminders(
    ReimbursementProject project, {
    required LocalWallTime nowLocal,
    int reminderHour = 9,
    int reminderMinute = 0,
  });

  /// Exact integer rational monthly cost normalization (ZERO floats).
  Money normalizedMonthlyCost(Subscription subscription);

  /// Exact integer rational yearly cost normalization (ZERO floats).
  Money normalizedYearlyCost(Subscription subscription);

  /// Forecasts exact integer cash outflow in `[windowStartUtc, windowStartUtc + days)`
  /// (left-closed, right-open).
  ///
  /// Counts all recurring occurrences within the window, includes trial
  /// conversion charges and `pendingCancel` subscriptions, and excludes
  /// `cancelled` subscriptions. Throws [MissingExchangeRateException] when a
  /// needed conversion rate is unavailable.
  SubscriptionForecast forecastWindow({
    required Iterable<Subscription> subscriptions,
    required DateTime windowStartUtc,
    int days = 30,
    required String targetCurrency,
    required ExchangeRateLookup rateLookup,
  });

  /// Deterministic positive 31-bit notification ID (`1..0x7FFFFFFF`).
  int computeNotificationId({
    required ReminderTargetType targetType,
    required String targetId,
    required ReminderKind kind,
    required DateTime cycleAnchorDateUtc,
    required int offsetDays,
  });
}
