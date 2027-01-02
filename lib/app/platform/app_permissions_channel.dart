import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/domain/ports.dart' show notificationSchedulerProvider;
import '../../core/notifications/local_notification_scheduler.dart';
import '../../features/settings/presentation/settings_providers.dart'
    show AppLockController, appLockControllerProvider;
import 'speech_input_channel.dart';

/// System runtime/special permissions surfaced in CoinPouch Settings & flows.
enum AppPermissionType {
  microphone,
  camera,
  notifications,
  exactAlarm,
}

/// Live immutable snapshot of OS permission grants.
///
/// `notificationsGranted` and `exactAlarmGranted` are tracked independently and
/// must never be conflated.
@immutable
final class AppPermissionSnapshot {
  const AppPermissionSnapshot({
    this.isLoaded = false,
    this.microphoneGranted = false,
    this.cameraGranted = false,
    this.notificationsGranted = false,
    this.exactAlarmGranted = false,
  });

  static const AppPermissionSnapshot unknown = AppPermissionSnapshot();

  final bool isLoaded;
  final bool microphoneGranted;
  final bool cameraGranted;
  final bool notificationsGranted;
  final bool exactAlarmGranted;

  bool isGranted(AppPermissionType type) {
    return switch (type) {
      AppPermissionType.microphone => microphoneGranted,
      AppPermissionType.camera => cameraGranted,
      AppPermissionType.notifications => notificationsGranted,
      AppPermissionType.exactAlarm => exactAlarmGranted,
    };
  }

  AppPermissionSnapshot copyWith({
    bool? isLoaded,
    bool? microphoneGranted,
    bool? cameraGranted,
    bool? notificationsGranted,
    bool? exactAlarmGranted,
  }) {
    return AppPermissionSnapshot(
      isLoaded: isLoaded ?? this.isLoaded,
      microphoneGranted: microphoneGranted ?? this.microphoneGranted,
      cameraGranted: cameraGranted ?? this.cameraGranted,
      notificationsGranted: notificationsGranted ?? this.notificationsGranted,
      exactAlarmGranted: exactAlarmGranted ?? this.exactAlarmGranted,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is AppPermissionSnapshot &&
            other.isLoaded == isLoaded &&
            other.microphoneGranted == microphoneGranted &&
            other.cameraGranted == cameraGranted &&
            other.notificationsGranted == notificationsGranted &&
            other.exactAlarmGranted == exactAlarmGranted;
  }

  @override
  int get hashCode => Object.hash(
    isLoaded,
    microphoneGranted,
    cameraGranted,
    notificationsGranted,
    exactAlarmGranted,
  );

  @override
  String toString() =>
      'AppPermissionSnapshot(isLoaded: $isLoaded, '
      'microphoneGranted: $microphoneGranted, '
      'cameraGranted: $cameraGranted, '
      'notificationsGranted: $notificationsGranted, '
      'exactAlarmGranted: $exactAlarmGranted)';
}

/// Platform channel abstraction for live permission queries, requests, and
/// opening OS app settings.
abstract interface class AppPermissionsChannel {
  /// Queries live OS permission states. Returns `null` when the native channel
  /// is unavailable (e.g. non-Android hosts or headless unit tests).
  Future<AppPermissionSnapshot?> checkPermissions();

  /// Requests [type] via the native Activity bridge and returns the fresh live
  /// permission snapshot, or `null` when the native channel is unavailable.
  Future<AppPermissionSnapshot?> requestPermission(AppPermissionType type);

  /// Launches the OS Application Details settings screen for CoinPouch.
  Future<bool> openAppSettings();
}

/// Android `MethodChannel` implementation backed by `MainActivity.kt`
/// (`com.hueylorishi.coinpouch/permissions`).
class MethodChannelAppPermissionsChannel implements AppPermissionsChannel {
  const MethodChannelAppPermissionsChannel({
    MethodChannel? methodChannel,
  }) : _methodChannel = methodChannel ?? const MethodChannel(channelName);

  static const String channelName = 'com.hueylorishi.coinpouch/permissions';

  final MethodChannel _methodChannel;

  @override
  Future<AppPermissionSnapshot?> checkPermissions() async {
    try {
      final raw = await _methodChannel.invokeMapMethod<String, dynamic>(
        'checkPermissions',
      );
      return _parseSnapshot(raw);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<AppPermissionSnapshot?> requestPermission(
    AppPermissionType type,
  ) async {
    try {
      final raw = await _methodChannel.invokeMapMethod<String, dynamic>(
        'requestPermission',
        <String, Object?>{'permission': type.name},
      );
      return _parseSnapshot(raw);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<bool> openAppSettings() async {
    try {
      final opened = await _methodChannel.invokeMethod<bool>('openAppSettings');
      return opened ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static AppPermissionSnapshot? _parseSnapshot(Map<String, dynamic>? raw) {
    if (raw == null) {
      return null;
    }
    return AppPermissionSnapshot(
      isLoaded: true,
      microphoneGranted: raw['microphone'] == true,
      cameraGranted: raw['camera'] == true,
      notificationsGranted: raw['notifications'] == true,
      exactAlarmGranted: raw['exactAlarm'] == true,
    );
  }
}

final appPermissionsChannelProvider = Provider<AppPermissionsChannel>(
  (ref) => const MethodChannelAppPermissionsChannel(),
);

/// Reactive controller maintaining live OS permission state with automatic
/// lock suppression during system permission dialogs and settings redirects.
class AppPermissionsController extends Notifier<AppPermissionSnapshot> {
  @override
  AppPermissionSnapshot build() {
    Future<void>.microtask(refresh);
    return AppPermissionSnapshot.unknown;
  }

  Future<T> _runWithLockSuppressed<T>(Future<T> Function() action) async {
    AppLockController? lockController;
    try {
      lockController = ref.read(appLockControllerProvider.notifier);
    } catch (_) {
      lockController = null;
    }
    if (lockController != null) {
      return lockController.runWithLockSuppressed(action);
    }
    return action();
  }

  /// Queries live OS permissions and updates [state]. Never caches stale denials.
  Future<AppPermissionSnapshot> refresh() async {
    final channel = ref.read(appPermissionsChannelProvider);
    final nativeSnapshot = await channel.checkPermissions();
    if (!ref.mounted) {
      return nativeSnapshot ?? AppPermissionSnapshot.unknown;
    }
    if (nativeSnapshot != null) {
      state = nativeSnapshot;
      return nativeSnapshot;
    }

    var microphoneGranted = false;
    try {
      final speechChannel = ref.read(speechInputChannelProvider);
      final availability = await speechChannel.checkAvailability();
      microphoneGranted = availability.hasPermission;
    } catch (_) {
      microphoneGranted = false;
    }

    var notificationsGranted = false;
    var exactAlarmGranted = false;
    try {
      final scheduler = ref.read(notificationSchedulerProvider);
      if (scheduler is LocalNotificationScheduler) {
        notificationsGranted = await scheduler.areNotificationsEnabled();
      }
      exactAlarmGranted = await scheduler.hasExactAlarmPermission();
    } catch (_) {
      notificationsGranted = false;
      exactAlarmGranted = false;
    }

    if (!ref.mounted) {
      return AppPermissionSnapshot.unknown;
    }
    final fallbackSnapshot = AppPermissionSnapshot(
      isLoaded: true,
      microphoneGranted: microphoneGranted,
      cameraGranted: state.cameraGranted,
      notificationsGranted: notificationsGranted,
      exactAlarmGranted: exactAlarmGranted,
    );
    state = fallbackSnapshot;
    return fallbackSnapshot;
  }

  /// Requests [type] while suppressing automatic App Lock and refreshes [state]
  /// immediately upon return.
  Future<AppPermissionSnapshot> request(AppPermissionType type) async {
    return _runWithLockSuppressed(() async {
      final channel = ref.read(appPermissionsChannelProvider);
      final nativeSnapshot = await channel.requestPermission(type);
      if (!ref.mounted) {
        return nativeSnapshot ?? AppPermissionSnapshot.unknown;
      }
      if (nativeSnapshot != null) {
        state = nativeSnapshot;
        return nativeSnapshot;
      }

      switch (type) {
        case AppPermissionType.microphone:
          try {
            await ref.read(speechInputChannelProvider).openVoiceSettings();
          } catch (_) {
            // Ignore when speech channel is unavailable.
          }
        case AppPermissionType.camera:
          try {
            await channel.openAppSettings();
          } catch (_) {
            // Ignore when platform channel is unavailable.
          }
        case AppPermissionType.notifications:
          try {
            await ref.read(notificationSchedulerProvider).requestPermissions();
          } catch (_) {
            // Ignore when notification scheduler is unavailable.
          }
        case AppPermissionType.exactAlarm:
          try {
            final scheduler = ref.read(notificationSchedulerProvider);
            if (scheduler is LocalNotificationScheduler) {
              await scheduler.requestExactAlarmPermission();
            }
          } catch (_) {
            // Ignore when notification scheduler is unavailable.
          }
      }

      return refresh();
    });
  }

  /// Opens OS Application Details settings while suppressing automatic App Lock.
  Future<bool> openSystemSettings() async {
    return _runWithLockSuppressed(() async {
      final channel = ref.read(appPermissionsChannelProvider);
      return channel.openAppSettings();
    });
  }
}

final appPermissionsControllerProvider =
    NotifierProvider<AppPermissionsController, AppPermissionSnapshot>(
      AppPermissionsController.new,
    );
