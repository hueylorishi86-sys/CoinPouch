import 'package:flutter/foundation.dart' show immutable;

const Object _unset = Object();

/// Persisted offline snapshot of the user's encrypted backup reminder state.
@immutable
final class BackupReminderRecord {
  const BackupReminderRecord({
    this.lastBackupAtUtc,
    this.dismissedAtUtc,
  });

  final DateTime? lastBackupAtUtc;
  final DateTime? dismissedAtUtc;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'lastBackupAtUtc': lastBackupAtUtc?.toUtc().toIso8601String(),
    'dismissedAtUtc': dismissedAtUtc?.toUtc().toIso8601String(),
  };

  factory BackupReminderRecord.fromJson(Map<String, dynamic> json) {
    DateTime? parseUtc(Object? raw) {
      if (raw is! String || raw.trim().isEmpty) {
        return null;
      }
      return DateTime.tryParse(raw.trim())?.toUtc();
    }

    return BackupReminderRecord(
      lastBackupAtUtc: parseUtc(json['lastBackupAtUtc']),
      dismissedAtUtc: parseUtc(json['dismissedAtUtc']),
    );
  }

  BackupReminderRecord copyWith({
    Object? lastBackupAtUtc = _unset,
    Object? dismissedAtUtc = _unset,
  }) {
    return BackupReminderRecord(
      lastBackupAtUtc: identical(lastBackupAtUtc, _unset)
          ? this.lastBackupAtUtc
          : lastBackupAtUtc as DateTime?,
      dismissedAtUtc: identical(dismissedAtUtc, _unset)
          ? this.dismissedAtUtc
          : dismissedAtUtc as DateTime?,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BackupReminderRecord &&
          other.lastBackupAtUtc == lastBackupAtUtc &&
          other.dismissedAtUtc == dismissedAtUtc;

  @override
  int get hashCode => Object.hash(lastBackupAtUtc, dismissedAtUtc);

  @override
  String toString() =>
      'BackupReminderRecord(lastBackupAtUtc: $lastBackupAtUtc, '
      'dismissedAtUtc: $dismissedAtUtc)';
}

/// Immutable evaluated view-state for the local encrypted backup reminder.
@immutable
final class BackupReminderState {
  const BackupReminderState({
    this.isLoaded = false,
    this.lastBackupAtUtc,
    this.dismissedAtUtc,
    this.shouldShow = false,
    this.daysSinceLastBackup,
  });

  static const Duration overdueThreshold = Duration(days: 30);
  static const Duration dismissSnoozeDuration = Duration(days: 7);

  final bool isLoaded;
  final DateTime? lastBackupAtUtc;
  final DateTime? dismissedAtUtc;
  final bool shouldShow;
  final int? daysSinceLastBackup;

  /// Pure evaluation of whether the encrypted backup reminder should be shown
  /// at [nowUtc].
  static BackupReminderState evaluate({
    required bool isLoaded,
    DateTime? lastBackupAtUtc,
    DateTime? dismissedAtUtc,
    required DateTime nowUtc,
  }) {
    final now = nowUtc.toUtc();
    final lastBackup = lastBackupAtUtc?.toUtc();
    final dismissed = dismissedAtUtc?.toUtc();

    final int? daysSinceLastBackup;
    if (lastBackup == null) {
      daysSinceLastBackup = null;
    } else {
      final rawDays = now.difference(lastBackup).inDays;
      daysSinceLastBackup = rawDays < 0 ? 0 : rawDays;
    }

    final bool shouldShow;
    if (!isLoaded) {
      shouldShow = false;
    } else if (dismissed != null &&
        !now.isBefore(dismissed) &&
        now.difference(dismissed) < dismissSnoozeDuration) {
      shouldShow = false;
    } else if (lastBackup == null) {
      shouldShow = true;
    } else if (now.difference(lastBackup) >= overdueThreshold) {
      shouldShow = true;
    } else {
      shouldShow = false;
    }

    return BackupReminderState(
      isLoaded: isLoaded,
      lastBackupAtUtc: lastBackup,
      dismissedAtUtc: dismissed,
      shouldShow: shouldShow,
      daysSinceLastBackup: daysSinceLastBackup,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BackupReminderState &&
          other.isLoaded == isLoaded &&
          other.lastBackupAtUtc == lastBackupAtUtc &&
          other.dismissedAtUtc == dismissedAtUtc &&
          other.shouldShow == shouldShow &&
          other.daysSinceLastBackup == daysSinceLastBackup;

  @override
  int get hashCode => Object.hash(
    isLoaded,
    lastBackupAtUtc,
    dismissedAtUtc,
    shouldShow,
    daysSinceLastBackup,
  );

  @override
  String toString() =>
      'BackupReminderState(isLoaded: $isLoaded, '
      'lastBackupAtUtc: $lastBackupAtUtc, dismissedAtUtc: $dismissedAtUtc, '
      'shouldShow: $shouldShow, daysSinceLastBackup: $daysSinceLastBackup)';
}
