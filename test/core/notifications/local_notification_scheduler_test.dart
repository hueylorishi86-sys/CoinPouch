import 'package:coinpouch/core/database/app_database.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/notifications/notification_providers.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

final class _ScheduledCall {
  const _ScheduledCall({
    required this.id,
    required this.title,
    required this.body,
    required this.scheduledDate,
    required this.useExactAlarm,
    required this.channelId,
    this.payload,
  });

  final int id;
  final String title;
  final String body;
  final tz.TZDateTime scheduledDate;
  final bool useExactAlarm;
  final String channelId;
  final String? payload;
}

final class _FakeNotificationPluginAdapter implements NotificationPluginAdapter {
  bool initialized = false;
  bool permissionGranted = true;
  bool notificationsEnabled = true;
  bool exactAlarmPermitted = true;
  bool exactAlarmRequestResult = true;
  bool openedSettings = true;
  int areNotificationsEnabledCalls = 0;
  int requestExactAlarmPermissionCalls = 0;

  final List<_ScheduledCall> scheduledCalls = <_ScheduledCall>[];
  final List<int> cancelledIds = <int>[];
  int cancelAllCallCount = 0;

  @override
  Future<void> initialize({
    void Function(String? payload)? onDidReceivePayload,
  }) async {
    initialized = true;
  }

  @override
  Future<bool> requestPermissions() async => permissionGranted;

  @override
  Future<bool> areNotificationsEnabled() async {
    areNotificationsEnabledCalls++;
    return notificationsEnabled;
  }

  @override
  Future<bool> hasExactAlarmPermission() async => exactAlarmPermitted;

  @override
  Future<bool> requestExactAlarmPermission() async {
    requestExactAlarmPermissionCalls++;
    return exactAlarmRequestResult;
  }

  @override
  Future<bool> openAppNotificationSettings() async => openedSettings;

  @override
  Future<void> zonedSchedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required bool useExactAlarm,
    required String channelId,
    required String channelName,
    required String channelDescription,
    String? payload,
  }) async {
    scheduledCalls.add(
      _ScheduledCall(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        useExactAlarm: useExactAlarm,
        channelId: channelId,
        payload: payload,
      ),
    );
  }

  @override
  Future<void> cancel(int id) async {
    cancelledIds.add(id);
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCallCount++;
  }
}

void main() {
  late AppDatabase db;
  late _FakeNotificationPluginAdapter fakePlugin;
  late DateTime fakeNowUtc;
  late LocalNotificationScheduler scheduler;
  late tz.Location shanghaiLocation;

  setUpAll(() {
    tz_data.initializeTimeZones();
  });

  setUp(() {
    db = AppDatabase.inMemory();
    fakePlugin = _FakeNotificationPluginAdapter();
    shanghaiLocation = tz.getLocation('Asia/Shanghai'); // UTC+8
    // 2026-12-28 10:00 Asia/Shanghai == 2026-12-28 02:00 UTC
    fakeNowUtc = DateTime.utc(2026, 12, 28, 2, 0);
    scheduler = LocalNotificationScheduler(
      database: db,
      pluginAdapter: fakePlugin,
      clockUtc: () => fakeNowUtc,
      locationProvider: () => shanghaiLocation,
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('LocalNotificationScheduler permissions & settings', () {
    test('delegates permission checks and openAppNotificationSettings to plugin adapter', () async {
      fakePlugin
        ..permissionGranted = true
        ..notificationsEnabled = true
        ..exactAlarmPermitted = false
        ..exactAlarmRequestResult = true
        ..openedSettings = true;

      expect(await scheduler.requestPermissions(), isTrue);
      expect(await scheduler.areNotificationsEnabled(), isTrue);
      expect(await scheduler.hasExactAlarmPermission(), isFalse);
      expect(await scheduler.requestExactAlarmPermission(), isTrue);
      expect(await scheduler.openAppNotificationSettings(), isTrue);
      expect(fakePlugin.areNotificationsEnabledCalls, 1);
      expect(fakePlugin.requestExactAlarmPermissionCalls, 1);
    });

    test('areNotificationsEnabled and requestExactAlarmPermission reflect false cleanly', () async {
      fakePlugin
        ..notificationsEnabled = false
        ..exactAlarmRequestResult = false;

      expect(await scheduler.areNotificationsEnabled(), isFalse);
      expect(await scheduler.requestExactAlarmPermission(), isFalse);
      expect(fakePlugin.initialized, isTrue);
    });
  });

  group('LocalNotificationScheduler.schedule & idempotency & past-time handling', () {
    test('schedules future notification and upserts reminder_logs idempotently', () async {
      final anchorUtc = DateTime.utc(2026, 12, 31);
      final plan = ScheduledReminderPlan(
        notificationId: 42001,
        targetType: ReminderTargetType.subscription,
        targetId: '11111111-1111-4111-8111-111111111111',
        kind: ReminderKind.subscriptionRenewal,
        offsetDays: 1,
        cycleAnchorDateUtc: anchorUtc,
        fireAtLocal: const LocalWallTime(year: 2026, month: 12, day: 30, hour: 9, minute: 0),
      );

      await scheduler.schedule(
        plan,
        'ChatGPT Plus renews tomorrow',
        'USD 20.00 will be charged on 2026-12-31',
        payload: 'subscription:11111111-1111-4111-8111-111111111111',
      );

      expect(fakePlugin.initialized, isTrue);
      expect(fakePlugin.scheduledCalls, hasLength(1));
      final call = fakePlugin.scheduledCalls.single;
      expect(call.id, 42001);
      expect(call.useExactAlarm, isTrue);
      expect(call.scheduledDate.location, shanghaiLocation);
      expect(call.scheduledDate.year, 2026);
      expect(call.scheduledDate.month, 12);
      expect(call.scheduledDate.day, 30);
      expect(call.scheduledDate.hour, 9);
      expect(call.scheduledDate.minute, 0);
      expect(call.payload, 'subscription:11111111-1111-4111-8111-111111111111');

      var rows = await db.remindersDao.getScheduledReminders();
      expect(rows, hasLength(1));
      expect(rows.single.notificationId, 42001);
      expect(rows.single.scheduledAt, DateTime.utc(2026, 12, 30, 1, 0).millisecondsSinceEpoch);

      // Scheduling same logical reminder again must upsert cleanly without duplicating DB rows.
      final updatedPlan = ScheduledReminderPlan(
        notificationId: 42001,
        targetType: ReminderTargetType.subscription,
        targetId: '11111111-1111-4111-8111-111111111111',
        kind: ReminderKind.subscriptionRenewal,
        offsetDays: 1,
        cycleAnchorDateUtc: anchorUtc,
        fireAtLocal: const LocalWallTime(year: 2026, month: 12, day: 30, hour: 10, minute: 30),
      );
      await scheduler.schedule(
        updatedPlan,
        'ChatGPT Plus renews tomorrow',
        'Updated body',
      );

      rows = await db.remindersDao.getScheduledReminders();
      expect(rows, hasLength(1));
      expect(rows.single.scheduledAt, DateTime.utc(2026, 12, 30, 2, 30).millisecondsSinceEpoch);
    });

    test('skips past and present fire times without calling plugin or inserting DB log', () async {
      // Current local wall time is 2026-12-28 10:00 Asia/Shanghai.
      final pastPlan = ScheduledReminderPlan(
        notificationId: 42002,
        targetType: ReminderTargetType.subscription,
        targetId: '11111111-1111-4111-8111-111111111111',
        kind: ReminderKind.subscriptionRenewal,
        offsetDays: 3,
        cycleAnchorDateUtc: DateTime.utc(2026, 12, 30),
        fireAtLocal: const LocalWallTime(year: 2026, month: 12, day: 27, hour: 9, minute: 0),
      );
      final exactNowPlan = ScheduledReminderPlan(
        notificationId: 42003,
        targetType: ReminderTargetType.subscription,
        targetId: '11111111-1111-4111-8111-111111111111',
        kind: ReminderKind.subscriptionRenewal,
        offsetDays: 2,
        cycleAnchorDateUtc: DateTime.utc(2026, 12, 30),
        fireAtLocal: const LocalWallTime(year: 2026, month: 12, day: 28, hour: 10, minute: 0),
      );

      await scheduler.schedule(pastPlan, 'Past', 'Should be ignored');
      await scheduler.schedule(exactNowPlan, 'Now', 'Should be ignored');

      expect(fakePlugin.scheduledCalls, isEmpty);
      expect(await db.remindersDao.getScheduledReminders(), isEmpty);
    });

    test('cancel and cancelAll cancel OS alarms and mark reminder_logs cancelled', () async {
      final plan1 = ScheduledReminderPlan(
        notificationId: 50001,
        targetType: ReminderTargetType.subscription,
        targetId: '11111111-1111-4111-8111-111111111111',
        kind: ReminderKind.subscriptionRenewal,
        offsetDays: 1,
        cycleAnchorDateUtc: DateTime.utc(2026, 12, 31),
        fireAtLocal: const LocalWallTime(year: 2026, month: 12, day: 30, hour: 9, minute: 0),
      );
      final plan2 = ScheduledReminderPlan(
        notificationId: 50002,
        targetType: ReminderTargetType.project,
        targetId: '22222222-2222-4222-8222-222222222222',
        kind: ReminderKind.projectDeadline,
        offsetDays: 3,
        cycleAnchorDateUtc: DateTime.utc(2027, 1, 5),
        fireAtLocal: const LocalWallTime(year: 2027, month: 1, day: 2, hour: 9, minute: 0),
      );

      await scheduler.schedule(plan1, 'T1', 'B1');
      await scheduler.schedule(plan2, 'T2', 'B2');
      expect(await db.remindersDao.getScheduledReminders(), hasLength(2));

      await scheduler.cancel(50001);
      expect(fakePlugin.cancelledIds, [50001]);
      final remaining = await db.remindersDao.getScheduledReminders();
      expect(remaining, hasLength(1));
      expect(remaining.single.notificationId, 50002);

      await scheduler.cancelAll();
      expect(fakePlugin.cancelAllCallCount, 1);
      expect(await db.remindersDao.getScheduledReminders(), isEmpty);
    });
  });

  group('LocalNotificationScheduler.reconcileAllReminders', () {
    test('reconciles active/pendingCancel subs and open projects, skips cancelled/reimbursed/past, and cancels stale alarms', () async {
      final nowMs = DateTime.utc(2026, 12, 20).millisecondsSinceEpoch;
      const activeSubId = 'aaaa1111-1111-4111-8111-111111111111';
      const pendingCancelTrialId = 'aaaa2222-2222-4222-8222-222222222222';
      const cancelledSubId = 'aaaa3333-3333-4333-8333-333333333333';
      const pendingProjectId = 'bbbb1111-1111-4111-8111-111111111111';
      const submittedProjectId = 'bbbb2222-2222-4222-8222-222222222222';
      const reimbursedProjectId = 'bbbb3333-3333-4333-8333-333333333333';

      // 1. Active sub billing on 2026-12-29 with offsets [3, 1, 0] at 09:00.
      // At nowLocal = 2026-12-28 10:00: offset 3 (12-26 09:00) and offset 1 (12-28 09:00) are PAST;
      // only offset 0 (12-29 09:00) is future!
      await db.subscriptionsDao.insertSubscription(
        SubscriptionsCompanion.insert(
          id: activeSubId,
          name: 'iCloud+',
          amountMinor: 600,
          currency: 'CNY',
          billingCycle: BillingCycle.monthly,
          anchorDayOfMonth: 29,
          nextBillingAt: DateTime.utc(2026, 12, 29).millisecondsSinceEpoch,
          status: const Value(SubscriptionStatus.active),
          remindDaysJson: const Value([3, 1, 0]),
          reminderHour: const Value(9),
          reminderMinute: const Value(0),
          createdAt: nowMs,
          updatedAt: nowMs,
        ),
      );

      // 2. pendingCancel trial ending 2027-01-02 with offsets [3, 1, 0] at 09:00 -> ALL 3 future!
      await db.subscriptionsDao.insertSubscription(
        SubscriptionsCompanion.insert(
          id: pendingCancelTrialId,
          name: 'Claude Pro Trial',
          amountMinor: 2000,
          currency: 'USD',
          billingCycle: BillingCycle.monthly,
          anchorDayOfMonth: 2,
          nextBillingAt: DateTime.utc(2027, 1, 2).millisecondsSinceEpoch,
          isTrial: const Value(true),
          trialEndsAt: Value(DateTime.utc(2027, 1, 2).millisecondsSinceEpoch),
          status: const Value(SubscriptionStatus.pendingCancel),
          remindDaysJson: const Value([3, 1, 0]),
          reminderHour: const Value(9),
          reminderMinute: const Value(0),
          createdAt: nowMs,
          updatedAt: nowMs,
        ),
      );

      // 3. Cancelled sub -> MUST produce 0 reminders.
      await db.subscriptionsDao.insertSubscription(
        SubscriptionsCompanion.insert(
          id: cancelledSubId,
          name: 'Cancelled Netflix',
          amountMinor: 1599,
          currency: 'USD',
          billingCycle: BillingCycle.monthly,
          anchorDayOfMonth: 30,
          nextBillingAt: DateTime.utc(2026, 12, 30).millisecondsSinceEpoch,
          status: const Value(SubscriptionStatus.cancelled),
          remindDaysJson: const Value([3, 1, 0]),
          createdAt: nowMs,
          updatedAt: nowMs,
        ),
      );

      // 4. Pending project with deadline 2027-01-05 (remind 3 days before = 2027-01-02 09:00).
      await db.claimsDao.insertProject(
        ReimbursementProjectsCompanion.insert(
          id: pendingProjectId,
          title: 'Beijing Trip',
          status: const Value(ProjectStatus.pending),
          baseCurrency: 'CNY',
          deadlineAt: Value(DateTime.utc(2027, 1, 5).millisecondsSinceEpoch),
          deadlineRemindDays: const Value(3),
          createdAt: nowMs,
          updatedAt: nowMs,
        ),
      );

      // 5. Submitted project on 2026-12-20 (unpaid follow-up +15d = 2027-01-04 09:00).
      await db.claimsDao.insertProject(
        ReimbursementProjectsCompanion.insert(
          id: submittedProjectId,
          title: 'Shenzhen Trip',
          status: const Value(ProjectStatus.submitted),
          baseCurrency: 'CNY',
          submittedAt: Value(DateTime.utc(2026, 12, 20, 8, 0).millisecondsSinceEpoch),
          unpaidFollowUpDays: const Value(15),
          createdAt: nowMs,
          updatedAt: nowMs,
        ),
      );

      // 6. Reimbursed project -> MUST produce 0 reminders.
      await db.claimsDao.insertProject(
        ReimbursementProjectsCompanion.insert(
          id: reimbursedProjectId,
          title: 'Paid Trip',
          status: const Value(ProjectStatus.reimbursed),
          baseCurrency: 'CNY',
          deadlineAt: Value(DateTime.utc(2027, 1, 10).millisecondsSinceEpoch),
          reimbursedAt: Value(DateTime.utc(2026, 12, 25).millisecondsSinceEpoch),
          createdAt: nowMs,
          updatedAt: nowMs,
        ),
      );

      // 7. Pre-existing stale scheduled reminder (e.g. from before Netflix was cancelled).
      await db.remindersDao.upsertReminderLog(
        ReminderLogsCompanion.insert(
          id: 'cccc1111-1111-4111-8111-111111111111',
          notificationId: 999888,
          targetType: ReminderTargetType.subscription,
          targetId: cancelledSubId,
          reminderKind: ReminderKind.subscriptionRenewal,
          offsetDays: 1,
          cycleAnchorAt: DateTime.utc(2026, 12, 30).millisecondsSinceEpoch,
          scheduledAt: DateTime.utc(2026, 12, 29, 1, 0).millisecondsSinceEpoch,
          status: const Value(ReminderLogStatus.scheduled),
          createdAt: nowMs,
        ),
      );

      const nowLocal = LocalWallTime(year: 2026, month: 12, day: 28, hour: 10, minute: 0);
      final todayUtc = DateTime.utc(2026, 12, 28);

      await scheduler.reconcileAllReminders(nowLocal: nowLocal, todayUtc: todayUtc);

      // Stale alarm 999888 must be cancelled.
      expect(fakePlugin.cancelledIds, contains(999888));

      // Expected scheduled count: 1 (activeSub) + 3 (pendingCancelTrial) + 1 (pendingProject) + 1 (submittedProject) = 6.
      final scheduledRows = await db.remindersDao.getScheduledReminders();
      expect(scheduledRows, hasLength(6));
      expect(
        scheduledRows.where((r) => r.targetId == activeSubId).map((r) => r.offsetDays),
        [0],
      );
      expect(
        scheduledRows.where((r) => r.targetId == pendingCancelTrialId).map((r) => r.reminderKind),
        everyElement(ReminderKind.subscriptionTrialEnd),
      );
      expect(scheduledRows.where((r) => r.targetId == cancelledSubId), isEmpty);
      expect(
        scheduledRows.where((r) => r.targetId == pendingProjectId).single.reminderKind,
        ReminderKind.projectDeadline,
      );
      expect(
        scheduledRows.where((r) => r.targetId == submittedProjectId).single.reminderKind,
        ReminderKind.projectUnpaidFollowup,
      );
      expect(scheduledRows.where((r) => r.targetId == reimbursedProjectId), isEmpty);

      // Reconciling a second time is idempotent (still exactly 6 scheduled rows).
      final firstIds = scheduledRows.map((r) => r.notificationId).toSet();
      await scheduler.reconcileAllReminders(nowLocal: nowLocal, todayUtc: todayUtc);
      final secondRows = await db.remindersDao.getScheduledReminders();
      expect(secondRows, hasLength(6));
      expect(secondRows.map((r) => r.notificationId).toSet(), equals(firstIds));

      // Cancelling the trial sub and reconciling must cancel all 3 of its notification IDs.
      final trialNotificationIds = scheduledRows
          .where((r) => r.targetId == pendingCancelTrialId)
          .map((r) => r.notificationId)
          .toList();
      await db.subscriptionsDao.updateSubscriptionById(
        pendingCancelTrialId,
        const SubscriptionsCompanion(status: Value(SubscriptionStatus.cancelled)),
      );
      await scheduler.reconcileAllReminders(nowLocal: nowLocal, todayUtc: todayUtc);
      for (final id in trialNotificationIds) {
        expect(fakePlugin.cancelledIds, contains(id));
      }
      expect(await db.remindersDao.getScheduledReminders(), hasLength(3));
    });

    test('rolls overdue monthly subscription forward preserving anchorDayOfMonth and respects exact alarm flag', () async {
      fakePlugin.exactAlarmPermitted = false;
      final nowMs = DateTime.utc(2026, 1, 1).millisecondsSinceEpoch;
      const overdueSubId = 'dddd1111-1111-4111-8111-111111111111';

      // Anchored on day 31: Jan 31 -> Feb 28 -> Mar 31 (must NOT drift to Mar 28!).
      await db.subscriptionsDao.insertSubscription(
        SubscriptionsCompanion.insert(
          id: overdueSubId,
          name: 'Monthly 31st Sub',
          amountMinor: 1500,
          currency: 'CNY',
          billingCycle: BillingCycle.monthly,
          anchorDayOfMonth: 31,
          nextBillingAt: DateTime.utc(2026, 1, 31).millisecondsSinceEpoch,
          status: const Value(SubscriptionStatus.active),
          remindDaysJson: const Value([1]),
          reminderHour: const Value(9),
          reminderMinute: const Value(0),
          createdAt: nowMs,
          updatedAt: nowMs,
        ),
      );

      await scheduler.reconcileAllReminders(
        nowLocal: const LocalWallTime(year: 2026, month: 3, day: 15, hour: 10, minute: 0),
        todayUtc: DateTime.utc(2026, 3, 15),
      );

      expect(fakePlugin.scheduledCalls, hasLength(1));
      final call = fakePlugin.scheduledCalls.single;
      expect(call.useExactAlarm, isFalse);
      // 1 day before 2026-03-31 => 2026-03-30 09:00
      expect(call.scheduledDate.year, 2026);
      expect(call.scheduledDate.month, 3);
      expect(call.scheduledDate.day, 30);
      expect(call.scheduledDate.hour, 9);

      final log = (await db.remindersDao.getScheduledReminders()).single;
      expect(log.cycleAnchorAt, DateTime.utc(2026, 3, 31).millisecondsSinceEpoch);
      expect(log.notificationId, greaterThan(0));
      expect(log.notificationId, lessThanOrEqualTo(0x7FFFFFFF));
    });
  });

  group('notificationProviderOverrides', () {
    test('overrides notificationSchedulerProvider with LocalNotificationScheduler', () {
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          ...notificationProviderOverrides(),
        ],
      );
      addTearDown(container.dispose);

      expect(
        container.read(notificationSchedulerProvider),
        isA<LocalNotificationScheduler>(),
      );
    });
  });
}
