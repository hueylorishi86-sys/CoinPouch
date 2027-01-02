/// Riverpod 3.x providers and offline persistence for CoinPouch Monthly Goals
/// (`月度目标`).
library;

import 'dart:async' show unawaited;
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/database/app_database.dart';
import '../../piggy_bank/data/piggy_bank_repository_impl.dart'
    show mapSavingsJarEntryRow;
import '../../piggy_bank/domain/piggy_bank_models.dart';
import '../../settings/presentation/backup_reminder_provider.dart';
import '../domain/monthly_goals_service.dart';
import 'ledger_providers.dart';
import 'v3_insights_providers.dart';

export '../domain/monthly_goals_service.dart';

/// Offline persistence contract for user-configured monthly goal definitions.
abstract interface class MonthlyGoalConfigStorage {
  Future<List<MonthlyGoalDefinition>?> read();

  Future<void> write(List<MonthlyGoalDefinition> definitions);

  Future<void> clear();
}

/// Local file-backed [MonthlyGoalConfigStorage] storing
/// `monthly_goals_config_v1.json` inside [getApplicationSupportDirectory].
final class FileMonthlyGoalConfigStorage implements MonthlyGoalConfigStorage {
  FileMonthlyGoalConfigStorage({
    Future<Directory> Function()? directoryProvider,
  }) : _directoryProvider = directoryProvider ?? getApplicationSupportDirectory;

  static const String fileName = 'monthly_goals_config_v1.json';

  final Future<Directory> Function() _directoryProvider;

  Future<File> _resolveFile() async {
    final dir = await _directoryProvider();
    return File(p.join(dir.path, fileName));
  }

  @override
  Future<List<MonthlyGoalDefinition>?> read() async {
    final File file;
    try {
      file = await _resolveFile();
    } catch (_) {
      // Directory unavailable (e.g. MissingPluginException in headless tests):
      // return null cleanly so defaults stay active.
      return null;
    }

    try {
      if (!await file.exists()) {
        return null;
      }
      final raw = (await file.readAsString()).trim();
      if (raw.isEmpty) {
        return null;
      }
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return null;
      }
      final parsed = <MonthlyGoalDefinition>[];
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          parsed.add(MonthlyGoalDefinition.fromJson(item));
        } else if (item is Map) {
          parsed.add(
            MonthlyGoalDefinition.fromJson(
              item.map((k, v) => MapEntry(k.toString(), v)),
            ),
          );
        }
      }
      return parsed.isEmpty
          ? null
          : List<MonthlyGoalDefinition>.unmodifiable(parsed);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(List<MonthlyGoalDefinition> definitions) async {
    try {
      final file = await _resolveFile();
      final parent = file.parent;
      if (!await parent.exists()) {
        await parent.create(recursive: true);
      }
      final payload = jsonEncode(
        definitions.map((d) => d.toJson()).toList(growable: false),
      );
      await file.writeAsString(payload, flush: true);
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

/// Fast deterministic in-memory [MonthlyGoalConfigStorage] for unit & widget
/// tests.
final class InMemoryMonthlyGoalConfigStorage
    implements MonthlyGoalConfigStorage {
  InMemoryMonthlyGoalConfigStorage({
    List<MonthlyGoalDefinition>? initialDefinitions,
  }) : _definitions = initialDefinitions == null
           ? null
           : List<MonthlyGoalDefinition>.unmodifiable(initialDefinitions);

  List<MonthlyGoalDefinition>? _definitions;

  /// Synchronous snapshot helper for deterministic test assertions.
  List<MonthlyGoalDefinition>? get definitionsSync => _definitions;

  @override
  Future<List<MonthlyGoalDefinition>?> read() async => _definitions;

  @override
  Future<void> write(List<MonthlyGoalDefinition> definitions) async {
    _definitions = List<MonthlyGoalDefinition>.unmodifiable(definitions);
  }

  @override
  Future<void> clear() async {
    _definitions = null;
  }
}

/// Injectable offline storage provider for [MonthlyGoalConfigController].
final monthlyGoalConfigStorageProvider = Provider<MonthlyGoalConfigStorage>(
  (ref) => FileMonthlyGoalConfigStorage(),
);

/// Reactive controller managing the user's monthly goal definitions.
class MonthlyGoalConfigController extends Notifier<List<MonthlyGoalDefinition>> {
  int _revision = 0;

  @override
  List<MonthlyGoalDefinition> build() {
    _revision = 0;
    final storage = ref.watch(monthlyGoalConfigStorageProvider);
    unawaited(_hydrate(storage, expectedRevision: _revision));
    return List<MonthlyGoalDefinition>.unmodifiable(
      kDefaultMonthlyGoalDefinitions,
    );
  }

  Future<void> _hydrate(
    MonthlyGoalConfigStorage storage, {
    required int expectedRevision,
  }) async {
    final stored = await storage.read();
    if (!ref.mounted ||
        _revision != expectedRevision ||
        stored == null ||
        stored.isEmpty) {
      return;
    }
    state = List<MonthlyGoalDefinition>.unmodifiable(stored);
  }

  /// Toggles whether goal [id] is enabled and persists the updated list.
  Future<void> toggleGoal(String id, bool enabled) async {
    _revision++;
    final next = List<MonthlyGoalDefinition>.unmodifiable(<MonthlyGoalDefinition>[
      for (final def in state)
        if (def.id == id) def.copyWith(enabled: enabled) else def,
    ]);
    state = next;
    await ref.read(monthlyGoalConfigStorageProvider).write(next);
  }

  /// Updates the integer target of goal [id] (clamped to `>= 1`) and persists
  /// the updated list.
  Future<void> updateTarget(String id, int newTarget) async {
    _revision++;
    final clamped = newTarget < 1 ? 1 : newTarget;
    final next = List<MonthlyGoalDefinition>.unmodifiable(<MonthlyGoalDefinition>[
      for (final def in state)
        if (def.id == id) def.copyWith(targetValue: clamped) else def,
    ]);
    state = next;
    await ref.read(monthlyGoalConfigStorageProvider).write(next);
  }

  /// Restores [kDefaultMonthlyGoalDefinitions] and persists them.
  Future<void> resetDefaults() async {
    _revision++;
    final next = List<MonthlyGoalDefinition>.unmodifiable(
      kDefaultMonthlyGoalDefinitions,
    );
    state = next;
    await ref.read(monthlyGoalConfigStorageProvider).write(next);
  }
}

final monthlyGoalConfigProvider =
    NotifierProvider<MonthlyGoalConfigController, List<MonthlyGoalDefinition>>(
      MonthlyGoalConfigController.new,
    );

/// Reactive stream of all savings jar entries from Drift, mapped to domain
/// [SavingsJarEntry] models. Overridable in tests.
final allSavingsJarEntriesProvider = StreamProvider<List<SavingsJarEntry>>((
  ref,
) {
  final db = ref.watch(appDatabaseProvider);
  return db.piggyBankDao.watchAllEntries().map(
    (rows) => List<SavingsJarEntry>.unmodifiable(
      rows.map(mapSavingsJarEntryRow),
    ),
  );
});

/// Reactive [MonthlyGoalsSummary] provider keyed by `({int year, int month})`.
///
/// Combines:
/// - `ledgerMonthTransactionsProvider(key)` (required for loading/error state)
/// - `radarCalendarMonthProvider(key)` (best-effort fallback `0` if loading/error)
/// - `backupReminderControllerProvider` (safe fallback `null`)
/// - `allSavingsJarEntriesProvider` (safe fallback empty list if unoverridden/error)
final monthlyGoalsSummaryProvider =
    Provider.family<AsyncValue<MonthlyGoalsSummary>, ({int year, int month})>((
      ref,
      key,
    ) {
      final todayLocal = ref.watch(ledgerClockProvider)();
      final definitions = ref.watch(monthlyGoalConfigProvider);
      final txsAsync = ref.watch(ledgerMonthTransactionsProvider(key));

      if (txsAsync.hasError) {
        return AsyncValue.error(
          txsAsync.error!,
          txsAsync.stackTrace ?? StackTrace.current,
        );
      }
      final monthTxs = txsAsync.value;
      if (monthTxs == null) {
        return const AsyncValue.loading();
      }

      var longestSafeStreakDays = 0;
      try {
        final radarAsync = ref.watch(radarCalendarMonthProvider(key));
        final radar = radarAsync.value;
        if (radar != null) {
          longestSafeStreakDays = radar.longestSafeStreakDays;
        }
      } catch (_) {
        longestSafeStreakDays = 0;
      }

      DateTime? lastBackupAtUtc;
      try {
        final backupState = ref.watch(backupReminderControllerProvider);
        lastBackupAtUtc = backupState.lastBackupAtUtc;
      } catch (_) {
        lastBackupAtUtc = null;
      }

      var allJarEntries = const <SavingsJarEntry>[];
      try {
        final entriesAsync = ref.watch(allSavingsJarEntriesProvider);
        allJarEntries = entriesAsync.value ?? const <SavingsJarEntry>[];
      } catch (_) {
        allJarEntries = const <SavingsJarEntry>[];
      }

      return AsyncValue.data(
        MonthlyGoalsService.evaluate(
          year: key.year,
          month: key.month,
          todayLocal: todayLocal,
          definitions: definitions,
          monthTransactions: monthTxs,
          longestSafeStreakDaysInMonth: longestSafeStreakDays,
          lastBackupAtUtc: lastBackupAtUtc,
          allJarEntries: allJarEntries,
        ),
      );
    });

/// Reactive [MonthlyGoalsSummary] for the current local calendar month using
/// [ledgerClockProvider].
final currentMonthGoalsSummaryProvider =
    Provider<AsyncValue<MonthlyGoalsSummary>>((ref) {
      final now = ref.watch(ledgerClockProvider)();
      return ref.watch(
        monthlyGoalsSummaryProvider((year: now.year, month: now.month)),
      );
    });
