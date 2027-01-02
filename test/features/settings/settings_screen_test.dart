import 'dart:io';

import 'package:coinpouch/app/l10n/app_localizations.dart';
import 'package:coinpouch/app/platform/app_permissions_channel.dart';
import 'package:coinpouch/app/platform/speech_input_channel.dart';
import 'package:coinpouch/app/providers/app_preferences_provider.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/core/database/app_database.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/core/security/app_lock_service.dart';
import 'package:coinpouch/core/widgets/widgets.dart';
import 'package:coinpouch/features/claims/presentation/claims_ui_helpers.dart';
import 'package:coinpouch/features/ledger/data/ledger_providers.dart';
import 'package:coinpouch/features/ledger/presentation/monthly_budget_sheet.dart';
import 'package:coinpouch/features/onboarding/onboarding.dart';
import 'package:coinpouch/features/settings/domain/backup_reminder_state.dart';
import 'package:coinpouch/features/settings/presentation/app_lock_gate.dart';
import 'package:coinpouch/features/settings/presentation/backup_reminder_provider.dart';
import 'package:coinpouch/features/settings/presentation/settings_providers.dart';
import 'package:coinpouch/features/settings/presentation/settings_screen.dart';
import 'package:coinpouch/features/settings/presentation/work_mode_provider.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

// -----------------------------------------------------------------------------
// In-Memory Security, Backup & Notification Fakes
// -----------------------------------------------------------------------------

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
  _FakeBiometricAdapter({
    this.supported = false,
    this.succeed = false,
  });

  bool supported;
  bool succeed;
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
    return succeed;
  }
}

final class _FakeBackupPort implements BackupPort {
  String? lastExportPassphrase;
  String? lastExportPath;
  String? lastRestorePassphrase;
  String? lastRestorePath;

  @override
  Future<BackupExportResult> exportEncryptedBackup(
    String passphrase,
    String outputPath,
  ) async {
    lastExportPassphrase = passphrase;
    lastExportPath = outputPath;
    return BackupExportResult(
      outputPath: outputPath,
      fileSizeBytes: 4096,
      attachmentCount: 2,
      exportedAtUtc: DateTime.utc(2026, 12, 27),
    );
  }

  @override
  Future<BackupRestoreResult> restoreEncryptedBackup(
    String passphrase,
    String backupFilePath,
  ) async {
    lastRestorePassphrase = passphrase;
    lastRestorePath = backupFilePath;
    return BackupRestoreResult(
      restoredAttachmentCount: 2,
      schemaVersion: 1,
      restoredAtUtc: DateTime.utc(2026, 12, 27),
    );
  }
}

final class _FakeBackupFilePicker implements BackupFilePickerPort {
  _FakeBackupFilePicker(this.pathToReturn);

  final String? pathToReturn;

  @override
  Future<String?> pickBackupFile() async => pathToReturn;
}

final class _FakeSharePort implements PackSharePort {
  final List<List<String>> sharedFiles = <List<String>>[];

  @override
  Future<void> shareFiles(
    List<String> filePaths, {
    String? subject,
    String? text,
  }) async {
    sharedFiles.add(List<String>.of(filePaths));
  }
}

final class _FakeNotificationScheduler implements NotificationSchedulerPort {
  bool exactAlarmGranted = false;
  int requestPermissionCalls = 0;
  int reconcileCalls = 0;

  @override
  Future<bool> requestPermissions() async {
    requestPermissionCalls++;
    exactAlarmGranted = true;
    return true;
  }

  @override
  Future<bool> hasExactAlarmPermission() async => exactAlarmGranted;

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
  }) async {
    reconcileCalls++;
  }
}

final class _FakeAppPermissionsChannel implements AppPermissionsChannel {
  _FakeAppPermissionsChannel({
    required AppPermissionSnapshot initial,
  }) : snapshot = initial;

  AppPermissionSnapshot snapshot;
  final List<AppPermissionType> requestedTypes = <AppPermissionType>[];
  int openSettingsCalls = 0;

  @override
  Future<AppPermissionSnapshot?> checkPermissions() async => snapshot;

  @override
  Future<AppPermissionSnapshot?> requestPermission(
    AppPermissionType type,
  ) async {
    requestedTypes.add(type);
    snapshot = switch (type) {
      AppPermissionType.microphone => snapshot.copyWith(
        isLoaded: true,
        microphoneGranted: true,
      ),
      AppPermissionType.camera => snapshot.copyWith(
        isLoaded: true,
        cameraGranted: true,
      ),
      AppPermissionType.notifications => snapshot.copyWith(
        isLoaded: true,
        notificationsGranted: true,
      ),
      AppPermissionType.exactAlarm => snapshot.copyWith(
        isLoaded: true,
        exactAlarmGranted: true,
      ),
    };
    return snapshot;
  }

  @override
  Future<bool> openAppSettings() async {
    openSettingsCalls++;
    return true;
  }
}

final class _FakeSpeechInputChannel implements SpeechInputChannel {
  _FakeSpeechInputChannel({
    this.availability = const SpeechAvailability(
      available: true,
      hasPermission: true,
      hasRecognitionService: true,
    ),
  });

  SpeechAvailability availability;
  int openSettingsCalls = 0;

  @override
  Future<SpeechInputResult> listen({
    String locale = 'zh-CN',
    String? prompt,
  }) async => const SpeechInputResult.cancelled();

  @override
  Future<SpeechAvailability> checkAvailability() async => availability;

  @override
  Future<void> cancelListen() async {}

  @override
  Future<bool> openVoiceSettings() async {
    openSettingsCalls++;
    return true;
  }

  @override
  Stream<SpeechSessionEvent> watchEvents() =>
      const Stream<SpeechSessionEvent>.empty();

  @override
  Future<SpeechInputStatus> startSession({String locale = 'zh-CN'}) async =>
      SpeechInputStatus.ok;

  @override
  Future<void> restartSession() async {}

  @override
  Future<String?> finishSession() async => null;
}

class _SettingsHarnessApp extends ConsumerWidget {
  const _SettingsHarnessApp({required this.home});

  final Widget home;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(appThemeModeProvider);
    final locale = ref.watch(appLocaleProvider);
    return MaterialApp(
      theme: CoinPouchTheme.light,
      darkTheme: CoinPouchTheme.dark,
      themeMode: themeMode,
      locale: locale ?? const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: home,
    );
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final fixedClockUtc = DateTime.utc(2026, 12, 20, 10, 0);

  Future<void> disposeWidgetAndDb(WidgetTester tester, AppDatabase db) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    await tester.runAsync(db.close);
  }

  group('SettingsScreen & AppLockGate widget tests', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('coinpouch_settings_test_');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    testWidgets(
      'SettingsScreen updates base currency, language, theme mode, PIN app lock, encrypted backup, and notification health',
      (tester) async {
        final db = AppDatabase.inMemory();
        final workModeStorage = InMemoryWorkModeStorage();
        final store = _MemorySecureStore();
        final biometric = _FakeBiometricAdapter(supported: false);
        final lockService = AppLockService(
          secureStore: store,
          biometricAdapter: biometric,
          pbkdf2Iterations: 1000,
        );
        final fakeBackup = _FakeBackupPort();
        final fakeShare = _FakeSharePort();
        final fakeScheduler = _FakeNotificationScheduler();
        var openedSystemSettings = false;

        final overrides = <Override>[
          appDatabaseProvider.overrideWithValue(db),
          ledgerClockProvider.overrideWithValue(() => fixedClockUtc),
          workModeStorageProvider.overrideWithValue(workModeStorage),
          backupReminderStorageProvider.overrideWithValue(
            InMemoryBackupReminderStorage(initialRecord: null),
          ),
          appLockServiceProvider.overrideWithValue(lockService),
          backupPortProvider.overrideWithValue(fakeBackup),
          backupFilePickerProvider.overrideWithValue(
            _FakeBackupFilePicker('${tempDir.path}/restore.lgbk'),
          ),
          backupExportDirectoryProvider.overrideWithValue(() async => tempDir),
          packSharePortProvider.overrideWithValue(fakeShare),
          notificationSchedulerProvider.overrideWithValue(fakeScheduler),
          openNotificationSettingsProvider.overrideWithValue(() async {
            openedSystemSettings = true;
            return true;
          }),
        ];

        await tester.pumpWidget(
          ProviderScope(
            retry: (retryCount, error) => null,
            overrides: overrides,
            child: const _SettingsHarnessApp(home: SettingsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        final ctx = tester.element(find.byType(SettingsScreen));
        final container = ProviderScope.containerOf(ctx);

        // 1. Default Base Currency picker
        await tester.tap(find.byKey(const ValueKey('settings_currency_tile')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('currency_option_USD')));
        await tester.pumpAndSettle();
        expect(container.read(appPreferencesProvider).defaultBaseCurrency, 'USD');

        // 2. Theme Mode selector (Light -> Dark)
        await tester.scrollUntilVisible(find.text('Dark'), 200);
        await tester.ensureVisible(find.text('Dark'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Dark'));
        await tester.pumpAndSettle();
        expect(container.read(appThemeModeProvider), ThemeMode.dark);
        expect(Theme.of(tester.element(find.byType(SettingsScreen))).brightness, Brightness.dark);

        // 3. Language selector (English -> 简体中文 -> English)
        await tester.ensureVisible(find.text('简体中文'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('简体中文'));
        await tester.pumpAndSettle();
        expect(container.read(appLocaleProvider), const Locale('zh'));
        expect(find.byType(BrandAppBar), findsOneWidget);
        expect(find.text('小钱兜'), findsOneWidget);
        await tester.ensureVisible(find.text('English'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('English'));
        await tester.pumpAndSettle();
        expect(container.read(appLocaleProvider), const Locale('en'));

        // 4. Verify dedicated PIN copy before & after enabling 6-digit PIN
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('settings_pin_tile')),
          200,
        );
        final pinTileFinder = find.byKey(const ValueKey('settings_pin_tile'));
        expect(
          find.descendant(of: pinTileFinder, matching: find.text('6-Digit App PIN')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: pinTileFinder, matching: find.text('Not set')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: pinTileFinder, matching: find.text('Set PIN')),
          findsOneWidget,
        );

        // App Lock toggle triggers 6-digit PIN setup when biometrics unavailable
        await tester.tap(find.byKey(const ValueKey('settings_app_lock_switch')));
        await tester.pumpAndSettle();
        expect(find.text('Enter 6-digit PIN'), findsOneWidget);
        expect(find.text('Confirm 6-digit PIN'), findsOneWidget);
        await tester.enterText(find.byKey(const ValueKey('pin_input_field')), '246810');
        await tester.enterText(find.byKey(const ValueKey('pin_confirm_field')), '246810');
        await tester.tap(find.byKey(const ValueKey('pin_save_button')));
        await tester.pumpAndSettle();

        expect(await lockService.isLockEnabled(), isTrue);
        expect(await lockService.verifyPin('246810'), isTrue);
        expect(
          find.descendant(of: pinTileFinder, matching: find.text('PIN enabled')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: pinTileFinder, matching: find.text('Change PIN')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: pinTileFinder, matching: find.text('Verified')),
          findsNothing,
        );

        // 5. Encrypted Backup Export dialog
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('settings_backup_export_tile')),
          200,
        );
        await tester.tap(find.byKey(const ValueKey('settings_backup_export_tile')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('backup_export_passphrase_field')),
          'StrongPass!2026',
        );
        await tester.enterText(
          find.byKey(const ValueKey('backup_export_confirm_field')),
          'StrongPass!2026',
        );
        await tester.tap(find.byKey(const ValueKey('backup_export_confirm_button')));
        await tester.pumpAndSettle();

        expect(fakeBackup.lastExportPassphrase, 'StrongPass!2026');
        await tester.tap(find.byKey(const ValueKey('backup_export_share_button')));
        await tester.pumpAndSettle();
        expect(fakeShare.sharedFiles.length, 1);
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();

        // 6. Encrypted Backup Restore dialog
        await tester.tap(find.byKey(const ValueKey('settings_backup_restore_tile')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('backup_restore_pick_file_button')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('backup_restore_passphrase_field')),
          'StrongPass!2026',
        );
        await tester.tap(find.byKey(const ValueKey('backup_restore_confirm_button')));
        await tester.pumpAndSettle();
        expect(fakeBackup.lastRestorePassphrase, 'StrongPass!2026');
        expect(fakeBackup.lastRestorePath, '${tempDir.path}/restore.lgbk');

        // 7. Notifications Health Check section
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('settings_open_notif_settings_button')),
          200,
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey('settings_request_notif_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('settings_request_notif_button')));
        await tester.pumpAndSettle();
        expect(fakeScheduler.requestPermissionCalls, 1);

        await tester.ensureVisible(
          find.byKey(const ValueKey('settings_open_notif_settings_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('settings_open_notif_settings_button')));
        await tester.pumpAndSettle();
        expect(openedSystemSettings, isTrue);

        // 8. Local-first privacy statement, v1.1.0 version & no onboarding replay entry
        await tester.scrollUntilVisible(
          find.textContaining('100% offline-first'),
          200,
        );
        expect(find.textContaining('100% offline-first'), findsOneWidget);
        expect(find.text('v1.1.0 (Build 2)'), findsOneWidget);
        expect(find.byKey(const ValueKey('settings_user_guide_tile')), findsNothing);

        await disposeWidgetAndDb(tester, db);
      },
    );

    test('FileWorkModeStorage persists, reads, and clears work_mode_v2.txt offline', () async {
      final storage = FileWorkModeStorage(
        directoryProvider: () async => tempDir,
      );
      expect(await storage.read(), isNull);

      await storage.write(WorkMode.claims);
      expect(File('${tempDir.path}/${FileWorkModeStorage.fileName}').existsSync(), isTrue);
      expect(await storage.read(), WorkMode.claims);

      await storage.write(WorkMode.ledger);
      expect(await storage.read(), WorkMode.ledger);

      await storage.clear();
      expect(await storage.read(), isNull);
    });

    testWidgets(
      'SettingsScreen toggles WorkMode, persists offline via WorkModeStorage, and edits Monthly Budget in Drift',
      (tester) async {
        final db = AppDatabase.inMemory();
        final workModeStorage = InMemoryWorkModeStorage();
        final store = _MemorySecureStore();
        final lockService = AppLockService(
          secureStore: store,
          biometricAdapter: _FakeBiometricAdapter(supported: false),
          pbkdf2Iterations: 1000,
        );

        final fakeSpeech = _FakeSpeechInputChannel(
          availability: const SpeechAvailability(
            available: true,
            hasPermission: false,
            hasRecognitionService: true,
          ),
        );
        final navigatedLocations = <String>[];
        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              ledgerClockProvider.overrideWithValue(() => fixedClockUtc),
              workModeStorageProvider.overrideWithValue(workModeStorage),
              appLockServiceProvider.overrideWithValue(lockService),
              speechInputChannelProvider.overrideWithValue(fakeSpeech),
            ],
            child: _SettingsHarnessApp(
              home: SettingsScreen(
                onNavigate: navigatedLocations.add,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final ctx = tester.element(find.byType(SettingsScreen));
        final container = ProviderScope.containerOf(ctx);

        // Upgraded UI v2/v3/v3.1 cards + colorful squircles + BrandAppBar rendered
        expect(find.byType(BrandAppBar), findsOneWidget);
        expect(find.byType(ElevatedSurfaceCard), findsWidgets);
        expect(find.byType(CategorySquircle), findsWidgets);

        // V3.1 Default Payment Account tile opens picker & updates provider
        final defaultAccountTile = find.byKey(
          const ValueKey('settings_default_account_tile'),
        );
        expect(defaultAccountTile, findsOneWidget);
        await tester.tap(defaultAccountTile);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('payment_account_option_alipay')),
        );
        await tester.pumpAndSettle();
        expect(
          container.read(lastUsedPaymentAccountProvider),
          PaymentAccount.alipay,
        );

        // V3.1 Voice Guide tile shows status badge and opens VoiceGuideSheet
        final voiceGuideTile = find.byKey(
          const ValueKey('settings_voice_guide_tile'),
        );
        expect(voiceGuideTile, findsOneWidget);
        expect(
          find.byKey(const ValueKey('settings_voice_status_badge')),
          findsOneWidget,
        );
        await tester.tap(voiceGuideTile);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('voice_guide_sheet')), findsOneWidget);
        await tester.tap(find.byKey(const Key('voice_guide_open_settings')));
        await tester.pumpAndSettle();
        expect(fakeSpeech.openSettingsCalls, 1);
        Navigator.of(tester.element(find.byKey(const Key('voice_guide_sheet')))).pop();
        await tester.pumpAndSettle();

        // Piggy Bank, Settlements (Reimburse & IOU), and Shield entry tiles navigate properly
        final piggyTile = find.byKey(const ValueKey('settings_piggy_bank_tile'));
        await tester.scrollUntilVisible(piggyTile, 150);
        await tester.ensureVisible(piggyTile);
        await tester.pumpAndSettle();
        await tester.tap(piggyTile);
        await tester.pumpAndSettle();
        expect(navigatedLocations, contains('/piggy-bank'));

        final settlementsTile = find.byKey(
          const ValueKey('settings_settlements_tile'),
        );
        await tester.scrollUntilVisible(settlementsTile, 150);
        await tester.ensureVisible(settlementsTile);
        await tester.pumpAndSettle();
        expect(settlementsTile, findsOneWidget);
        await tester.tap(settlementsTile);
        await tester.pumpAndSettle();
        expect(navigatedLocations, contains('/claims'));

        final shieldTile = find.byKey(const ValueKey('settings_shield_tile'));
        await tester.scrollUntilVisible(shieldTile, 150);
        await tester.ensureVisible(shieldTile);
        await tester.pumpAndSettle();
        await tester.tap(shieldTile);
        await tester.pumpAndSettle();
        expect(navigatedLocations, contains('/shield'));

        // Scroll back to top for WorkMode & Monthly Budget controls
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('settings_work_mode_selector')),
          -200,
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey('settings_work_mode_selector')),
        );
        await tester.pumpAndSettle();

        // 1. WorkMode defaults synchronously to WorkMode.ledger
        expect(container.read(workModeProvider), WorkMode.ledger);
        final workModeSelector = tester.widget<SegmentedButton<WorkMode>>(
          find.byKey(const ValueKey('settings_work_mode_selector')),
        );
        expect(workModeSelector.showSelectedIcon, isFalse);

        // Toggle to Balances First -> persists via WorkModeStorage
        await tester.tap(find.text('Balances First'));
        await tester.pumpAndSettle();
        expect(container.read(workModeProvider), WorkMode.claims);
        expect(workModeStorage.modeSync, WorkMode.claims);

        // Toggle back to Bookkeeping First
        await tester.tap(find.text('Bookkeeping First'));
        await tester.pumpAndSettle();
        expect(container.read(workModeProvider), WorkMode.ledger);
        expect(workModeStorage.modeSync, WorkMode.ledger);

        // 2. Monthly Budget row initially shows Not set
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('settings_monthly_budget_tile')),
            matching: find.text('Not set'),
          ),
          findsOneWidget,
        );

        // Open unified MonthlyBudgetSheet, pick ¥5,000 preset, verify daily safe preview, and save
        await tester.tap(find.byKey(const ValueKey('settings_monthly_budget_tile')));
        await tester.pumpAndSettle();
        expect(find.byType(MonthlyBudgetSheet), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('budget_preset_500000')));
        await tester.pumpAndSettle();

        // Dec 20..Dec 31 = 12 days inclusive -> floor(500000 / 12) = 41666 -> ¥416.66/day
        expect(
          find.text('12 days left this month · Safe ¥416.66/day'),
          findsOneWidget,
        );

        // Toggle exclude reimbursable off and save
        await tester.tap(
          find.byKey(const ValueKey('monthly_budget_exclude_reimb_switch')),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('monthly_budget_save_button')));
        await tester.pumpAndSettle();

        final persistedBudget = await container
            .read(ledgerRepositoryProvider)
            .getMonthlyBudget('2026-12');
        expect(persistedBudget, isNotNull);
        expect(persistedBudget!.budget, Money(amountMinor: 500000, currencyCode: 'CNY'));
        expect(persistedBudget.excludeReimbursable, isFalse);

        expect(
          find.descendant(
            of: find.byKey(const ValueKey('settings_monthly_budget_tile')),
            matching: find.text('¥5,000.00'),
          ),
          findsOneWidget,
        );

        // Re-open sheet and remove budget
        await tester.tap(find.byKey(const ValueKey('settings_monthly_budget_tile')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('monthly_budget_clear_button')));
        await tester.pumpAndSettle();

        expect(
          await container.read(ledgerRepositoryProvider).getMonthlyBudget('2026-12'),
          isNull,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('settings_monthly_budget_tile')),
            matching: find.text('Not set'),
          ),
          findsOneWidget,
        );

        await disposeWidgetAndDb(tester, db);
      },
    );

    testWidgets(
      'SettingsScreen renders single-line ZH segmented buttons and dedicated ZH PIN copy on vivo X60 viewport (360x792dp)',
      (tester) async {
        final db = AppDatabase.inMemory();
        tester.view.physicalSize = const Size(1080, 2376);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.reset);

        final store = _MemorySecureStore();
        final lockService = AppLockService(
          secureStore: store,
          biometricAdapter: _FakeBiometricAdapter(supported: false),
          pbkdf2Iterations: 1000,
        );

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              ledgerClockProvider.overrideWithValue(() => fixedClockUtc),
              workModeStorageProvider.overrideWithValue(
                InMemoryWorkModeStorage(initialMode: WorkMode.claims),
              ),
              appLockServiceProvider.overrideWithValue(lockService),
              appLocaleProvider.overrideWith(_ChineseLocaleNotifier.new),
              onboardingStorageProvider.overrideWithValue(
                InMemoryOnboardingStorage(initialCompleted: true),
              ),
            ],
            child: const _SettingsHarnessApp(home: SettingsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // All three SegmentedButtons hide the selected checkmark icon to prevent wrapping
        void expectSingleLineSegments(Finder selectorFinder) {
          final textFinder = find.descendant(
            of: selectorFinder,
            matching: find.byType(Text),
          );
          expect(textFinder, findsWidgets);
          for (final element in textFinder.evaluate()) {
            final renderParagraph = element.renderObject! as RenderParagraph;
            final plain = renderParagraph.text.toPlainText();
            final boxes = renderParagraph.getBoxesForSelection(
              TextSelection(baseOffset: 0, extentOffset: plain.length),
            );
            final distinctLines = boxes.map((b) => b.top.round()).toSet();
            expect(
              distinctLines.length,
              1,
              reason: 'Segment "$plain" wrapped onto multiple lines',
            );
            expect(renderParagraph.maxLines, 1);
            expect(renderParagraph.softWrap, isFalse);
          }
        }

        final workModeFinder = find.byKey(
          const ValueKey('settings_work_mode_selector'),
        );
        final workModeSelector = tester.widget<SegmentedButton<WorkMode>>(
          workModeFinder,
        );
        expect(workModeSelector.showSelectedIcon, isFalse);
        expect(workModeSelector.selected, {WorkMode.claims});
        expectSingleLineSegments(workModeFinder);

        final langFinder = find.byKey(
          const ValueKey('settings_language_selector'),
        );
        await tester.scrollUntilVisible(langFinder, 200);
        await tester.ensureVisible(langFinder);
        await tester.pumpAndSettle();
        final langSelector = tester.widget<SegmentedButton<String>>(langFinder);
        expect(langSelector.showSelectedIcon, isFalse);
        expectSingleLineSegments(langFinder);

        final themeFinder = find.byKey(
          const ValueKey('settings_theme_selector'),
        );
        await tester.scrollUntilVisible(themeFinder, 200);
        await tester.ensureVisible(themeFinder);
        await tester.pumpAndSettle();
        final themeSelector = tester.widget<SegmentedButton<ThemeMode>>(
          themeFinder,
        );
        expect(themeSelector.showSelectedIcon, isFalse);
        expectSingleLineSegments(themeFinder);

        // Verify dedicated ZH PIN labels before & after setting PIN
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('settings_pin_tile')),
          200,
        );
        final pinTile = find.byKey(const ValueKey('settings_pin_tile'));
        expect(
          find.descendant(of: pinTile, matching: find.text('6 位应用密码 (PIN)')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: pinTile, matching: find.text('未设置')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: pinTile, matching: find.text('设置密码')),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(const ValueKey('settings_pin_action_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('settings_pin_action_button')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const ValueKey('pin_input_field')), '123456');
        await tester.enterText(find.byKey(const ValueKey('pin_confirm_field')), '123456');
        await tester.tap(find.byKey(const ValueKey('pin_save_button')));
        await tester.pumpAndSettle();

        expect(
          find.descendant(of: pinTile, matching: find.text('已设置')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: pinTile, matching: find.text('修改密码')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await disposeWidgetAndDb(tester, db);
      },
    );

    testWidgets(
      'AppLockGate blocks wrapped app when enabled, rejects wrong PIN, and unlocks with valid 6-digit PIN',
      (tester) async {
        final store = _MemorySecureStore();
        final biometric = _FakeBiometricAdapter(supported: true, succeed: false);
        final lockService = AppLockService(
          secureStore: store,
          biometricAdapter: biometric,
          pbkdf2Iterations: 1000,
        );
        await lockService.setPin('135790');
        await lockService.setLockEnabled(true);

        await tester.pumpWidget(
          ProviderScope(
            retry: (retryCount, error) => null,
            overrides: [
              appLockServiceProvider.overrideWithValue(lockService),
              appThemeModeProvider.overrideWith(_DarkThemeNotifier.new),
            ],
            child: const _SettingsHarnessApp(
              home: AppLockGate(
                child: Scaffold(
                  body: Center(child: Text('PROTECTED_APP_SHELL')),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Biometric attempt fired automatically, failed, so lock screen & PIN keypad stay visible
        expect(biometric.authenticateCalls, greaterThanOrEqualTo(1));
        expect(find.byKey(const ValueKey('app_lock_gate_overlay')), findsOneWidget);
        expect(find.text('PROTECTED_APP_SHELL'), findsNothing);

        // Enter wrong 6-digit PIN: 000000
        for (var i = 0; i < 6; i++) {
          await tester.tap(find.byKey(const ValueKey('app_lock_digit_0')));
          await tester.pump();
        }
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('app_lock_pin_error')), findsOneWidget);
        expect(find.text('PROTECTED_APP_SHELL'), findsNothing);

        // Enter correct 6-digit PIN: 135790
        for (final digit in const ['1', '3', '5', '7', '9', '0']) {
          await tester.tap(find.byKey(ValueKey('app_lock_digit_$digit')));
          await tester.pump();
        }
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('app_lock_gate_overlay')), findsNothing);
        expect(find.text('PROTECTED_APP_SHELL'), findsOneWidget);
      },
    );

    testWidgets(
      'SettingsScreen displays 4 distinct permission rows without conflating notifications and exact alarms, grants immediately on 1-tap, and refreshes both Settings and open VoiceGuideSheet on resume',
      (tester) async {
        final db = AppDatabase.inMemory();
        final store = _MemorySecureStore();
        final lockService = AppLockService(
          secureStore: store,
          biometricAdapter: _FakeBiometricAdapter(supported: false),
          pbkdf2Iterations: 1000,
        );
        final fakePerms = _FakeAppPermissionsChannel(
          initial: const AppPermissionSnapshot(
            isLoaded: true,
            notificationsGranted: true,
            exactAlarmGranted: false,
            microphoneGranted: false,
            cameraGranted: false,
          ),
        );
        final fakeSpeech = _FakeSpeechInputChannel(
          availability: const SpeechAvailability(
            available: true,
            hasPermission: false,
            hasRecognitionService: true,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              ledgerClockProvider.overrideWithValue(() => fixedClockUtc),
              workModeStorageProvider.overrideWithValue(
                InMemoryWorkModeStorage(),
              ),
              appLockServiceProvider.overrideWithValue(lockService),
              appPermissionsChannelProvider.overrideWithValue(fakePerms),
              speechInputChannelProvider.overrideWithValue(fakeSpeech),
            ],
            child: const _SettingsHarnessApp(home: SettingsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Scroll to System Permissions section
        final notifRow = find.byKey(
          const ValueKey('settings_perm_row_notifications'),
        );
        final exactAlarmRow = find.byKey(
          const ValueKey('settings_perm_row_exactAlarm'),
        );
        final micRow = find.byKey(
          const ValueKey('settings_perm_row_microphone'),
        );
        final cameraRow = find.byKey(
          const ValueKey('settings_perm_row_camera'),
        );

        await tester.scrollUntilVisible(cameraRow, 200);
        await tester.pumpAndSettle();

        // (a) Notifications=Granted and ExactAlarm=Not Granted are strictly distinct
        expect(
          find.descendant(of: notifRow, matching: find.text('Granted')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: exactAlarmRow, matching: find.text('Not Granted')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: micRow, matching: find.text('Not Granted')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: cameraRow, matching: find.text('Not Granted')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('settings_exact_alarm_badge')),
            matching: find.text('Not Granted'),
          ),
          findsOneWidget,
        );

        // (b) 1-tap authorize on exactAlarm immediately flips exactAlarm row & badge to Granted
        await tester.ensureVisible(
          find.byKey(const ValueKey('settings_perm_action_exactAlarm')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('settings_perm_action_exactAlarm')),
        );
        await tester.pumpAndSettle();

        expect(fakePerms.requestedTypes, contains(AppPermissionType.exactAlarm));
        expect(
          find.descendant(of: exactAlarmRow, matching: find.text('Granted')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('settings_exact_alarm_badge')),
            matching: find.text('Granted'),
          ),
          findsOneWidget,
        );

        // 1-tap authorize on microphone immediately flips microphone row to Granted
        fakeSpeech.availability = const SpeechAvailability(
          available: true,
          hasPermission: true,
          hasRecognitionService: true,
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey('settings_perm_action_microphone')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('settings_perm_action_microphone')),
        );
        await tester.pumpAndSettle();

        expect(fakePerms.requestedTypes, contains(AppPermissionType.microphone));
        expect(
          find.descendant(of: micRow, matching: find.text('Granted')),
          findsOneWidget,
        );

        // (c) Simulate mic revoked + camera granted externally while backgrounded,
        // open VoiceGuideSheet while mic is needed, then grant mic in OS Settings
        // and resume -> both VoiceGuideSheet and Settings badges update immediately.
        fakePerms.snapshot = fakePerms.snapshot.copyWith(
          microphoneGranted: false,
          cameraGranted: false,
        );
        fakeSpeech.availability = const SpeechAvailability(
          available: true,
          hasPermission: false,
          hasRecognitionService: true,
        );
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();

        final voiceGuideTile = find.byKey(
          const ValueKey('settings_voice_guide_tile'),
        );
        await tester.scrollUntilVisible(voiceGuideTile, -200);
        await tester.ensureVisible(voiceGuideTile);
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byKey(const ValueKey('settings_voice_status_badge')),
            matching: find.text('Mic Needed'),
          ),
          findsOneWidget,
        );

        await tester.tap(voiceGuideTile);
        await tester.pumpAndSettle();
        final guideSheet = find.byKey(const Key('voice_guide_sheet'));
        expect(guideSheet, findsOneWidget);
        expect(
          find.descendant(of: guideSheet, matching: find.text('Mic Needed')),
          findsOneWidget,
        );

        // User grants microphone & camera in OS Settings and returns to app
        fakePerms.snapshot = fakePerms.snapshot.copyWith(
          microphoneGranted: true,
          cameraGranted: true,
        );
        fakeSpeech.availability = const SpeechAvailability(
          available: true,
          hasPermission: true,
          hasRecognitionService: true,
        );
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();

        // VoiceGuideSheet badge flipped from Mic Needed -> Ready immediately
        expect(
          find.descendant(of: guideSheet, matching: find.text('Ready')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: guideSheet, matching: find.text('Mic Needed')),
          findsNothing,
        );

        // Close sheet and confirm Settings screen badges also refreshed
        Navigator.of(tester.element(guideSheet)).pop();
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('settings_voice_status_badge')),
            matching: find.text('Ready'),
          ),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(cameraRow, 200);
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: cameraRow, matching: find.text('Granted')),
          findsOneWidget,
        );

        await disposeWidgetAndDb(tester, db);
      },
    );

    testWidgets(
      'Plaintext CSV export tile requires confirmation, skips on cancel, and exports 6 UTF-8 BOM CSV files on confirm',
      (tester) async {
        final db = AppDatabase.inMemory();
        final store = _MemorySecureStore();
        final lockService = AppLockService(
          secureStore: store,
          biometricAdapter: _FakeBiometricAdapter(supported: false),
          pbkdf2Iterations: 1000,
        );
        final fakeShare = _FakeSharePort();

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              ledgerClockProvider.overrideWithValue(() => fixedClockUtc),
              workModeStorageProvider.overrideWithValue(
                InMemoryWorkModeStorage(),
              ),
              backupReminderStorageProvider.overrideWithValue(
                InMemoryBackupReminderStorage(initialRecord: null),
              ),
              appLockServiceProvider.overrideWithValue(lockService),
              backupExportDirectoryProvider.overrideWithValue(
                () async => tempDir,
              ),
              packSharePortProvider.overrideWithValue(fakeShare),
            ],
            child: const _SettingsHarnessApp(home: SettingsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        final plaintextTile = find.byKey(
          const ValueKey('settings_plaintext_export_tile'),
        );
        await tester.scrollUntilVisible(plaintextTile, 200);
        await tester.ensureVisible(plaintextTile);
        await tester.pumpAndSettle();

        // Tap tile -> confirmation dialog appears; cancel must NOT export or share
        await tester.tap(plaintextTile);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('plaintext_export_confirm_dialog')),
          findsOneWidget,
        );
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(fakeShare.sharedFiles, isEmpty);
        expect(tempDir.listSync(), isEmpty);

        // Tap tile again -> confirm -> exports 6 UTF-8 BOM .csv files & shares them
        await tester.tap(plaintextTile);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('plaintext_export_confirm_dialog')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey('plaintext_export_confirm_button')),
        );
        for (var i = 0; i < 60 && fakeShare.sharedFiles.isEmpty; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();

        expect(fakeShare.sharedFiles.length, 1);
        final sharedPaths = fakeShare.sharedFiles.single;
        expect(sharedPaths.length, 6);
        for (final path in sharedPaths) {
          expect(path.endsWith('.csv'), isTrue);
          final file = File(path);
          expect(file.existsSync(), isTrue);
          final bytes = file.readAsBytesSync();
          expect(bytes.length, greaterThanOrEqualTo(3));
          expect(bytes.sublist(0, 3), <int>[0xEF, 0xBB, 0xBF]);
        }

        await disposeWidgetAndDb(tester, db);
      },
    );

    testWidgets(
      'Backup reminder banner shows on fresh install, dismisses with timestamp, and clears after encrypted backup when >30d overdue',
      (tester) async {
        // Part 1: Fresh install (never backed up) -> banner appears, dismiss hides it & stores dismissedAtUtc
        final db1 = AppDatabase.inMemory();
        final freshStorage = InMemoryBackupReminderStorage(
          initialRecord: const BackupReminderRecord(),
        );
        final lockService1 = AppLockService(
          secureStore: _MemorySecureStore(),
          biometricAdapter: _FakeBiometricAdapter(supported: false),
          pbkdf2Iterations: 1000,
        );

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              appDatabaseProvider.overrideWithValue(db1),
              ledgerClockProvider.overrideWithValue(() => fixedClockUtc),
              backupReminderClockProvider.overrideWithValue(
                () => fixedClockUtc,
              ),
              backupReminderStorageProvider.overrideWithValue(freshStorage),
              workModeStorageProvider.overrideWithValue(
                InMemoryWorkModeStorage(),
              ),
              appLockServiceProvider.overrideWithValue(lockService1),
            ],
            child: const _SettingsHarnessApp(home: SettingsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        final bannerFinder = find.byKey(
          const ValueKey('settings_backup_reminder_banner'),
        );
        await tester.scrollUntilVisible(bannerFinder, 200);
        await tester.ensureVisible(bannerFinder);
        await tester.pumpAndSettle();
        expect(bannerFinder, findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('settings_backup_reminder_dismiss')),
        );
        await tester.pumpAndSettle();
        expect(bannerFinder, findsNothing);
        expect(freshStorage.recordSync?.dismissedAtUtc, fixedClockUtc);

        await disposeWidgetAndDb(tester, db1);

        // Part 2: >30d overdue backup -> completing encrypted backup records lastBackupAtUtc & hides banner
        final db2 = AppDatabase.inMemory();
        final overdueStorage = InMemoryBackupReminderStorage(
          initialRecord: BackupReminderRecord(
            lastBackupAtUtc: DateTime.utc(2026, 11, 10, 10, 0),
          ),
        );
        final fakeBackup = _FakeBackupPort();
        final lockService2 = AppLockService(
          secureStore: _MemorySecureStore(),
          biometricAdapter: _FakeBiometricAdapter(supported: false),
          pbkdf2Iterations: 1000,
        );

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              appDatabaseProvider.overrideWithValue(db2),
              ledgerClockProvider.overrideWithValue(() => fixedClockUtc),
              backupReminderClockProvider.overrideWithValue(
                () => fixedClockUtc,
              ),
              backupReminderStorageProvider.overrideWithValue(overdueStorage),
              workModeStorageProvider.overrideWithValue(
                InMemoryWorkModeStorage(),
              ),
              appLockServiceProvider.overrideWithValue(lockService2),
              backupPortProvider.overrideWithValue(fakeBackup),
              backupExportDirectoryProvider.overrideWithValue(
                () async => tempDir,
              ),
              packSharePortProvider.overrideWithValue(_FakeSharePort()),
            ],
            child: const _SettingsHarnessApp(home: SettingsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(bannerFinder, 200);
        await tester.ensureVisible(bannerFinder);
        await tester.pumpAndSettle();
        expect(bannerFinder, findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('settings_backup_reminder_cta')),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey('backup_export_passphrase_field')),
          'StrongPass!2026',
        );
        await tester.enterText(
          find.byKey(const ValueKey('backup_export_confirm_field')),
          'StrongPass!2026',
        );
        await tester.tap(
          find.byKey(const ValueKey('backup_export_confirm_button')),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();

        expect(
          overdueStorage.recordSync?.lastBackupAtUtc,
          DateTime.utc(2026, 12, 27),
        );
        expect(overdueStorage.recordSync?.dismissedAtUtc, isNull);
        expect(bannerFinder, findsNothing);

        await disposeWidgetAndDb(tester, db2);
      },
    );

    testWidgets(
      'SettingsScreen(initialAction: backup) auto-opens backup export dialog',
      (tester) async {
        final db = AppDatabase.inMemory();
        final lockService = AppLockService(
          secureStore: _MemorySecureStore(),
          biometricAdapter: _FakeBiometricAdapter(supported: false),
          pbkdf2Iterations: 1000,
        );

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              ledgerClockProvider.overrideWithValue(() => fixedClockUtc),
              workModeStorageProvider.overrideWithValue(
                InMemoryWorkModeStorage(),
              ),
              backupReminderStorageProvider.overrideWithValue(
                InMemoryBackupReminderStorage(initialRecord: null),
              ),
              appLockServiceProvider.overrideWithValue(lockService),
            ],
            child: const _SettingsHarnessApp(
              home: SettingsScreen(initialAction: 'backup'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('backup_export_passphrase_field')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('backup_export_confirm_button')),
          findsOneWidget,
        );

        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        await disposeWidgetAndDb(tester, db);
      },
    );
  });
}

class _DarkThemeNotifier extends AppThemeModeNotifier {
  @override
  ThemeMode build() => ThemeMode.dark;
}

class _ChineseLocaleNotifier extends AppLocaleNotifier {
  @override
  Locale? build() => const Locale('zh');
}
