import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:leakguard/app/l10n/app_localizations.dart';
import 'package:leakguard/app/platform/speech_input_channel.dart';
import 'package:leakguard/app/providers/app_preferences_provider.dart';
import 'package:leakguard/app/theme/leakguard_theme.dart';
import 'package:leakguard/core/database/app_database.dart';
import 'package:leakguard/core/domain/domain.dart';
import 'package:leakguard/core/money/money.dart';
import 'package:leakguard/core/security/app_lock_service.dart';
import 'package:leakguard/core/widgets/widgets.dart';
import 'package:leakguard/features/claims/presentation/claims_ui_helpers.dart';
import 'package:leakguard/features/ledger/data/ledger_providers.dart';
import 'package:leakguard/features/ledger/presentation/monthly_budget_sheet.dart';
import 'package:leakguard/features/onboarding/onboarding.dart';
import 'package:leakguard/features/settings/presentation/app_lock_gate.dart';
import 'package:leakguard/features/settings/presentation/settings_providers.dart';
import 'package:leakguard/features/settings/presentation/settings_screen.dart';
import 'package:leakguard/features/settings/presentation/work_mode_provider.dart';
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
      theme: LeakGuardTheme.light,
      darkTheme: LeakGuardTheme.dark,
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
      tempDir = Directory.systemTemp.createTempSync('leakguard_settings_test_');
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
        await tester.tap(find.byKey(const ValueKey('settings_request_notif_button')));
        await tester.pumpAndSettle();
        expect(fakeScheduler.requestPermissionCalls, 1);

        await tester.tap(find.byKey(const ValueKey('settings_open_notif_settings_button')));
        await tester.pumpAndSettle();
        expect(openedSystemSettings, isTrue);

        // 8. Local-first privacy statement, v3.2.2 version & no onboarding replay entry
        await tester.scrollUntilVisible(
          find.textContaining('100% offline-first'),
          200,
        );
        expect(find.textContaining('100% offline-first'), findsOneWidget);
        expect(find.text('v3.2.2 (Build 13)'), findsOneWidget);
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

        // Toggle to Reimburse & IOU First -> persists via WorkModeStorage
        await tester.tap(find.text('Reimburse & IOU First'));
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
