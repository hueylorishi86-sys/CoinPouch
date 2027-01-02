import 'dart:io';

import 'package:coinpouch/features/settings/domain/backup_reminder_state.dart';
import 'package:coinpouch/features/settings/presentation/backup_reminder_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BackupReminderState.evaluate', () {
    final now = DateTime.utc(2027, 2, 15, 12, 0);

    test('stays hidden when not loaded', () {
      final state = BackupReminderState.evaluate(
        isLoaded: false,
        lastBackupAtUtc: null,
        dismissedAtUtc: null,
        nowUtc: now,
      );

      expect(state.isLoaded, isFalse);
      expect(state.shouldShow, isFalse);
      expect(state.daysSinceLastBackup, isNull);
    });

    test('triggers when loaded and never backed up', () {
      final state = BackupReminderState.evaluate(
        isLoaded: true,
        lastBackupAtUtc: null,
        dismissedAtUtc: null,
        nowUtc: now,
      );

      expect(state.isLoaded, isTrue);
      expect(state.shouldShow, isTrue);
      expect(state.daysSinceLastBackup, isNull);
    });

    test('does not trigger at 29 days since last backup', () {
      final lastBackup = now.subtract(const Duration(days: 29));
      final state = BackupReminderState.evaluate(
        isLoaded: true,
        lastBackupAtUtc: lastBackup,
        dismissedAtUtc: null,
        nowUtc: now,
      );

      expect(state.shouldShow, isFalse);
      expect(state.daysSinceLastBackup, 29);
    });

    test('triggers at exactly 30 days since last backup', () {
      final lastBackup = now.subtract(const Duration(days: 30));
      final state = BackupReminderState.evaluate(
        isLoaded: true,
        lastBackupAtUtc: lastBackup,
        dismissedAtUtc: null,
        nowUtc: now,
      );

      expect(state.shouldShow, isTrue);
      expect(state.daysSinceLastBackup, 30);
    });

    test('snoozes for 6d23h after dismiss and re-triggers at 7d', () {
      final dismissedAt = DateTime.utc(2027, 2, 1, 10, 0);

      final snoozed = BackupReminderState.evaluate(
        isLoaded: true,
        lastBackupAtUtc: null,
        dismissedAtUtc: dismissedAt,
        nowUtc: dismissedAt.add(const Duration(days: 6, hours: 23)),
      );
      expect(snoozed.shouldShow, isFalse);

      final retriggered = BackupReminderState.evaluate(
        isLoaded: true,
        lastBackupAtUtc: null,
        dismissedAtUtc: dismissedAt,
        nowUtc: dismissedAt.add(const Duration(days: 7)),
      );
      expect(retriggered.shouldShow, isTrue);
    });

    test('clamps negative daysSinceLastBackup to 0 when clock is behind', () {
      final futureBackup = now.add(const Duration(days: 2));
      final state = BackupReminderState.evaluate(
        isLoaded: true,
        lastBackupAtUtc: futureBackup,
        dismissedAtUtc: null,
        nowUtc: now,
      );

      expect(state.shouldShow, isFalse);
      expect(state.daysSinceLastBackup, 0);
    });
  });

  group('BackupReminderRecord', () {
    test('serializes, deserializes, copies, and compares by value', () {
      final lastBackup = DateTime.utc(2027, 1, 10, 8, 30);
      final dismissed = DateTime.utc(2027, 2, 12, 9, 15);
      final original = BackupReminderRecord(
        lastBackupAtUtc: lastBackup,
        dismissedAtUtc: dismissed,
      );

      final roundTripped = BackupReminderRecord.fromJson(original.toJson());
      expect(roundTripped, equals(original));
      expect(roundTripped.hashCode, equals(original.hashCode));

      final clearedDismiss = original.copyWith(dismissedAtUtc: null);
      expect(clearedDismiss.lastBackupAtUtc, equals(lastBackup));
      expect(clearedDismiss.dismissedAtUtc, isNull);
    });
  });

  group('BackupReminderController', () {
    test('hydrates fresh install and triggers reminder', () async {
      final now = DateTime.utc(2027, 3, 1, 12, 0);
      final storage = InMemoryBackupReminderStorage();
      final container = ProviderContainer(
        overrides: [
          backupReminderStorageProvider.overrideWithValue(storage),
          backupReminderClockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(container.dispose);

      // Initial synchronous state before hydration completes.
      expect(container.read(backupReminderControllerProvider).isLoaded, isFalse);
      expect(
        container.read(backupReminderControllerProvider).shouldShow,
        isFalse,
      );

      await container.read(backupReminderControllerProvider.notifier).refresh();

      final loaded = container.read(backupReminderControllerProvider);
      expect(loaded.isLoaded, isTrue);
      expect(loaded.shouldShow, isTrue);
      expect(loaded.daysSinceLastBackup, isNull);
    });

    test('stays hidden when storage returns null (unavailable directory)', () async {
      final now = DateTime.utc(2027, 3, 1, 12, 0);
      final storage = InMemoryBackupReminderStorage(initialRecord: null);
      final container = ProviderContainer(
        overrides: [
          backupReminderStorageProvider.overrideWithValue(storage),
          backupReminderClockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(container.dispose);

      await container.read(backupReminderControllerProvider.notifier).refresh();

      final state = container.read(backupReminderControllerProvider);
      expect(state.isLoaded, isFalse);
      expect(state.shouldShow, isFalse);
    });

    test(
      'dismiss snoozes for 6d23h and re-triggers at 7d on refresh',
      () async {
        var now = DateTime.utc(2027, 3, 1, 12, 0);
        final storage = InMemoryBackupReminderStorage();
        final container = ProviderContainer(
          overrides: [
            backupReminderStorageProvider.overrideWithValue(storage),
            backupReminderClockProvider.overrideWithValue(() => now),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(
          backupReminderControllerProvider.notifier,
        );
        await notifier.refresh();
        expect(
          container.read(backupReminderControllerProvider).shouldShow,
          isTrue,
        );

        await notifier.dismiss();
        expect(
          container.read(backupReminderControllerProvider).shouldShow,
          isFalse,
        );
        expect(storage.recordSync?.dismissedAtUtc, equals(now));

        // 6 days 23 hours later: still snoozed.
        now = now.add(const Duration(days: 6, hours: 23));
        await notifier.refresh();
        expect(
          container.read(backupReminderControllerProvider).shouldShow,
          isFalse,
        );

        // 7 days total: reminder re-triggers.
        now = now.add(const Duration(hours: 1));
        await notifier.refresh();
        expect(
          container.read(backupReminderControllerProvider).shouldShow,
          isTrue,
        );
      },
    );

    test(
      'recordSuccessfulBackup clears dismiss, persists, hides for 29d, and re-triggers at 30d',
      () async {
        var now = DateTime.utc(2027, 3, 1, 12, 0);
        final storage = InMemoryBackupReminderStorage(
          initialRecord: BackupReminderRecord(
            lastBackupAtUtc: DateTime.utc(2027, 1, 1, 0, 0),
            dismissedAtUtc: DateTime.utc(2027, 2, 28, 12, 0),
          ),
        );
        final container = ProviderContainer(
          overrides: [
            backupReminderStorageProvider.overrideWithValue(storage),
            backupReminderClockProvider.overrideWithValue(() => now),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(
          backupReminderControllerProvider.notifier,
        );
        await notifier.recordSuccessfulBackup(now);

        final afterBackup = container.read(backupReminderControllerProvider);
        expect(afterBackup.isLoaded, isTrue);
        expect(afterBackup.shouldShow, isFalse);
        expect(afterBackup.lastBackupAtUtc, equals(now));
        expect(afterBackup.dismissedAtUtc, isNull);
        expect(afterBackup.daysSinceLastBackup, 0);
        expect(storage.recordSync?.lastBackupAtUtc, equals(now));
        expect(storage.recordSync?.dismissedAtUtc, isNull);

        // 29 days later: still hidden.
        now = now.add(const Duration(days: 29));
        await notifier.refresh();
        final day29 = container.read(backupReminderControllerProvider);
        expect(day29.shouldShow, isFalse);
        expect(day29.daysSinceLastBackup, 29);

        // 30 days later: re-triggers.
        now = now.add(const Duration(days: 1));
        await notifier.refresh();
        final day30 = container.read(backupReminderControllerProvider);
        expect(day30.shouldShow, isTrue);
        expect(day30.daysSinceLastBackup, 30);
      },
    );
  });

  group('FileBackupReminderStorage', () {
    test(
      'returns empty record on fresh dir, round-trips write/read, and resets after clear',
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'coinpouch_backup_reminder_test_',
        );
        addTearDown(() async {
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        });

        final storage = FileBackupReminderStorage(
          directoryProvider: () async => tempDir,
        );

        // Fresh directory without file -> non-null empty record (fresh install).
        final initial = await storage.read();
        expect(initial, equals(const BackupReminderRecord()));

        final record = BackupReminderRecord(
          lastBackupAtUtc: DateTime.utc(2027, 4, 5, 14, 22, 33),
          dismissedAtUtc: DateTime.utc(2027, 5, 6, 7, 8, 9),
        );
        await storage.write(record);

        final loaded = await storage.read();
        expect(loaded, equals(record));

        await storage.clear();
        final afterClear = await storage.read();
        expect(afterClear, equals(const BackupReminderRecord()));
      },
    );

    test('returns null when directoryProvider throws', () async {
      final storage = FileBackupReminderStorage(
        directoryProvider: () async => throw StateError('no platform channel'),
      );

      final result = await storage.read();
      expect(result, isNull);
    });
  });
}
