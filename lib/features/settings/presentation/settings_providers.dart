import 'dart:async';
import 'dart:io';

import 'package:coinpouch/app/providers/app_preferences_provider.dart';
import 'package:coinpouch/core/domain/ports.dart';
import 'package:coinpouch/core/money/currency.dart';
import 'package:coinpouch/core/notifications/local_notification_scheduler.dart';
import 'package:coinpouch/core/security/app_lock_service.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

/// Callback wrapper executing an external platform Activity (camera, gallery,
/// file picker, share sheet, OS settings) while suppressing automatic App Lock.
typedef LockSuppressionRunner =
    Future<T> Function<T>(Future<T> Function() action);

/// Injectable clock used by [AppLockController] and [AppLockGate] for
/// deterministic grace-window calculations.
final appLockClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// Holds the user's preferred default base currency (ISO 4217, e.g. `'CNY'`).
class DefaultBaseCurrencyNotifier extends Notifier<String> {
  int _revision = 0;
  Future<void>? _hydrationFuture;

  @override
  String build() {
    _revision = 0;
    final coordinator = ref.watch(appPreferencesCoordinatorProvider);
    _hydrationFuture = _hydrate(coordinator, expectedRevision: _revision);
    unawaited(_hydrationFuture);
    return 'CNY';
  }

  /// Waits for initial storage hydration to complete (useful in tests).
  Future<void> ensureLoaded() => _hydrationFuture ?? Future<void>.value();

  Future<void> _hydrate(
    AppPreferencesStoreCoordinator coordinator, {
    required int expectedRevision,
  }) async {
    final snapshot = await coordinator.loadInitial();
    if (!ref.mounted || _revision != expectedRevision || snapshot == null) {
      return;
    }
    if (state != snapshot.defaultBaseCurrency) {
      state = snapshot.defaultBaseCurrency;
    }
  }

  void setCurrency(String currencyCode) {
    final normalized = CurrencyRegistry.of(currencyCode).code;
    _revision++;
    state = normalized;
    ref
        .read(appPreferencesCoordinatorProvider)
        .persistDefaultBaseCurrency(normalized);
  }
}

final defaultBaseCurrencyProvider =
    NotifierProvider<DefaultBaseCurrencyNotifier, String>(
      DefaultBaseCurrencyNotifier.new,
    );

/// Unified immutable preferences view coordinating base currency, theme mode,
/// and locale across the Settings screen and root [CoinPouchApp].
@immutable
final class AppPreferencesState {
  const AppPreferencesState({
    required this.defaultBaseCurrency,
    required this.themeMode,
    required this.locale,
  });

  final String defaultBaseCurrency;
  final ThemeMode themeMode;
  final Locale? locale;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppPreferencesState &&
          other.defaultBaseCurrency == defaultBaseCurrency &&
          other.themeMode == themeMode &&
          other.locale == locale;

  @override
  int get hashCode => Object.hash(defaultBaseCurrency, themeMode, locale);
}

/// Facade notifier syncing `defaultBaseCurrencyProvider`,
/// `appThemeModeProvider`, and `appLocaleProvider`.
class AppPreferencesController extends Notifier<AppPreferencesState> {
  @override
  AppPreferencesState build() {
    final currency = ref.watch(defaultBaseCurrencyProvider);
    final themeMode = ref.watch(appThemeModeProvider);
    final locale = ref.watch(appLocaleProvider);
    return AppPreferencesState(
      defaultBaseCurrency: currency,
      themeMode: themeMode,
      locale: locale,
    );
  }

  void setBaseCurrency(String currencyCode) {
    ref.read(defaultBaseCurrencyProvider.notifier).setCurrency(currencyCode);
  }

  void setThemeMode(ThemeMode mode) {
    ref.read(appThemeModeProvider.notifier).setThemeMode(mode);
  }

  void setLocale(Locale? locale) {
    ref.read(appLocaleProvider.notifier).setLocale(locale);
  }
}

final appPreferencesProvider =
    NotifierProvider<AppPreferencesController, AppPreferencesState>(
      AppPreferencesController.new,
    );

/// Reactive application lock state shared by [SettingsScreen] and [AppLockGate].
@immutable
final class AppLockState {
  const AppLockState({
    this.isLoaded = false,
    this.isEnabled = false,
    this.hasPin = false,
    this.isBiometricAvailable = false,
    this.isUnlocked = true,
  });

  final bool isLoaded;
  final bool isEnabled;
  final bool hasPin;
  final bool isBiometricAvailable;
  final bool isUnlocked;

  bool get shouldShowLockScreen => isLoaded && isEnabled && !isUnlocked;

  AppLockState copyWith({
    bool? isLoaded,
    bool? isEnabled,
    bool? hasPin,
    bool? isBiometricAvailable,
    bool? isUnlocked,
  }) {
    return AppLockState(
      isLoaded: isLoaded ?? this.isLoaded,
      isEnabled: isEnabled ?? this.isEnabled,
      hasPin: hasPin ?? this.hasPin,
      isBiometricAvailable: isBiometricAvailable ?? this.isBiometricAvailable,
      isUnlocked: isUnlocked ?? this.isUnlocked,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppLockState &&
          other.isLoaded == isLoaded &&
          other.isEnabled == isEnabled &&
          other.hasPin == hasPin &&
          other.isBiometricAvailable == isBiometricAvailable &&
          other.isUnlocked == isUnlocked;

  @override
  int get hashCode =>
      Object.hash(isLoaded, isEnabled, hasPin, isBiometricAvailable, isUnlocked);
}

/// Controller coordinating [AppLockService] with reactive UI lock state.
class AppLockController extends Notifier<AppLockState> {
  static const Duration defaultPostActivityGrace = Duration(seconds: 2);
  static const Duration defaultPostAuthGrace = Duration(seconds: 2);

  int _suppressionCount = 0;
  int _activeAuthCount = 0;
  int _suppressionEpoch = 0;
  int _revision = 0;
  DateTime? _suppressUntil;
  DateTime? _authGraceUntil;

  DateTime _now() => ref.read(appLockClockProvider)();

  /// True while an external Activity (camera, picker, share, OS settings) or
  /// in-flight authentication prompt is actively running.
  bool get isSuppressionActive => _suppressionCount > 0 || _activeAuthCount > 0;

  /// True while biometric or PIN authentication is actively in progress.
  bool get isAuthenticating => _activeAuthCount > 0;

  /// Monotonically incremented whenever suppression or auth enters/exits so
  /// [AppLockGate] can detect suppressed activities spanning a pause window.
  int get suppressionEpoch => _suppressionEpoch;

  /// Whether automatic lifecycle-driven locking should currently be suppressed,
  /// including active external Activities, in-flight authentication, and their
  /// short post-completion grace windows.
  bool isAutoLockSuppressed({DateTime? now}) {
    if (_suppressionCount > 0 || _activeAuthCount > 0) {
      return true;
    }
    final current = now ?? _now();
    if (_suppressUntil != null && current.isBefore(_suppressUntil!)) {
      return true;
    }
    if (_authGraceUntil != null && current.isBefore(_authGraceUntil!)) {
      return true;
    }
    return false;
  }

  /// Runs [action] (typically launching an external Android Activity such as
  /// camera, gallery, file picker, share sheet, or system settings) while
  /// ref-counting lock suppression and recording a short post-activity grace
  /// window in `finally` to absorb asynchronous `AppLifecycleState.resumed`
  /// delivery after the Activity closes.
  Future<T> runWithLockSuppressed<T>(
    Future<T> Function() action, {
    Duration postActivityGrace = defaultPostActivityGrace,
  }) async {
    _suppressionCount++;
    _suppressionEpoch++;
    try {
      return await action();
    } finally {
      _suppressionCount = (_suppressionCount - 1).clamp(0, 1 << 30);
      _suppressionEpoch++;
      if (postActivityGrace > Duration.zero) {
        final candidate = _now().add(postActivityGrace);
        if (_suppressUntil == null || candidate.isAfter(_suppressUntil!)) {
          _suppressUntil = candidate;
        }
      }
    }
  }

  @override
  AppLockState build() {
    _suppressionCount = 0;
    _activeAuthCount = 0;
    _suppressionEpoch = 0;
    _revision = 0;
    _suppressUntil = null;
    _authGraceUntil = null;
    Future<void>.microtask(refresh);
    return const AppLockState();
  }

  Future<void> refresh({bool preserveUnlockState = false}) async {
    final expectedRevision = ++_revision;
    try {
      final service = ref.read(appLockServiceProvider);
      final enabled = await service.isLockEnabled();
      final hasPin = await service.hasPin();
      final biometricAvailable = await service.isBiometricAvailable();
      if (!ref.mounted || _revision != expectedRevision) return;
      final unlocked = preserveUnlockState
          ? (enabled ? state.isUnlocked : true)
          : !enabled;
      state = AppLockState(
        isLoaded: true,
        isEnabled: enabled,
        hasPin: hasPin,
        isBiometricAvailable: biometricAvailable,
        isUnlocked: unlocked,
      );
    } catch (_) {
      // Gracefully fall back when secure storage / biometric platform channels
      // are unavailable (e.g. standalone widget tests without lock overrides).
      if (!ref.mounted || _revision != expectedRevision) return;
      state = const AppLockState(isLoaded: true, isUnlocked: true);
    }
  }

  Future<void> setLockEnabled(bool enabled) async {
    _revision++;
    final service = ref.read(appLockServiceProvider);
    await service.setLockEnabled(enabled);
    if (!ref.mounted) return;
    state = state.copyWith(
      isLoaded: true,
      isEnabled: enabled,
      isUnlocked: true,
    );
  }

  Future<void> setPin(String pin) async {
    _revision++;
    final service = ref.read(appLockServiceProvider);
    await service.setPin(pin);
    if (!ref.mounted) return;
    state = state.copyWith(isLoaded: true, hasPin: true);
  }

  Future<void> clearPin() async {
    _revision++;
    final service = ref.read(appLockServiceProvider);
    await service.clearPin();
    if (!ref.mounted) return;
    final stillCanUnlock = state.isBiometricAvailable;
    if (!stillCanUnlock && state.isEnabled) {
      await service.setLockEnabled(false);
    }
    if (!ref.mounted) return;
    state = state.copyWith(
      isLoaded: true,
      hasPin: false,
      isEnabled: stillCanUnlock ? state.isEnabled : false,
      isUnlocked: true,
    );
  }

  void lockNow() {
    if (state.isEnabled) {
      state = state.copyWith(isUnlocked: false);
    }
  }

  Future<AppLockAuthResult> unlockWithBiometrics(
    String localizedReason, {
    Duration postAuthGrace = defaultPostAuthGrace,
  }) async {
    _activeAuthCount++;
    _suppressionEpoch++;
    try {
      final service = ref.read(appLockServiceProvider);
      final result = await service.authenticateWithDetails(
        localizedReason: localizedReason,
      );
      if (ref.mounted && result.isAuthenticated) {
        state = state.copyWith(isUnlocked: true);
      }
      return result;
    } finally {
      _activeAuthCount = (_activeAuthCount - 1).clamp(0, 1 << 30);
      _suppressionEpoch++;
      if (postAuthGrace > Duration.zero) {
        final candidate = _now().add(postAuthGrace);
        if (_authGraceUntil == null || candidate.isAfter(_authGraceUntil!)) {
          _authGraceUntil = candidate;
        }
      }
    }
  }

  Future<AppLockAuthResult> unlockWithPin(
    String pin,
    String localizedReason, {
    Duration postAuthGrace = defaultPostAuthGrace,
  }) async {
    _activeAuthCount++;
    _suppressionEpoch++;
    try {
      final service = ref.read(appLockServiceProvider);
      final result = await service.authenticateWithDetails(
        localizedReason: localizedReason,
        pin: pin,
      );
      if (ref.mounted && result.isAuthenticated) {
        state = state.copyWith(isUnlocked: true);
      }
      return result;
    } finally {
      _activeAuthCount = (_activeAuthCount - 1).clamp(0, 1 << 30);
      _suppressionEpoch++;
      if (postAuthGrace > Duration.zero) {
        final candidate = _now().add(postAuthGrace);
        if (_authGraceUntil == null || candidate.isAfter(_authGraceUntil!)) {
          _authGraceUntil = candidate;
        }
      }
    }
  }
}

final appLockControllerProvider =
    NotifierProvider<AppLockController, AppLockState>(
      AppLockController.new,
    );

/// Injectable backup file picker for Settings restore flow.
abstract interface class BackupFilePickerPort {
  Future<String?> pickBackupFile();
}

final class DefaultBackupFilePicker implements BackupFilePickerPort {
  const DefaultBackupFilePicker({
    this.runWithLockSuppressed,
  });

  final LockSuppressionRunner? runWithLockSuppressed;

  @override
  Future<String?> pickBackupFile() async {
    Future<String?> pick() async {
      final file = await FilePicker.pickFile(type: FileType.any);
      return file?.path;
    }

    final runner = runWithLockSuppressed;
    return runner != null ? runner(pick) : pick();
  }
}

final backupFilePickerProvider = Provider<BackupFilePickerPort>(
  (ref) => DefaultBackupFilePicker(
    runWithLockSuppressed: <T>(Future<T> Function() action) =>
        ref.read(appLockControllerProvider.notifier).runWithLockSuppressed(action),
  ),
);

/// Injectable directory provider for exported encrypted backups.
final backupExportDirectoryProvider = Provider<Future<Directory> Function()>(
  (ref) => getApplicationDocumentsDirectory,
);

/// Injectable callback opening OS notification settings.
final openNotificationSettingsProvider = Provider<Future<bool> Function()>(
  (ref) {
    return () {
      return ref
          .read(appLockControllerProvider.notifier)
          .runWithLockSuppressed(() async {
            try {
              final scheduler = ref.read(notificationSchedulerProvider);
              if (scheduler is LocalNotificationScheduler) {
                return await scheduler.openAppNotificationSettings();
              }
            } catch (_) {
              // Optional port not overridden.
            }
            return false;
          });
    };
  },
);
