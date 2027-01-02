import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Immutable user preferences governing liquid-glass visual fidelity and
/// lightweight bookkeeping feedback.
@immutable
final class VisualPreferencesState {
  static const int currentFpsMetricVersion = 2;

  const VisualPreferencesState({
    this.isLoaded = false,
    this.glassEffectEnabled = true,
    this.autoDegradedForFps = false,
    this.manualGlassOverride = false,
    this.bookingSuccessFeedbackEnabled = true,
  });

  final bool isLoaded;
  final bool glassEffectEnabled;
  final bool autoDegradedForFps;
  final bool manualGlassOverride;
  final bool bookingSuccessFeedbackEnabled;

  VisualPreferencesState copyWith({
    bool? isLoaded,
    bool? glassEffectEnabled,
    bool? autoDegradedForFps,
    bool? manualGlassOverride,
    bool? bookingSuccessFeedbackEnabled,
  }) {
    return VisualPreferencesState(
      isLoaded: isLoaded ?? this.isLoaded,
      glassEffectEnabled: glassEffectEnabled ?? this.glassEffectEnabled,
      autoDegradedForFps: autoDegradedForFps ?? this.autoDegradedForFps,
      manualGlassOverride: manualGlassOverride ?? this.manualGlassOverride,
      bookingSuccessFeedbackEnabled:
          bookingSuccessFeedbackEnabled ?? this.bookingSuccessFeedbackEnabled,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'glassEffectEnabled': glassEffectEnabled,
    'autoDegradedForFps': autoDegradedForFps,
    'manualGlassOverride': manualGlassOverride,
    'fpsMetricVersion': currentFpsMetricVersion,
    'bookingSuccessFeedbackEnabled': bookingSuccessFeedbackEnabled,
  };

  factory VisualPreferencesState.fromJson(Map<String, dynamic> json) {
    final metricVersion = json['fpsMetricVersion'] as int? ?? 1;
    final rawGlass = json['glassEffectEnabled'] as bool? ?? true;
    final rawAutoDegraded = json['autoDegradedForFps'] as bool? ?? false;
    final rawManualOverride = json['manualGlassOverride'] as bool? ?? false;
    final shouldRecoverFromLegacyAutoDegrade =
        metricVersion < currentFpsMetricVersion && rawAutoDegraded;

    return VisualPreferencesState(
      isLoaded: true,
      glassEffectEnabled: shouldRecoverFromLegacyAutoDegrade ? true : rawGlass,
      autoDegradedForFps: shouldRecoverFromLegacyAutoDegrade
          ? false
          : rawAutoDegraded,
      manualGlassOverride: shouldRecoverFromLegacyAutoDegrade
          ? false
          : rawManualOverride,
      bookingSuccessFeedbackEnabled:
          json['bookingSuccessFeedbackEnabled'] as bool? ?? true,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VisualPreferencesState &&
          other.isLoaded == isLoaded &&
          other.glassEffectEnabled == glassEffectEnabled &&
          other.autoDegradedForFps == autoDegradedForFps &&
          other.manualGlassOverride == manualGlassOverride &&
          other.bookingSuccessFeedbackEnabled == bookingSuccessFeedbackEnabled;

  @override
  int get hashCode => Object.hash(
    isLoaded,
    glassEffectEnabled,
    autoDegradedForFps,
    manualGlassOverride,
    bookingSuccessFeedbackEnabled,
  );
}

/// Persistence contract for [VisualPreferencesState].
abstract interface class VisualPreferencesStorage {
  Future<VisualPreferencesState?> read();
  Future<void> write(VisualPreferencesState state);
}

typedef SupportDirectoryProvider = Future<Directory> Function();

/// JSON file-backed [VisualPreferencesStorage] saving `visual_preferences_v1.json`
/// inside the application support directory.
class FileVisualPreferencesStorage implements VisualPreferencesStorage {
  const FileVisualPreferencesStorage({
    SupportDirectoryProvider? directoryProvider,
  }) : _directoryProvider = directoryProvider ?? getApplicationSupportDirectory;

  static const String fileName = 'visual_preferences_v1.json';

  final SupportDirectoryProvider _directoryProvider;

  Future<File?> _resolveFile() async {
    try {
      final dir = await _directoryProvider();
      return File(p.join(dir.path, fileName));
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<VisualPreferencesState?> read() async {
    final file = await _resolveFile();
    if (file == null) {
      return null;
    }
    if (!await file.exists()) {
      return const VisualPreferencesState(isLoaded: true);
    }
    try {
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return VisualPreferencesState.fromJson(decoded);
      }
      return const VisualPreferencesState(isLoaded: true);
    } catch (_) {
      return const VisualPreferencesState(isLoaded: true);
    }
  }

  @override
  Future<void> write(VisualPreferencesState state) async {
    try {
      final file = await _resolveFile();
      if (file == null) {
        return;
      }
      if (!await file.parent.exists()) {
        await file.parent.create(recursive: true);
      }
      await file.writeAsString(jsonEncode(state.toJson()), flush: true);
    } catch (_) {
      // Never block user interaction if local preference persistence fails.
    }
  }
}

/// In-memory [VisualPreferencesStorage] for fast deterministic tests.
class InMemoryVisualPreferencesStorage implements VisualPreferencesStorage {
  InMemoryVisualPreferencesStorage([VisualPreferencesState? initial])
    : _stored = initial;

  VisualPreferencesState? _stored;

  @override
  Future<VisualPreferencesState?> read() async =>
      _stored ?? const VisualPreferencesState(isLoaded: true);

  @override
  Future<void> write(VisualPreferencesState state) async {
    _stored = state.copyWith(isLoaded: true);
  }
}

final visualPreferencesStorageProvider = Provider<VisualPreferencesStorage>(
  (ref) => const FileVisualPreferencesStorage(),
);

/// Pure sliding-window frame duration evaluator used to auto-degrade real-time
/// liquid glass when sustained frame times exceed the target budget (< 50 fps).
class FpsDegradeEvaluator {
  FpsDegradeEvaluator({
    this.windowSize = 45,
    this.frameBudgetMs = 20.0,
    this.maxValidFrameMs = 500.0,
  }) : assert(windowSize > 0),
       assert(frameBudgetMs > 0),
       assert(maxValidFrameMs > frameBudgetMs);

  final int windowSize;
  final double frameBudgetMs;
  final double maxValidFrameMs;

  final Queue<double> _samplesMs = Queue<double>();
  double _runningSumMs = 0.0;

  int get sampleCount => _samplesMs.length;

  bool get isWindowFull => _samplesMs.length >= windowSize;

  double get averageFrameMs =>
      _samplesMs.isEmpty ? 0.0 : _runningSumMs / _samplesMs.length;

  /// Returns `true` when the sliding window is full and the average frame
  /// duration strictly exceeds [frameBudgetMs] (default `20.0ms`, i.e. `< 50fps`).
  bool get shouldDegrade => isWindowFull && averageFrameMs > frameBudgetMs;

  /// Returns the effective pipelined Flutter frame work duration by taking
  /// `max(buildDuration, rasterDuration)`, excluding SurfaceFlinger VSync /
  /// triple-buffer presentation wait included in `FrameTiming.totalSpan`.
  static Duration effectiveFrameWorkDuration(
    Duration buildDuration,
    Duration rasterDuration,
  ) {
    return buildDuration >= rasterDuration ? buildDuration : rasterDuration;
  }

  /// Records a single frame duration and returns the updated [shouldDegrade].
  ///
  /// Non-positive durations and idle/outlier gaps `> maxValidFrameMs` (500ms)
  /// are ignored so background pauses or idle frames never trigger degradation.
  bool recordFrame(Duration frameDuration) {
    final durationMs = frameDuration.inMicroseconds / 1000.0;
    return recordFrameMs(durationMs);
  }

  /// Convenience overload accepting a frame duration in milliseconds.
  bool recordFrameMs(double durationMs) {
    if (durationMs <= 0 || durationMs > maxValidFrameMs) {
      return shouldDegrade;
    }
    _samplesMs.addLast(durationMs);
    _runningSumMs += durationMs;
    while (_samplesMs.length > windowSize) {
      _runningSumMs -= _samplesMs.removeFirst();
    }
    return shouldDegrade;
  }

  void reset() {
    _samplesMs.clear();
    _runningSumMs = 0.0;
  }
}

/// Riverpod controller managing [VisualPreferencesState] and persisting changes.
class VisualPreferencesController extends Notifier<VisualPreferencesState> {
  int _revision = 0;
  Future<void>? _hydrationFuture;

  @override
  VisualPreferencesState build() {
    _revision = 0;
    final storage = ref.watch(visualPreferencesStorageProvider);
    _hydrationFuture = _hydrate(storage, expectedRevision: _revision);
    unawaited(_hydrationFuture);
    return const VisualPreferencesState();
  }

  /// Waits for initial storage hydration to complete (useful in tests).
  Future<void> ensureLoaded() => _hydrationFuture ?? Future<void>.value();

  Future<void> _hydrate(
    VisualPreferencesStorage storage, {
    required int expectedRevision,
  }) async {
    final loaded = await storage.read();
    if (!ref.mounted || _revision != expectedRevision) {
      return;
    }
    if (loaded == null) {
      state = state.copyWith(isLoaded: true);
      return;
    }
    state = loaded.copyWith(isLoaded: true);
  }

  Future<void> setGlassEffectEnabled(bool enabled) async {
    _revision++;
    final next = state.copyWith(
      isLoaded: true,
      glassEffectEnabled: enabled,
      autoDegradedForFps: false,
      manualGlassOverride: enabled,
    );
    state = next;
    await ref.read(visualPreferencesStorageProvider).write(next);
  }

  Future<void> markAutoDegradedForLowFps() async {
    if (state.manualGlassOverride) {
      return;
    }
    _revision++;
    final next = state.copyWith(
      isLoaded: true,
      glassEffectEnabled: false,
      autoDegradedForFps: true,
    );
    state = next;
    await ref.read(visualPreferencesStorageProvider).write(next);
  }

  Future<void> setBookingSuccessFeedbackEnabled(bool enabled) async {
    _revision++;
    final next = state.copyWith(
      isLoaded: true,
      bookingSuccessFeedbackEnabled: enabled,
    );
    state = next;
    await ref.read(visualPreferencesStorageProvider).write(next);
  }
}

final visualPreferencesProvider =
    NotifierProvider<VisualPreferencesController, VisualPreferencesState>(
      VisualPreferencesController.new,
    );

/// InheritedWidget propagating visual preferences without requiring every
/// leaf widget to depend on Riverpod.
class CoinPouchGlassScope extends InheritedWidget {
  const CoinPouchGlassScope({
    super.key,
    this.glassEffectEnabled = true,
    this.bookingSuccessFeedbackEnabled = true,
    required super.child,
  });

  final bool glassEffectEnabled;
  final bool bookingSuccessFeedbackEnabled;

  static bool glassEnabledOf(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<CoinPouchGlassScope>()
            ?.glassEffectEnabled ??
        true;
  }

  static bool bookingFeedbackEnabledOf(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<CoinPouchGlassScope>()
            ?.bookingSuccessFeedbackEnabled ??
        true;
  }

  @override
  bool updateShouldNotify(CoinPouchGlassScope oldWidget) {
    return glassEffectEnabled != oldWidget.glassEffectEnabled ||
        bookingSuccessFeedbackEnabled !=
            oldWidget.bookingSuccessFeedbackEnabled;
  }
}
