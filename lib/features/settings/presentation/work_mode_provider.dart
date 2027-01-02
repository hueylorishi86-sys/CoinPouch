import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/domain/enums.dart';

/// Offline persistence contract for the user's preferred Tab 2 [WorkMode]
/// (`WorkMode.ledger` vs `WorkMode.claims`).
abstract interface class WorkModeStorage {
  Future<WorkMode?> read();

  Future<void> write(WorkMode mode);

  Future<void> clear();
}

/// Local file-backed [WorkModeStorage] writing `work_mode_v2.txt` inside
/// [getApplicationSupportDirectory], requiring zero extra dependencies.
final class FileWorkModeStorage implements WorkModeStorage {
  FileWorkModeStorage({
    Future<Directory> Function()? directoryProvider,
  }) : _directoryProvider = directoryProvider ?? getApplicationSupportDirectory;

  static const String fileName = 'work_mode_v2.txt';

  final Future<Directory> Function() _directoryProvider;

  Future<File> _resolveFile() async {
    final dir = await _directoryProvider();
    return File(p.join(dir.path, fileName));
  }

  @override
  Future<WorkMode?> read() async {
    try {
      final file = await _resolveFile();
      if (!await file.exists()) {
        return null;
      }
      final raw = (await file.readAsString()).trim();
      if (raw.isEmpty) {
        return null;
      }
      return WorkMode.fromDbValue(raw);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(WorkMode mode) async {
    try {
      final file = await _resolveFile();
      final parent = file.parent;
      if (!await parent.exists()) {
        await parent.create(recursive: true);
      }
      await file.writeAsString('${mode.dbValue}\n', flush: true);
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

/// Fast deterministic in-memory [WorkModeStorage] for unit & widget tests.
final class InMemoryWorkModeStorage implements WorkModeStorage {
  InMemoryWorkModeStorage({WorkMode? initialMode}) : _mode = initialMode;

  WorkMode? _mode;

  /// Synchronous snapshot helper for test assertions.
  WorkMode? get modeSync => _mode;

  @override
  Future<WorkMode?> read() async => _mode;

  @override
  Future<void> write(WorkMode mode) async {
    _mode = mode;
  }

  @override
  Future<void> clear() async {
    _mode = null;
  }
}

/// Injectable offline storage provider for [WorkModeController].
final workModeStorageProvider = Provider<WorkModeStorage>(
  (ref) => FileWorkModeStorage(),
);

/// Shared reactive [WorkMode] controller synchronizing `SettingsScreen` and
/// Tab 2 `WorkspaceHubScreen`.
///
/// Defaults synchronously to [WorkMode.ledger], hydrates asynchronously from
/// [workModeStorageProvider] without clobbering explicit user toggles, and
/// persists every mode change offline via [setMode].
class WorkModeController extends Notifier<WorkMode> {
  int _revision = 0;
  bool _hasHydrated = false;

  /// Monotonic mutation counter incremented on every explicit mode change.
  /// Route-sync microtasks capture this value before scheduling so they can
  /// never overwrite a subsequent user toggle.
  int get revision => _revision;

  @override
  WorkMode build() {
    _revision = 0;
    _hasHydrated = false;
    final storage = ref.watch(workModeStorageProvider);
    unawaited(_hydrateFromStorage(storage, expectedRevision: _revision));
    return WorkMode.ledger;
  }

  Future<void> _hydrateFromStorage(
    WorkModeStorage storage, {
    required int expectedRevision,
  }) async {
    final stored = await storage.read();
    if (_hasHydrated || !ref.mounted || _revision != expectedRevision) {
      return;
    }
    _hasHydrated = true;
    if (stored != null && state != stored) {
      state = stored;
    }
  }

  /// Applies a route-driven mode sync only if no user interaction occurred
  /// since [expectedRevision] was captured.
  Future<void> syncFromRoute(
    WorkMode mode, {
    required int expectedRevision,
  }) async {
    if (!ref.mounted || _revision != expectedRevision) {
      return;
    }
    await setMode(mode);
  }

  /// Updates the live [WorkMode] immediately and persists it offline.
  Future<void> setMode(WorkMode mode) async {
    _hasHydrated = true;
    _revision++;
    if (state != mode) {
      state = mode;
    }
    await ref.read(workModeStorageProvider).write(mode);
  }

  /// Toggles between [WorkMode.ledger] and [WorkMode.claims] and persists offline.
  Future<void> toggle() {
    final next = state == WorkMode.ledger ? WorkMode.claims : WorkMode.ledger;
    return setMode(next);
  }
}

/// Shared live [WorkMode] preference provider defaulting to [WorkMode.ledger].
final workModeProvider = NotifierProvider<WorkModeController, WorkMode>(
  WorkModeController.new,
);
