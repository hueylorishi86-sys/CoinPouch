import 'package:flutter/foundation.dart' show immutable;

import 'enums.dart';

/// Timezone-naive local wall-clock instant for scheduling user-facing reminders
/// consistently across time zones and DST transitions.
@immutable
final class LocalWallTime implements Comparable<LocalWallTime> {
  const LocalWallTime({
    required this.year,
    required this.month,
    required this.day,
    required this.hour,
    required this.minute,
  });

  final int year;
  final int month;
  final int day;
  final int hour;
  final int minute;

  @override
  int compareTo(LocalWallTime other) {
    final byYear = year.compareTo(other.year);
    if (byYear != 0) return byYear;
    final byMonth = month.compareTo(other.month);
    if (byMonth != 0) return byMonth;
    final byDay = day.compareTo(other.day);
    if (byDay != 0) return byDay;
    final byHour = hour.compareTo(other.hour);
    if (byHour != 0) return byHour;
    return minute.compareTo(other.minute);
  }

  /// Lexicographical comparison against another local wall-clock instant.
  bool isAfter(LocalWallTime other) => compareTo(other) > 0;

  bool isAtOrBefore(LocalWallTime other) => compareTo(other) <= 0;

  bool isBefore(LocalWallTime other) => compareTo(other) < 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LocalWallTime &&
          other.year == year &&
          other.month == month &&
          other.day == day &&
          other.hour == hour &&
          other.minute == minute;

  @override
  int get hashCode => Object.hash(year, month, day, hour, minute);

  @override
  String toString() {
    final y = year.toString().padLeft(4, '0');
    final m = month.toString().padLeft(2, '0');
    final d = day.toString().padLeft(2, '0');
    final h = hour.toString().padLeft(2, '0');
    final min = minute.toString().padLeft(2, '0');
    return '$y-$m-$d $h:$min';
  }
}

/// Pure scheduled local notification plan shared between `RenewalScheduler`
/// (subscriptions/claims) and `NotificationSchedulerPort` (platform alerts).
@immutable
final class ScheduledReminderPlan {
  const ScheduledReminderPlan({
    required this.notificationId,
    required this.targetType,
    required this.targetId,
    required this.kind,
    required this.offsetDays,
    required this.cycleAnchorDateUtc,
    required this.fireAtLocal,
  });

  /// Deterministic FNV-1a positive 31-bit int (`1..0x7FFFFFFF`) computed from:
  /// `'$targetType|$targetId|$kind|${cycleAnchorDateUtc.millisecondsSinceEpoch}|$offsetDays'`
  final int notificationId;
  final ReminderTargetType targetType;
  final String targetId;
  final ReminderKind kind;
  final int offsetDays;
  final DateTime cycleAnchorDateUtc;
  final LocalWallTime fireAtLocal;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScheduledReminderPlan &&
          other.notificationId == notificationId &&
          other.targetType == targetType &&
          other.targetId == targetId &&
          other.kind == kind &&
          other.offsetDays == offsetDays &&
          other.cycleAnchorDateUtc == cycleAnchorDateUtc &&
          other.fireAtLocal == fireAtLocal;

  @override
  int get hashCode => Object.hash(
    notificationId,
    targetType,
    targetId,
    kind,
    offsetDays,
    cycleAnchorDateUtc,
    fireAtLocal,
  );

  @override
  String toString() =>
      'ScheduledReminderPlan(id: $notificationId, ${targetType.dbValue}/$targetId, ${kind.dbValue}, offset: $offsetDays, fireAt: $fireAtLocal)';
}
