import 'dart:async';
import 'dart:typed_data';

import 'package:coinpouch/app/app.dart';
import 'package:coinpouch/app/l10n/app_localizations.dart';
import 'package:coinpouch/app/platform/share_intent_channel.dart';
import 'package:coinpouch/app/providers/app_preferences_provider.dart';
import 'package:coinpouch/app/router/app_router.dart';
import 'package:coinpouch/app/router/workspace_hub_screen.dart';
import 'package:coinpouch/app/theme/coinpouch_icons.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/core/database/app_database.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/exchange_rate_repository.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/core/security/app_lock_service.dart';
import 'package:coinpouch/core/widgets/widgets.dart';
import 'package:coinpouch/features/claims/data/claims_providers.dart';
import 'package:coinpouch/features/claims/data/claims_repository_impl.dart';
import 'package:coinpouch/features/claims/domain/ocr_engine_port.dart';
import 'package:coinpouch/features/claims/domain/receipt_parser.dart';
import 'package:coinpouch/features/claims/presentation/claims_ui_helpers.dart';
import 'package:coinpouch/features/dashboard/dashboard.dart';
import 'package:coinpouch/features/ledger/data/drift_ledger_repository.dart';
import 'package:coinpouch/features/ledger/data/ledger_providers.dart';
import 'package:coinpouch/features/ledger/domain/ledger_repository.dart';
import 'package:coinpouch/features/ledger/domain/ledger_subscription_bridge.dart';
import 'package:coinpouch/features/ledger/presentation/presentation.dart';
import 'package:coinpouch/features/onboarding/onboarding.dart';
import 'package:coinpouch/features/settings/presentation/settings_providers.dart';
import 'package:coinpouch/features/settings/presentation/work_mode_provider.dart';
import 'package:coinpouch/features/subscriptions/data/drift_subscription_repository.dart';
import 'package:coinpouch/features/subscriptions/domain/subscription_repository.dart';
import 'package:coinpouch/features/subscriptions/presentation/subscription_form_screen.dart';
import 'package:coinpouch/features/subscriptions/presentation/subscription_ui_helpers.dart';
import 'package:coinpouch/main.dart' show buildCoinPouchProviderOverrides;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/widgets.dart' as pw;

void main() {
  group('CoinPouch integrated app smoke tests', () {
    testWidgets('boots integrated app shell and navigates all 4 V2 tabs (EN)', (
      tester,
    ) async {
      final db = AppDatabase.inMemory();
      final notifFake = _FakeNotificationScheduler();
      final overrides = _buildTestOverrides(
        db: db,
        notifScheduler: notifFake,
        localeNotifier: _EnglishLocaleNotifier.new,
      );

      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: overrides,
          child: const CoinPouchApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Startup reminder reconciliation fired cleanly without blocking boot.
      expect(notifFake.reconcileCalls, 1);

      // Default tab 0: Bookkeeping-first WorkspaceHubScreen (WorkMode.ledger)
      // V3 5-slot floating Liquid Glass dock: [Ledger | Subscriptions | (+) | Overview | Settings]
      final navDock = find.byKey(const ValueKey('app_shell_glass_nav_dock'));
      expect(navDock, findsOneWidget);
      expect(
        find.byKey(const ValueKey('shell_center_calculator_button')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('shell_nav_tab_0')),
          matching: find.text('Ledger'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('shell_nav_tab_1')),
          matching: find.text('Subscriptions'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('shell_nav_tab_2')),
          matching: find.text('Overview'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('shell_nav_tab_3')),
          matching: find.text('Settings'),
        ),
        findsOneWidget,
      );
      expect(find.byType(WorkspaceHubScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('workspace_mode_switcher')), findsOneWidget);
      expect(find.byKey(const ValueKey('ledger_free_record_dock')), findsOneWidget);
      // Duplicate corner FAB is hidden on Tab 0 (Ledger mode) because center (+) launches calculator.
      expect(find.byType(FloatingActionButton), findsNothing);

      // Center (+) button launches QuickEntryCalculatorSheet from Tab 0
      await tester.tap(
        find.byKey(const ValueKey('shell_center_calculator_button')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(QuickEntryCalculatorSheet), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('quick_entry_close_button')));
      await tester.pumpAndSettle();
      expect(find.byType(QuickEntryCalculatorSheet), findsNothing);

      // Switch to tab 1: Real SubscriptionsScreen (unified BrandAppBar)
      await tester.tap(find.byKey(const ValueKey('shell_nav_tab_1')));
      await tester.pumpAndSettle();
      expect(find.byType(BrandAppBar), findsOneWidget);
      expect(find.text('CoinPouch'), findsOneWidget);
      expect(find.text('No subscriptions tracked yet'), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsOneWidget);

      // Center (+) button also launches QuickEntryCalculatorSheet from Tab 1 (Subscriptions)
      await tester.tap(
        find.byKey(const ValueKey('shell_center_calculator_button')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(QuickEntryCalculatorSheet), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('quick_entry_close_button')));
      await tester.pumpAndSettle();

      // Switch to tab 2: Real DashboardScreen V2 (FAB hidden on empty state to avoid CTA overlap)
      await tester.tap(find.byKey(const ValueKey('shell_nav_tab_2')));
      await tester.pumpAndSettle();
      expect(find.text('CoinPouch'), findsOneWidget);
      expect(find.text('Local Encrypted'), findsOneWidget);
      expect(find.text('Personal Net Spend'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('dashboard_kpi_pending_claims')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('dashboard_kpi_pending_claims')),
          matching: find.text('Balances'),
        ),
        findsOneWidget,
      );
      expect(find.text('Next 30d Subscriptions'), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);

      // Switch to tab 3: Real SettingsScreen (unified BrandAppBar + Quick Entry & Voice)
      await tester.tap(find.byKey(const ValueKey('shell_nav_tab_3')));
      await tester.pumpAndSettle();
      expect(find.byType(BrandAppBar), findsOneWidget);
      expect(find.text('Quick Entry & Voice'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Appearance & Language'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Appearance & Language'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Security & Local Backup'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Security & Local Backup'), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);

      // Center (+) button launches QuickEntryCalculatorSheet even from Tab 3 (Settings)
      await tester.tap(
        find.byKey(const ValueKey('shell_center_calculator_button')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(QuickEntryCalculatorSheet), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('quick_entry_close_button')));
      await tester.pumpAndSettle();

      await _disposeAppAndDatabase(tester, db);
    });

    testWidgets('resolves Simplified Chinese (zh) across integrated tabs', (
      tester,
    ) async {
      final db = AppDatabase.inMemory();
      final overrides = _buildTestOverrides(
        db: db,
        localeNotifier: _ChineseLocaleNotifier.new,
      );

      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: overrides,
          child: const CoinPouchApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Exact bookkeeping-first 5-slot bottom dock order: [记账, 订阅, (+), 总览, 我的]
      expect(
        find.byKey(const ValueKey('app_shell_glass_nav_dock')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('shell_nav_tab_0')),
          matching: find.text('记账'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('shell_nav_tab_1')),
          matching: find.text('订阅'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('shell_center_calculator_button')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('shell_nav_tab_2')),
          matching: find.text('总览'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('shell_nav_tab_3')),
          matching: find.text('我的'),
        ),
        findsOneWidget,
      );
      // Default tab 0 is 记账 with 「随心记」 dock
      expect(find.text('随心记'), findsOneWidget);

      // Switch to tab 2 (总览) to verify brand title & offline badge
      await tester.tap(find.byKey(const ValueKey('shell_nav_tab_2')));
      await tester.pumpAndSettle();

      expect(find.text('小钱兜'), findsOneWidget);
      expect(find.text('本地加密'), findsOneWidget);

      final context = tester.element(find.text('小钱兜'));
      final l10n = AppLocalizations.of(context)!;
      expect(l10n.badgeDeadlineDays(3), '剩 3 天截止');
      expect(l10n.exportProgressStep(4, 10), '正在处理第 4/10 张票据...');
      expect(l10n.a11yUrgentCount(2), '2 条紧急财务提醒');

      await _disposeAppAndDatabase(tester, db);
    });

    testWidgets('provides WCAG-verified Light and Dark Material 3 V2 themes with tabular figures', (
      tester,
    ) async {
      final db = AppDatabase.inMemory();
      final overrides = _buildTestOverrides(
        db: db,
        localeNotifier: _EnglishLocaleNotifier.new,
        themeModeNotifier: _LightThemeModeNotifier.new,
      );

      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: overrides,
          child: const CoinPouchApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('shell_nav_tab_2')));
      await tester.pumpAndSettle();

      final lightContext = tester.element(find.text('CoinPouch'));
      final lightTheme = Theme.of(lightContext);
      expect(lightTheme.brightness, Brightness.light);
      expect(lightTheme.colorScheme.primary, const Color(0xFF1E40AF));
      expect(lightTheme.colorScheme.surface, const Color(0xFFF4F7FB));
      expect(lightTheme.colorScheme.surfaceTint, Colors.transparent);
      final lightSemantic = lightTheme.extension<CoinPouchSemanticColors>();
      expect(lightSemantic, isNotNull);
      expect(lightSemantic!.ocrLowConfidenceBorder, const Color(0xFFD97706));
      expect(lightTheme.extension<CoinPouchHeroTokens>(), isNotNull);
      expect(lightTheme.extension<CoinPouchCategoryColors>(), isNotNull);

      final moneyStyle = CoinPouchTypography.kpiMoney(lightContext);
      expect(moneyStyle.fontFeatures, contains(const FontFeature.tabularFigures()));

      // Live-switch ThemeMode to Dark via appThemeModeProvider
      final container = ProviderScope.containerOf(lightContext);
      container.read(appThemeModeProvider.notifier).setThemeMode(ThemeMode.dark);
      await tester.pumpAndSettle();

      final darkContext = tester.element(find.text('CoinPouch'));
      final darkTheme = Theme.of(darkContext);
      expect(darkTheme.brightness, Brightness.dark);
      expect(darkTheme.colorScheme.primary, const Color(0xFF60A5FA));
      expect(darkTheme.colorScheme.surface, const Color(0xFF0B1220));
      expect(darkTheme.colorScheme.surfaceContainer, const Color(0xFF141E33));
      expect(darkTheme.colorScheme.surfaceTint, Colors.transparent);
      final darkSemantic = darkTheme.extension<CoinPouchSemanticColors>();
      expect(darkSemantic, isNotNull);
      expect(darkSemantic!.ocrLowConfidenceFill, const Color(0xFF2E1F05));
      expect(darkTheme.extension<CoinPouchHeroTokens>(), isNotNull);
      expect(darkTheme.extension<CoinPouchCategoryColors>(), isNotNull);

      await _disposeAppAndDatabase(tester, db);
    });

    testWidgets('supports deep-link routes and ShareIntent navigation to ReceiptCaptureScreen', (
      tester,
    ) async {
      final db = AppDatabase.inMemory();
      final router = createAppRouter(initialLocation: AppRoutePaths.dashboard);
      final shareFake = _FakeShareIntentChannel();
      addTearDown(router.dispose);
      addTearDown(shareFake.dispose);

      final overrides = _buildTestOverrides(
        db: db,
        localeNotifier: _EnglishLocaleNotifier.new,
        shareChannel: shareFake,
        extraOverrides: [
          appRouterProvider.overrideWithValue(router),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: overrides,
          child: const CoinPouchApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Deep link to /subscriptions/new
      router.go(AppRoutePaths.subscriptionNewPath(templateId: 'chatgpt_plus'));
      await tester.pumpAndSettle();
      expect(find.text('Add Subscription'), findsOneWidget);

      // Deep link to /capture alias
      router.go(AppRoutePaths.captureAlias);
      await tester.pumpAndSettle();
      expect(find.text('Confirm Receipt'), findsOneWidget);

      // Deep link to /claims?filter=unreimbursed lands in Claims mode
      router.go(AppRoutePaths.claimsPath(filter: 'unreimbursed'));
      await tester.pumpAndSettle();
      expect(find.byType(WorkspaceHubScreen), findsOneWidget);
      final claimsContext = tester.element(find.byType(WorkspaceHubScreen));
      expect(
        ProviderScope.containerOf(claimsContext).read(workModeProvider),
        WorkMode.claims,
      );
      await tester.scrollUntilVisible(
        find.text('No balance records yet'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('No balance records yet'), findsOneWidget);

      // Deep link to /ledger?view=charts lands in Ledger mode Charts sub-view
      router.go(AppRoutePaths.ledgerPath(view: 'charts'));
      await tester.pumpAndSettle();
      expect(
        ProviderScope.containerOf(claimsContext).read(workModeProvider),
        WorkMode.ledger,
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('ledger_charts_view')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.text('Add entries this month to see category & daily charts.'),
        findsAtLeastNWidgets(1),
      );

      // Warm Android Share Intent event pushes ReceiptCaptureScreen
      router.go(AppRoutePaths.dashboard);
      await tester.pumpAndSettle();
      shareFake.emitSharedFiles(const <SharedAttachmentFile>[
        SharedAttachmentFile(
          path: '/tmp/nonexistent_demo.pdf',
          mimeType: 'application/pdf',
          originalName: 'e_invoice.pdf',
        ),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Confirm Receipt'), findsOneWidget);

      await _disposeAppAndDatabase(tester, db);
    });

    testWidgets(
      'Tab 2 WorkspaceHubScreen switches WorkMode, updates nav destination/icon, and wires contextual FAB',
      (tester) async {
        final db = AppDatabase.inMemory();
        final overrides = _buildTestOverrides(
          db: db,
          localeNotifier: _EnglishLocaleNotifier.new,
        );

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: overrides,
            child: const CoinPouchApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Default Tab 0 starts in WorkMode.ledger directly
        final tab0 = find.byKey(const ValueKey('shell_nav_tab_0'));
        expect(find.descendant(of: tab0, matching: find.text('Ledger')), findsOneWidget);
        expect(find.byType(WorkspaceHubScreen), findsOneWidget);
        expect(
          find.descendant(
            of: tab0,
            matching: find.byIcon(CoinPouchIcons.settingsDefaultAccount),
          ),
          findsOneWidget,
        );
        // Corner FAB hidden on Ledger mode; center (+) button opens QuickEntryCalculatorSheet in 1 tap.
        expect(find.byType(FloatingActionButton), findsNothing);
        await tester.tap(
          find.byKey(const ValueKey('shell_center_calculator_button')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(QuickEntryCalculatorSheet), findsOneWidget);

        // Dismiss QuickEntryCalculatorSheet
        await tester.tap(find.byKey(const ValueKey('quick_entry_close_button')));
        await tester.pumpAndSettle();
        expect(find.byType(QuickEntryCalculatorSheet), findsNothing);

        // Switch WorkspaceHubScreen pill toggle to WorkMode.claims
        final switcher = find.byKey(const ValueKey('workspace_mode_switcher'));
        await tester.tap(
          find.descendant(of: switcher, matching: find.text('Balances')),
        );
        await tester.pumpAndSettle();

        // Tab 0 nav destination updates dynamically to Balances + receipt_long_rounded
        expect(
          find.descendant(of: tab0, matching: find.text('Balances')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: tab0,
            matching: find.byIcon(CoinPouchIcons.navClaims),
          ),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
        find.text('No balance records yet'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('No balance records yet'), findsOneWidget);

        // v3.2 hides the duplicate corner FAB on Tab 0 (Claims/IOU mode too);
        // the center (+) dock button remains the primary quick-entry trigger.
        expect(find.byType(FloatingActionButton), findsNothing);
        await tester.tap(
          find.descendant(of: switcher, matching: find.text('Daily Ledger')),
        );
        await tester.pumpAndSettle();

        expect(
          find.descendant(of: tab0, matching: find.text('Ledger')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: tab0,
            matching: find.byIcon(CoinPouchIcons.settingsDefaultAccount),
          ),
          findsOneWidget,
        );
        expect(find.byType(FloatingActionButton), findsNothing);

        await _disposeAppAndDatabase(tester, db);
      },
    );

    testWidgets(
      'Dashboard V2 displays Bookkeeping Cashflow Hero + Claims Bento + Subscriptions Bento together and wires callbacks',
      (tester) async {
        final fixedNow = DateTime.utc(2026, 12, 28, 10, 0);
        final db = AppDatabase.inMemory();
        final fxRepo = DriftExchangeRateRepository(db);
        final ledgerRepo = DriftLedgerRepository(
          db: db,
          exchangeRateRepository: fxRepo,
          defaultBaseCurrency: 'CNY',
          clockUtc: () => fixedNow,
        );
        final claimsRepo = ClaimsRepositoryImpl(
          db: db,
          exchangeRateRepository: fxRepo,
        );
        final subRepo = DriftSubscriptionRepository(
          db,
          clockUtc: () => fixedNow,
        );

        await ledgerRepo.addTransaction(
          LedgerTransactionDraft(
            type: LedgerTransactionType.expense,
            amount: Money(amountMinor: 12000, currencyCode: 'CNY'),
            category: LedgerCategory.food,
            account: PaymentAccount.wechat,
            occurredAtUtc: DateTime.utc(2026, 12, 27),
            notes: 'Team lunch',
          ),
        );
        final project = await claimsRepo.createProject(
          title: 'Dec Shanghai Trip',
          baseCurrency: 'CNY',
          deadlineAtUtc: DateTime.utc(2027, 1, 5),
          nowUtc: fixedNow,
        );
        await claimsRepo.addExpense(
          projectId: project.id,
          amount: Money(amountMinor: 35000, currencyCode: 'CNY'),
          incurredAtUtc: DateTime.utc(2026, 12, 26),
          category: ExpenseCategory.transport,
          merchant: 'Didi Express',
          nowUtc: fixedNow,
        );
        await subRepo.createSubscription(
          SubscriptionDraft(
            name: 'iCloud+ 200GB',
            providerChannel: BillingChannel.appleIap,
            category: SubscriptionCategory.cloud,
            amount: Money(amountMinor: 2100, currencyCode: 'CNY'),
            billingCycle: BillingCycle.monthly,
            nextBillingAtUtc: DateTime.utc(2027, 1, 10),
          ),
        );

        final overrides = _buildTestOverrides(
          db: db,
          localeNotifier: _EnglishLocaleNotifier.new,
          extraOverrides: [
            dashboardClockProvider.overrideWithValue(() => fixedNow),
            ledgerClockProvider.overrideWithValue(() => fixedNow),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: overrides,
            child: const CoinPouchApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Switch to Tab 2 (Overview) to verify unified Dashboard V2
        await tester.tap(find.byKey(const ValueKey('shell_nav_tab_2')));
        await tester.pumpAndSettle();

        // Bookkeeping Cashflow Hero + Claims Bento + Subscriptions Bento all coexist on Overview
        expect(find.byKey(const ValueKey('dashboard_hero_card')), findsOneWidget);
        expect(find.byKey(const ValueKey('dashboard_piggy_card')), findsOneWidget);
        expect(find.byKey(const ValueKey('dashboard_flow_calendar_pill')), findsOneWidget);
        expect(find.text('Personal Net Spend'), findsOneWidget);
        expect(
        find.byKey(const ValueKey('dashboard_kpi_pending_claims')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('dashboard_kpi_pending_claims')),
          matching: find.text('Balances'),
        ),
        findsOneWidget,
      );
        expect(find.text('Next 30d Subscriptions'), findsOneWidget);
        // v3.2 hides duplicate corner FAB on Overview (Tab 2) so cards stay unobstructed.
        expect(find.byType(FloatingActionButton), findsNothing);

        // Tapping budget prompt opens MonthlyBudgetSheet via wired onOpenBudgetSheet
        await tester.tap(find.byKey(const ValueKey('dashboard_hero_budget_prompt')));
        await tester.pumpAndSettle();
        expect(find.byType(MonthlyBudgetSheet), findsOneWidget);
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();

        // Tapping Reimburse & IOU Bento switches Tab 2 to WorkMode.claims
        await tester.tap(
          find.byKey(const ValueKey('dashboard_kpi_pending_claims')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(WorkspaceHubScreen), findsOneWidget);
        final hubContext = tester.element(find.byType(WorkspaceHubScreen));
        expect(
          ProviderScope.containerOf(hubContext).read(workModeProvider),
          WorkMode.claims,
        );
        await tester.scrollUntilVisible(
          find.text('Dec Shanghai Trip'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Dec Shanghai Trip'), findsOneWidget);

        await _disposeAppAndDatabase(tester, db);
      },
    );

    testWidgets(
      'SubscriptionPrefillFromLedger extra routes cleanly to /subscriptions/new and prefills SubscriptionFormScreen',
      (tester) async {
        final db = AppDatabase.inMemory();
        final router = createAppRouter(initialLocation: AppRoutePaths.dashboard);
        addTearDown(router.dispose);

        final overrides = _buildTestOverrides(
          db: db,
          localeNotifier: _EnglishLocaleNotifier.new,
          extraOverrides: [
            appRouterProvider.overrideWithValue(router),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: overrides,
            child: const CoinPouchApp(),
          ),
        );
        await tester.pumpAndSettle();

        final prefill = SubscriptionPrefillFromLedger(
          sourceLedgerTransactionId: 'ledger_tx_1',
          sourceOccurredAtUtc: DateTime.utc(2026, 12, 28),
          name: 'Spotify Family',
          amount: Money(amountMinor: 1999, currencyCode: 'USD'),
          category: SubscriptionCategory.music,
          providerChannel: BillingChannel.creditCard,
          anchorDayOfMonth: 28,
          nextBillingAtUtc: DateTime.utc(2027, 1, 28),
          notes: 'Monthly music plan',
        );

        unawaited(
          router.push(AppRoutePaths.subscriptionNew, extra: prefill),
        );
        await tester.pumpAndSettle();

        expect(find.byType(SubscriptionFormScreen), findsOneWidget);
        expect(find.text('Add Subscription'), findsOneWidget);
        expect(find.text('Spotify Family'), findsOneWidget);
        expect(find.text('19.99'), findsOneWidget);

        await _disposeAppAndDatabase(tester, db);
      },
    );

    test('buildCoinPouchProviderOverrides unifies base currency across Dashboard, Ledger, and Subscriptions', () async {
      final db = AppDatabase.inMemory();
      final container = ProviderContainer(
        overrides: buildCoinPouchProviderOverrides(database: db),
      );
      addTearDown(() async {
        container.dispose();
        await db.close();
      });

      expect(container.read(defaultBaseCurrencyProvider), 'CNY');
      expect(container.read(dashboardBaseCurrencyProvider), 'CNY');
      expect(container.read(ledgerBaseCurrencyProvider), 'CNY');
      expect(container.read(subscriptionsBaseCurrencyProvider), 'CNY');

      container.read(appPreferencesProvider.notifier).setBaseCurrency('USD');

      expect(container.read(defaultBaseCurrencyProvider), 'USD');
      expect(container.read(dashboardBaseCurrencyProvider), 'USD');
      expect(container.read(ledgerBaseCurrencyProvider), 'USD');
      expect(container.read(subscriptionsBaseCurrencyProvider), 'USD');
    });

    testWidgets('bundles static offline NotoSansSC-Regular.ttf and renders Chinese PDF cleanly', (
      tester,
    ) async {
      final fontBundle = await tester.runAsync(
        () => const DefaultExportFontLoader().loadFonts(),
      );
      expect(fontBundle, isNotNull);
      expect(fontBundle!.regularTtfBytes.lengthInBytes, greaterThan(1000000));

      final pdfBytes = await tester.runAsync<Uint8List>(() async {
        final regularFont = pw.Font.ttf(
          ByteData.sublistView(fontBundle.regularTtfBytes),
        );
        final boldFont = pw.Font.ttf(
          ByteData.sublistView(fontBundle.boldTtfBytes),
        );
        final doc = pw.Document(
          theme: pw.ThemeData.withFont(base: regularFont, bold: boldFont),
        );
        doc.addPage(
          pw.Page(
            build: (_) => pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('报账卫士 CoinPouch — 12月上海出差报销包'),
                pw.Text('滴滴出行科技有限公司 · 餐饮/交通 · ¥1,280.50 / \$20.00'),
              ],
            ),
          ),
        );
        return doc.save();
      });

      expect(pdfBytes, isNotNull);
      expect(pdfBytes!.length, greaterThan(500));
      // Verify standard PDF header `%PDF-`
      expect(String.fromCharCodes(pdfBytes.sublist(0, 5)), '%PDF-');
    });

    testWidgets(
      'first-launch user lands directly on /workspace (no auto /onboarding redirect) with zero FAB overlap on vivo X60 and no Settings replay tile',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2376);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.reset);

        final db = AppDatabase.inMemory();
        final onboardingStorage = InMemoryOnboardingStorage(initialCompleted: false);
        final overrides = _buildTestOverrides(
          db: db,
          localeNotifier: _ChineseLocaleNotifier.new,
          onboardingStorage: onboardingStorage,
        );

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: overrides,
            child: const CoinPouchApp(),
          ),
        );
        await tester.pumpAndSettle();

        // V3 launches directly to /workspace without forcing 4-slide /onboarding redirect.
        expect(find.byKey(const ValueKey('onboarding_screen')), findsNothing);
        expect(find.byType(WorkspaceHubScreen), findsOneWidget);
        expect(find.text('随心记'), findsOneWidget);
        expect(find.byType(FloatingActionButton), findsNothing);
        expect(
          find.byKey(const ValueKey('shell_center_calculator_button')),
          findsOneWidget,
        );

        // Switch to Overview (Tab 2) -> brand title '小钱兜', empty state & zero FAB overlap
        await tester.tap(find.byKey(const ValueKey('shell_nav_tab_2')));
        await tester.pumpAndSettle();
        expect(find.text('小钱兜'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('记第一个订阅'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('记第一个订阅'), findsOneWidget);
        expect(find.byType(FloatingActionButton), findsNothing);

        // Settings uses unified BrandAppBar ('小钱兜'), has no onboarding replay entry, and hides corner FAB
        await tester.tap(find.byKey(const ValueKey('shell_nav_tab_3')));
        await tester.pumpAndSettle();
        expect(find.byType(BrandAppBar), findsOneWidget);
        expect(find.text('小钱兜'), findsOneWidget);
        expect(find.byKey(const ValueKey('settings_user_guide_tile')), findsNothing);
        expect(find.byType(FloatingActionButton), findsNothing);

        await _disposeAppAndDatabase(tester, db);
      },
    );

    testWidgets(
      'returning user opens directly on /workspace and hides corner FAB on Overview even with data',
      (tester) async {
        final db = AppDatabase.inMemory();
        final subRepo = DriftSubscriptionRepository(
          db,
          clockUtc: () => DateTime.utc(2026, 12, 28),
        );
        await subRepo.createSubscription(
          SubscriptionDraft(
            name: 'iCloud+',
            providerChannel: BillingChannel.appleIap,
            category: SubscriptionCategory.cloud,
            amount: Money(amountMinor: 600, currencyCode: 'CNY'),
            billingCycle: BillingCycle.monthly,
            nextBillingAtUtc: DateTime.utc(2027, 1, 10),
          ),
        );

        final overrides = _buildTestOverrides(
          db: db,
          localeNotifier: _EnglishLocaleNotifier.new,
          onboardingStorage: InMemoryOnboardingStorage(initialCompleted: true),
        );

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: overrides,
            child: const CoinPouchApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('onboarding_screen')), findsNothing);
        expect(find.byType(WorkspaceHubScreen), findsOneWidget);
        // Tab 0 Ledger mode hides duplicate corner FAB (uses center '+' calculator button).
        expect(find.byType(FloatingActionButton), findsNothing);

        // Switch to Overview tab -> brand title 'CoinPouch' & duplicate corner FAB stays hidden
        await tester.tap(find.byKey(const ValueKey('shell_nav_tab_2')));
        await tester.pumpAndSettle();
        expect(find.text('CoinPouch'), findsOneWidget);
        expect(find.byKey(const ValueKey('dashboard_empty_state')), findsNothing);
        expect(find.byType(FloatingActionButton), findsNothing);

        await _disposeAppAndDatabase(tester, db);
      },
    );
  });
}

Future<void> _disposeAppAndDatabase(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pumpAndSettle();
  await tester.runAsync(db.close);
  await tester.pump(Duration.zero);
}

List<Override> _buildTestOverrides({
  required AppDatabase db,
  _FakeNotificationScheduler? notifScheduler,
  _FakeShareIntentChannel? shareChannel,
  AppLocaleNotifier Function()? localeNotifier,
  AppThemeModeNotifier Function()? themeModeNotifier,
  OnboardingStorage? onboardingStorage,
  WorkModeStorage? workModeStorage,
  List<Override> extraOverrides = const <Override>[],
}) {
  final scheduler = notifScheduler ?? _FakeNotificationScheduler();
  final lockService = AppLockService(
    secureStore: _InMemorySecureStore(),
    biometricAdapter: _UnsupportedBiometricAdapter(),
    pbkdf2Iterations: 1000,
  );

  return <Override>[
    appDatabaseProvider.overrideWithValue(db),
    attachmentVaultProvider.overrideWithValue(_FakeAttachmentVault()),
    notificationSchedulerProvider.overrideWithValue(scheduler),
    backupPortProvider.overrideWithValue(_FakeBackupPort()),
    appLockServiceProvider.overrideWithValue(lockService),
    ocrEngineProvider.overrideWithValue(_FakeOcrEngine()),
    onboardingStorageProvider.overrideWithValue(
      onboardingStorage ?? InMemoryOnboardingStorage(initialCompleted: true),
    ),
    workModeStorageProvider.overrideWithValue(
      workModeStorage ?? InMemoryWorkModeStorage(),
    ),
    dashboardBaseCurrencyProvider.overrideWith(
      (ref) => ref.watch(defaultBaseCurrencyProvider),
    ),
    ledgerBaseCurrencyProvider.overrideWith(
      (ref) => ref.watch(defaultBaseCurrencyProvider),
    ),
    subscriptionsBaseCurrencyProvider.overrideWith(
      (ref) => ref.watch(defaultBaseCurrencyProvider),
    ),
    if (shareChannel != null)
      shareIntentChannelProvider.overrideWithValue(shareChannel),
    if (localeNotifier != null)
      appLocaleProvider.overrideWith(localeNotifier),
    if (themeModeNotifier != null)
      appThemeModeProvider.overrideWith(themeModeNotifier),
    ...extraOverrides,
  ];
}

class _EnglishLocaleNotifier extends AppLocaleNotifier {
  @override
  Locale? build() => const Locale('en');
}

class _ChineseLocaleNotifier extends AppLocaleNotifier {
  @override
  Locale? build() => const Locale('zh');
}

class _LightThemeModeNotifier extends AppThemeModeNotifier {
  @override
  ThemeMode build() => ThemeMode.light;
}

class _InMemorySecureStore implements SecureKeyValueStore {
  final Map<String, String> _values = <String, String>{};

  @override
  Future<void> delete(String key) async => _values.remove(key);

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;
}

class _UnsupportedBiometricAdapter implements BiometricAuthAdapter {
  @override
  Future<bool> authenticate({
    required String localizedReason,
    bool biometricOnly = false,
  }) async => false;

  @override
  Future<bool> canCheckBiometrics() async => false;

  @override
  Future<List<BiometricType>> getAvailableBiometrics() async => const <BiometricType>[];

  @override
  Future<bool> isDeviceSupported() async => false;
}

class _FakeAttachmentVault implements AttachmentVaultPort {
  @override
  Future<void> deleteFile(String localRelPath) async {}

  @override
  Future<VaultStoredFile> importFile(
    String sourcePath,
    AttachmentFileType type,
  ) async {
    return VaultStoredFile(
      localRelPath: 'vault/2026/12/fake.${type == AttachmentFileType.pdf ? 'pdf' : 'jpg'}',
      sha256Hash: 'a' * 64,
      fileSizeBytes: 1024,
      mimeType: type == AttachmentFileType.pdf ? 'application/pdf' : 'image/jpeg',
    );
  }

  @override
  Future<String> resolveAbsolutePath(String localRelPath) async => localRelPath;

  @override
  Future<Uint8List> readDecryptedBytes(String localRelPath) async => Uint8List(0);
}

class _FakeNotificationScheduler implements NotificationSchedulerPort {
  int reconcileCalls = 0;

  @override
  Future<void> cancel(int notificationId) async {}

  @override
  Future<void> cancelAll() async {}

  @override
  Future<bool> hasExactAlarmPermission() async => true;

  @override
  Future<void> reconcileAllReminders({
    required LocalWallTime nowLocal,
    required DateTime todayUtc,
  }) async {
    reconcileCalls += 1;
  }

  @override
  Future<bool> requestPermissions() async => true;

  @override
  Future<void> schedule(
    ScheduledReminderPlan plan,
    String localizedTitle,
    String localizedBody, {
    String? payload,
  }) async {}
}

class _FakeBackupPort implements BackupPort {
  @override
  Future<BackupExportResult> exportEncryptedBackup(
    String passphrase,
    String outputPath,
  ) async {
    return BackupExportResult(
      outputPath: outputPath,
      fileSizeBytes: 128,
      attachmentCount: 0,
      exportedAtUtc: DateTime.utc(2026, 12, 28),
    );
  }

  @override
  Future<BackupRestoreResult> restoreEncryptedBackup(
    String passphrase,
    String backupFilePath,
  ) async {
    return BackupRestoreResult(
      restoredAttachmentCount: 0,
      schemaVersion: 1,
      restoredAtUtc: DateTime.utc(2026, 12, 28),
    );
  }
}

class _FakeShareIntentChannel extends ShareIntentChannel {
  final StreamController<List<SharedAttachmentFile>> _controller =
      StreamController<List<SharedAttachmentFile>>.broadcast();

  void emitSharedFiles(List<SharedAttachmentFile> files) {
    _controller.add(files);
  }

  Future<void> dispose() => _controller.close();

  @override
  Future<List<SharedAttachmentFile>> getInitialSharedFiles() async => const [];

  @override
  Stream<List<SharedAttachmentFile>> watchSharedFiles() => _controller.stream;
}

class _FakeOcrEngine implements OcrEnginePort {
  @override
  Future<OcrDocument> extractFromPdf(String absolutePdfPath) async =>
      const OcrDocument(fullText: '', blocks: <OcrTextBlock>[]);

  @override
  Future<OcrDocument> recognizeImage(String absoluteImagePath) async =>
      const OcrDocument(fullText: '', blocks: <OcrTextBlock>[]);
}
