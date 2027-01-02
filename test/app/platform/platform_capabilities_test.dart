import 'package:coinpouch/app/l10n/app_localizations.dart';
import 'package:coinpouch/app/platform/app_permissions_channel.dart';
import 'package:coinpouch/app/platform/platform_capabilities.dart';
import 'package:coinpouch/app/platform/speech_input_channel.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/core/database/app_database.dart';
import 'package:coinpouch/core/security/app_lock_service.dart';
import 'package:coinpouch/features/ledger/data/ledger_providers.dart';
import 'package:coinpouch/features/ledger/presentation/voice_guide_sheet.dart';
import 'package:coinpouch/features/settings/presentation/backup_reminder_provider.dart';
import 'package:coinpouch/features/settings/presentation/settings_screen.dart';
import 'package:coinpouch/features/settings/presentation/work_mode_provider.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

final class _MemorySecureStore implements SecureKeyValueStore {
  final Map<String, String> _map = <String, String>{};

  @override
  Future<String?> read(String key) async => _map[key];

  @override
  Future<void> write(String key, String value) async => _map[key] = value;

  @override
  Future<void> delete(String key) async => _map.remove(key);
}

final class _FakeBiometricAdapter implements BiometricAuthAdapter {
  @override
  Future<bool> isDeviceSupported() async => false;

  @override
  Future<bool> canCheckBiometrics() async => false;

  @override
  Future<List<BiometricType>> getAvailableBiometrics() async => const [];

  @override
  Future<bool> authenticate({
    required String localizedReason,
    bool biometricOnly = false,
  }) async => false;
}

final class _FakeAppPermissionsChannel implements AppPermissionsChannel {
  const _FakeAppPermissionsChannel(this.snapshot);

  final AppPermissionSnapshot snapshot;

  @override
  Future<AppPermissionSnapshot?> checkPermissions() async => snapshot;

  @override
  Future<AppPermissionSnapshot?> requestPermission(
    AppPermissionType type,
  ) async => snapshot;

  @override
  Future<bool> openAppSettings() async => true;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('PlatformCapabilities.forPlatform', () {
    test('returns full Android capability set for TargetPlatform.android', () {
      final caps = PlatformCapabilities.forPlatform(TargetPlatform.android);

      expect(caps.isIOS, isFalse);
      expect(caps.isAndroid, isTrue);
      expect(caps.supportsOfflineSherpaVoice, isTrue);
      expect(caps.supportsSystemShareIntent, isTrue);
      expect(caps.supportsExactAlarmSetting, isTrue);
      expect(caps.supportsSqlCipher, isTrue);
      expect(caps.supportsInAppFileImportAndShare, isTrue);
      expect(caps.supportsLocalNotifications, isTrue);
      expect(caps.supportsBiometricLock, isTrue);
    });

    test('returns iOS capability set for TargetPlatform.iOS', () {
      final caps = PlatformCapabilities.forPlatform(TargetPlatform.iOS);

      expect(caps.isIOS, isTrue);
      expect(caps.isAndroid, isFalse);
      expect(caps.supportsOfflineSherpaVoice, isFalse);
      expect(caps.supportsSystemShareIntent, isFalse);
      expect(caps.supportsExactAlarmSetting, isFalse);
      expect(caps.supportsSqlCipher, isTrue);
      expect(caps.supportsInAppFileImportAndShare, isTrue);
      expect(caps.supportsLocalNotifications, isTrue);
      expect(caps.supportsBiometricLock, isTrue);
    });

    test('returns desktop capability set for windows and macOS', () {
      for (final platform in const <TargetPlatform>[
        TargetPlatform.windows,
        TargetPlatform.macOS,
      ]) {
        final caps = PlatformCapabilities.forPlatform(platform);

        expect(caps.isIOS, isFalse);
        expect(caps.isAndroid, isFalse);
        expect(caps.supportsOfflineSherpaVoice, isFalse);
        expect(caps.supportsSystemShareIntent, isFalse);
        expect(caps.supportsExactAlarmSetting, isFalse);
        expect(caps.supportsSqlCipher, isTrue);
        expect(caps.supportsInAppFileImportAndShare, isTrue);
        expect(caps.supportsLocalNotifications, isTrue);
        expect(caps.supportsBiometricLock, isTrue);
      }
    });

    test('PlatformCapabilities.current honors debugDefaultTargetPlatformOverride', () {
      try {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        expect(PlatformCapabilities.current.isIOS, isTrue);
        expect(PlatformCapabilities.current.supportsOfflineSherpaVoice, isFalse);

        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        expect(PlatformCapabilities.current.isAndroid, isTrue);
        expect(PlatformCapabilities.current.supportsOfflineSherpaVoice, isTrue);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });

  group('iOS widget adaptations', () {
    testWidgets(
      'VoiceGuideSheet renders iOS fallback notice and prioritizes keyboard dictation on iOS',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);

        var keyboardTapped = false;
        var openSettingsTapped = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: CoinPouchTheme.light,
            locale: const Locale('zh'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: FilledButton(
                    key: const ValueKey('open_voice_guide_trigger'),
                    onPressed: () {
                      showVoiceGuideSheet(
                        context,
                        availability: const SpeechAvailability(
                          available: false,
                          hasPermission: false,
                        ),
                        onOpenSettings: () => openSettingsTapped = true,
                        onUseKeyboardVoice: () => keyboardTapped = true,
                      );
                    },
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('open_voice_guide_trigger')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('voice_guide_sheet')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('voice_guide_ios_fallback_notice')),
          findsOneWidget,
        );
        expect(find.text('iOS 暂未内置离线语音引擎'), findsOneWidget);
        // Android OEM speech-service step is not shown on iOS.
        expect(find.textContaining('国产机型'), findsNothing);

        // Keyboard dictation button is prioritized as a primary FilledButton.
        final keyboardBtnFinder = find.byKey(
          const Key('voice_guide_keyboard_fallback'),
        );
        expect(keyboardBtnFinder, findsOneWidget);
        expect(
          tester.widget(keyboardBtnFinder),
          isA<FilledButton>(),
        );

        await tester.tap(keyboardBtnFinder);
        await tester.pumpAndSettle();
        expect(keyboardTapped, isTrue);
        expect(openSettingsTapped, isFalse);
      },
    );

    testWidgets(
      'SettingsScreen renders iOS capability notice, hides exactAlarm & OEM tips, and keeps notifications/mic/camera rows on iOS',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);

        final db = AppDatabase.inMemory();
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(milliseconds: 50));
          await tester.pumpAndSettle();
          await tester.runAsync(db.close);
        });

        final lockService = AppLockService(
          secureStore: _MemorySecureStore(),
          biometricAdapter: _FakeBiometricAdapter(),
          pbkdf2Iterations: 1000,
        );
        const fakePermissions = _FakeAppPermissionsChannel(
          AppPermissionSnapshot(
            isLoaded: true,
            notificationsGranted: true,
            exactAlarmGranted: false,
            microphoneGranted: false,
            cameraGranted: true,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              ledgerClockProvider.overrideWithValue(
                () => DateTime.utc(2026, 12, 20, 10, 0),
              ),
              workModeStorageProvider.overrideWithValue(
                InMemoryWorkModeStorage(),
              ),
              backupReminderStorageProvider.overrideWithValue(
                InMemoryBackupReminderStorage(initialRecord: null),
              ),
              appLockServiceProvider.overrideWithValue(lockService),
              appPermissionsChannelProvider.overrideWithValue(fakePermissions),
            ],
            child: MaterialApp(
              theme: CoinPouchTheme.light,
              locale: const Locale('zh'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: const SettingsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final noticeFinder = find.byKey(
          const ValueKey('settings_ios_capability_notice'),
        );
        await tester.scrollUntilVisible(noticeFinder, 250);
        await tester.pumpAndSettle();

        expect(noticeFinder, findsOneWidget);
        expect(find.text('iOS 自测版功能说明'), findsOneWidget);

        // Scroll slightly further so all permission rows are visible in viewport.
        final cameraRowFinder = find.byKey(
          const ValueKey('settings_perm_row_camera'),
        );
        await tester.scrollUntilVisible(cameraRowFinder, 200);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('settings_perm_row_notifications')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('settings_perm_row_microphone')),
          findsOneWidget,
        );
        expect(cameraRowFinder, findsOneWidget);

        // Android-only exactAlarm row and OEM keepalive tips must be hidden.
        expect(
          find.byKey(const ValueKey('settings_perm_row_exactAlarm')),
          findsNothing,
        );
        expect(find.textContaining('小米'), findsNothing);
        expect(find.textContaining('华为'), findsNothing);
      },
    );
  });
}
