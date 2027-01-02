import 'package:coinpouch/app/platform/app_permissions_channel.dart';
import 'package:coinpouch/app/platform/speech_input_channel.dart';
import 'package:coinpouch/core/database/app_database.dart';
import 'package:coinpouch/core/domain/ports.dart' show notificationSchedulerProvider;
import 'package:coinpouch/core/notifications/local_notification_scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

final class _FakeAppPermissionsChannel implements AppPermissionsChannel {
  _FakeAppPermissionsChannel({
    AppPermissionSnapshot? initialSnapshot,
    this.available = true,
  }) : currentSnapshot =
           initialSnapshot ??
           const AppPermissionSnapshot(
             isLoaded: true,
             microphoneGranted: false,
             cameraGranted: false,
             notificationsGranted: false,
             exactAlarmGranted: false,
           );

  bool available;
  AppPermissionSnapshot currentSnapshot;
  int checkCount = 0;
  int openSettingsCount = 0;
  final List<AppPermissionType> requestedTypes = <AppPermissionType>[];

  @override
  Future<AppPermissionSnapshot?> checkPermissions() async {
    checkCount++;
    if (!available) return null;
    return currentSnapshot;
  }

  @override
  Future<AppPermissionSnapshot?> requestPermission(
    AppPermissionType type,
  ) async {
    requestedTypes.add(type);
    if (!available) return null;
    currentSnapshot = switch (type) {
      AppPermissionType.microphone => currentSnapshot.copyWith(
        isLoaded: true,
        microphoneGranted: true,
      ),
      AppPermissionType.camera => currentSnapshot.copyWith(
        isLoaded: true,
        cameraGranted: true,
      ),
      AppPermissionType.notifications => currentSnapshot.copyWith(
        isLoaded: true,
        notificationsGranted: true,
      ),
      AppPermissionType.exactAlarm => currentSnapshot.copyWith(
        isLoaded: true,
        exactAlarmGranted: true,
      ),
    };
    return currentSnapshot;
  }

  @override
  Future<bool> openAppSettings() async {
    openSettingsCount++;
    return available;
  }
}

final class _FakeSpeechInputChannel extends SpeechInputChannel {
  _FakeSpeechInputChannel({required this.hasPermission});

  bool hasPermission;
  int openVoiceSettingsCalls = 0;

  @override
  Future<SpeechAvailability> checkAvailability() async {
    return SpeechAvailability(
      available: true,
      hasPermission: hasPermission,
      isOfflineEngine: true,
    );
  }

  @override
  Future<bool> openVoiceSettings() async {
    openVoiceSettingsCalls++;
    return true;
  }

  @override
  Future<SpeechInputResult> listen({
    String locale = 'zh-CN',
    String? prompt,
  }) async => const SpeechInputResult.cancelled();
}

final class _FakeNotificationAdapter implements NotificationPluginAdapter {
  _FakeNotificationAdapter({
    required this.notificationsEnabled,
    required this.exactAlarmPermitted,
  });

  bool notificationsEnabled;
  bool exactAlarmPermitted;
  int requestPermissionsCalls = 0;
  int requestExactAlarmCalls = 0;

  @override
  Future<void> initialize({
    void Function(String? payload)? onDidReceivePayload,
  }) async {}

  @override
  Future<bool> requestPermissions() async {
    requestPermissionsCalls++;
    notificationsEnabled = true;
    return true;
  }

  @override
  Future<bool> areNotificationsEnabled() async => notificationsEnabled;

  @override
  Future<bool> hasExactAlarmPermission() async => exactAlarmPermitted;

  @override
  Future<bool> requestExactAlarmPermission() async {
    requestExactAlarmCalls++;
    exactAlarmPermitted = true;
    return true;
  }

  @override
  Future<bool> openAppNotificationSettings() async => true;

  @override
  Future<void> zonedSchedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required bool useExactAlarm,
    required String channelId,
    required String channelName,
    required String channelDescription,
    String? payload,
  }) async {}

  @override
  Future<void> cancel(int id) async {}

  @override
  Future<void> cancelAll() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppPermissionsController with native channel', () {
    test('initial refresh loads live snapshot cleanly', () async {
      final fakeChannel = _FakeAppPermissionsChannel(
        initialSnapshot: const AppPermissionSnapshot(
          isLoaded: true,
          microphoneGranted: true,
          cameraGranted: false,
          notificationsGranted: true,
          exactAlarmGranted: false,
        ),
      );

      final container = ProviderContainer(
        overrides: [
          appPermissionsChannelProvider.overrideWithValue(fakeChannel),
        ],
      );
      addTearDown(container.dispose);

      expect(
        container.read(appPermissionsControllerProvider),
        AppPermissionSnapshot.unknown,
      );

      final loaded = await container
          .read(appPermissionsControllerProvider.notifier)
          .refresh();

      expect(loaded.isLoaded, isTrue);
      expect(loaded.microphoneGranted, isTrue);
      expect(loaded.cameraGranted, isFalse);
      expect(loaded.notificationsGranted, isTrue);
      expect(loaded.exactAlarmGranted, isFalse);
      expect(loaded.isGranted(AppPermissionType.microphone), isTrue);
      expect(loaded.isGranted(AppPermissionType.camera), isFalse);
      expect(loaded.isGranted(AppPermissionType.notifications), isTrue);
      expect(loaded.isGranted(AppPermissionType.exactAlarm), isFalse);
      expect(container.read(appPermissionsControllerProvider), loaded);
    });

    test(
      'requesting each permission updates controller state immediately',
      () async {
        final fakeChannel = _FakeAppPermissionsChannel(
          initialSnapshot: const AppPermissionSnapshot(
            isLoaded: true,
            microphoneGranted: false,
            cameraGranted: false,
            notificationsGranted: false,
            exactAlarmGranted: false,
          ),
        );

        final container = ProviderContainer(
          overrides: [
            appPermissionsChannelProvider.overrideWithValue(fakeChannel),
          ],
        );
        addTearDown(container.dispose);

        final controller = container.read(
          appPermissionsControllerProvider.notifier,
        );
        await controller.refresh();

        await controller.request(AppPermissionType.microphone);
        expect(
          container.read(appPermissionsControllerProvider).microphoneGranted,
          isTrue,
        );
        expect(
          container.read(appPermissionsControllerProvider).cameraGranted,
          isFalse,
        );

        await controller.request(AppPermissionType.camera);
        expect(
          container.read(appPermissionsControllerProvider).cameraGranted,
          isTrue,
        );

        await controller.request(AppPermissionType.notifications);
        expect(
          container.read(appPermissionsControllerProvider).notificationsGranted,
          isTrue,
        );
        // Must NOT conflate notifications with exactAlarm!
        expect(
          container.read(appPermissionsControllerProvider).exactAlarmGranted,
          isFalse,
        );

        await controller.request(AppPermissionType.exactAlarm);
        expect(
          container.read(appPermissionsControllerProvider).exactAlarmGranted,
          isTrue,
        );
        expect(fakeChannel.requestedTypes, <AppPermissionType>[
          AppPermissionType.microphone,
          AppPermissionType.camera,
          AppPermissionType.notifications,
          AppPermissionType.exactAlarm,
        ]);
      },
    );

    test(
      'keeps notificationsGranted and exactAlarmGranted strictly distinct',
      () async {
        final fakeChannel = _FakeAppPermissionsChannel(
          initialSnapshot: const AppPermissionSnapshot(
            isLoaded: true,
            microphoneGranted: false,
            cameraGranted: false,
            notificationsGranted: true,
            exactAlarmGranted: false,
          ),
        );

        final container = ProviderContainer(
          overrides: [
            appPermissionsChannelProvider.overrideWithValue(fakeChannel),
          ],
        );
        addTearDown(container.dispose);

        final snapshot = await container
            .read(appPermissionsControllerProvider.notifier)
            .refresh();
        expect(snapshot.notificationsGranted, isTrue);
        expect(snapshot.exactAlarmGranted, isFalse);
        expect(snapshot.isGranted(AppPermissionType.notifications), isTrue);
        expect(snapshot.isGranted(AppPermissionType.exactAlarm), isFalse);
      },
    );

    test('reflects external OS permission changes immediately on refresh', () async {
      final fakeChannel = _FakeAppPermissionsChannel(
        initialSnapshot: const AppPermissionSnapshot(
          isLoaded: true,
          microphoneGranted: false,
          cameraGranted: true,
          notificationsGranted: true,
          exactAlarmGranted: false,
        ),
      );

      final container = ProviderContainer(
        overrides: [
          appPermissionsChannelProvider.overrideWithValue(fakeChannel),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(
        appPermissionsControllerProvider.notifier,
      );
      await controller.refresh();
      expect(
        container.read(appPermissionsControllerProvider).exactAlarmGranted,
        isFalse,
      );

      // Simulate user granting exact alarm and revoking camera in OS Settings.
      fakeChannel.currentSnapshot = const AppPermissionSnapshot(
        isLoaded: true,
        microphoneGranted: true,
        cameraGranted: false,
        notificationsGranted: true,
        exactAlarmGranted: true,
      );

      await controller.refresh();
      final updated = container.read(appPermissionsControllerProvider);
      expect(updated.microphoneGranted, isTrue);
      expect(updated.cameraGranted, isFalse);
      expect(updated.notificationsGranted, isTrue);
      expect(updated.exactAlarmGranted, isTrue);
    });
  });

  group('AppPermissionsController fallback when native channel returns null', () {
    test(
      'falls back cleanly without throwing and keeps mic/notif/exactAlarm distinct',
      () async {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);

        final fakeChannel = _FakeAppPermissionsChannel(available: false);
        final fakeSpeech = _FakeSpeechInputChannel(hasPermission: true);
        final fakeNotifAdapter = _FakeNotificationAdapter(
          notificationsEnabled: true,
          exactAlarmPermitted: false,
        );
        final scheduler = LocalNotificationScheduler(
          database: db,
          pluginAdapter: fakeNotifAdapter,
        );

        final container = ProviderContainer(
          overrides: [
            appPermissionsChannelProvider.overrideWithValue(fakeChannel),
            speechInputChannelProvider.overrideWithValue(fakeSpeech),
            notificationSchedulerProvider.overrideWithValue(scheduler),
          ],
        );
        addTearDown(container.dispose);

        final controller = container.read(
          appPermissionsControllerProvider.notifier,
        );
        final snapshot = await controller.refresh();

        expect(snapshot.isLoaded, isTrue);
        expect(snapshot.microphoneGranted, isTrue);
        expect(snapshot.cameraGranted, isFalse);
        expect(snapshot.notificationsGranted, isTrue);
        expect(snapshot.exactAlarmGranted, isFalse);

        // Requesting exactAlarm via fallback calls requestExactAlarmPermission
        // and refreshes immediately without conflating.
        final afterExactRequest = await controller.request(
          AppPermissionType.exactAlarm,
        );
        expect(fakeNotifAdapter.requestExactAlarmCalls, 1);
        expect(afterExactRequest.exactAlarmGranted, isTrue);
        expect(afterExactRequest.notificationsGranted, isTrue);
      },
    );
  });

  group('MethodChannelAppPermissionsChannel', () {
    const channel = MethodChannel(
      MethodChannelAppPermissionsChannel.channelName,
    );

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('returns null/false gracefully when plugin is missing', () async {
      const permissionsChannel = MethodChannelAppPermissionsChannel();
      expect(await permissionsChannel.checkPermissions(), isNull);
      expect(
        await permissionsChannel.requestPermission(AppPermissionType.camera),
        isNull,
      );
      expect(await permissionsChannel.openAppSettings(), isFalse);
    });

    test('parses live permission map from native method channel', () async {
      String? lastRequestedPermission;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'checkPermissions') {
              return <String, bool>{
                'microphone': true,
                'camera': false,
                'notifications': true,
                'exactAlarm': false,
              };
            }
            if (call.method == 'requestPermission') {
              lastRequestedPermission =
                  (call.arguments as Map<Object?, Object?>)['permission']
                      as String?;
              return <String, bool>{
                'microphone': true,
                'camera': true,
                'notifications': true,
                'exactAlarm': false,
              };
            }
            if (call.method == 'openAppSettings') {
              return true;
            }
            return null;
          });

      const permissionsChannel = MethodChannelAppPermissionsChannel();
      final checked = await permissionsChannel.checkPermissions();
      expect(
        checked,
        const AppPermissionSnapshot(
          isLoaded: true,
          microphoneGranted: true,
          cameraGranted: false,
          notificationsGranted: true,
          exactAlarmGranted: false,
        ),
      );

      final requested = await permissionsChannel.requestPermission(
        AppPermissionType.camera,
      );
      expect(lastRequestedPermission, 'camera');
      expect(requested?.cameraGranted, isTrue);
      expect(await permissionsChannel.openAppSettings(), isTrue);
    });
  });
}
