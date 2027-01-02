import 'dart:typed_data';

import 'package:coinpouch/app/l10n/app_localizations.dart';
import 'package:coinpouch/app/platform/app_permissions_channel.dart';
import 'package:coinpouch/app/platform/speech_input_channel.dart';
import 'package:coinpouch/app/router/app_router.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/core/database/app_database.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/exchange_rate_repository.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/core/security/app_lock_service.dart';
import 'package:coinpouch/core/widgets/widgets.dart';
import 'package:coinpouch/features/dashboard/presentation/dashboard_providers.dart';
import 'package:coinpouch/features/ledger/data/drift_ledger_repository.dart';
import 'package:coinpouch/features/ledger/data/ledger_providers.dart';
import 'package:coinpouch/features/ledger/domain/ledger_repository.dart';
import 'package:coinpouch/features/onboarding/onboarding.dart';
import 'package:coinpouch/features/settings/presentation/work_mode_provider.dart';
import 'package:coinpouch/features/subscriptions/data/drift_subscription_repository.dart';
import 'package:coinpouch/features/subscriptions/domain/subscription_repository.dart';
import 'package:coinpouch/features/subscriptions/presentation/subscription_ui_helpers.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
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

final class _FakeVaultPort implements AttachmentVaultPort {
  @override
  Future<VaultStoredFile> importFile(
    String sourcePath,
    AttachmentFileType type,
  ) async => VaultStoredFile(
    localRelPath: 'vault/dummy.jpg',
    sha256Hash: '0' * 64,
    fileSizeBytes: 128,
    mimeType: 'image/jpeg',
  );

  @override
  Future<String> resolveAbsolutePath(String localRelPath) async => localRelPath;

  @override
  Future<Uint8List> readDecryptedBytes(String localRelPath) async =>
      Uint8List(0);

  @override
  Future<void> deleteFile(String localRelPath) async {}
}

final class _FakeNotificationScheduler implements NotificationSchedulerPort {
  @override
  Future<bool> hasExactAlarmPermission() async => true;

  @override
  Future<bool> requestPermissions() async => true;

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

final class _FakeAppPermissionsChannel implements AppPermissionsChannel {
  @override
  Future<AppPermissionSnapshot?> checkPermissions() async =>
      const AppPermissionSnapshot(
        isLoaded: true,
        microphoneGranted: true,
        cameraGranted: true,
        notificationsGranted: true,
        exactAlarmGranted: true,
      );

  @override
  Future<AppPermissionSnapshot?> requestPermission(
    AppPermissionType type,
  ) async => checkPermissions();

  @override
  Future<bool> openAppSettings() async => true;
}

final class _FakeSpeechInputChannel implements SpeechInputChannel {
  @override
  Future<SpeechInputResult> listen({
    String locale = 'zh-CN',
    String? prompt,
  }) async => const SpeechInputResult.cancelled();

  @override
  Future<SpeechAvailability> checkAvailability() async =>
      const SpeechAvailability(
        available: true,
        hasPermission: true,
        hasRecognitionService: true,
      );

  @override
  Future<void> cancelListen() async {}

  @override
  Future<bool> openVoiceSettings() async => true;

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

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final fixedClock = DateTime(2026, 12, 20, 10, 0);
  final fixedClockUtc = DateTime.utc(2026, 12, 20, 10, 0);

  Future<({AppDatabase db, ProviderContainer container})> mountShellApp(
    WidgetTester tester, {
    int rowsPerMonth = 8,
  }) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.inMemory();
    final fxRepo = DriftExchangeRateRepository(db);
    final ledgerRepo = DriftLedgerRepository(
      db: db,
      exchangeRateRepository: fxRepo,
      defaultBaseCurrency: 'CNY',
      clockUtc: () => fixedClockUtc,
    );
    final subRepo = DriftSubscriptionRepository(
      db,
      clockUtc: () => fixedClockUtc,
    );

    // Seed rich data in November + December before mounting the widget tree.
    for (var i = 0; i < rowsPerMonth; i++) {
      await ledgerRepo.addTransaction(
        LedgerTransactionDraft(
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amount: Money(amountMinor: 2500 + i * 300, currencyCode: 'CNY'),
          account: PaymentAccount.wechat,
          occurredAtUtc: DateTime.utc(2026, 12, 18 - (i % 15), 9),
          merchant: 'Dec Merchant #$i',
          baseCurrency: 'CNY',
        ),
      );
      await ledgerRepo.addTransaction(
        LedgerTransactionDraft(
          type: LedgerTransactionType.expense,
          category: LedgerCategory.transport,
          amount: Money(amountMinor: 1800 + i * 200, currencyCode: 'CNY'),
          account: PaymentAccount.alipay,
          occurredAtUtc: DateTime.utc(2026, 11, 20 - (i % 15), 9),
          merchant: 'Nov Merchant #$i',
          baseCurrency: 'CNY',
        ),
      );
    }

    for (var i = 0; i < 6; i++) {
      await subRepo.createSubscription(
        SubscriptionDraft(
          name: i == 0 ? 'Trial Cloud Pro' : 'Service #$i',
          category: SubscriptionCategory.cloud,
          amount: Money(amountMinor: 3000 + i * 500, currencyCode: 'CNY'),
          billingCycle: BillingCycle.monthly,
          nextBillingAtUtc: DateTime.utc(2026, 12, 22 + i),
          isTrial: i == 0,
          trialEndsAtUtc: i == 0 ? DateTime.utc(2026, 12, 23) : null,
        ),
      );
    }

    final lockService = AppLockService(
      secureStore: _MemorySecureStore(),
      biometricAdapter: _FakeBiometricAdapter(),
      pbkdf2Iterations: 1000,
    );

    final router = createAppRouter(initialLocation: AppRoutePaths.workspace);
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          ledgerClockProvider.overrideWithValue(() => fixedClockUtc),
          dashboardClockProvider.overrideWithValue(() => fixedClock),
          subscriptionsClockProvider.overrideWithValue(() => fixedClockUtc),
          attachmentVaultProvider.overrideWithValue(_FakeVaultPort()),
          notificationSchedulerProvider.overrideWithValue(
            _FakeNotificationScheduler(),
          ),
          workModeStorageProvider.overrideWithValue(
            InMemoryWorkModeStorage(initialMode: WorkMode.ledger),
          ),
          onboardingStorageProvider.overrideWithValue(
            InMemoryOnboardingStorage(initialCompleted: true),
          ),
          appLockServiceProvider.overrideWithValue(lockService),
          appPermissionsChannelProvider.overrideWithValue(
            _FakeAppPermissionsChannel(),
          ),
          speechInputChannelProvider.overrideWithValue(
            _FakeSpeechInputChannel(),
          ),
        ],
        child: MaterialApp.router(
          theme: CoinPouchTheme.light,
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    );
    return (db: db, container: container);
  }

  Future<void> disposeShellApp(WidgetTester tester, AppDatabase db) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.runAsync(db.close);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets(
    'Ledger scrolled halfway + month switch retains scroll position with zero spinner flicker',
    (tester) async {
      final env = await mountShellApp(tester, rowsPerMonth: 12);
      final container = env.container;

      final ledgerScrollFinder = find.byKey(
        const PageStorageKey<String>('ledger_scroll_view'),
      );
      expect(ledgerScrollFinder, findsOneWidget);
      final ledgerController = tester
          .widget<CustomScrollView>(ledgerScrollFinder)
          .controller!;
      expect(ledgerController.hasClients, isTrue);
      expect(ledgerController.position.maxScrollExtent, greaterThanOrEqualTo(300));

      // Scroll Ledger halfway down (>= 180px) while keeping month switcher visible.
      ledgerController.jumpTo(190);
      await tester.pumpAndSettle();
      final initialOffset = ledgerController.offset;
      expect(initialOffset, greaterThanOrEqualTo(180));

      // Tap previous month and verify frame-by-frame: zero CircularProgressIndicator,
      // selected month updates to Nov, and scroll offset is preserved (not reset to 0).
      final prevBtn = find.byKey(const ValueKey('ledger_prev_month'));
      expect(prevBtn, findsOneWidget);
      await tester.tap(prevBtn);
      for (var frame = 0; frame < 8; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(find.byType(CircularProgressIndicator), findsNothing);
      }
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(
        container.read(ledgerSelectedMonthProvider),
        (year: 2026, month: 11),
      );
      expect(ledgerController.hasClients, isTrue);
      expect(ledgerController.offset, greaterThanOrEqualTo(150));

      // Tap next month back to Dec and verify zero spinner + scroll offset preserved.
      final nextBtn = find.byKey(const ValueKey('ledger_next_month'));
      expect(nextBtn, findsOneWidget);
      await tester.tap(nextBtn);
      for (var frame = 0; frame < 8; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(find.byType(CircularProgressIndicator), findsNothing);
      }
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(
        container.read(ledgerSelectedMonthProvider),
        (year: 2026, month: 12),
      );
      expect(ledgerController.hasClients, isTrue);
      expect(ledgerController.offset, greaterThanOrEqualTo(150));

      await disposeShellApp(tester, env.db);
    },
  );

  testWidgets(
    'Dashboard scrolled halfway + month switch retains scroll position with zero spinner flicker',
    (tester) async {
      final env = await mountShellApp(tester, rowsPerMonth: 10);
      final container = env.container;

      // Switch to Tab 2 (Dashboard / Overview).
      await tester.tap(find.byKey(const ValueKey('shell_nav_tab_2')));
      await tester.pumpAndSettle();

      final dashScrollFinder = find.byKey(
        const PageStorageKey<String>('dashboard_scroll_view'),
      );
      expect(dashScrollFinder, findsOneWidget);
      final dashController = tester
          .widget<CustomScrollView>(dashScrollFinder)
          .controller!;
      expect(dashController.hasClients, isTrue);

      // Scroll Dashboard down to offset >= 180.
      dashController.jumpTo(200);
      await tester.pumpAndSettle();
      expect(dashController.offset, greaterThanOrEqualTo(180));

      // Switch to previous month via provider and verify frame-by-frame.
      container.read(dashboardSelectedMonthProvider.notifier).previousMonth();
      for (var frame = 0; frame < 8; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(find.byType(CircularProgressIndicator), findsNothing);
      }
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(
        container.read(dashboardSelectedMonthProvider),
        (year: 2026, month: 11),
      );
      expect(dashController.hasClients, isTrue);
      expect(dashController.offset, greaterThanOrEqualTo(150));

      // Switch back to next month via provider and verify frame-by-frame.
      container.read(dashboardSelectedMonthProvider.notifier).nextMonth();
      for (var frame = 0; frame < 8; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(find.byType(CircularProgressIndicator), findsNothing);
      }
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(
        container.read(dashboardSelectedMonthProvider),
        (year: 2026, month: 12),
      );
      expect(dashController.hasClients, isTrue);
      expect(dashController.offset, greaterThanOrEqualTo(150));

      // Scroll back so dashboard_month_prev is visible and tap it directly.
      dashController.jumpTo(0);
      await tester.pumpAndSettle();
      final prevMonthBtn = find.byKey(const ValueKey('dashboard_month_prev'));
      expect(prevMonthBtn, findsOneWidget);
      await tester.tap(prevMonthBtn);
      for (var frame = 0; frame < 8; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(find.byType(CircularProgressIndicator), findsNothing);
      }
      await tester.pumpAndSettle();
      expect(
        container.read(dashboardSelectedMonthProvider),
        (year: 2026, month: 11),
      );

      await disposeShellApp(tester, env.db);
    },
  );

  testWidgets(
    'Rapidly switching 4 shell tabs 24+ times preserves ALL tab state (Ledger draft/filter/scroll, Subscriptions filter, Dashboard scroll/month), constant backdrop accentSeed, and zero loading flashes',
    (tester) async {
      final env = await mountShellApp(tester, rowsPerMonth: 10);
      final container = env.container;

      // 0. On Ledger (Tab 0): enter draft text, select expense filter, and scroll >= 150.
      final freeRecordField = find.byKey(
        const ValueKey('free_record_text_field'),
      );
      expect(freeRecordField, findsOneWidget);
      await tester.enterText(freeRecordField, 'Coffee 28');
      await tester.pumpAndSettle();

      final ledgerScrollFinder = find.byKey(
        const PageStorageKey<String>('ledger_scroll_view'),
      );
      expect(ledgerScrollFinder, findsOneWidget);
      final ledgerController = tester
          .widget<CustomScrollView>(ledgerScrollFinder)
          .controller!;
      expect(ledgerController.hasClients, isTrue);

      ledgerController.jumpTo(180);
      await tester.pumpAndSettle();
      final savedLedgerOffset = ledgerController.offset;
      expect(savedLedgerOffset, greaterThanOrEqualTo(150));

      final expenseFilterChip = find.byKey(
        const ValueKey('ledger_filter_expense'),
      );
      expect(expenseFilterChip, findsOneWidget);
      await tester.tap(expenseFilterChip);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(expenseFilterChip).selected, isTrue);

      // 1. Switch to Subscriptions (tab 1) and select a non-default filter (Trial).
      await tester.tap(find.byKey(const ValueKey('shell_nav_tab_1')));
      await tester.pumpAndSettle();

      final trialChipFinder = find.byKey(const ValueKey('subs_filter_trials'));
      expect(trialChipFinder, findsOneWidget);
      await tester.tap(trialChipFinder);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(trialChipFinder).selected, isTrue);

      // 2. Switch to Overview / Dashboard (tab 2), change month to previous month,
      // and scroll Dashboard down past offset >= 150.
      await tester.tap(find.byKey(const ValueKey('shell_nav_tab_2')));
      await tester.pumpAndSettle();

      final prevMonthBtn = find.byKey(const ValueKey('dashboard_month_prev'));
      expect(prevMonthBtn, findsOneWidget);
      await tester.tap(prevMonthBtn);
      await tester.pumpAndSettle();
      expect(
        container.read(dashboardSelectedMonthProvider),
        (year: 2026, month: 11),
      );

      final dashScrollFinder = find.byKey(
        const PageStorageKey<String>('dashboard_scroll_view'),
      );
      expect(dashScrollFinder, findsOneWidget);
      final dashScrollView = tester.widget<CustomScrollView>(dashScrollFinder);
      final dashController = dashScrollView.controller!;
      expect(dashController.hasClients, isTrue);
      dashController.jumpTo(220);
      await tester.pumpAndSettle();
      final savedDashOffset = dashController.offset;
      expect(savedDashOffset, greaterThanOrEqualTo(150));

      // Verify shell DynamicGlassBackdrop accentSeed is pinned to 0.
      void expectConstantBackdropSeed() {
        final backdrops = tester
            .widgetList<DynamicGlassBackdrop>(find.byType(DynamicGlassBackdrop))
            .toList(growable: false);
        expect(backdrops, isNotEmpty);
        for (final backdrop in backdrops) {
          expect(backdrop.accentSeed, 0);
        }
      }

      expectConstantBackdropSeed();

      // 3. Rapidly tap bottom navigation tabs 24 times including consecutive taps
      // on shell_nav_tab_2 and fast cross-tab sequences.
      const rapidSequence = <int>[
        2, 2, 2,
        0, 2, 1, 2, 3, 2, 0, 2,
        2, 1, 3, 0, 2, 2, 1, 2, 3, 2, 0, 2, 2,
      ];
      expect(rapidSequence.length, greaterThanOrEqualTo(24));

      for (final tabIndex in rapidSequence) {
        await tester.tap(find.byKey(ValueKey('shell_nav_tab_$tabIndex')));
        await tester.pump(const Duration(milliseconds: 30));
        expect(tester.takeException(), isNull);
        expectConstantBackdropSeed();
        expect(find.byType(CircularProgressIndicator), findsNothing);
      }
      await tester.pumpAndSettle();

      // 4. Verify Dashboard scroll offset AND selected month are preserved.
      expect(
        container.read(dashboardSelectedMonthProvider),
        (year: 2026, month: 11),
      );
      expect(dashController.hasClients, isTrue);
      expect(dashController.offset, closeTo(savedDashOffset, 1.0));
      expect(find.byType(CircularProgressIndicator), findsNothing);

      // 5. Switch back to Subscriptions (tab 1) and verify Trial filter is preserved.
      await tester.tap(find.byKey(const ValueKey('shell_nav_tab_1')));
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(trialChipFinder).selected, isTrue);
      expect(tester.takeException(), isNull);

      // 6. Switch back to Ledger (tab 0) and verify scroll offset, filter chip,
      // and draft text are ALL preserved.
      await tester.tap(find.byKey(const ValueKey('shell_nav_tab_0')));
      await tester.pumpAndSettle();
      expect(ledgerController.hasClients, isTrue);
      expect(ledgerController.offset, closeTo(savedLedgerOffset, 1.0));
      expect(
        tester.widget<ChoiceChip>(expenseFilterChip).selected,
        isTrue,
      );
      ledgerController.jumpTo(0);
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(freeRecordField).controller?.text,
        'Coffee 28',
      );
      expect(tester.takeException(), isNull);

      await disposeShellApp(tester, env.db);
    },
  );
}
