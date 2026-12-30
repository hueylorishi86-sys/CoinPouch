import 'dart:convert';

import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';
import 'renewal_scheduler.dart';

/// Default pure-Dart implementation of [RenewalScheduler] adhering strictly to
/// `docs/DOMAIN_CONTRACTS.md` §3.4.
final class DefaultRenewalScheduler implements RenewalScheduler {
  const DefaultRenewalScheduler();

  static const int _fnv1a32OffsetBasis = 0x811c9dc5;
  static const int _maxNotificationId = 0x7FFFFFFF;

  @override
  List<int> defaultRemindDays({required bool isTrial}) => isTrial ? const [3, 1, 0] : const [3, 1];

  @override
  bool isLeapYear(int year) => (year % 4 == 0 && year % 100 != 0) || (year % 400 == 0);

  @override
  int daysInMonth(int year, int month) {
    RangeError.checkValueInInterval(month, 1, 12, 'month');
    return switch (month) {
      1 || 3 || 5 || 7 || 8 || 10 || 12 => 31,
      4 || 6 || 9 || 11 => 30,
      2 => isLeapYear(year) ? 29 : 28,
      _ => throw RangeError.range(month, 1, 12, 'month'),
    };
  }

  @override
  DateTime calculateNextBillingDate({
    required DateTime currentBillingDateUtc,
    required BillingCycle cycle,
    required int anchorDayOfMonth,
    int? customCycleDays,
  }) {
    _validateAnchorDay(anchorDayOfMonth);
    final current = toUtcCalendarDate(currentBillingDateUtc);

    return switch (cycle) {
      BillingCycle.weekly => DateTime.utc(
        current.year,
        current.month,
        current.day + 7,
      ),
      BillingCycle.monthly => _addMonthsClamped(
        current.year,
        current.month,
        1,
        anchorDayOfMonth,
      ),
      BillingCycle.quarterly => _addMonthsClamped(
        current.year,
        current.month,
        3,
        anchorDayOfMonth,
      ),
      BillingCycle.yearly => _addMonthsClamped(
        current.year,
        current.month,
        12,
        anchorDayOfMonth,
      ),
      BillingCycle.customDays => _addCustomDays(current, customCycleDays),
    };
  }

  @override
  DateTime rollForwardToOnOrAfter({
    required DateTime nextBillingDateUtc,
    required DateTime todayUtc,
    required BillingCycle cycle,
    required int anchorDayOfMonth,
    int? customCycleDays,
  }) {
    _validateAnchorDay(anchorDayOfMonth);
    if (cycle == BillingCycle.customDays) {
      _validateCustomCycleDays(customCycleDays);
    }

    var candidate = toUtcCalendarDate(nextBillingDateUtc);
    final target = toUtcCalendarDate(todayUtc);

    while (candidate.isBefore(target)) {
      candidate = calculateNextBillingDate(
        currentBillingDateUtc: candidate,
        cycle: cycle,
        anchorDayOfMonth: anchorDayOfMonth,
        customCycleDays: customCycleDays,
      );
    }
    return candidate;
  }

  @override
  List<ScheduledReminderPlan> buildSubscriptionReminders(
    Subscription subscription, {
    required LocalWallTime nowLocal,
  }) {
    if (subscription.status == SubscriptionStatus.cancelled) {
      return const [];
    }

    final ReminderKind kind;
    final DateTime anchorDateUtc;
    if (subscription.isTrial) {
      kind = ReminderKind.subscriptionTrialEnd;
      anchorDateUtc = toUtcCalendarDate(
        subscription.trialEndsAtUtc ?? subscription.nextBillingAtUtc,
      );
    } else {
      kind = ReminderKind.subscriptionRenewal;
      anchorDateUtc = toUtcCalendarDate(subscription.nextBillingAtUtc);
    }

    final offsets = subscription.remindDays.where((d) => d >= 0).toSet().toList()
      ..sort((a, b) => b.compareTo(a));

    final plans = <ScheduledReminderPlan>[];
    for (final offsetDays in offsets) {
      final fireDate = DateTime.utc(
        anchorDateUtc.year,
        anchorDateUtc.month,
        anchorDateUtc.day - offsetDays,
      );
      final fireAtLocal = LocalWallTime(
        year: fireDate.year,
        month: fireDate.month,
        day: fireDate.day,
        hour: subscription.reminderHour,
        minute: subscription.reminderMinute,
      );
      if (fireAtLocal.isAtOrBefore(nowLocal)) {
        continue;
      }

      plans.add(
        ScheduledReminderPlan(
          notificationId: computeNotificationId(
            targetType: ReminderTargetType.subscription,
            targetId: subscription.id,
            kind: kind,
            cycleAnchorDateUtc: anchorDateUtc,
            offsetDays: offsetDays,
          ),
          targetType: ReminderTargetType.subscription,
          targetId: subscription.id,
          kind: kind,
          offsetDays: offsetDays,
          cycleAnchorDateUtc: anchorDateUtc,
          fireAtLocal: fireAtLocal,
        ),
      );
    }

    return List<ScheduledReminderPlan>.unmodifiable(plans);
  }

  @override
  List<ScheduledReminderPlan> buildProjectReminders(
    ReimbursementProject project, {
    required LocalWallTime nowLocal,
    int reminderHour = 9,
    int reminderMinute = 0,
  }) {
    switch (project.status) {
      case ProjectStatus.reimbursed:
        return const [];

      case ProjectStatus.draft:
      case ProjectStatus.pending:
        final deadline = project.deadlineAtUtc;
        if (deadline == null || project.deadlineRemindDays < 0) {
          return const [];
        }
        final anchorDateUtc = toUtcCalendarDate(deadline);
        final fireDate = DateTime.utc(
          anchorDateUtc.year,
          anchorDateUtc.month,
          anchorDateUtc.day - project.deadlineRemindDays,
        );
        final fireAtLocal = LocalWallTime(
          year: fireDate.year,
          month: fireDate.month,
          day: fireDate.day,
          hour: reminderHour,
          minute: reminderMinute,
        );
        if (fireAtLocal.isAtOrBefore(nowLocal)) {
          return const [];
        }
        return List<ScheduledReminderPlan>.unmodifiable([
          ScheduledReminderPlan(
            notificationId: computeNotificationId(
              targetType: ReminderTargetType.project,
              targetId: project.id,
              kind: ReminderKind.projectDeadline,
              cycleAnchorDateUtc: anchorDateUtc,
              offsetDays: project.deadlineRemindDays,
            ),
            targetType: ReminderTargetType.project,
            targetId: project.id,
            kind: ReminderKind.projectDeadline,
            offsetDays: project.deadlineRemindDays,
            cycleAnchorDateUtc: anchorDateUtc,
            fireAtLocal: fireAtLocal,
          ),
        ]);

      case ProjectStatus.submitted:
        final submitted = project.submittedAtUtc;
        if (submitted == null || project.unpaidFollowUpDays < 1) {
          return const [];
        }
        final anchorDateUtc = toUtcCalendarDate(submitted);
        final fireDate = DateTime.utc(
          anchorDateUtc.year,
          anchorDateUtc.month,
          anchorDateUtc.day + project.unpaidFollowUpDays,
        );
        final fireAtLocal = LocalWallTime(
          year: fireDate.year,
          month: fireDate.month,
          day: fireDate.day,
          hour: reminderHour,
          minute: reminderMinute,
        );
        if (fireAtLocal.isAtOrBefore(nowLocal)) {
          return const [];
        }
        return List<ScheduledReminderPlan>.unmodifiable([
          ScheduledReminderPlan(
            notificationId: computeNotificationId(
              targetType: ReminderTargetType.project,
              targetId: project.id,
              kind: ReminderKind.projectUnpaidFollowup,
              cycleAnchorDateUtc: anchorDateUtc,
              offsetDays: project.unpaidFollowUpDays,
            ),
            targetType: ReminderTargetType.project,
            targetId: project.id,
            kind: ReminderKind.projectUnpaidFollowup,
            offsetDays: project.unpaidFollowUpDays,
            cycleAnchorDateUtc: anchorDateUtc,
            fireAtLocal: fireAtLocal,
          ),
        ]);
    }
  }

  @override
  Money normalizedMonthlyCost(Subscription subscription) {
    final amount = subscription.amount;
    return switch (subscription.billingCycle) {
      BillingCycle.weekly => amount.multiplyRational(52, 12),
      BillingCycle.monthly => amount,
      BillingCycle.quarterly => amount.multiplyRational(1, 3),
      BillingCycle.yearly => amount.multiplyRational(1, 12),
      BillingCycle.customDays => amount.multiplyRational(
        365,
        _validateCustomCycleDays(subscription.customCycleDays) * 12,
      ),
    };
  }

  @override
  Money normalizedYearlyCost(Subscription subscription) {
    final amount = subscription.amount;
    return switch (subscription.billingCycle) {
      BillingCycle.weekly => amount.multiplyInt(52),
      BillingCycle.monthly => amount.multiplyInt(12),
      BillingCycle.quarterly => amount.multiplyInt(4),
      BillingCycle.yearly => amount,
      BillingCycle.customDays => amount.multiplyRational(
        365,
        _validateCustomCycleDays(subscription.customCycleDays),
      ),
    };
  }

  @override
  SubscriptionForecast forecastWindow({
    required Iterable<Subscription> subscriptions,
    required DateTime windowStartUtc,
    int days = 30,
    required String targetCurrency,
    required ExchangeRateLookup rateLookup,
  }) {
    final targetCode = CurrencyRegistry.of(targetCurrency).code;
    if (days < 0) {
      throw ArgumentError.value(days, 'days', 'Window days must be >= 0.');
    }

    final start = toUtcCalendarDate(windowStartUtc);
    if (days == 0) {
      return SubscriptionForecast(
        targetCurrency: targetCode,
        windowTotal: Money.zero(targetCode),
        occurrenceCount: 0,
        upcomingEvents: const [],
      );
    }

    final end = DateTime.utc(start.year, start.month, start.day + days);
    final events = <UpcomingBillingEvent>[];

    for (final sub in subscriptions) {
      if (sub.status == SubscriptionStatus.cancelled) {
        continue;
      }

      DateTime occurrence;
      var nextIsTrialConversion = false;

      if (sub.isTrial) {
        final trialDate = toUtcCalendarDate(
          sub.trialEndsAtUtc ?? sub.nextBillingAtUtc,
        );
        if (!trialDate.isBefore(start)) {
          occurrence = trialDate;
          nextIsTrialConversion = true;
        } else {
          occurrence = rollForwardToOnOrAfter(
            nextBillingDateUtc: trialDate,
            todayUtc: start,
            cycle: sub.billingCycle,
            anchorDayOfMonth: sub.anchorDayOfMonth,
            customCycleDays: sub.customCycleDays,
          );
        }
      } else {
        occurrence = rollForwardToOnOrAfter(
          nextBillingDateUtc: sub.nextBillingAtUtc,
          todayUtc: start,
          cycle: sub.billingCycle,
          anchorDayOfMonth: sub.anchorDayOfMonth,
          customCycleDays: sub.customCycleDays,
        );
      }

      if (!occurrence.isBefore(end)) {
        continue;
      }

      final Money convertedAmount;
      if (sub.amount.currencyCode == targetCode) {
        convertedAmount = sub.amount;
      } else {
        final rate = rateLookup(sub.amount.currencyCode, targetCode);
        if (rate == null) {
          throw MissingExchangeRateException(
            fromCurrency: sub.amount.currencyCode,
            toCurrency: targetCode,
          );
        }
        convertedAmount = sub.amount.convertTo(targetCode, rate);
      }

      while (occurrence.isBefore(end)) {
        events.add(
          UpcomingBillingEvent(
            subscriptionId: sub.id,
            subscriptionName: sub.name,
            billingDateUtc: occurrence,
            originalAmount: sub.amount,
            convertedAmount: convertedAmount,
            isTrialConversion: nextIsTrialConversion,
            daysUntil: occurrence.difference(start).inDays,
          ),
        );
        nextIsTrialConversion = false;
        occurrence = calculateNextBillingDate(
          currentBillingDateUtc: occurrence,
          cycle: sub.billingCycle,
          anchorDayOfMonth: sub.anchorDayOfMonth,
          customCycleDays: sub.customCycleDays,
        );
      }
    }

    events.sort((a, b) {
      final byDate = a.billingDateUtc.compareTo(b.billingDateUtc);
      if (byDate != 0) return byDate;
      final byName = a.subscriptionName.compareTo(b.subscriptionName);
      if (byName != 0) return byName;
      return a.subscriptionId.compareTo(b.subscriptionId);
    });

    final windowTotal = Money.sum(
      events.map((e) => e.convertedAmount),
      currencyCode: targetCode,
    );

    return SubscriptionForecast(
      targetCurrency: targetCode,
      windowTotal: windowTotal,
      occurrenceCount: events.length,
      upcomingEvents: List<UpcomingBillingEvent>.unmodifiable(events),
    );
  }

  @override
  int computeNotificationId({
    required ReminderTargetType targetType,
    required String targetId,
    required ReminderKind kind,
    required DateTime cycleAnchorDateUtc,
    required int offsetDays,
  }) {
    final anchorUtc = toUtcCalendarDate(cycleAnchorDateUtc);
    final canonicalKey =
        '${targetType.dbValue}|$targetId|${kind.dbValue}|${anchorUtc.millisecondsSinceEpoch}|$offsetDays';
    final bytes = utf8.encode(canonicalKey);

    var hash = _fnv1a32OffsetBasis;
    for (final byte in bytes) {
      hash ^= byte;
      // Exact 32-bit FNV-1a prime multiplication (0x01000193 = 2^24 + 2^8 + 2^7 + 2^4 + 2^1 + 1)
      // using only 32-bit masked additions so it stays exact on every platform.
      hash =
          (hash + ((hash << 1) + (hash << 4) + (hash << 7) + (hash << 8) + (hash << 24))) &
          0xFFFFFFFF;
    }

    final positive31Bit = hash & _maxNotificationId;
    return positive31Bit == 0 ? 1 : positive31Bit;
  }

  DateTime _addMonthsClamped(
    int year,
    int month,
    int monthsToAdd,
    int anchorDayOfMonth,
  ) {
    final zeroBasedMonth = (month - 1) + monthsToAdd;
    final targetYear = year + (zeroBasedMonth ~/ 12);
    final targetMonth = (zeroBasedMonth % 12) + 1;
    final maxDay = daysInMonth(targetYear, targetMonth);
    final clampedDay = anchorDayOfMonth <= maxDay ? anchorDayOfMonth : maxDay;
    return DateTime.utc(targetYear, targetMonth, clampedDay);
  }

  DateTime _addCustomDays(DateTime current, int? customCycleDays) {
    final days = _validateCustomCycleDays(customCycleDays);
    return DateTime.utc(current.year, current.month, current.day + days);
  }

  void _validateAnchorDay(int anchorDayOfMonth) {
    if (anchorDayOfMonth < 1 || anchorDayOfMonth > 31) {
      throw ArgumentError.value(
        anchorDayOfMonth,
        'anchorDayOfMonth',
        'anchorDayOfMonth must be between 1 and 31.',
      );
    }
  }

  int _validateCustomCycleDays(int? customCycleDays) {
    if (customCycleDays == null || customCycleDays < 1) {
      throw ArgumentError.value(
        customCycleDays,
        'customCycleDays',
        'customCycleDays must be >= 1 when billingCycle is customDays.',
      );
    }
    return customCycleDays;
  }
}
