import 'package:flutter_test/flutter_test.dart';
import 'package:leakguard/core/domain/domain.dart';
import 'package:leakguard/core/money/money.dart';
import 'package:leakguard/features/subscriptions/domain/renewal_scheduler.dart';

Subscription _makeSubscription({
  String id = '11111111-1111-4111-8111-111111111111',
  String name = 'Test Sub',
  BillingChannel providerChannel = BillingChannel.webStripe,
  SubscriptionCategory category = SubscriptionCategory.ai,
  required Money amount,
  BillingCycle billingCycle = BillingCycle.monthly,
  int? customCycleDays,
  int? anchorDayOfMonth,
  required DateTime nextBillingAtUtc,
  bool isTrial = false,
  DateTime? trialEndsAtUtc,
  SubscriptionStatus status = SubscriptionStatus.active,
  List<int> remindDays = const [3, 1, 0],
  int reminderHour = 9,
  int reminderMinute = 0,
}) {
  final normalizedNext = toUtcCalendarDate(nextBillingAtUtc);
  return Subscription(
    id: id,
    name: name,
    providerChannel: providerChannel,
    category: category,
    amount: amount,
    billingCycle: billingCycle,
    customCycleDays: customCycleDays,
    anchorDayOfMonth: anchorDayOfMonth ?? normalizedNext.day,
    nextBillingAtUtc: normalizedNext,
    isTrial: isTrial,
    trialEndsAtUtc: trialEndsAtUtc != null ? toUtcCalendarDate(trialEndsAtUtc) : null,
    status: status,
    remindDays: remindDays,
    reminderHour: reminderHour,
    reminderMinute: reminderMinute,
    createdAtUtc: DateTime.utc(2026, 1, 1),
    updatedAtUtc: DateTime.utc(2026, 1, 1),
  );
}

ReimbursementProject _makeProject({
  String id = '22222222-2222-4222-8222-222222222222',
  String title = 'Shanghai Client Trip',
  required ProjectStatus status,
  String baseCurrency = 'CNY',
  DateTime? deadlineAtUtc,
  DateTime? submittedAtUtc,
  DateTime? reimbursedAtUtc,
  int deadlineRemindDays = 3,
  int unpaidFollowUpDays = 15,
}) {
  return ReimbursementProject(
    id: id,
    title: title,
    status: status,
    baseCurrency: baseCurrency,
    deadlineAtUtc: deadlineAtUtc,
    submittedAtUtc: submittedAtUtc,
    reimbursedAtUtc: reimbursedAtUtc,
    deadlineRemindDays: deadlineRemindDays,
    unpaidFollowUpDays: unpaidFollowUpDays,
    createdAtUtc: DateTime.utc(2026, 12, 1),
    updatedAtUtc: DateTime.utc(2026, 12, 1),
  );
}

void main() {
  late RenewalScheduler scheduler;

  setUp(() {
    scheduler = const DefaultRenewalScheduler();
  });

  group('RenewalScheduler calendar helpers', () {
    test('defaultRemindDays returns [3, 1, 0] for trials and [3, 1] for standard', () {
      expect(scheduler.defaultRemindDays(isTrial: true), equals([3, 1, 0]));
      expect(scheduler.defaultRemindDays(isTrial: false), equals([3, 1]));
    });

    test('isLeapYear handles 4, 100, and 400 year Gregorian rules', () {
      expect(scheduler.isLeapYear(2024), isTrue);
      expect(scheduler.isLeapYear(2028), isTrue);
      expect(scheduler.isLeapYear(2000), isTrue);
      expect(scheduler.isLeapYear(2026), isFalse);
      expect(scheduler.isLeapYear(1900), isFalse);
      expect(scheduler.isLeapYear(2100), isFalse);
    });

    test('daysInMonth returns exact calendar days and rejects invalid month', () {
      expect(scheduler.daysInMonth(2026, 1), equals(31));
      expect(scheduler.daysInMonth(2026, 2), equals(28));
      expect(scheduler.daysInMonth(2028, 2), equals(29));
      expect(scheduler.daysInMonth(2026, 4), equals(30));
      expect(scheduler.daysInMonth(2026, 12), equals(31));
      expect(() => scheduler.daysInMonth(2026, 0), throwsRangeError);
      expect(() => scheduler.daysInMonth(2026, 13), throwsRangeError);
    });
  });

  group('RenewalScheduler TDD Matrix (REN-01..REN-15)', () {
    test('REN-01: monthly month-end clamping in common year preserves anchor=31', () {
      var date = DateTime.utc(2026, 1, 31);
      final sequence = <DateTime>[];
      for (var i = 0; i < 4; i++) {
        date = scheduler.calculateNextBillingDate(
          currentBillingDateUtc: date,
          cycle: BillingCycle.monthly,
          anchorDayOfMonth: 31,
        );
        sequence.add(date);
      }

      expect(
        sequence,
        equals([
          DateTime.utc(2026, 2, 28),
          DateTime.utc(2026, 3, 31),
          DateTime.utc(2026, 4, 30),
          DateTime.utc(2026, 5, 31),
        ]),
      );
    });

    test('REN-02: monthly month-end clamping in leap year preserves anchor=31', () {
      final feb = scheduler.calculateNextBillingDate(
        currentBillingDateUtc: DateTime.utc(2028, 1, 31),
        cycle: BillingCycle.monthly,
        anchorDayOfMonth: 31,
      );
      final mar = scheduler.calculateNextBillingDate(
        currentBillingDateUtc: feb,
        cycle: BillingCycle.monthly,
        anchorDayOfMonth: 31,
      );

      expect(feb, equals(DateTime.utc(2028, 2, 29)));
      expect(mar, equals(DateTime.utc(2028, 3, 31)));
    });

    test('REN-03: yearly leap-day clamping returns to Feb 29 on next leap year', () {
      var date = DateTime.utc(2024, 2, 29);
      final sequence = <DateTime>[];
      for (var i = 0; i < 4; i++) {
        date = scheduler.calculateNextBillingDate(
          currentBillingDateUtc: date,
          cycle: BillingCycle.yearly,
          anchorDayOfMonth: 29,
        );
        sequence.add(date);
      }

      expect(
        sequence,
        equals([
          DateTime.utc(2025, 2, 28),
          DateTime.utc(2026, 2, 28),
          DateTime.utc(2027, 2, 28),
          DateTime.utc(2028, 2, 29),
        ]),
      );
    });

    test('REN-04: quarterly cross-year and month-end clamping preserves anchor=30', () {
      var date = DateTime.utc(2026, 11, 30);
      final sequence = <DateTime>[];
      for (var i = 0; i < 4; i++) {
        date = scheduler.calculateNextBillingDate(
          currentBillingDateUtc: date,
          cycle: BillingCycle.quarterly,
          anchorDayOfMonth: 30,
        );
        sequence.add(date);
      }

      expect(
        sequence,
        equals([
          DateTime.utc(2027, 2, 28),
          DateTime.utc(2027, 5, 30),
          DateTime.utc(2027, 8, 30),
          DateTime.utc(2027, 11, 30),
        ]),
      );
    });

    test('REN-05: weekly cycle crosses year boundary by exact +7 calendar days', () {
      final next = scheduler.calculateNextBillingDate(
        currentBillingDateUtc: DateTime.utc(2026, 12, 28),
        cycle: BillingCycle.weekly,
        anchorDayOfMonth: 28,
      );

      expect(next, equals(DateTime.utc(2027, 1, 4)));
    });

    test('REN-06: customDays adds exact days and rejects null or < 1', () {
      final next = scheduler.calculateNextBillingDate(
        currentBillingDateUtc: DateTime.utc(2026, 1, 1),
        cycle: BillingCycle.customDays,
        anchorDayOfMonth: 1,
        customCycleDays: 45,
      );
      expect(next, equals(DateTime.utc(2026, 2, 15)));

      expect(
        () => scheduler.calculateNextBillingDate(
          currentBillingDateUtc: DateTime.utc(2026, 1, 1),
          cycle: BillingCycle.customDays,
          anchorDayOfMonth: 1,
          customCycleDays: null,
        ),
        throwsArgumentError,
      );
      expect(
        () => scheduler.calculateNextBillingDate(
          currentBillingDateUtc: DateTime.utc(2026, 1, 1),
          cycle: BillingCycle.customDays,
          anchorDayOfMonth: 1,
          customCycleDays: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => scheduler.calculateNextBillingDate(
          currentBillingDateUtc: DateTime.utc(2026, 1, 1),
          cycle: BillingCycle.customDays,
          anchorDayOfMonth: 1,
          customCycleDays: -10,
        ),
        throwsArgumentError,
      );
      expect(
        () => scheduler.calculateNextBillingDate(
          currentBillingDateUtc: DateTime.utc(2026, 1, 1),
          cycle: BillingCycle.monthly,
          anchorDayOfMonth: 32,
        ),
        throwsArgumentError,
      );
    });

    test('REN-07: rollForwardToOnOrAfter rolls past missed months without anchor drift', () {
      final rolled = scheduler.rollForwardToOnOrAfter(
        nextBillingDateUtc: DateTime.utc(2025, 11, 30),
        todayUtc: DateTime.utc(2026, 3, 15),
        cycle: BillingCycle.monthly,
        anchorDayOfMonth: 30,
      );
      expect(rolled, equals(DateTime.utc(2026, 3, 30)));

      // Already on todayUtc -> stays on todayUtc
      final sameDay = scheduler.rollForwardToOnOrAfter(
        nextBillingDateUtc: DateTime.utc(2026, 3, 15, 18, 30),
        todayUtc: DateTime.utc(2026, 3, 15, 8, 0),
        cycle: BillingCycle.monthly,
        anchorDayOfMonth: 15,
      );
      expect(sameDay, equals(DateTime.utc(2026, 3, 15)));
    });

    test('REN-08: trial subscription schedules subscriptionTrialEnd reminders', () {
      final trialSub = _makeSubscription(
        name: 'Claude Pro Trial',
        amount: Money(amountMinor: 2000, currencyCode: 'USD'),
        nextBillingAtUtc: DateTime.utc(2027, 1, 2),
        isTrial: true,
        trialEndsAtUtc: DateTime.utc(2027, 1, 2),
        remindDays: const [3, 1, 0],
        reminderHour: 9,
        reminderMinute: 0,
      );

      final plans = scheduler.buildSubscriptionReminders(
        trialSub,
        nowLocal: const LocalWallTime(
          year: 2026,
          month: 12,
          day: 28,
          hour: 10,
          minute: 0,
        ),
      );

      expect(plans, hasLength(3));
      expect(
        plans.every((p) => p.kind == ReminderKind.subscriptionTrialEnd),
        isTrue,
      );
      expect(
        plans.every((p) => p.targetType == ReminderTargetType.subscription),
        isTrue,
      );
      expect(
        plans.every((p) => p.cycleAnchorDateUtc == DateTime.utc(2027, 1, 2)),
        isTrue,
      );
      expect(plans.map((p) => p.offsetDays).toList(), equals([3, 1, 0]));
      expect(
        plans.map((p) => p.fireAtLocal).toList(),
        equals([
          const LocalWallTime(year: 2026, month: 12, day: 30, hour: 9, minute: 0),
          const LocalWallTime(year: 2027, month: 1, day: 1, hour: 9, minute: 0),
          const LocalWallTime(year: 2027, month: 1, day: 2, hour: 9, minute: 0),
        ]),
      );
    });

    test('REN-09: skips past and equal fireAtLocal timestamps', () {
      final sub = _makeSubscription(
        amount: Money(amountMinor: 1900, currencyCode: 'CNY'),
        nextBillingAtUtc: DateTime.utc(2026, 12, 29),
        remindDays: const [7, 3, 1, 0],
        reminderHour: 9,
        reminderMinute: 0,
      );

      final plans = scheduler.buildSubscriptionReminders(
        sub,
        nowLocal: const LocalWallTime(
          year: 2026,
          month: 12,
          day: 28,
          hour: 14,
          minute: 0,
        ),
      );

      expect(plans, hasLength(1));
      expect(plans.single.kind, equals(ReminderKind.subscriptionRenewal));
      expect(plans.single.offsetDays, equals(0));
      expect(
        plans.single.fireAtLocal,
        equals(const LocalWallTime(year: 2026, month: 12, day: 29, hour: 9, minute: 0)),
      );

      // Exact equality fireAtLocal == nowLocal must also be skipped
      final atExactTime = scheduler.buildSubscriptionReminders(
        sub,
        nowLocal: const LocalWallTime(
          year: 2026,
          month: 12,
          day: 29,
          hour: 9,
          minute: 0,
        ),
      );
      expect(atExactTime, isEmpty);
    });

    test('REN-10: pendingCancel stays active for reminders; cancelled returns empty', () {
      final pendingCancelSub = _makeSubscription(
        amount: Money(amountMinor: 2500, currencyCode: 'CNY'),
        nextBillingAtUtc: DateTime.utc(2027, 1, 10),
        status: SubscriptionStatus.pendingCancel,
        remindDays: const [3, 1],
      );
      final cancelledSub = pendingCancelSub.copyWith(
        status: SubscriptionStatus.cancelled,
      );

      const now = LocalWallTime(year: 2027, month: 1, day: 1, hour: 8, minute: 0);

      final pendingPlans = scheduler.buildSubscriptionReminders(
        pendingCancelSub,
        nowLocal: now,
      );
      final cancelledPlans = scheduler.buildSubscriptionReminders(
        cancelledSub,
        nowLocal: now,
      );

      expect(pendingPlans, hasLength(2));
      expect(cancelledPlans, isEmpty);
    });

    test('REN-11: deduplicates and sorts remindDays descending (chronological fire order)', () {
      final sub = _makeSubscription(
        amount: Money(amountMinor: 1500, currencyCode: 'CNY'),
        nextBillingAtUtc: DateTime.utc(2027, 1, 20),
        remindDays: const [1, 3, 1, 0],
      );

      final plans = scheduler.buildSubscriptionReminders(
        sub,
        nowLocal: const LocalWallTime(year: 2027, month: 1, day: 1, hour: 8, minute: 0),
      );

      expect(plans, hasLength(3));
      expect(plans.map((p) => p.offsetDays).toList(), equals([3, 1, 0]));
      expect(
        plans.map((p) => p.fireAtLocal).toList(),
        equals([
          const LocalWallTime(year: 2027, month: 1, day: 17, hour: 9, minute: 0),
          const LocalWallTime(year: 2027, month: 1, day: 19, hour: 9, minute: 0),
          const LocalWallTime(year: 2027, month: 1, day: 20, hour: 9, minute: 0),
        ]),
      );
    });

    test('REN-12: notificationId is deterministic, positive 31-bit, and distinguishes inputs', () {
      final idA1 = scheduler.computeNotificationId(
        targetType: ReminderTargetType.subscription,
        targetId: '11111111-1111-4111-8111-111111111111',
        kind: ReminderKind.subscriptionRenewal,
        cycleAnchorDateUtc: DateTime.utc(2027, 1, 20),
        offsetDays: 3,
      );
      final idA2 = scheduler.computeNotificationId(
        targetType: ReminderTargetType.subscription,
        targetId: '11111111-1111-4111-8111-111111111111',
        kind: ReminderKind.subscriptionRenewal,
        cycleAnchorDateUtc: DateTime.utc(2027, 1, 20),
        offsetDays: 3,
      );
      final idDiffOffset = scheduler.computeNotificationId(
        targetType: ReminderTargetType.subscription,
        targetId: '11111111-1111-4111-8111-111111111111',
        kind: ReminderKind.subscriptionRenewal,
        cycleAnchorDateUtc: DateTime.utc(2027, 1, 20),
        offsetDays: 1,
      );
      final idDiffTarget = scheduler.computeNotificationId(
        targetType: ReminderTargetType.subscription,
        targetId: '22222222-2222-4222-8222-222222222222',
        kind: ReminderKind.subscriptionRenewal,
        cycleAnchorDateUtc: DateTime.utc(2027, 1, 20),
        offsetDays: 3,
      );
      final idDiffKind = scheduler.computeNotificationId(
        targetType: ReminderTargetType.subscription,
        targetId: '11111111-1111-4111-8111-111111111111',
        kind: ReminderKind.subscriptionTrialEnd,
        cycleAnchorDateUtc: DateTime.utc(2027, 1, 20),
        offsetDays: 3,
      );

      expect(idA1, equals(idA2));
      expect(idA1, greaterThan(0));
      expect(idA1, lessThanOrEqualTo(0x7FFFFFFF));
      expect({idA1, idDiffOffset, idDiffTarget, idDiffKind}, hasLength(4));
    });

    test(
      'REN-13: project reminders for pending/draft deadline, submitted follow-up, and reimbursed',
      () {
        const now = LocalWallTime(year: 2026, month: 12, day: 20, hour: 8, minute: 0);

        final pendingProject = _makeProject(
          status: ProjectStatus.pending,
          deadlineAtUtc: DateTime.utc(2026, 12, 30),
          deadlineRemindDays: 3,
        );
        final pendingPlans = scheduler.buildProjectReminders(
          pendingProject,
          nowLocal: now,
        );
        expect(pendingPlans, hasLength(1));
        expect(pendingPlans.single.targetType, equals(ReminderTargetType.project));
        expect(pendingPlans.single.kind, equals(ReminderKind.projectDeadline));
        expect(pendingPlans.single.offsetDays, equals(3));
        expect(pendingPlans.single.cycleAnchorDateUtc, equals(DateTime.utc(2026, 12, 30)));
        expect(
          pendingPlans.single.fireAtLocal,
          equals(const LocalWallTime(year: 2026, month: 12, day: 27, hour: 9, minute: 0)),
        );

        final draftProject = _makeProject(
          status: ProjectStatus.draft,
          deadlineAtUtc: DateTime.utc(2026, 12, 25),
          deadlineRemindDays: 2,
        );
        final draftPlans = scheduler.buildProjectReminders(
          draftProject,
          nowLocal: now,
          reminderHour: 10,
          reminderMinute: 30,
        );
        expect(draftPlans, hasLength(1));
        expect(draftPlans.single.kind, equals(ReminderKind.projectDeadline));
        expect(
          draftPlans.single.fireAtLocal,
          equals(const LocalWallTime(year: 2026, month: 12, day: 23, hour: 10, minute: 30)),
        );

        final submittedProject = _makeProject(
          status: ProjectStatus.submitted,
          submittedAtUtc: DateTime.utc(2026, 12, 18, 16, 45),
          unpaidFollowUpDays: 15,
        );
        final submittedPlans = scheduler.buildProjectReminders(
          submittedProject,
          nowLocal: now,
        );
        expect(submittedPlans, hasLength(1));
        expect(submittedPlans.single.kind, equals(ReminderKind.projectUnpaidFollowup));
        expect(submittedPlans.single.offsetDays, equals(15));
        expect(submittedPlans.single.cycleAnchorDateUtc, equals(DateTime.utc(2026, 12, 18)));
        expect(
          submittedPlans.single.fireAtLocal,
          equals(const LocalWallTime(year: 2027, month: 1, day: 2, hour: 9, minute: 0)),
        );

        final reimbursedProject = _makeProject(
          status: ProjectStatus.reimbursed,
          deadlineAtUtc: DateTime.utc(2026, 12, 30),
          submittedAtUtc: DateTime.utc(2026, 12, 18),
          reimbursedAtUtc: DateTime.utc(2026, 12, 19),
        );
        expect(
          scheduler.buildProjectReminders(reimbursedProject, nowLocal: now),
          isEmpty,
        );

        // Missing deadline or submittedAt returns empty
        expect(
          scheduler.buildProjectReminders(
            _makeProject(status: ProjectStatus.pending),
            nowLocal: now,
          ),
          isEmpty,
        );
        expect(
          scheduler.buildProjectReminders(
            _makeProject(status: ProjectStatus.submitted),
            nowLocal: now,
          ),
          isEmpty,
        );
      },
    );

    test('REN-14: exact integer monthly and yearly cost normalization across all cycles', () {
      // $100.00/year -> $8.33/month, $100.00/year
      final yearlyUsd = _makeSubscription(
        amount: Money(amountMinor: 10000, currencyCode: 'USD'),
        billingCycle: BillingCycle.yearly,
        nextBillingAtUtc: DateTime.utc(2027, 1, 1),
      );
      expect(
        scheduler.normalizedMonthlyCost(yearlyUsd),
        equals(Money(amountMinor: 833, currencyCode: 'USD')),
      );
      expect(
        scheduler.normalizedYearlyCost(yearlyUsd),
        equals(Money(amountMinor: 10000, currencyCode: 'USD')),
      );

      // ¥15.00/month -> ¥15.00/month, ¥180.00/year
      final monthlyCny = _makeSubscription(
        amount: Money(amountMinor: 1500, currencyCode: 'CNY'),
        billingCycle: BillingCycle.monthly,
        nextBillingAtUtc: DateTime.utc(2027, 1, 1),
      );
      expect(
        scheduler.normalizedMonthlyCost(monthlyCny),
        equals(Money(amountMinor: 1500, currencyCode: 'CNY')),
      );
      expect(
        scheduler.normalizedYearlyCost(monthlyCny),
        equals(Money(amountMinor: 18000, currencyCode: 'CNY')),
      );

      // $10.00/week -> $520.00/year, $43.33/month
      final weeklyUsd = _makeSubscription(
        amount: Money(amountMinor: 1000, currencyCode: 'USD'),
        billingCycle: BillingCycle.weekly,
        nextBillingAtUtc: DateTime.utc(2027, 1, 1),
      );
      expect(
        scheduler.normalizedYearlyCost(weeklyUsd),
        equals(Money(amountMinor: 52000, currencyCode: 'USD')),
      );
      expect(
        scheduler.normalizedMonthlyCost(weeklyUsd),
        equals(Money(amountMinor: 4333, currencyCode: 'USD')),
      );

      // ¥100.00/quarter -> ¥400.00/year, ¥33.33/month
      final quarterlyCny = _makeSubscription(
        amount: Money(amountMinor: 10000, currencyCode: 'CNY'),
        billingCycle: BillingCycle.quarterly,
        nextBillingAtUtc: DateTime.utc(2027, 1, 1),
      );
      expect(
        scheduler.normalizedYearlyCost(quarterlyCny),
        equals(Money(amountMinor: 40000, currencyCode: 'CNY')),
      );
      expect(
        scheduler.normalizedMonthlyCost(quarterlyCny),
        equals(Money(amountMinor: 3333, currencyCode: 'CNY')),
      );

      // Custom 30 days: ¥30.00 -> yearly = 3000 * 365 / 30 = 36500, monthly = 3000 * 365 / 360 = 3042
      final customCny = _makeSubscription(
        amount: Money(amountMinor: 3000, currencyCode: 'CNY'),
        billingCycle: BillingCycle.customDays,
        customCycleDays: 30,
        nextBillingAtUtc: DateTime.utc(2027, 1, 1),
      );
      expect(
        scheduler.normalizedYearlyCost(customCny),
        equals(Money(amountMinor: 36500, currencyCode: 'CNY')),
      );
      expect(
        scheduler.normalizedMonthlyCost(customCny),
        equals(Money(amountMinor: 3042, currencyCode: 'CNY')),
      );
    });

    test('REN-15: 30-day cash outflow forecast counts multi-occurrence weekly, converts FX, includes trial & pendingCancel, excludes cancelled', () {
      final windowStart = DateTime.utc(2026, 12, 1);
      // Window is [2026-12-01, 2026-12-31) -> 30 days

      // 1. Weekly CNY ¥10.00 starting Dec 1 -> Dec 1, 8, 15, 22, 29 (5 occurrences = ¥50.00 = 5000)
      final weeklySub = _makeSubscription(
        id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        name: 'Weekly Gym',
        amount: Money(amountMinor: 1000, currencyCode: 'CNY'),
        billingCycle: BillingCycle.weekly,
        nextBillingAtUtc: DateTime.utc(2026, 12, 1),
      );

      // 2. Monthly USD $20.00 on Dec 10 with rate 7.25 -> ¥145.00 = 14500 (pendingCancel still bills!)
      final usdMonthly = _makeSubscription(
        id: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
        name: 'ChatGPT Plus',
        amount: Money(amountMinor: 2000, currencyCode: 'USD'),
        billingCycle: BillingCycle.monthly,
        nextBillingAtUtc: DateTime.utc(2026, 12, 10),
        status: SubscriptionStatus.pendingCancel,
      );

      // 3. Free trial converting on Dec 15 (¥25.00 = 2500)
      final trialSub = _makeSubscription(
        id: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
        name: 'Bilibili Trial',
        amount: Money(amountMinor: 2500, currencyCode: 'CNY'),
        billingCycle: BillingCycle.monthly,
        nextBillingAtUtc: DateTime.utc(2026, 12, 15),
        isTrial: true,
        trialEndsAtUtc: DateTime.utc(2026, 12, 15),
      );

      // 4. Cancelled subscription on Dec 5 -> must be excluded!
      final cancelledSub = _makeSubscription(
        id: 'dddddddd-dddd-4ddd-8ddd-dddddddddddd',
        name: 'Cancelled Video',
        amount: Money(amountMinor: 9900, currencyCode: 'CNY'),
        billingCycle: BillingCycle.monthly,
        nextBillingAtUtc: DateTime.utc(2026, 12, 5),
        status: SubscriptionStatus.cancelled,
      );

      // 5. Exactly on right-open boundary Dec 31 -> must be excluded from [Dec 1, Dec 31)
      final boundarySub = _makeSubscription(
        id: 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee',
        name: 'Dec 31 Boundary',
        amount: Money(amountMinor: 5000, currencyCode: 'CNY'),
        billingCycle: BillingCycle.monthly,
        nextBillingAtUtc: DateTime.utc(2026, 12, 31),
      );

      final usdToCny = ExchangeRate.parse(
        '7.250000',
        fromCurrency: 'USD',
        toCurrency: 'CNY',
      );

      final forecast = scheduler.forecastWindow(
        subscriptions: [
          weeklySub,
          usdMonthly,
          trialSub,
          cancelledSub,
          boundarySub,
        ],
        windowStartUtc: windowStart,
        days: 30,
        targetCurrency: 'CNY',
        rateLookup: (from, to) {
          if (from == to) return ExchangeRate.identity(from);
          if (from == 'USD' && to == 'CNY') return usdToCny;
          return null;
        },
      );

      expect(forecast.targetCurrency, equals('CNY'));
      expect(forecast.occurrenceCount, equals(7)); // 5 weekly + 1 USD + 1 trial
      // 5000 + 14500 + 2500 = 22000 (¥220.00)
      expect(forecast.windowTotal, equals(Money(amountMinor: 22000, currencyCode: 'CNY')));

      final weeklyEvents = forecast.upcomingEvents
          .where((e) => e.subscriptionId == weeklySub.id)
          .toList();
      expect(weeklyEvents, hasLength(5));
      expect(
        weeklyEvents.map((e) => e.daysUntil).toList(),
        equals([0, 7, 14, 21, 28]),
      );

      final trialEvent = forecast.upcomingEvents.singleWhere(
        (e) => e.subscriptionId == trialSub.id,
      );
      expect(trialEvent.isTrialConversion, isTrue);
      expect(trialEvent.daysUntil, equals(14));

      final usdEvent = forecast.upcomingEvents.singleWhere(
        (e) => e.subscriptionId == usdMonthly.id,
      );
      expect(usdEvent.originalAmount, equals(Money(amountMinor: 2000, currencyCode: 'USD')));
      expect(usdEvent.convertedAmount, equals(Money(amountMinor: 14500, currencyCode: 'CNY')));

      // Missing FX rate throws MissingExchangeRateException
      expect(
        () => scheduler.forecastWindow(
          subscriptions: [usdMonthly],
          windowStartUtc: windowStart,
          days: 30,
          targetCurrency: 'CNY',
          rateLookup: (_, _) => null,
        ),
        throwsA(isA<MissingExchangeRateException>()),
      );
    });
  });
}
