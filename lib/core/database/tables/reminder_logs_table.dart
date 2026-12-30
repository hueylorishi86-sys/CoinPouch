import 'package:drift/drift.dart';

import '../converters/enum_converters.dart';

@DataClassName('ReminderLogRow')
@TableIndex(
  name: 'idx_reminder_status_scheduled',
  columns: {#status, #scheduledAt},
)
@TableIndex(
  name: 'idx_reminder_target',
  columns: {#targetType, #targetId},
)
class ReminderLogs extends Table {
  @override
  String get tableName => 'reminder_logs';

  TextColumn get id => text().withLength(min: 36, max: 36)();

  /// Deterministic positive 31-bit integer passed to flutter_local_notifications.
  IntColumn get notificationId => integer()();

  TextColumn get targetType => text().map(const ReminderTargetTypeConverter())();

  TextColumn get targetId => text().withLength(min: 36, max: 36)();

  TextColumn get reminderKind => text().map(const ReminderKindConverter())();

  /// Days before target anchor (>=0 for advance alerts; positive follow-up days for unpaid).
  IntColumn get offsetDays => integer()();

  /// UTC midnight epoch_ms of the billing/trial/deadline/submitted date.
  IntColumn get cycleAnchorAt => integer()();

  /// UTC instant epoch_ms when OS notification is scheduled to fire.
  IntColumn get scheduledAt => integer()();

  /// UTC instant epoch_ms when delivered or acknowledged.
  IntColumn get triggeredAt => integer().nullable()();

  TextColumn get status =>
      text().withDefault(const Constant('scheduled')).map(const ReminderLogStatusConverter())();

  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
    'CHECK (notification_id > 0)',
    "CHECK (target_type IN ('subscription', 'project'))",
    "CHECK (reminder_kind IN ('subscription_renewal', 'subscription_trial_end', 'project_deadline', 'project_unpaid_followup'))",
    "CHECK (status IN ('scheduled', 'sent', 'dismissed', 'cancelled'))",
  ];
}
