import 'dart:async';

import 'package:coinpouch/app/l10n/app_localizations.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/core/domain/ports.dart';
import 'package:coinpouch/core/domain/reminder_plan.dart';
import 'package:coinpouch/core/security/app_lock_service.dart';
import 'package:coinpouch/features/claims/presentation/claims_ui_helpers.dart';
import 'package:coinpouch/features/settings/presentation/app_lock_gate.dart';
import 'package:coinpouch/features/settings/presentation/settings_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

// -----------------------------------------------------------------------------
// Deterministic Security & Widget State Test Fakes
// -----------------------------------------------------------------------------

final class _MemorySecureStore implements SecureKeyValueStore {
  final Map<String, String> _values = <String, String>{};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;

  @override
  Future<void> delete(String key) async => _values.remove(key);
}

final class _ControllableBiometricAdapter implements BiometricAuthAdapter {
  _ControllableBiometricAdapter({
    this.supported = true,
    this.succeed = true,
    this.onAuthenticate,
  });

  bool supported;
  bool succeed;
  Future<bool> Function()? onAuthenticate;
  int authenticateCalls = 0;

  @override
  Future<bool> isDeviceSupported() async => supported;

  @override
  Future<bool> canCheckBiometrics() async => supported;

  @override
  Future<List<BiometricType>> getAvailableBiometrics() async =>
      supported ? const <BiometricType>[BiometricType.fingerprint] : const [];

  @override
  Future<bool> authenticate({
    required String localizedReason,
    bool biometricOnly = false,
  }) async {
    authenticateCalls++;
    if (onAuthenticate != null) {
      return onAuthenticate!();
    }
    return succeed;
  }
}

class _LifecycleProbeChild extends StatefulWidget {
  const _LifecycleProbeChild({
    required this.onInitState,
    required this.onDispose,
  });

  final VoidCallback onInitState;
  final VoidCallback onDispose;

  @override
  State<_LifecycleProbeChild> createState() => _LifecycleProbeChildState();
}

class _LifecycleProbeChildState extends State<_LifecycleProbeChild> {
  int _counter = 0;

  @override
  void initState() {
    super.initState();
    widget.onInitState();
  }

  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('CHILD_COUNTER_$_counter'),
            FilledButton(
              key: const ValueKey('increment_probe_button'),
              onPressed: () => setState(() => _counter++),
              child: const Text('INCREMENT'),
            ),
          ],
        ),
      ),
    );
  }
}

final class _SpyImagePicker extends ImagePicker {
  _SpyImagePicker(this.onPick);

  final Future<XFile?> Function(ImageSource source) onPick;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) => onPick(source);
}

final class _SpyNotificationScheduler implements NotificationSchedulerPort {
  @override
  Future<bool> requestPermissions() async => true;

  @override
  Future<bool> hasExactAlarmPermission() async => true;

  @override
  Future<void> schedule(
    ScheduledReminderPlan plan,
    String localizedTitle,
    String localizedBody, {
    String? payload,
  }) async {}

  @override
  Future<void> cancel(int notificationId) async {}

  @override
  Future<void> cancelAll() async {}

  @override
  Future<void> reconcileAllReminders({
    required LocalWallTime nowLocal,
    required DateTime todayUtc,
  }) async {}
}

Widget _buildGateHarness({
  required List<Override> overrides,
  required Widget child,
  Duration reLockGrace = const Duration(seconds: 10),
  DateTime Function()? clock,
}) {
  return ProviderScope(
    retry: (retryCount, error) => null,
    overrides: overrides,
    child: MaterialApp(
      theme: CoinPouchTheme.light,
      darkTheme: CoinPouchTheme.dark,
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: AppLockGate(
        reLockGrace: reLockGrace,
        clock: clock,
        child: child,
      ),
    ),
  );
}

void _simulateAppPause(WidgetTester tester) {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
}

void _simulateAppResume(WidgetTester tester) {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
}

void main() {
  group('AppLockGate & AppLockController regression tests', () {
    testWidgets(
      '(a) runWithLockSuppressed prevents locking across paused -> resumed (even past reLockGrace) and suppresses trailing resume bounce',
      (tester) async {
        var fakeNow = DateTime.utc(2026, 12, 28, 12, 0, 0);
        final store = _MemorySecureStore();
        final biometric = _ControllableBiometricAdapter(
          supported: true,
          succeed: true,
        );
        final lockService = AppLockService(
          secureStore: store,
          biometricAdapter: biometric,
          pbkdf2Iterations: 1000,
        );
        await lockService.setPin('135790');
        await lockService.setLockEnabled(true);

        var initCount = 0;
        var disposeCount = 0;

        await tester.pumpWidget(
          _buildGateHarness(
            reLockGrace: const Duration(seconds: 10),
            clock: () => fakeNow,
            overrides: [
              appLockServiceProvider.overrideWithValue(lockService),
              appLockClockProvider.overrideWithValue(() => fakeNow),
            ],
            child: _LifecycleProbeChild(
              onInitState: () => initCount++,
              onDispose: () => disposeCount++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Initial launch auto-authenticated with biometrics -> child visible.
        expect(find.byKey(const ValueKey('app_lock_gate_overlay')), findsNothing);
        expect(find.text('CHILD_COUNTER_0'), findsOneWidget);
        expect(initCount, 1);
        final authCallsAfterBoot = biometric.authenticateCalls;

        final container = ProviderScope.containerOf(
          tester.element(find.byType(AppLockGate)),
        );
        final controller = container.read(appLockControllerProvider.notifier);

        // Simulate a long external activity (e.g. camera open for 45s > 10s grace)
        // with nested suppression (ref-counted).
        final outerCompleter = Completer<String?>();
        final innerCompleter = Completer<void>();
        var suppressedBeforeInner = false;
        var suppressedAfterInner = false;

        final outerFuture = controller.runWithLockSuppressed<String?>(() async {
          suppressedBeforeInner = controller.isSuppressionActive;
          await controller.runWithLockSuppressed<void>(() => innerCompleter.future);
          suppressedAfterInner = controller.isSuppressionActive;
          return outerCompleter.future;
        });

        // External camera launches -> app moves to paused.
        _simulateAppPause(tester);
        await tester.pump();
        expect(suppressedBeforeInner, isTrue);

        // 45 seconds pass inside camera (far exceeding 10s reLockGrace).
        fakeNow = fakeNow.add(const Duration(seconds: 45));
        innerCompleter.complete();
        await tester.pump();
        expect(suppressedAfterInner, isTrue);
        expect(controller.isSuppressionActive, isTrue);

        // User cancels camera -> action resolves BEFORE Android delivers resumed.
        outerCompleter.complete(null);
        expect(await outerFuture, isNull);
        expect(controller.isSuppressionActive, isFalse);
        expect(controller.isAutoLockSuppressed(now: fakeNow), isTrue);

        // 300ms later Android delivers resumed -> must NOT lock!
        fakeNow = fakeNow.add(const Duration(milliseconds: 300));
        _simulateAppResume(tester);
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('app_lock_gate_overlay')), findsNothing);
        expect(find.text('CHILD_COUNTER_0'), findsOneWidget);
        expect(biometric.authenticateCalls, authCallsAfterBoot);
        expect(initCount, 1);
        expect(disposeCount, 0);

        // Even if an action throws, suppression ref-count must decrement cleanly.
        await expectLater(
          controller.runWithLockSuppressed<void>(
            () => Future<void>.error(StateError('picker failed')),
          ),
          throwsStateError,
        );
        expect(controller.isSuppressionActive, isFalse);

        // After post-activity grace expires (3s later), genuine >10s backgrounding locks.
        fakeNow = fakeNow.add(const Duration(seconds: 3));
        expect(controller.isAutoLockSuppressed(now: fakeNow), isFalse);
        biometric.succeed = false; // Keep lock screen visible for assertion.

        _simulateAppPause(tester);
        await tester.pump();
        fakeNow = fakeNow.add(const Duration(seconds: 12));
        _simulateAppResume(tester);
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('app_lock_gate_overlay')), findsOneWidget);
        expect(initCount, 1);
        expect(disposeCount, 0);
      },
    );

    testWidgets(
      '(b) genuine paused exceeding grace locks while preserving child widget State (initState == 1); inactive or brief pause never locks',
      (tester) async {
        var fakeNow = DateTime.utc(2026, 12, 28, 13, 0, 0);
        final store = _MemorySecureStore();
        final biometric = _ControllableBiometricAdapter(
          supported: false,
          succeed: false,
        );
        final lockService = AppLockService(
          secureStore: store,
          biometricAdapter: biometric,
          pbkdf2Iterations: 1000,
        );
        await lockService.setPin('246810');
        await lockService.setLockEnabled(true);

        var initCount = 0;
        var disposeCount = 0;

        await tester.pumpWidget(
          _buildGateHarness(
            reLockGrace: const Duration(seconds: 10),
            clock: () => fakeNow,
            overrides: [
              appLockServiceProvider.overrideWithValue(lockService),
              appLockClockProvider.overrideWithValue(() => fakeNow),
            ],
            child: _LifecycleProbeChild(
              onInitState: () => initCount++,
              onDispose: () => disposeCount++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Initially locked (no biometrics, PIN configured). Child is ALREADY mounted once!
        expect(find.byKey(const ValueKey('app_lock_gate_overlay')), findsOneWidget);
        expect(find.text('CHILD_COUNTER_0'), findsNothing);
        expect(initCount, 1);
        expect(disposeCount, 0);

        // Unlock with 6-digit PIN: 246810.
        for (final digit in const ['2', '4', '6', '8', '1', '0']) {
          await tester.tap(find.byKey(ValueKey('app_lock_digit_$digit')));
          await tester.pump();
        }
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('app_lock_gate_overlay')), findsNothing);
        expect(find.text('CHILD_COUNTER_0'), findsOneWidget);
        expect(initCount, 1);

        // Mutate child state to verify state persistence across future lock/unlock.
        await tester.tap(find.byKey(const ValueKey('increment_probe_button')));
        await tester.pump();
        expect(find.text('CHILD_COUNTER_1'), findsOneWidget);

        // Advance past post-auth grace.
        fakeNow = fakeNow.add(const Duration(seconds: 5));

        // 1) Transient `inactive` alone (even for 30s) must NEVER lock.
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        await tester.pump();
        fakeNow = fakeNow.add(const Duration(seconds: 30));
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('app_lock_gate_overlay')), findsNothing);
        expect(find.text('CHILD_COUNTER_1'), findsOneWidget);

        // 2) Brief `paused` (5s < 10s reLockGrace) must NOT lock.
        _simulateAppPause(tester);
        await tester.pump();
        fakeNow = fakeNow.add(const Duration(seconds: 5));
        _simulateAppResume(tester);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('app_lock_gate_overlay')), findsNothing);
        expect(find.text('CHILD_COUNTER_1'), findsOneWidget);

        // 3) Genuine `paused` exceeding 10s grace (11s) MUST lock, without unmounting child!
        _simulateAppPause(tester);
        await tester.pump();
        fakeNow = fakeNow.add(const Duration(seconds: 11));
        _simulateAppResume(tester);
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('app_lock_gate_overlay')), findsOneWidget);
        expect(find.text('CHILD_COUNTER_1'), findsNothing);
        expect(initCount, 1);
        expect(disposeCount, 0);

        // 4) Unlock again with PIN -> child State & counter preserved, initStateCount STILL == 1!
        for (final digit in const ['2', '4', '6', '8', '1', '0']) {
          await tester.tap(find.byKey(ValueKey('app_lock_digit_$digit')));
          await tester.pump();
        }
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('app_lock_gate_overlay')), findsNothing);
        expect(find.text('CHILD_COUNTER_1'), findsOneWidget);
        expect(initCount, 1);
        expect(disposeCount, 0);
      },
    );

    testWidgets(
      '(c) local_auth biometric prompt lifecycle bounce during and immediately after unlock does NOT re-lock',
      (tester) async {
        var fakeNow = DateTime.utc(2026, 12, 28, 14, 0, 0);
        final store = _MemorySecureStore();
        final authCompleter = Completer<bool>();
        final biometric = _ControllableBiometricAdapter(
          supported: true,
          onAuthenticate: () => authCompleter.future,
        );
        final lockService = AppLockService(
          secureStore: store,
          biometricAdapter: biometric,
          pbkdf2Iterations: 1000,
        );
        await lockService.setPin('135790');
        await lockService.setLockEnabled(true);

        var initCount = 0;

        await tester.pumpWidget(
          _buildGateHarness(
            // Even with zero reLockGrace, auth-in-progress + post-auth grace
            // MUST suppress BiometricPrompt lifecycle bounces!
            reLockGrace: Duration.zero,
            clock: () => fakeNow,
            overrides: [
              appLockServiceProvider.overrideWithValue(lockService),
              appLockClockProvider.overrideWithValue(() => fakeNow),
            ],
            child: _LifecycleProbeChild(
              onInitState: () => initCount++,
              onDispose: () {},
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
        await tester.pump();

        expect(biometric.authenticateCalls, 1);
        expect(find.byKey(const ValueKey('app_lock_gate_overlay')), findsOneWidget);

        // System BiometricPrompt steals focus -> inactive -> hidden -> paused while authenticating.
        _simulateAppPause(tester);
        await tester.pump();

        // User passes fingerprint unlock.
        authCompleter.complete(true);
        await tester.pump();
        await tester.pump();

        // OEM delivers resumed AND a trailing paused -> resumed bounce right after unlock (within 2s post-auth grace).
        fakeNow = fakeNow.add(const Duration(milliseconds: 200));
        _simulateAppResume(tester);
        await tester.pump();

        fakeNow = fakeNow.add(const Duration(milliseconds: 200));
        _simulateAppPause(tester);
        await tester.pump();
        fakeNow = fakeNow.add(const Duration(milliseconds: 200));
        _simulateAppResume(tester);
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('app_lock_gate_overlay')), findsNothing);
        expect(find.text('CHILD_COUNTER_0'), findsOneWidget);
        expect(biometric.authenticateCalls, 1);
        expect(initCount, 1);
      },
    );

    test(
      '(d) openNotificationSettingsProvider and default external-activity ports execute inside lock suppression',
      () async {
        final store = _MemorySecureStore();
        final lockService = AppLockService(
          secureStore: store,
          biometricAdapter: _ControllableBiometricAdapter(supported: false),
          pbkdf2Iterations: 1000,
        );
        final container = ProviderContainer(
          overrides: [
            appLockServiceProvider.overrideWithValue(lockService),
            notificationSchedulerProvider.overrideWithValue(
              _SpyNotificationScheduler(),
            ),
          ],
        );
        addTearDown(container.dispose);

        final controller = container.read(appLockControllerProvider.notifier);
        final initialEpoch = controller.suppressionEpoch;

        final openSettings = container.read(openNotificationSettingsProvider);
        await openSettings();
        expect(controller.suppressionEpoch, greaterThan(initialEpoch));
        expect(controller.isSuppressionActive, isFalse);

        // Verify DefaultReceiptMediaPicker genuinely runs camera & gallery picks
        // inside AppLockController.runWithLockSuppressed (isSuppressionActive == true).
        final activeDuringPick = <bool>[];
        final mediaPicker = DefaultReceiptMediaPicker(
          imagePicker: _SpyImagePicker((source) async {
            activeDuringPick.add(controller.isSuppressionActive);
            return XFile('/tmp/${source.name}.jpg');
          }),
          runWithLockSuppressed: controller.runWithLockSuppressed,
        );

        expect(await mediaPicker.pickFromCamera(), '/tmp/camera.jpg');
        expect(await mediaPicker.pickFromGallery(), '/tmp/gallery.jpg');
        expect(activeDuringPick, const <bool>[true, true]);
        expect(controller.isSuppressionActive, isFalse);

        // Verify DefaultPackSharePort & DefaultBackupFilePicker accept suppression runner.
        final backupPicker = DefaultBackupFilePicker(
          runWithLockSuppressed: controller.runWithLockSuppressed,
        );
        expect(backupPicker, isA<BackupFilePickerPort>());

        final sharePort = DefaultPackSharePort(
          runWithLockSuppressed: controller.runWithLockSuppressed,
        );
        expect(sharePort, isA<PackSharePort>());
      },
    );

    testWidgets(
      '(e) shows localized lockout message after 5 failed PIN attempts while keeping biometric unlock available',
      (tester) async {
        final fakeNow = DateTime.utc(2026, 12, 30, 12, 0, 0);
        final store = _MemorySecureStore();
        final biometric = _ControllableBiometricAdapter(
          supported: true,
          succeed: false,
        );
        final lockService = AppLockService(
          secureStore: store,
          biometricAdapter: biometric,
          clockUtc: () => fakeNow,
          pbkdf2Iterations: 1000,
        );
        await lockService.setPin('246810');
        await lockService.setLockEnabled(true);

        await tester.pumpWidget(
          _buildGateHarness(
            clock: () => fakeNow,
            overrides: [
              appLockServiceProvider.overrideWithValue(lockService),
              appLockClockProvider.overrideWithValue(() => fakeNow),
            ],
            child: _LifecycleProbeChild(
              onInitState: () {},
              onDispose: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('app_lock_gate_overlay')), findsOneWidget);

        // Enter wrong PIN 5 times.
        for (var attempt = 0; attempt < 5; attempt++) {
          for (final digit in const ['0', '0', '0', '0', '0', '0']) {
            await tester.tap(find.byKey(ValueKey('app_lock_digit_$digit')));
            await tester.pump();
          }
          await tester.pumpAndSettle();
        }

        expect(find.byKey(const ValueKey('app_lock_lockout_message')), findsOneWidget);
        expect(find.textContaining('30s'), findsOneWidget);

        // Biometric button stays enabled and unlocks during PIN lockout.
        biometric.succeed = true;
        await tester.tap(find.byKey(const ValueKey('app_lock_biometric_key')));
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('app_lock_gate_overlay')), findsNothing);
        expect(find.text('CHILD_COUNTER_0'), findsOneWidget);
      },
    );
  });
}
