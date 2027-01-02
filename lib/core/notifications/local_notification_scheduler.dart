import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:uuid/uuid.dart';

import '../database/app_database.dart';
import '../domain/entities.dart' show toUtcCalendarDate;
import '../domain/enums.dart';
import '../domain/ports.dart';
import '../domain/reminder_plan.dart';

/// Injectable platform adapter wrapping `flutter_local_notifications 22.3.3` so
/// unit tests execute cleanly without Android/iOS method channels.
abstract interface class NotificationPluginAdapter {
  Future<void> initialize({
    void Function(String? payload)? onDidReceivePayload,
  });

  Future<bool> requestPermissions();

  Future<bool> areNotificationsEnabled();

  Future<bool> hasExactAlarmPermission();

  Future<bool> requestExactAlarmPermission();

  Future<bool> openAppNotificationSettings();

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
  });

  Future<void> cancel(int id);

  Future<void> cancelAll();
}

/// Production [NotificationPluginAdapter] backed by
/// [FlutterLocalNotificationsPlugin] (22.3.3).
final class FlutterLocalNotificationsAdapter implements NotificationPluginAdapter {
  FlutterLocalNotificationsAdapter({
    FlutterLocalNotificationsPlugin? plugin,
    this._androidSmallIcon = '@mipmap/ic_launcher',
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  final String _androidSmallIcon;
  bool _initialized = false;

  @override
  Future<void> initialize({
    void Function(String? payload)? onDidReceivePayload,
  }) async {
    if (_initialized) {
      return;
    }

    ensureTimeZonesInitialized();

    final settings = InitializationSettings(
      android: AndroidInitializationSettings(_androidSmallIcon),
      iOS: const DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
      macOS: const DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );

    try {
      await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: onDidReceivePayload == null
            ? null
            : (NotificationResponse response) {
                onDidReceivePayload(response.payload);
              },
      );

      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        await androidPlugin.createNotificationChannel(
          const AndroidNotificationChannel(
            LocalNotificationScheduler.subscriptionChannelId,
            LocalNotificationScheduler.subscriptionChannelName,
            description: LocalNotificationScheduler.subscriptionChannelDescription,
            importance: Importance.high,
          ),
        );
        await androidPlugin.createNotificationChannel(
          const AndroidNotificationChannel(
            LocalNotificationScheduler.claimChannelId,
            LocalNotificationScheduler.claimChannelName,
            description: LocalNotificationScheduler.claimChannelDescription,
            importance: Importance.high,
          ),
        );
      }
      _initialized = true;
    } on PlatformException {
      // Allow graceful degradation on headless/unsupported hosts.
    } on MissingPluginException {
      // Allow graceful degradation on headless/unsupported hosts.
    }
  }

  @override
  Future<bool> requestPermissions() async {
    try {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        return await androidPlugin.requestNotificationsPermission() ?? false;
      }

      final iosPlugin = _plugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (iosPlugin != null) {
        return await iosPlugin.requestPermissions(alert: true, badge: true, sound: true) ?? false;
      }

      final macosPlugin = _plugin
          .resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>();
      if (macosPlugin != null) {
        return await macosPlugin.requestPermissions(alert: true, badge: true, sound: true) ?? false;
      }
      return false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> areNotificationsEnabled() async {
    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _plugin
            .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
        return await androidPlugin?.areNotificationsEnabled() ?? true;
      }
      return true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> hasExactAlarmPermission() async {
    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _plugin
            .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
        return await androidPlugin?.canScheduleExactNotifications() ?? false;
      }
      return true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> requestExactAlarmPermission() async {
    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _plugin
            .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
        return await androidPlugin?.requestExactAlarmsPermission() ?? false;
      }
      return true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> openAppNotificationSettings() async {
    try {
      return await _plugin.openAppNotificationSettings() ?? false;
    } on UnimplementedError {
      return false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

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
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDescription,
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: const DarwinNotificationDetails(),
      macOS: const DarwinNotificationDetails(),
    );

    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: scheduledDate,
      notificationDetails: details,
      androidScheduleMode: useExactAlarm
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      payload: payload,
    );
  }

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);

  @override
  Future<void> cancelAll() => _plugin.cancelAll();
}

/// Optional callback allowing the presentation layer to supply localized ARB
/// notification titles/bodies during background reconciliation.
typedef ReminderMessageBuilder = ({String title, String body}) Function(
  ScheduledReminderPlan plan,
  String targetLabel,
);

/// Initializes the bundled IANA timezone database once if not yet loaded.
void ensureTimeZonesInitialized() {
  if (tz.timeZoneDatabase.locations.isEmpty) {
    tz_data.initializeTimeZones();
  }
}

/// Concrete [NotificationSchedulerPort] coordinating local OS notification
/// alarms (`flutter_local_notifications` + `timezone`) with idempotent Drift
/// `reminder_logs` persistence.
class LocalNotificationScheduler implements NotificationSchedulerPort {
  LocalNotificationScheduler({
    required this._database,
    NotificationPluginAdapter? pluginAdapter,
    DateTime Function()? clockUtc,
    tz.Location Function()? locationProvider,
    String Function()? idGenerator,
    ReminderMessageBuilder? messageBuilder,
    this._onDidReceivePayload,
    this._defaultProjectReminderHour = 9,
    this._defaultProjectReminderMinute = 0,
  }) : _pluginAdapter = pluginAdapter ?? FlutterLocalNotificationsAdapter(),
       _clockUtc = clockUtc ?? (() => DateTime.now().toUtc()),
       _locationProvider = locationProvider ?? _defaultLocation,
       _idGenerator = idGenerator ?? const Uuid().v4,
       _messageBuilder = messageBuilder ?? _defaultReminderMessage;

  static const String subscriptionChannelId = 'coinpouch_subscriptions';
  static const String subscriptionChannelName = 'Subscription Renewals';
  static const String subscriptionChannelDescription =
      'Upcoming subscription renewal and free-trial expiration alerts';

  static const String claimChannelId = 'coinpouch_claims';
  static const String claimChannelName = 'Reimbursement Deadlines';
  static const String claimChannelDescription =
      'Reimbursement submission deadlines and unpaid follow-up reminders';

  final AppDatabase _database;
  final NotificationPluginAdapter _pluginAdapter;
  final DateTime Function() _clockUtc;
  final tz.Location Function() _locationProvider;
  final String Function() _idGenerator;
  final ReminderMessageBuilder _messageBuilder;
  final void Function(String? payload)? _onDidReceivePayload;
  final int _defaultProjectReminderHour;
  final int _defaultProjectReminderMinute;
  bool _initialized = false;

  static tz.Location _defaultLocation() {
    ensureTimeZonesInitialized();
    try {
      return tz.local;
    } catch (_) {
      return tz.UTC;
    }
  }

  Future<void> _ensureInitialized() async {
    if (_initialized) {
      return;
    }
    ensureTimeZonesInitialized();
    await _pluginAdapter.initialize(onDidReceivePayload: _onDidReceivePayload);
    _initialized = true;
  }

  @override
  Future<bool> requestPermissions() async {
    await _ensureInitialized();
    return _pluginAdapter.requestPermissions();
  }

  /// Checks whether app notifications are currently enabled at the OS level.
  Future<bool> areNotificationsEnabled() async {
    await _ensureInitialized();
    return _pluginAdapter.areNotificationsEnabled();
  }

  @override
  Future<bool> hasExactAlarmPermission() async {
    await _ensureInitialized();
    return _pluginAdapter.hasExactAlarmPermission();
  }

  /// Requests exact-alarm scheduling permission on Android 12+ (`API 31+`).
  Future<bool> requestExactAlarmPermission() async {
    await _ensureInitialized();
    return _pluginAdapter.requestExactAlarmPermission();
  }

  /// Opens the platform notification settings screen for this app.
  Future<bool> openAppNotificationSettings() async {
    await _ensureInitialized();
    return _pluginAdapter.openAppNotificationSettings();
  }

  @override
  Future<void> schedule(
    ScheduledReminderPlan plan,
    String localizedTitle,
    String localizedBody, {
    String? payload,
  }) async {
    await _ensureInitialized();
    final location = _locationProvider();
    final nowUtc = _clockUtc().toUtc();
    final nowTz = tz.TZDateTime.from(nowUtc, location);
    final nowLocal = LocalWallTime(
      year: nowTz.year,
      month: nowTz.month,
      day: nowTz.day,
      hour: nowTz.hour,
      minute: nowTz.minute,
    );

    if (plan.fireAtLocal.isAtOrBefore(nowLocal)) {
      return;
    }

    await _scheduleValidatedFuturePlan(
      plan: plan,
      title: localizedTitle,
      body: localizedBody,
      payload: payload,
      location: location,
      nowUtc: nowUtc,
    );
  }

  @override
  Future<void> cancel(int notificationId) async {
    await _ensureInitialized();
    await _pluginAdapter.cancel(notificationId);

    final scheduledRows = await _database.remindersDao.getScheduledReminders();
    for (final row in scheduledRows) {
      if (row.notificationId == notificationId) {
        await _database.remindersDao.updateReminderStatus(
          row.id,
          ReminderLogStatus.cancelled,
        );
      }
    }
  }

  @override
  Future<void> cancelAll() async {
    await _ensureInitialized();
    await _pluginAdapter.cancelAll();

    final scheduledRows = await _database.remindersDao.getScheduledReminders();
    for (final row in scheduledRows) {
      await _database.remindersDao.updateReminderStatus(
        row.id,
        ReminderLogStatus.cancelled,
      );
    }
  }

  @override
  Future<void> reconcileAllReminders({
    required LocalWallTime nowLocal,
    required DateTime todayUtc,
  }) async {
    await _ensureInitialized();
    final location = _locationProvider();
    final normalizedTodayUtc = toUtcCalendarDate(todayUtc.toUtc());
    final nowUtc = _clockUtc().toUtc();

    final desiredEntries = await _buildDesiredReminderEntries(
      nowLocal: nowLocal,
      todayUtc: normalizedTodayUtc,
    );
    final desiredIds = <int>{
      for (final entry in desiredEntries) entry.plan.notificationId,
    };

    // Cancel stale scheduled OS alarms & DB rows that are no longer desired.
    final existingScheduled = await _database.remindersDao.getScheduledReminders();
    for (final row in existingScheduled) {
      if (!desiredIds.contains(row.notificationId)) {
        await _pluginAdapter.cancel(row.notificationId);
        await _database.remindersDao.updateReminderStatus(
          row.id,
          ReminderLogStatus.cancelled,
        );
      }
    }

    // Schedule and idempotently upsert every desired future reminder.
    final useExactAlarm = await _pluginAdapter.hasExactAlarmPermission();
    for (final entry in desiredEntries) {
      final copy = _messageBuilder(entry.plan, entry.targetLabel);
      await _scheduleValidatedFuturePlan(
        plan: entry.plan,
        title: copy.title,
        body: copy.body,
        payload: '${entry.plan.targetType.dbValue}:${entry.plan.targetId}',
        location: location,
        nowUtc: nowUtc,
        useExactAlarmOverride: useExactAlarm,
      );
    }
  }

  Future<void> _scheduleValidatedFuturePlan({
    required ScheduledReminderPlan plan,
    required String title,
    required String body,
    required String? payload,
    required tz.Location location,
    required DateTime nowUtc,
    bool? useExactAlarmOverride,
  }) async {
    final scheduledTz = tz.TZDateTime(
      location,
      plan.fireAtLocal.year,
      plan.fireAtLocal.month,
      plan.fireAtLocal.day,
      plan.fireAtLocal.hour,
      plan.fireAtLocal.minute,
    );

    final useExactAlarm = useExactAlarmOverride ?? await _pluginAdapter.hasExactAlarmPermission();
    final isSubscription = plan.targetType == ReminderTargetType.subscription;

    await _pluginAdapter.zonedSchedule(
      id: plan.notificationId,
      title: title,
      body: body,
      scheduledDate: scheduledTz,
      useExactAlarm: useExactAlarm,
      channelId: isSubscription ? subscriptionChannelId : claimChannelId,
      channelName: isSubscription ? subscriptionChannelName : claimChannelName,
      channelDescription: isSubscription ? subscriptionChannelDescription : claimChannelDescription,
      payload: payload,
    );

    await _database.remindersDao.upsertReminderLog(
      ReminderLogsCompanion.insert(
        id: _idGenerator(),
        notificationId: plan.notificationId,
        targetType: plan.targetType,
        targetId: plan.targetId,
        reminderKind: plan.kind,
        offsetDays: plan.offsetDays,
        cycleAnchorAt: toUtcCalendarDate(plan.cycleAnchorDateUtc.toUtc()).millisecondsSinceEpoch,
        scheduledAt: scheduledTz.toUtc().millisecondsSinceEpoch,
        status: const Value(ReminderLogStatus.scheduled),
        createdAt: nowUtc.millisecondsSinceEpoch,
      ),
    );
  }

  Future<List<({ScheduledReminderPlan plan, String targetLabel})>> _buildDesiredReminderEntries({
    required LocalWallTime nowLocal,
    required DateTime todayUtc,
  }) async {
    final entries = <({ScheduledReminderPlan plan, String targetLabel})>[];

    final subscriptionRows = await _database.subscriptionsDao.getAllSubscriptions();
    for (final sub in subscriptionRows) {
      if (sub.status == SubscriptionStatus.cancelled) {
        continue;
      }

      final DateTime anchorDateUtc;
      final ReminderKind kind;
      if (sub.isTrial && sub.trialEndsAt != null) {
        anchorDateUtc = toUtcCalendarDate(
          DateTime.fromMillisecondsSinceEpoch(sub.trialEndsAt!, isUtc: true),
        );
        kind = ReminderKind.subscriptionTrialEnd;
      } else {
        final rawNext = toUtcCalendarDate(
          DateTime.fromMillisecondsSinceEpoch(sub.nextBillingAt, isUtc: true),
        );
        anchorDateUtc = _rollForwardOnOrAfter(
          nextBillingDateUtc: rawNext,
          todayUtc: todayUtc,
          cycle: sub.billingCycle,
          anchorDayOfMonth: sub.anchorDayOfMonth,
          customCycleDays: sub.customCycleDays,
        );
        kind = ReminderKind.subscriptionRenewal;
      }

      final sortedOffsets = sub.remindDaysJson.where((d) => d >= 0).toSet().toList()
        ..sort((a, b) => b.compareTo(a));

      for (final offsetDays in sortedOffsets) {
        final fireDateUtc = DateTime.utc(
          anchorDateUtc.year,
          anchorDateUtc.month,
          anchorDateUtc.day - offsetDays,
        );
        final fireAtLocal = LocalWallTime(
          year: fireDateUtc.year,
          month: fireDateUtc.month,
          day: fireDateUtc.day,
          hour: sub.reminderHour,
          minute: sub.reminderMinute,
        );
        if (fireAtLocal.isAtOrBefore(nowLocal)) {
          continue;
        }

        final plan = ScheduledReminderPlan(
          notificationId: computeNotificationId(
            targetType: ReminderTargetType.subscription,
            targetId: sub.id,
            kind: kind,
            cycleAnchorDateUtc: anchorDateUtc,
            offsetDays: offsetDays,
          ),
          targetType: ReminderTargetType.subscription,
          targetId: sub.id,
          kind: kind,
          offsetDays: offsetDays,
          cycleAnchorDateUtc: anchorDateUtc,
          fireAtLocal: fireAtLocal,
        );
        entries.add((plan: plan, targetLabel: sub.name));
      }
    }

    final projectRows = await _database.claimsDao.getAllProjects();
    for (final project in projectRows) {
      if (project.status == ProjectStatus.reimbursed) {
        continue;
      }

      if ((project.status == ProjectStatus.draft || project.status == ProjectStatus.pending) &&
          project.deadlineAt != null) {
        final deadlineUtc = toUtcCalendarDate(
          DateTime.fromMillisecondsSinceEpoch(project.deadlineAt!, isUtc: true),
        );
        final fireDateUtc = DateTime.utc(
          deadlineUtc.year,
          deadlineUtc.month,
          deadlineUtc.day - project.deadlineRemindDays,
        );
        final fireAtLocal = LocalWallTime(
          year: fireDateUtc.year,
          month: fireDateUtc.month,
          day: fireDateUtc.day,
          hour: _defaultProjectReminderHour,
          minute: _defaultProjectReminderMinute,
        );
        if (fireAtLocal.isAfter(nowLocal)) {
          final plan = ScheduledReminderPlan(
            notificationId: computeNotificationId(
              targetType: ReminderTargetType.project,
              targetId: project.id,
              kind: ReminderKind.projectDeadline,
              cycleAnchorDateUtc: deadlineUtc,
              offsetDays: project.deadlineRemindDays,
            ),
            targetType: ReminderTargetType.project,
            targetId: project.id,
            kind: ReminderKind.projectDeadline,
            offsetDays: project.deadlineRemindDays,
            cycleAnchorDateUtc: deadlineUtc,
            fireAtLocal: fireAtLocal,
          );
          entries.add((plan: plan, targetLabel: project.title));
        }
      } else if (project.status == ProjectStatus.submitted && project.submittedAt != null) {
        final submittedDateUtc = toUtcCalendarDate(
          DateTime.fromMillisecondsSinceEpoch(project.submittedAt!, isUtc: true),
        );
        final fireDateUtc = DateTime.utc(
          submittedDateUtc.year,
          submittedDateUtc.month,
          submittedDateUtc.day + project.unpaidFollowUpDays,
        );
        final fireAtLocal = LocalWallTime(
          year: fireDateUtc.year,
          month: fireDateUtc.month,
          day: fireDateUtc.day,
          hour: _defaultProjectReminderHour,
          minute: _defaultProjectReminderMinute,
        );
        if (fireAtLocal.isAfter(nowLocal)) {
          final plan = ScheduledReminderPlan(
            notificationId: computeNotificationId(
              targetType: ReminderTargetType.project,
              targetId: project.id,
              kind: ReminderKind.projectUnpaidFollowup,
              cycleAnchorDateUtc: submittedDateUtc,
              offsetDays: project.unpaidFollowUpDays,
            ),
            targetType: ReminderTargetType.project,
            targetId: project.id,
            kind: ReminderKind.projectUnpaidFollowup,
            offsetDays: project.unpaidFollowUpDays,
            cycleAnchorDateUtc: submittedDateUtc,
            fireAtLocal: fireAtLocal,
          );
          entries.add((plan: plan, targetLabel: project.title));
        }
      }
    }

    return entries;
  }

  /// Deterministic FNV-1a positive 31-bit notification ID (`1..0x7FFFFFFF`)
  /// matching `docs/DOMAIN_CONTRACTS.md` §3.4.
  static int computeNotificationId({
    required ReminderTargetType targetType,
    required String targetId,
    required ReminderKind kind,
    required DateTime cycleAnchorDateUtc,
    required int offsetDays,
  }) {
    final anchorMs = toUtcCalendarDate(cycleAnchorDateUtc.toUtc()).millisecondsSinceEpoch;
    final key = '${targetType.dbValue}|$targetId|${kind.dbValue}|$anchorMs|$offsetDays';
    var hash = 0x811c9dc5;
    for (final byte in utf8.encode(key)) {
      hash ^= byte;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    final positive = hash & 0x7FFFFFFF;
    return positive == 0 ? 1 : positive;
  }

  static bool _isLeapYear(int year) => (year % 4 == 0 && year % 100 != 0) || (year % 400 == 0);

  static int _daysInMonth(int year, int month) => switch (month) {
    1 || 3 || 5 || 7 || 8 || 10 || 12 => 31,
    4 || 6 || 9 || 11 => 30,
    2 => _isLeapYear(year) ? 29 : 28,
    _ => throw ArgumentError.value(month, 'month', 'Must be in 1..12.'),
  };

  static DateTime _advanceMonthsClamped(DateTime dateUtc, int monthsToAdd, int anchorDay) {
    final totalMonths = (dateUtc.year * 12 + (dateUtc.month - 1)) + monthsToAdd;
    final nextYear = totalMonths ~/ 12;
    final nextMonth = (totalMonths % 12) + 1;
    final maxDay = _daysInMonth(nextYear, nextMonth);
    final clampedDay = anchorDay <= maxDay ? anchorDay : maxDay;
    return DateTime.utc(nextYear, nextMonth, clampedDay);
  }

  static DateTime _rollForwardOnOrAfter({
    required DateTime nextBillingDateUtc,
    required DateTime todayUtc,
    required BillingCycle cycle,
    required int anchorDayOfMonth,
    int? customCycleDays,
  }) {
    var candidate = toUtcCalendarDate(nextBillingDateUtc);
    while (candidate.isBefore(todayUtc)) {
      candidate = switch (cycle) {
        BillingCycle.weekly => DateTime.utc(candidate.year, candidate.month, candidate.day + 7),
        BillingCycle.monthly => _advanceMonthsClamped(candidate, 1, anchorDayOfMonth),
        BillingCycle.quarterly => _advanceMonthsClamped(candidate, 3, anchorDayOfMonth),
        BillingCycle.yearly => _advanceMonthsClamped(candidate, 12, anchorDayOfMonth),
        BillingCycle.customDays => DateTime.utc(
          candidate.year,
          candidate.month,
          candidate.day + (customCycleDays ?? 30),
        ),
      };
    }
    return candidate;
  }

  static ({String title, String body}) _defaultReminderMessage(
    ScheduledReminderPlan plan,
    String targetLabel,
  ) {
    final anchor = plan.cycleAnchorDateUtc;
    final dateStr =
        '${anchor.year.toString().padLeft(4, '0')}-'
        '${anchor.month.toString().padLeft(2, '0')}-'
        '${anchor.day.toString().padLeft(2, '0')}';

    return switch (plan.kind) {
      ReminderKind.subscriptionTrialEnd => (
        title: targetLabel,
        body: 'Free trial ends $dateStr (${plan.offsetDays}d notice)',
      ),
      ReminderKind.subscriptionRenewal => (
        title: targetLabel,
        body: 'Subscription renews $dateStr (${plan.offsetDays}d notice)',
      ),
      ReminderKind.projectDeadline => (
        title: targetLabel,
        body: 'Reimbursement deadline $dateStr (${plan.offsetDays}d notice)',
      ),
      ReminderKind.projectUnpaidFollowup => (
        title: targetLabel,
        body: 'Submitted reimbursement follow-up (${plan.offsetDays}d since $dateStr)',
      ),
    };
  }
}
