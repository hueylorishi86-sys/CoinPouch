import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../domain/backup_reminder_state.dart';

/// Offline persistence contract for encrypted backup reminder timestamps.
abstract interface class BackupReminderStorage {
  Future<BackupReminderRecord?> read();

  Future<void> write(BackupReminderRecord record);

  Future<void> clear();
}

/// Local file-backed [BackupReminderStorage] storing `backup_reminder_v1.json`
/// inside [getApplicationSupportDirectory].
final class FileBackupReminderStorage implements BackupReminderStorage {
  FileBackupReminderStorage({
    Future<Directory> Function()? directoryProvider,
  }) : _directoryProvider = directoryProvider ?? getApplicationSupportDirectory;

  static const String fileName = 'backup_reminder_v1.json';

  final Future<Directory> Function() _directoryProvider;

  Future<File> _resolveFile() async {
    final dir = await _directoryProvider();
    return File(p.join(dir.path, fileName));
  }

  @override
  Future<BackupReminderRecord?> read() async {
    final File file;
    try {
      file = await _resolveFile();
    } catch (_) {
      // Directory unavailable (e.g. MissingPluginException in headless widget
      // tests without storage override): return null so isLoaded stays false
      // and shouldShow stays false.
      return null;
    }

    try {
      if (!await file.exists()) {
        // Directory resolved cleanly and no record exists yet (fresh install).
        return const BackupReminderRecord();
      }
      final raw = (await file.readAsString()).trim();
      if (raw.isEmpty) {
        return const BackupReminderRecord();
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return const BackupReminderRecord();
      }
      return BackupReminderRecord.fromJson(decoded);
    } catch (_) {
      return const BackupReminderRecord();
    }
  }

  @override
  Future<void> write(BackupReminderRecord record) async {
    try {
      final file = await _resolveFile();
      final parent = file.parent;
      if (!await parent.exists()) {
        await parent.create(recursive: true);
      }
      await file.writeAsString(jsonEncode(record.toJson()), flush: true);
    } catch (_) {
      // Never block user interaction if local preference persistence fails.
    }
  }

  @override
  Future<void> clear() async {
    try {
      final file = await _resolveFile();
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Ignore cleanup errors.
    }
  }
}

/// Fast deterministic in-memory [BackupReminderStorage] for unit & widget tests.
final class InMemoryBackupReminderStorage implements BackupReminderStorage {
  InMemoryBackupReminderStorage({
    BackupReminderRecord? initialRecord = const BackupReminderRecord(),
  }) : _record = initialRecord;

  BackupReminderRecord? _record;

  /// Synchronous snapshot helper for deterministic test assertions.
  BackupReminderRecord? get recordSync => _record;

  @override
  Future<BackupReminderRecord?> read() async => _record;

  @override
  Future<void> write(BackupReminderRecord record) async {
    _record = record;
  }

  @override
  Future<void> clear() async {
    _record = null;
  }
}

/// Injectable UTC clock for deterministic backup reminder threshold checks.
final backupReminderClockProvider = Provider<DateTime Function()>(
  (ref) => () => DateTime.now().toUtc(),
);

/// Injectable offline storage provider for [BackupReminderController].
final backupReminderStorageProvider = Provider<BackupReminderStorage>(
  (ref) => FileBackupReminderStorage(),
);

/// Reactive controller managing encrypted backup reminder visibility and
/// snooze/backup persistence.
class BackupReminderController extends Notifier<BackupReminderState> {
  int _revision = 0;
  Future<void>? _hydrationFuture;

  @override
  BackupReminderState build() {
    _revision = 0;
    final storage = ref.watch(backupReminderStorageProvider);
    _hydrationFuture = _hydrate(storage, expectedRevision: _revision);
    unawaited(_hydrationFuture);
    return const BackupReminderState();
  }

  /// Waits for initial storage hydration to complete (useful in tests).
  Future<void> ensureLoaded() => _hydrationFuture ?? Future<void>.value();

  Future<void> _hydrate(
    BackupReminderStorage storage, {
    required int expectedRevision,
  }) async {
    final record = await storage.read();
    if (!ref.mounted || _revision != expectedRevision || record == null) {
      return;
    }
    final nowUtc = ref.read(backupReminderClockProvider)().toUtc();
    state = BackupReminderState.evaluate(
      isLoaded: true,
      lastBackupAtUtc: record.lastBackupAtUtc,
      dismissedAtUtc: record.dismissedAtUtc,
      nowUtc: nowUtc,
    );
  }

  /// Re-reads persisted backup reminder metadata and re-evaluates against the
  /// current clock.
  Future<void> refresh() async {
    final expectedRevision = ++_revision;
    final record = await ref.read(backupReminderStorageProvider).read();
    if (!ref.mounted || _revision != expectedRevision) {
      return;
    }
    if (record == null) {
      state = const BackupReminderState();
      return;
    }
    final nowUtc = ref.read(backupReminderClockProvider)().toUtc();
    state = BackupReminderState.evaluate(
      isLoaded: true,
      lastBackupAtUtc: record.lastBackupAtUtc,
      dismissedAtUtc: record.dismissedAtUtc,
      nowUtc: nowUtc,
    );
  }

  /// Records a successful encrypted backup at [exportedAtUtc], clears any
  /// snooze timestamp, and updates state immediately.
  Future<void> recordSuccessfulBackup(DateTime exportedAtUtc) async {
    _revision++;
    final nextRecord = BackupReminderRecord(
      lastBackupAtUtc: exportedAtUtc.toUtc(),
      dismissedAtUtc: null,
    );
    final nowUtc = ref.read(backupReminderClockProvider)().toUtc();
    state = BackupReminderState.evaluate(
      isLoaded: true,
      lastBackupAtUtc: nextRecord.lastBackupAtUtc,
      dismissedAtUtc: nextRecord.dismissedAtUtc,
      nowUtc: nowUtc,
    );
    await ref.read(backupReminderStorageProvider).write(nextRecord);
  }

  /// Snoozes the backup reminder for [BackupReminderState.dismissSnoozeDuration]
  /// starting at the current clock time.
  Future<void> dismiss() async {
    _revision++;
    final nowUtc = ref.read(backupReminderClockProvider)().toUtc();
    final nextRecord = BackupReminderRecord(
      lastBackupAtUtc: state.lastBackupAtUtc,
      dismissedAtUtc: nowUtc,
    );
    state = BackupReminderState.evaluate(
      isLoaded: true,
      lastBackupAtUtc: nextRecord.lastBackupAtUtc,
      dismissedAtUtc: nextRecord.dismissedAtUtc,
      nowUtc: nowUtc,
    );
    await ref.read(backupReminderStorageProvider).write(nextRecord);
  }
}

final backupReminderControllerProvider =
    NotifierProvider<BackupReminderController, BackupReminderState>(
      BackupReminderController.new,
    );
