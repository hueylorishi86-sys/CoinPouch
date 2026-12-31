import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Persistence contract for tracking whether the user has completed the
/// first-launch CoinPouch onboarding tutorial.
abstract interface class OnboardingStorage {
  Future<bool> isCompleted();

  Future<void> markCompleted();

  Future<void> reset();
}

/// Local marker-file implementation backed by `onboarding_v1.done` inside
/// [getApplicationSupportDirectory], requiring zero extra dependencies.
final class FileOnboardingStorage implements OnboardingStorage {
  FileOnboardingStorage({
    Future<Directory> Function()? directoryProvider,
  }) : _directoryProvider = directoryProvider ?? getApplicationSupportDirectory;

  static const String markerFileName = 'onboarding_v1.done';

  final Future<Directory> Function() _directoryProvider;

  Future<File> _resolveMarkerFile() async {
    final dir = await _directoryProvider();
    return File(p.join(dir.path, markerFileName));
  }

  @override
  Future<bool> isCompleted() async {
    try {
      final file = await _resolveMarkerFile();
      return await file.exists();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> markCompleted() async {
    try {
      final file = await _resolveMarkerFile();
      final parent = file.parent;
      if (!await parent.exists()) {
        await parent.create(recursive: true);
      }
      await file.writeAsString(
        '${DateTime.now().toUtc().toIso8601String()}\n',
        flush: true,
      );
    } catch (_) {
      // Never block user entry into the app if marker persistence fails.
    }
  }

  @override
  Future<void> reset() async {
    try {
      final file = await _resolveMarkerFile();
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Ignore cleanup errors.
    }
  }
}

/// Fast deterministic in-memory [OnboardingStorage] for unit & widget tests.
final class InMemoryOnboardingStorage implements OnboardingStorage {
  InMemoryOnboardingStorage({bool initialCompleted = false})
      : _completed = initialCompleted;

  bool _completed;

  /// Synchronous snapshot helper for test assertions.
  bool get completedSync => _completed;

  @override
  Future<bool> isCompleted() async => _completed;

  @override
  Future<void> markCompleted() async {
    _completed = true;
  }

  @override
  Future<void> reset() async {
    _completed = false;
  }
}
