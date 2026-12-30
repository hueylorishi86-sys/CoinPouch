import 'package:drift/drift.dart';

import '../../domain/enums.dart';
import '../app_database.dart';
import '../tables/reminder_logs_table.dart';

part 'reminders_dao.g.dart';

@DriftAccessor(tables: [ReminderLogs])
class RemindersDao extends DatabaseAccessor<AppDatabase> with _$RemindersDaoMixin {
  RemindersDao(super.db);

  /// Idempotently inserts or updates a reminder log keyed by the unique
  /// deduplication index `ux_reminder_dedup` on
  /// `(target_type, target_id, reminder_kind, cycle_anchor_at, offset_days)`.
  Future<void> upsertReminderLog(ReminderLogsCompanion entry) {
    return into(reminderLogs).insert(
      entry,
      onConflict: DoUpdate(
        (_) => ReminderLogsCompanion(
          notificationId: entry.notificationId,
          scheduledAt: entry.scheduledAt,
          triggeredAt: entry.triggeredAt,
          status: entry.status,
        ),
        target: [
          reminderLogs.targetType,
          reminderLogs.targetId,
          reminderLogs.reminderKind,
          reminderLogs.cycleAnchorAt,
          reminderLogs.offsetDays,
        ],
      ),
    );
  }

  Future<List<ReminderLogRow>> getRemindersForTarget(
    ReminderTargetType targetType,
    String targetId,
  ) {
    return (select(reminderLogs)
          ..where(
            (t) => t.targetType.equalsValue(targetType) & t.targetId.equals(targetId),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.scheduledAt)]))
        .get();
  }

  Stream<List<ReminderLogRow>> watchScheduledReminders() {
    return (select(reminderLogs)
          ..where((t) => t.status.equalsValue(ReminderLogStatus.scheduled))
          ..orderBy([(t) => OrderingTerm.asc(t.scheduledAt)]))
        .watch();
  }

  Future<List<ReminderLogRow>> getScheduledReminders() {
    return (select(reminderLogs)
          ..where((t) => t.status.equalsValue(ReminderLogStatus.scheduled))
          ..orderBy([(t) => OrderingTerm.asc(t.scheduledAt)]))
        .get();
  }

  Future<int> updateReminderStatus(
    String id,
    ReminderLogStatus status, {
    int? triggeredAtUtcMs,
  }) {
    return (update(reminderLogs)..where((t) => t.id.equals(id))).write(
      ReminderLogsCompanion(
        status: Value(status),
        triggeredAt: triggeredAtUtcMs != null ? Value(triggeredAtUtcMs) : const Value.absent(),
      ),
    );
  }

  Future<int> cancelRemindersForTarget(
    ReminderTargetType targetType,
    String targetId,
  ) {
    return (update(reminderLogs)..where(
          (t) =>
              t.targetType.equalsValue(targetType) &
              t.targetId.equals(targetId) &
              t.status.equalsValue(ReminderLogStatus.scheduled),
        ))
        .write(
          const ReminderLogsCompanion(status: Value(ReminderLogStatus.cancelled)),
        );
  }

  Future<int> deleteReminderById(String id) =>
      (delete(reminderLogs)..where((t) => t.id.equals(id))).go();
}
