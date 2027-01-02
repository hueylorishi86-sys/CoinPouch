import 'dart:typed_data';

import 'package:coinpouch/app/l10n/app_localizations.dart';
import 'package:coinpouch/app/router/app_router.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/core/database/app_database.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/exchange_rate_repository.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/core/widgets/widgets.dart';
import 'package:coinpouch/features/claims/data/claims_repository_impl.dart';
import 'package:coinpouch/features/dashboard/dashboard.dart';
import 'package:coinpouch/features/dashboard/presentation/coinpouch_shield_screen.dart';
import 'package:coinpouch/features/dashboard/presentation/thermal_receipt_sheet.dart';
import 'package:coinpouch/features/ledger/data/drift_ledger_repository.dart';
import 'package:coinpouch/features/ledger/data/ledger_providers.dart';
import 'package:coinpouch/features/ledger/data/monthly_goals_provider.dart';
import 'package:coinpouch/features/ledger/domain/ledger_repository.dart';
import 'package:coinpouch/features/piggy_bank/piggy_bank.dart';
import 'package:coinpouch/features/settlements/settlements.dart';
import 'package:coinpouch/features/subscriptions/data/drift_subscription_repository.dart';
import 'package:coinpouch/features/subscriptions/domain/subscription_repository.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeVaultPort implements AttachmentVaultPort {
  @override
  Future<VaultStoredFile> importFile(
    String sourcePath,
    AttachmentFileType type,
  ) async {
    return VaultStoredFile(
      localRelPath: 'vault/dummy.jpg',
      sha256Hash: '0' * 64,
      fileSizeBytes: 128,
      mimeType: type == AttachmentFileType.pdf ? 'application/pdf' : 'image/jpeg',
    );
  }

  @override
  Future<String> resolveAbsolutePath(String localRelPath) async => localRelPath;

  @override
  Future<Uint8List> readDecryptedBytes(String localRelPath) async => Uint8List(0);

  @override
  Future<void> deleteFile(String localRelPath) async {}
}

class _FakeNotificationScheduler implements NotificationSchedulerPort {
  _FakeNotificationScheduler({this.exactAlarmGranted = true});

  bool exactAlarmGranted;
  int requestPermissionCalls = 0;
  int reconcileCalls = 0;

  @override
  Future<bool> hasExactAlarmPermission() async => exactAlarmGranted;

  @override
  Future<bool> requestPermissions() async {
    requestPermissionCalls++;
    return exactAlarmGranted;
  }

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

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final fixedNowUtc = DateTime.utc(2026, 12, 28, 9, 0);

  Widget buildHarness({
    required AppDatabase db,
    required Widget child,
    Locale locale = const Locale('en'),
    ThemeMode themeMode = ThemeMode.light,
    NotificationSchedulerPort? schedulerPort,
    double textScale = 1.0,
    List<Override> extraOverrides = const [],
  }) {
    return ProviderScope(
      retry: (retryCount, error) => null,
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        dashboardClockProvider.overrideWithValue(() => fixedNowUtc),
        ledgerClockProvider.overrideWithValue(() => fixedNowUtc),
        dashboardBaseCurrencyProvider.overrideWithValue('CNY'),
        ledgerBaseCurrencyProvider.overrideWithValue('CNY'),
        attachmentVaultProvider.overrideWithValue(_FakeVaultPort()),
        notificationSchedulerProvider.overrideWithValue(
          schedulerPort ?? _FakeNotificationScheduler(),
        ),
        ...extraOverrides,
      ],
      child: MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: CoinPouchTheme.light,
        darkTheme: CoinPouchTheme.dark,
        themeMode: themeMode,
        builder: (context, widget) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: widget!,
        ),
        home: child,
      ),
    );
  }

  Future<void> scrollAndEnsureVisible(
    WidgetTester tester,
    Finder finder, {
    double delta = 200,
  }) async {
    await tester.scrollUntilVisible(finder, delta);
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  Future<void> disposeWidgetAndDb(WidgetTester tester, AppDatabase db) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.runAsync(db.close);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<({String shanghaiProjectId, String chatgptSubId})> seedRichUnifiedData(
    AppDatabase db, {
    bool includeMonthlyBudget = true,
    int monthlyBudgetMinor = 100000,
    bool includeDueTodaySubscription = false,
  }) async {
    final fxRepo = DriftExchangeRateRepository(db);
    final claimsRepo = ClaimsRepositoryImpl(
      db: db,
      exchangeRateRepository: fxRepo,
    );
    final subRepo = DriftSubscriptionRepository(
      db,
      clockUtc: () => fixedNowUtc,
    );
    final ledgerRepo = DriftLedgerRepository(
      db: db,
      exchangeRateRepository: fxRepo,
      defaultBaseCurrency: 'CNY',
      clockUtc: () => fixedNowUtc,
    );

    // 1. Bookkeeping entries in Dec 2026:
    //    - Salary income: +¥10,000.00
    //    - Personal Food (today): ¥120.00
    //    - Personal Transport (yesterday): ¥80.00
    //    - Company reimbursable Taxi (Dec 26, excluded from personal net spend): ¥150.00
    //    => Personal Net Spend = ¥200.00, Income = ¥10,000.00, Net Balance = +¥9,800.00,
    //       Excluded Reimbursable = ¥150.00
    await ledgerRepo.addTransaction(
      LedgerTransactionDraft(
        type: LedgerTransactionType.income,
        category: LedgerCategory.salary,
        amount: Money(amountMinor: 1000000, currencyCode: 'CNY'),
        account: PaymentAccount.bankCard,
        occurredAtUtc: DateTime.utc(2026, 12, 15),
        merchant: 'ACME Corp Payroll',
      ),
      nowUtc: DateTime.utc(2026, 12, 15, 10),
    );
    await ledgerRepo.addTransaction(
      LedgerTransactionDraft(
        type: LedgerTransactionType.expense,
        category: LedgerCategory.food,
        amount: Money(amountMinor: 12000, currencyCode: 'CNY'),
        account: PaymentAccount.wechat,
        occurredAtUtc: DateTime.utc(2026, 12, 28),
        merchant: 'Beef Noodle Lunch',
      ),
      nowUtc: DateTime.utc(2026, 12, 28, 8, 30),
    );
    await ledgerRepo.addTransaction(
      LedgerTransactionDraft(
        type: LedgerTransactionType.expense,
        category: LedgerCategory.transport,
        amount: Money(amountMinor: 8000, currencyCode: 'CNY'),
        account: PaymentAccount.alipay,
        occurredAtUtc: DateTime.utc(2026, 12, 27),
        merchant: 'Metro Pass',
      ),
      nowUtc: DateTime.utc(2026, 12, 27, 19, 0),
    );
    await ledgerRepo.addTransaction(
      LedgerTransactionDraft(
        type: LedgerTransactionType.expense,
        category: LedgerCategory.travel,
        amount: Money(amountMinor: 15000, currencyCode: 'CNY'),
        account: PaymentAccount.creditCard,
        occurredAtUtc: DateTime.utc(2026, 12, 26),
        merchant: 'Airport Express',
        isReimbursable: true,
      ),
      nowUtc: DateTime.utc(2026, 12, 26, 14, 0),
    );

    if (includeMonthlyBudget) {
      await ledgerRepo.upsertMonthlyBudget(
        yearMonth: '2026-12',
        budget: Money(amountMinor: monthlyBudgetMinor, currencyCode: 'CNY'),
        excludeReimbursable: true,
        nowUtc: fixedNowUtc,
      );
    }

    // 2. Claims:
    //    - Draft CNY claim (deadline in 2d): ¥125.50 + ¥64.50 = ¥190.00
    //    - Submitted USD claim (submitted 18d ago -> payout delayed!): $100.00 -> ¥725.00
    //    - Reimbursed project (excluded!)
    //    => Pending Reimbursements Total = ¥915.00 across 2 active projects
    final shanghai = await claimsRepo.createProject(
      title: 'Shanghai Client Trip',
      baseCurrency: 'CNY',
      deadlineAtUtc: DateTime.utc(2026, 12, 30),
      nowUtc: fixedNowUtc,
    );
    await claimsRepo.addExpense(
      projectId: shanghai.id,
      amount: Money(amountMinor: 12550, currencyCode: 'CNY'),
      incurredAtUtc: DateTime.utc(2026, 12, 24),
      merchant: 'Didi',
      category: ExpenseCategory.transport,
      nowUtc: fixedNowUtc,
    );
    await claimsRepo.addExpense(
      projectId: shanghai.id,
      amount: Money(amountMinor: 6450, currencyCode: 'CNY'),
      incurredAtUtc: DateTime.utc(2026, 12, 25),
      merchant: 'Starbucks',
      category: ExpenseCategory.meal,
      nowUtc: fixedNowUtc,
    );

    final usTrip = await claimsRepo.createProject(
      title: 'SF Summit',
      baseCurrency: 'USD',
      nowUtc: DateTime.utc(2026, 12, 1),
    );
    await claimsRepo.addExpense(
      projectId: usTrip.id,
      amount: Money(amountMinor: 10000, currencyCode: 'USD'),
      incurredAtUtc: DateTime.utc(2026, 12, 5),
      merchant: 'Uber',
      category: ExpenseCategory.transport,
      nowUtc: DateTime.utc(2026, 12, 5),
    );
    await claimsRepo.transitionProjectStatus(
      usTrip.id,
      ProjectStatus.submitted,
      nowUtc: DateTime.utc(2026, 12, 10),
    );

    final paid = await claimsRepo.createProject(
      title: 'November Office',
      baseCurrency: 'CNY',
      nowUtc: DateTime.utc(2026, 11, 1),
    );
    await claimsRepo.addExpense(
      projectId: paid.id,
      amount: Money(amountMinor: 50000, currencyCode: 'CNY'),
      incurredAtUtc: DateTime.utc(2026, 11, 10),
      merchant: 'JD',
      nowUtc: DateTime.utc(2026, 11, 10),
    );
    await claimsRepo.transitionProjectStatus(
      paid.id,
      ProjectStatus.submitted,
      nowUtc: DateTime.utc(2026, 11, 12),
    );
    await claimsRepo.transitionProjectStatus(
      paid.id,
      ProjectStatus.reimbursed,
      nowUtc: DateTime.utc(2026, 11, 20),
    );

    // 3. Subscriptions:
    //    - ChatGPT Plus ($20.00 -> ¥145.00), due tomorrow
    //    - Cursor Pro Trial (¥50.00), trial ends in 3d
    //    - Cancelled Netflix (¥99.00), excluded
    //    - Optional due-today iCloud+ (¥21.00) for sync banner verification
    final chatgpt = await subRepo.createSubscription(
      SubscriptionDraft(
        name: 'ChatGPT Plus',
        providerChannel: BillingChannel.webStripe,
        category: SubscriptionCategory.ai,
        amount: Money(amountMinor: 2000, currencyCode: 'USD'),
        billingCycle: BillingCycle.monthly,
        nextBillingAtUtc: DateTime.utc(2026, 12, 29),
      ),
    );
    await subRepo.createSubscription(
      SubscriptionDraft(
        name: 'Cursor Pro Trial',
        providerChannel: BillingChannel.creditCard,
        category: SubscriptionCategory.ai,
        amount: Money(amountMinor: 5000, currencyCode: 'CNY'),
        billingCycle: BillingCycle.monthly,
        nextBillingAtUtc: DateTime.utc(2026, 12, 31),
        isTrial: true,
        trialEndsAtUtc: DateTime.utc(2026, 12, 31),
      ),
    );
    await subRepo.createSubscription(
      SubscriptionDraft(
        name: 'Cancelled Netflix',
        providerChannel: BillingChannel.creditCard,
        category: SubscriptionCategory.streaming,
        amount: Money(amountMinor: 9900, currencyCode: 'CNY'),
        billingCycle: BillingCycle.monthly,
        nextBillingAtUtc: DateTime.utc(2026, 12, 29),
        status: SubscriptionStatus.cancelled,
      ),
    );

    if (includeDueTodaySubscription) {
      await subRepo.createSubscription(
        SubscriptionDraft(
          name: 'iCloud+ 200GB',
          providerChannel: BillingChannel.appleIap,
          category: SubscriptionCategory.cloud,
          amount: Money(amountMinor: 2100, currencyCode: 'CNY'),
          billingCycle: BillingCycle.monthly,
          nextBillingAtUtc: DateTime.utc(2026, 12, 28),
        ),
      );
    }

    return (shanghaiProjectId: shanghai.id, chatgptSubId: chatgpt.id);
  }

  group('DashboardScreen V2 widget tests', () {
    testWidgets(
      'renders first-run empty state with 3 module CTAs, GradientHeroCard budget prompt, tabular KPIs & quick actions',
      (tester) async {
        final db = AppDatabase.inMemory();
        try {
          final navigated = <String>[];
          var quickEntryOpened = 0;
          var budgetSheetOpened = 0;

          await tester.pumpWidget(
            buildHarness(
              db: db,
              child: DashboardScreen(
                onNavigate: (loc, {bool push = false}) => navigated.add(loc),
                onOpenQuickEntry: () => quickEntryOpened++,
                onOpenBudgetSheet: () => budgetSheetOpened++,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('CoinPouch'), findsOneWidget);
          expect(find.text('Local Encrypted'), findsOneWidget);
          expect(find.byType(GradientHeroCard), findsOneWidget);
          expect(find.byKey(const ValueKey('dashboard_piggy_card')), findsOneWidget);
          expect(find.byKey(const ValueKey('dashboard_flow_calendar_pill')), findsOneWidget);
          expect(find.text('Personal Net Spend'), findsOneWidget);
          expect(find.byKey(const ValueKey('dashboard_hero_budget_prompt')), findsOneWidget);
          expect(find.text('Set a monthly budget to unlock Daily Safe Spend'), findsOneWidget);

          expect(find.byKey(const ValueKey('dashboard_header_quick_add')), findsOneWidget);
          expect(find.byKey(const ValueKey('dashboard_kpi_pending_claims')), findsOneWidget);
          expect(find.byKey(const ValueKey('dashboard_settlements_card')), findsOneWidget);
          expect(find.text('Balances'), findsOneWidget);
          expect(find.text('Total Receivable'), findsOneWidget);
          expect(find.text('Next 30d Subscriptions'), findsOneWidget);
          expect(find.byKey(const ValueKey('dashboard_shield_card')), findsOneWidget);
          expect(find.byKey(const ValueKey('dashboard_receipt_button')), findsOneWidget);

          // Tapping header quick-add opens QuickCaptureSheet cleanly (replacing hidden FAB)
          await tester.tap(find.byKey(const ValueKey('dashboard_header_quick_add')));
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('quick_capture_glass_sheet')), findsOneWidget);
          await tester.tap(find.byTooltip('Close'));
          await tester.pumpAndSettle();

          // Verify FontFeature.tabularFigures() on Hero amount text
          final heroNetSpendText = tester.widget<Text>(
            find.descendant(
              of: find.byKey(const ValueKey('dashboard_hero_net_spend')),
              matching: find.byType(Text),
            ),
          );
          expect(
            heroNetSpendText.style?.fontFeatures,
            contains(const FontFeature.tabularFigures()),
          );

          // Tap budget setup prompt -> invokes onOpenBudgetSheet
          await tester.ensureVisible(
            find.byKey(const ValueKey('dashboard_hero_budget_prompt')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('dashboard_hero_budget_prompt')));
          await tester.pumpAndSettle();
          expect(budgetSheetOpened, 1);

          // First-run empty state exposes all 3 module CTAs
          await scrollAndEnsureVisible(
            tester,
            find.byKey(const ValueKey('dashboard_empty_quick_entry_cta')),
          );
          expect(find.byKey(const ValueKey('dashboard_empty_state')), findsOneWidget);
          expect(find.text('Log First Entry'), findsOneWidget);
          expect(find.text('Scan First Receipt'), findsOneWidget);
          expect(find.text('Add First Subscription'), findsOneWidget);

          await tester.tap(find.byKey(const ValueKey('dashboard_empty_quick_entry_cta')));
          await tester.pumpAndSettle();
          expect(quickEntryOpened, 1);

          // Quick actions navigation
          await scrollAndEnsureVisible(
            tester,
            find.byKey(const ValueKey('dashboard_quick_add_sub')),
          );
          await tester.tap(find.byKey(const ValueKey('dashboard_quick_entry')));
          await tester.tap(find.byKey(const ValueKey('dashboard_quick_scan')));
          await tester.tap(find.byKey(const ValueKey('dashboard_quick_import_pdf')));
          await tester.tap(find.byKey(const ValueKey('dashboard_quick_add_sub')));
          await tester.pumpAndSettle();

          expect(quickEntryOpened, 2);
          expect(navigated, [
            '/receipt/capture?mode=camera',
            '/receipt/capture?mode=pdf',
            AppRoutePaths.subscriptionNew,
          ]);
        } finally {
          await disposeWidgetAndDb(tester, db);
        }
      },
    );

    testWidgets(
      'unifies Bookkeeping + Claims + Subscriptions KPIs, budget meter, sparkline + mini ring, urgent feed & recent activity',
      (tester) async {
        final db = AppDatabase.inMemory();
        try {
          final seeded = await seedRichUnifiedData(db);

          final navigated = <String>[];
          final switchedModes = <WorkMode>[];
          var budgetSheetOpened = 0;

          await tester.pumpWidget(
            buildHarness(
              db: db,
              child: DashboardScreen(
                onNavigate: (loc, {bool push = false}) => navigated.add(loc),
                onOpenBudgetSheet: () => budgetSheetOpened++,
                onSwitchWorkMode: switchedModes.add,
              ),
            ),
          );
          await tester.pumpAndSettle();

          // 1. GradientHeroCard: Personal Net Spend = ¥200.00 (excludes ¥150.00 company advance!)
          expect(find.byType(GradientHeroCard), findsOneWidget);
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('dashboard_hero_net_spend')),
              matching: find.text('¥200.00'),
            ),
            findsOneWidget,
          );
          expect(find.text('+¥10,000.00'), findsOneWidget);
          expect(find.text('+¥9,800.00'), findsOneWidget);
          expect(find.text('¥150.00'), findsOneWidget);

          // Budget meter + Daily Safe Spend (¥800 remaining / 4 days = ¥200/day, 20% used)
          expect(find.byType(HeroBudgetProgressBar), findsOneWidget);
          expect(find.text('Left ¥800.00 (20% used)'), findsOneWidget);
          expect(find.text('Safe: ¥200.00/day'), findsOneWidget);

          await tester.tap(find.byKey(const ValueKey('dashboard_hero_budget_section')));
          await tester.pumpAndSettle();
          expect(budgetSheetOpened, 1);

          // 2. 2×2 Balanced Bento Matrix:
          //    Merged Reimburse & IOU: ¥190.00 + ($100 * 7.25 = ¥725.00) = ¥915.00
          //    Next 30d Subs: ($20 * 7.25 = ¥145.00) + ¥50.00 = ¥195.00
          expect(find.byKey(const ValueKey('dashboard_kpi_pending_claims')), findsOneWidget);
          expect(find.byKey(const ValueKey('dashboard_settlements_card')), findsOneWidget);
          expect(find.text('Pending Reimbursements'), findsNothing);
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('dashboard_settlements_receivable_total')),
              matching: find.text('¥915.00'),
            ),
            findsOneWidget,
          );
          expect(find.text('2 items'), findsOneWidget);
          expect(find.text('¥195.00'), findsOneWidget);
          expect(find.text('2 upcoming charges'), findsOneWidget);

          // Verify tabular figures on KPI values
          final claimsText = tester.widget<Text>(
            find.descendant(
              of: find.byKey(const ValueKey('dashboard_settlements_receivable_total')),
              matching: find.text('¥915.00'),
            ),
          );
          final subsText = tester.widget<Text>(find.text('¥195.00'));
          expect(claimsText.style?.fontFeatures, contains(const FontFeature.tabularFigures()));
          expect(subsText.style?.fontFeatures, contains(const FontFeature.tabularFigures()));

          // Tapping Left Bento switches Tab 2 to WorkMode.claims
          await tester.ensureVisible(
            find.byKey(const ValueKey('dashboard_kpi_pending_claims')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('dashboard_kpi_pending_claims')));
          await tester.pumpAndSettle();
          expect(switchedModes, [WorkMode.claims]);

          // 3. Visual Analytics Strip: SevenDaySparkline + MiniCategoryRing + top categories
          await scrollAndEnsureVisible(
            tester,
            find.byKey(const ValueKey('dashboard_analytics_strip')),
          );
          expect(find.byType(SevenDaySparkline), findsOneWidget);
          expect(find.byType(MiniCategoryRing), findsOneWidget);
          expect(find.text('Food'), findsOneWidget);
          expect(find.text('60.0%'), findsOneWidget);
          expect(find.text('Transport'), findsOneWidget);
          expect(find.text('40.0%'), findsOneWidget);

          await tester.tap(find.byKey(const ValueKey('dashboard_analytics_strip')));
          await tester.pumpAndSettle();
          expect(navigated, contains('/ledger?view=charts'));

          // 4. Urgent Action Feed excludes cancelled/reimbursed and routes cleanly
          await scrollAndEnsureVisible(tester, find.text('ChatGPT Plus'));
          expect(find.text('ChatGPT Plus'), findsOneWidget);
          expect(find.text('Cancelled Netflix'), findsNothing);
          expect(find.text('November Office'), findsNothing);

          await scrollAndEnsureVisible(tester, find.text('Review / Cancel Info').first);
          await tester.tap(find.text('Review / Cancel Info').first);
          await tester.pumpAndSettle();
          expect(navigated, contains(AppRoutePaths.subscriptionDetailPath(seeded.chatgptSubId)));

          await scrollAndEnsureVisible(tester, find.text('Export Pack'));
          await tester.tap(find.text('Export Pack'));
          await tester.pumpAndSettle();
          expect(
            navigated,
            contains(
              AppRoutePaths.claimDetailPath(seeded.shanghaiProjectId, openExport: true),
            ),
          );

          // 5. Recent Unified Activity displays Ledger entries + Reimbursable badge + View Ledger CTA
          await scrollAndEnsureVisible(
            tester,
            find.byKey(const ValueKey('dashboard_view_ledger_btn')),
          );
          await tester.tap(find.byKey(const ValueKey('dashboard_view_ledger_btn')));
          await tester.pumpAndSettle();
          expect(switchedModes, [WorkMode.claims, WorkMode.ledger]);

          await scrollAndEnsureVisible(
            tester,
            find.byKey(const ValueKey('dashboard_recent_activity_card')),
          );
          expect(find.text('Beef Noodle Lunch'), findsOneWidget);
          expect(find.text('Metro Pass'), findsOneWidget);
          expect(find.text('Airport Express'), findsOneWidget);
          expect(find.text('Reimbursable'), findsOneWidget);
        } finally {
          await disposeWidgetAndDb(tester, db);
        }
      },
    );

    testWidgets(
      'displays due-subscription quick-sync banner and logs all due charges in 1 tap with snackbar feedback',
      (tester) async {
        final db = AppDatabase.inMemory();
        try {
          await seedRichUnifiedData(db, includeDueTodaySubscription: true);
          final fakeScheduler = _FakeNotificationScheduler();

          await tester.pumpWidget(
            buildHarness(
              db: db,
              schedulerPort: fakeScheduler,
              child: const DashboardScreen(),
            ),
          );
          await tester.pumpAndSettle();

          // Due banner appears for iCloud+ 200GB (¥21.00 due on 2026-12-28)
          await scrollAndEnsureVisible(
            tester,
            find.byKey(const ValueKey('dashboard_due_subs_sync_cta')),
          );
          expect(find.byKey(const ValueKey('dashboard_due_subs_sync_banner')), findsOneWidget);
          expect(find.text('1 due subscriptions ready to log'), findsOneWidget);
          expect(find.text('iCloud+ 200GB · Total ¥21.00'), findsOneWidget);

          // Tap 1-tap Log All button
          await tester.tap(find.byKey(const ValueKey('dashboard_due_subs_sync_cta')));
          await tester.pumpAndSettle();

          // Snackbar confirmation shown & banner disappears reactively
          expect(find.text('Logged ¥21.00 & updated next renewal'), findsOneWidget);
          expect(find.text('View Ledger'), findsOneWidget);
          expect(find.byKey(const ValueKey('dashboard_due_subs_sync_banner')), findsNothing);
          expect(fakeScheduler.reconcileCalls, 1);

          // Hero Personal Net Spend incremented strictly in integer minor units: ¥200.00 + ¥21.00 = ¥221.00
          await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
          await tester.pumpAndSettle();
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('dashboard_hero_net_spend')),
              matching: find.text('¥221.00'),
            ),
            findsOneWidget,
          );

          // Synced subscription transaction appears in Recent Activity with Subscription badge
          await scrollAndEnsureVisible(
            tester,
            find.byKey(const ValueKey('dashboard_recent_activity_card')),
          );
          expect(find.text('iCloud+ 200GB'), findsOneWidget);
          expect(find.text('Subscription'), findsOneWidget);
        } finally {
          await disposeWidgetAndDb(tester, db);
        }
      },
    );

    testWidgets(
      'displays over-budget warning on Hero card and switches calendar months cleanly',
      (tester) async {
        final db = AppDatabase.inMemory();
        try {
          // Monthly budget ¥150.00 vs personal net spend ¥200.00 => Over budget by ¥50.00
          await seedRichUnifiedData(
            db,
            includeMonthlyBudget: true,
            monthlyBudgetMinor: 15000,
          );

          await tester.pumpWidget(
            buildHarness(
              db: db,
              child: const DashboardScreen(),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Over budget by ¥50.00'), findsOneWidget);

          // Tap previous month button -> shows November 2026 (¥0.00 personal spend)
          await tester.tap(find.byKey(const ValueKey('dashboard_month_prev')));
          await tester.pumpAndSettle();
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('dashboard_hero_net_spend')),
              matching: find.text('¥0.00'),
            ),
            findsOneWidget,
          );

          // Tap next month button -> returns to December 2026 (¥200.00)
          await tester.tap(find.byKey(const ValueKey('dashboard_month_next')));
          await tester.pumpAndSettle();
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('dashboard_hero_net_spend')),
              matching: find.text('¥200.00'),
            ),
            findsOneWidget,
          );
        } finally {
          await disposeWidgetAndDb(tester, db);
        }
      },
    );

    testWidgets('shows permission health banner when exact alarm permission is denied', (
      tester,
    ) async {
      final db = AppDatabase.inMemory();
      try {
        final subRepo = DriftSubscriptionRepository(db, clockUtc: () => fixedNowUtc);
        await subRepo.createSubscription(
          SubscriptionDraft(
            name: 'iCloud+',
            providerChannel: BillingChannel.appleIap,
            category: SubscriptionCategory.cloud,
            amount: Money(amountMinor: 299, currencyCode: 'USD'),
            billingCycle: BillingCycle.monthly,
            nextBillingAtUtc: DateTime.utc(2027, 1, 10),
          ),
        );

        final fakeScheduler = _FakeNotificationScheduler(exactAlarmGranted: false);
        await tester.pumpWidget(
          buildHarness(
            db: db,
            schedulerPort: fakeScheduler,
            child: const DashboardScreen(),
          ),
        );
        await tester.pumpAndSettle();

        await scrollAndEnsureVisible(
          tester,
          find.text('Enable exact alerts to prevent missed renewals'),
        );
        expect(
          find.text('Enable exact alerts to prevent missed renewals'),
          findsOneWidget,
        );
        expect(find.text('Open Settings'), findsOneWidget);
      } finally {
        await disposeWidgetAndDb(tester, db);
      }
    });

    testWidgets(
      'QuickCaptureSheet V3 removes gallery/manual tiles, adds settlement tile, and routes all 7 prioritized actions',
      (tester) async {
        final db = AppDatabase.inMemory();
        try {
          final navigated = <String>[];
          var quickEntryTapped = 0;

          await tester.pumpWidget(
            buildHarness(
              db: db,
              child: Scaffold(
                body: Builder(
                  builder: (context) => Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FilledButton(
                          onPressed: () => showQuickCaptureSheet(
                            context,
                            preselectedProjectId: 'proj-42',
                            onOpenQuickEntry: () => quickEntryTapped++,
                            onNavigate: navigated.add,
                          ),
                          child: const Text('Trigger'),
                        ),
                        OutlinedButton(
                          onPressed: () => handleShellQuickAdd(
                            context,
                            1,
                            onNavigate: navigated.add,
                          ),
                          child: const Text('ShellSub'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );

          // Verify V3 exact 7-item QuickCaptureSheet (NO gallery, NO manual, HAS settlement).
          await tester.tap(find.text('Trigger'));
          await tester.pumpAndSettle();
          expect(find.text('Quick Add'), findsOneWidget);
          expect(find.text('Quick Note'), findsOneWidget);
          expect(find.text('Log expenses or income in one tap'), findsOneWidget);
          expect(find.byKey(const ValueKey('quick_capture_ledger_entry')), findsOneWidget);
          expect(find.byKey(const ValueKey('quick_capture_piggy_bank')), findsOneWidget);
          expect(find.byKey(const ValueKey('quick_capture_bill_import')), findsOneWidget);
          expect(find.byKey(const ValueKey('quick_capture_settlement')), findsOneWidget);
          expect(find.byKey(const ValueKey('quick_capture_pdf')), findsOneWidget);
          expect(find.byKey(const ValueKey('quick_capture_camera')), findsOneWidget);
          expect(find.byKey(const ValueKey('quick_capture_subscription')), findsOneWidget);
          expect(find.byKey(const ValueKey('quick_capture_gallery')), findsNothing);
          expect(find.byKey(const ValueKey('quick_capture_manual')), findsNothing);

          await tester.tap(find.byKey(const ValueKey('quick_capture_ledger_entry')));
          await tester.pumpAndSettle();
          expect(quickEntryTapped, 1);

          // Piggy Bank
          await tester.tap(find.text('Trigger'));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('quick_capture_piggy_bank')));
          await tester.pumpAndSettle();

          // Settlement -> /claims?action=new
          await tester.tap(find.text('Trigger'));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('quick_capture_settlement')));
          await tester.pumpAndSettle();

          // Camera
          await tester.tap(find.text('Trigger'));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('quick_capture_camera')));
          await tester.pumpAndSettle();

          // PDF
          await tester.tap(find.text('Trigger'));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('quick_capture_pdf')));
          await tester.pumpAndSettle();

          // Add Subscription
          await tester.tap(find.text('Trigger'));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('quick_capture_subscription')));
          await tester.pumpAndSettle();

          // Shell branch 1 shortcut (Subscriptions) -> subscriptionNew directly
          await tester.tap(find.text('ShellSub'));
          await tester.pumpAndSettle();

          expect(navigated, [
            AppRoutePaths.piggyBank,
            AppRoutePaths.claimsPath(action: 'new'),
            '/receipt/capture?mode=camera&projectId=proj-42',
            '/receipt/capture?mode=pdf&projectId=proj-42',
            AppRoutePaths.subscriptionNew,
            AppRoutePaths.subscriptionNew,
          ]);
        } finally {
          await disposeWidgetAndDb(tester, db);
        }
      },
    );

    testWidgets(
      'Dashboard v3 dashboard_settlements_card renders pending reimburse/lend/borrow totals while daily ledger excludes settlement_records',
      (tester) async {
        final db = AppDatabase.inMemory();
        try {
          final fxRepo = DriftExchangeRateRepository(db);
          final ledgerRepo = DriftLedgerRepository(
            db: db,
            exchangeRateRepository: fxRepo,
            defaultBaseCurrency: 'CNY',
            clockUtc: () => fixedNowUtc,
          );
          final settlementRepo = DriftSettlementRepository(
            db: db,
            clockUtc: () => fixedNowUtc,
          );

          // Seed a single personal ledger expense of ¥50.00 (no income).
          await ledgerRepo.addTransaction(
            LedgerTransactionDraft(
              type: LedgerTransactionType.expense,
              category: LedgerCategory.food,
              amount: Money(amountMinor: 5000, currencyCode: 'CNY'),
              account: PaymentAccount.wechat,
              occurredAtUtc: DateTime.utc(2026, 12, 28),
              merchant: 'Noodles',
            ),
          );

          // Seed open Reimburse (¥300.00), Lend (¥500.00), Borrow (¥200.00), plus a Settled Lend (¥999.00 excluded).
          await settlementRepo.add(
            SettlementDraft(
              kind: SettlementKind.reimburse,
              title: 'Client Taxi',
              counterparty: 'Finance',
              amount: Money(amountMinor: 30000, currencyCode: 'CNY'),
              occurredAtUtc: DateTime.utc(2026, 12, 27),
            ),
          );
          await settlementRepo.add(
            SettlementDraft(
              kind: SettlementKind.lend,
              title: 'Dinner split',
              counterparty: 'Alex',
              amount: Money(amountMinor: 50000, currencyCode: 'CNY'),
              occurredAtUtc: DateTime.utc(2026, 12, 26),
            ),
          );
          await settlementRepo.add(
            SettlementDraft(
              kind: SettlementKind.borrow,
              title: 'Concert ticket',
              counterparty: 'Bob',
              amount: Money(amountMinor: 20000, currencyCode: 'CNY'),
              occurredAtUtc: DateTime.utc(2026, 12, 25),
            ),
          );
          final settled = await settlementRepo.add(
            SettlementDraft(
              kind: SettlementKind.lend,
              title: 'Already repaid',
              counterparty: 'Carl',
              amount: Money(amountMinor: 99900, currencyCode: 'CNY'),
              occurredAtUtc: DateTime.utc(2026, 12, 20),
            ),
          );
          await settlementRepo.markSettled(settled.id);

          final switchedModes = <WorkMode>[];
          await tester.pumpWidget(
            buildHarness(
              db: db,
              locale: const Locale('zh'),
              child: DashboardScreen(
                onSwitchWorkMode: switchedModes.add,
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Daily ledger personal net spend stays strictly ¥50.00 (excludes all settlements!).
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('dashboard_hero_net_spend')),
              matching: find.text('¥50.00'),
            ),
            findsOneWidget,
          );

          // Settlements summary card renders exact integer totals for 待报销 / 待收回 / 待还 + 待收合计.
          final card = find.byKey(const ValueKey('dashboard_settlements_card'));
          await scrollAndEnsureVisible(tester, card);
          expect(card, findsOneWidget);
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('dashboard_settlements_receivable_total')),
              matching: find.text('¥800.00'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('dashboard_settlement_reimburse')),
              matching: find.text('¥300.00'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('dashboard_settlement_lend')),
              matching: find.text('¥500.00'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('dashboard_settlement_borrow')),
              matching: find.text('¥200.00'),
            ),
            findsOneWidget,
          );

          // Tapping card jumps straight to WorkMode.claims.
          await tester.tap(card);
          await tester.pumpAndSettle();
          expect(switchedModes, [WorkMode.claims]);
          expect(tester.takeException(), isNull);
        } finally {
          await disposeWidgetAndDb(tester, db);
        }
      },
    );

    testWidgets(
      'Dashboard v3.2 sums remainingAmount after partial repayments, converts multi-currency piggy bank jars, and exposes zero FAB obstruction',
      (tester) async {
        final db = AppDatabase.inMemory();
        try {
          final settlementRepo = DriftSettlementRepository(
            db: db,
            clockUtc: () => fixedNowUtc,
          );
          final fxRepo = DriftExchangeRateRepository(db);
          await fxRepo.upsertUserRate(
            ExchangeRate(
              fromCurrency: 'USD',
              toCurrency: 'CNY',
              rateMicros: 7250000,
            ),
            nowUtc: fixedNowUtc,
          );

          // Partially settled Reimburse: ¥1,000.00 total, ¥400.00 received -> ¥600.00 remaining
          final reimb = await settlementRepo.add(
            SettlementDraft(
              kind: SettlementKind.reimburse,
              title: 'Annual Summit',
              counterparty: 'Finance',
              amount: Money(amountMinor: 100000, currencyCode: 'CNY'),
              occurredAtUtc: DateTime.utc(2026, 12, 20),
            ),
          );
          await settlementRepo.recordPayment(
            settlementId: reimb.id,
            amount: Money(amountMinor: 40000, currencyCode: 'CNY'),
            occurredAtUtc: DateTime.utc(2026, 12, 22),
          );

          // Partially settled Lend: ¥500.00 total, ¥150.00 repaid -> ¥350.00 remaining
          final lend = await settlementRepo.add(
            SettlementDraft(
              kind: SettlementKind.lend,
              title: 'Camera Deposit',
              counterparty: 'Alex',
              amount: Money(amountMinor: 50000, currencyCode: 'CNY'),
              occurredAtUtc: DateTime.utc(2026, 12, 18),
            ),
          );
          await settlementRepo.recordPayment(
            settlementId: lend.id,
            amount: Money(amountMinor: 15000, currencyCode: 'CNY'),
            occurredAtUtc: DateTime.utc(2026, 12, 23),
          );

          // Partially settled Borrow: ¥300.00 total, ¥100.00 repaid -> ¥200.00 remaining
          final borrow = await settlementRepo.add(
            SettlementDraft(
              kind: SettlementKind.borrow,
              title: 'Hotel Split',
              counterparty: 'Bob',
              amount: Money(amountMinor: 30000, currencyCode: 'CNY'),
              occurredAtUtc: DateTime.utc(2026, 12, 19),
            ),
          );
          await settlementRepo.recordPayment(
            settlementId: borrow.id,
            amount: Money(amountMinor: 10000, currencyCode: 'CNY'),
            occurredAtUtc: DateTime.utc(2026, 12, 24),
          );

          // Multi-currency piggy bank jars: ¥200.00 CNY + $100.00 USD (7.25 = ¥725.00) -> ¥925.00
          final now = DateTime.utc(2026, 12, 20);
          final cnyJar = SavingsJarSummary.compute(
            jar: SavingsJar(
              id: 'jar-cny',
              name: 'Emergency',
              currency: 'CNY',
              createdAtUtc: now,
              updatedAtUtc: now,
            ),
            balanceMinor: 20000,
            totalDepositedMinor: 20000,
            totalOutflowMinor: 0,
            entryCount: 1,
          );
          final usdJar = SavingsJarSummary.compute(
            jar: SavingsJar(
              id: 'jar-usd',
              name: 'Travel USD',
              currency: 'USD',
              createdAtUtc: now,
              updatedAtUtc: now,
            ),
            balanceMinor: 10000,
            totalDepositedMinor: 10000,
            totalOutflowMinor: 0,
            entryCount: 1,
          );
          final piggyOverview = PiggyBankOverview.fromSummaries([cnyJar, usdJar]);

          await tester.pumpWidget(
            ProviderScope(
              retry: (retryCount, error) => null,
              overrides: [
                appDatabaseProvider.overrideWithValue(db),
                dashboardClockProvider.overrideWithValue(() => fixedNowUtc),
                ledgerClockProvider.overrideWithValue(() => fixedNowUtc),
                dashboardBaseCurrencyProvider.overrideWithValue('CNY'),
                ledgerBaseCurrencyProvider.overrideWithValue('CNY'),
                attachmentVaultProvider.overrideWithValue(_FakeVaultPort()),
                notificationSchedulerProvider.overrideWithValue(
                  _FakeNotificationScheduler(),
                ),
                piggyBankOverviewProvider.overrideWithValue(
                  AsyncValue.data(piggyOverview),
                ),
              ],
              child: MaterialApp(
                locale: const Locale('zh'),
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                theme: CoinPouchTheme.light,
                home: const DashboardScreen(),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Total Receivable Remaining = ¥600.00 + ¥350.00 = ¥950.00
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('dashboard_settlements_receivable_total')),
              matching: find.text('¥950.00'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('dashboard_settlement_reimburse')),
              matching: find.text('¥600.00'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('dashboard_settlement_lend')),
              matching: find.text('¥350.00'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('dashboard_settlement_borrow')),
              matching: find.text('¥200.00'),
            ),
            findsOneWidget,
          );

          // Verify Provider exact counts & net receivable
          final container = ProviderScope.containerOf(
            tester.element(find.byType(DashboardScreen)),
          );
          final summary = container.read(dashboardV2SummaryProvider).requireValue;
          expect(summary.openReimburseCount, 1);
          expect(summary.openLendCount, 1);
          expect(summary.openBorrowCount, 1);
          expect(
            summary.totalReceivableRemaining,
            Money(amountMinor: 95000, currencyCode: 'CNY'),
          );
          expect(
            summary.netSettlementReceivable,
            Money(amountMinor: 75000, currencyCode: 'CNY'),
          );

          // Multi-currency piggy bank converted total: ¥200.00 + $100.00*7.25 = ¥925.00
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('dashboard_piggy_total_saved')),
              matching: find.text('¥925.00'),
            ),
            findsOneWidget,
          );
          expect(find.byKey(const ValueKey('dashboard_piggy_fx_hint')), findsOneWidget);

          // Header quick-add exists, zero floating action buttons on Overview
          expect(find.byKey(const ValueKey('dashboard_header_quick_add')), findsOneWidget);
          expect(find.byType(FloatingActionButton), findsNothing);
          expect(tester.takeException(), isNull);
        } finally {
          await disposeWidgetAndDb(tester, db);
        }
      },
    );

    test('dashboardClockProvider defaults to local wall clock', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final now = container.read(dashboardClockProvider)();
      expect(now.isUtc, isFalse);
    });

    testWidgets(
      'renders populated ZH & EN in Light & Dark themes at 360dp width and 2.0x text scale with zero overflow',
      (tester) async {
        final db = AppDatabase.inMemory();
        try {
          await seedRichUnifiedData(
            db,
            includeMonthlyBudget: true,
            includeDueTodaySubscription: true,
          );

          tester.view.physicalSize = const Size(360, 740);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          for (final locale in const [Locale('zh'), Locale('en')]) {
            for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
              await tester.pumpWidget(
                buildHarness(
                  db: db,
                  locale: locale,
                  themeMode: mode,
                  textScale: 2.0,
                  child: PageStorage(
                    bucket: PageStorageBucket(),
                    child: DashboardScreen(
                      key: ValueKey('dash_${locale.languageCode}_${mode.name}'),
                    ),
                  ),
                ),
              );
              await tester.pumpAndSettle();

              if (locale.languageCode == 'zh') {
                expect(find.text('小钱兜'), findsOneWidget);
                expect(find.text('本地加密'), findsOneWidget);
                expect(find.text('个人净支出'), findsOneWidget);
                await scrollAndEnsureVisible(tester, find.text('一键入账'));
                expect(find.text('一键入账'), findsOneWidget);
              } else {
                expect(find.text('CoinPouch'), findsOneWidget);
                expect(find.text('Local Encrypted'), findsOneWidget);
                expect(find.text('Personal Net Spend'), findsOneWidget);
                await scrollAndEnsureVisible(tester, find.text('Log All'));
                expect(find.text('Log All'), findsOneWidget);
              }

              // Scroll all the way down to ensure every section renders with 0 overflow
              await scrollAndEnsureVisible(
                tester,
                find.byKey(const ValueKey('dashboard_quick_add_sub')),
                delta: 240,
              );
              expect(tester.takeException(), isNull);
            }
          }
        } finally {
          await disposeWidgetAndDb(tester, db);
        }
      },
    );

    testWidgets(
      'enforces >= 96dp bottom scroll clearance and crisp ZH empty-state layout on vivo X60 viewport (1080x2376 @ 3.0)',
      (tester) async {
        final db = AppDatabase.inMemory();
        try {
          tester.view.physicalSize = const Size(1080, 2376);
          tester.view.devicePixelRatio = 3.0;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(
            buildHarness(
              db: db,
              locale: const Locale('zh'),
              child: const DashboardScreen(),
            ),
          );
          await tester.pumpAndSettle();

          final sliverPadding = tester.widget<SliverPadding>(
            find.byType(SliverPadding).first,
          );
          final resolved = sliverPadding.padding.resolve(TextDirection.ltr);
          expect(resolved.bottom, greaterThanOrEqualTo(96));

          await scrollAndEnsureVisible(tester, find.text('记第一个订阅'));
          expect(find.text('记第一笔账'), findsOneWidget);
          expect(find.text('拍第一张发票'), findsOneWidget);
          expect(find.text('记第一个订阅'), findsOneWidget);
          expect(tester.takeException(), isNull);
        } finally {
          await disposeWidgetAndDb(tester, db);
        }
      },
    );

    testWidgets(
      'Dashboard v3 exposes Shield Trophy Pill, Shield Banner Card & 1-tap Monthly Receipt sheet without duplicate settings gear or donut spinner',
      (tester) async {
        final db = AppDatabase.inMemory();
        try {
          await seedRichUnifiedData(db);
          final navigated = <String>[];

          await tester.pumpWidget(
            buildHarness(
              db: db,
              locale: const Locale('zh'),
              child: DashboardScreen(
                onNavigate: (loc, {bool push = false}) => navigated.add(loc),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // No duplicate settings gear or stuck donut spinner icon on Dashboard
          expect(find.byIcon(Icons.settings_outlined), findsNothing);
          expect(find.byIcon(Icons.donut_large_rounded), findsNothing);

          // AppBar Shield Trophy Pill navigates to /shield
          expect(find.byKey(const ValueKey('dashboard_shield_pill')), findsOneWidget);
          await tester.tap(find.byKey(const ValueKey('dashboard_shield_pill')));
          await tester.pumpAndSettle();
          expect(navigated, [AppRoutePaths.shield]);

          // Compact Shield Banner Card shows rescued total & 1-tap Monthly Receipt CTA
          await scrollAndEnsureVisible(
            tester,
            find.byKey(const ValueKey('dashboard_shield_card')),
          );
          expect(find.byKey(const ValueKey('dashboard_shield_card')), findsOneWidget);
          expect(find.byKey(const ValueKey('dashboard_receipt_button')), findsOneWidget);

          // Tap 1-tap Monthly Receipt button -> opens ThermalReceiptCard sheet
          await tester.tap(find.byKey(const ValueKey('dashboard_receipt_button')));
          await tester.pumpAndSettle();
          expect(find.byType(ThermalReceiptCard), findsOneWidget);
          expect(tester.takeException(), isNull);
        } finally {
          await disposeWidgetAndDb(tester, db);
        }
      },
    );

    testWidgets(
      'DashboardScreen renders dashboard_monthly_goals_card with progress bars, remaining counts, and navigates to /shield on tap',
      (tester) async {
        final db = AppDatabase.inMemory();
        try {
          await seedRichUnifiedData(db);
          final navigated = <String>[];
          final goalsStorage = InMemoryMonthlyGoalConfigStorage();

          await tester.pumpWidget(
            buildHarness(
              db: db,
              locale: const Locale('zh'),
              extraOverrides: [
                monthlyGoalConfigStorageProvider.overrideWithValue(goalsStorage),
              ],
              child: DashboardScreen(
                onNavigate: (loc, {bool push = false}) => navigated.add(loc),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final goalsCard = find.byKey(
            const ValueKey('dashboard_monthly_goals_card'),
          );
          await scrollAndEnsureVisible(tester, goalsCard);
          expect(goalsCard, findsOneWidget);
          expect(
            find.descendant(of: goalsCard, matching: find.text('本月目标')),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: goalsCard,
              matching: find.text('月底结算 · 次月自动清零刷新 · 未完成零惩罚'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: goalsCard,
              matching: find.textContaining('还差'),
            ),
            findsWidgets,
          );
          expect(
            find.descendant(
              of: goalsCard,
              matching: find.byType(FractionallySizedBox),
            ),
            findsWidgets,
          );

          await tester.tap(goalsCard);
          await tester.pumpAndSettle();
          expect(navigated, contains(AppRoutePaths.shield));
          expect(tester.takeException(), isNull);
        } finally {
          await disposeWidgetAndDb(tester, db);
        }
      },
    );

    testWidgets(
      'CoinPouchShieldScreen renders Monthly Goals and customizes/persists goal config via InMemoryMonthlyGoalConfigStorage',
      (tester) async {
        final db = AppDatabase.inMemory();
        try {
          await seedRichUnifiedData(db);
          final goalsStorage = InMemoryMonthlyGoalConfigStorage();

          await tester.pumpWidget(
            buildHarness(
              db: db,
              locale: const Locale('zh'),
              extraOverrides: [
                monthlyGoalConfigStorageProvider.overrideWithValue(goalsStorage),
              ],
              child: const CoinPouchShieldScreen(
                initialYear: 2026,
                initialMonth: 12,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('本月目标'), findsOneWidget);
          expect(
            find.text('月底结算 · 次月自动清零刷新 · 未完成零惩罚'),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('monthly_goal_card_ledger_days_20')),
            findsOneWidget,
          );

          // Open customize sheet
          final customizeBtn = find.byKey(
            const ValueKey('monthly_goals_customize_button'),
          );
          await tester.ensureVisible(customizeBtn);
          await tester.pumpAndSettle();
          await tester.tap(customizeBtn);
          await tester.pumpAndSettle();

          // Increment target of ledger_days_20 from 20 -> 21
          final incBtn = find.byKey(
            const ValueKey('monthly_goal_inc_ledger_days_20'),
          );
          await tester.tap(incBtn);
          await tester.pumpAndSettle();

          // Toggle off piggy_deposits_3
          final togglePiggy = find.byKey(
            const ValueKey('monthly_goal_toggle_piggy_deposits_3'),
          );
          await tester.ensureVisible(togglePiggy);
          await tester.pumpAndSettle();
          await tester.tap(togglePiggy);
          await tester.pumpAndSettle();

          // Close sheet
          await tester.tap(
            find.byKey(const ValueKey('monthly_goals_config_done_button')),
          );
          await tester.pumpAndSettle();

          // Verify persisted to InMemoryMonthlyGoalConfigStorage
          final persisted = goalsStorage.definitionsSync;
          expect(persisted, isNotNull);
          final ledgerDef = persisted!.firstWhere(
            (d) => d.id == 'ledger_days_20',
          );
          expect(ledgerDef.targetValue, 21);
          final piggyDef = persisted.firstWhere(
            (d) => d.id == 'piggy_deposits_3',
          );
          expect(piggyDef.enabled, isFalse);

          // UI reflects updated target (21) and disabled goal hidden
          expect(find.text('本月记账满 21 天'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('monthly_goal_card_piggy_deposits_3')),
            findsNothing,
          );
          expect(tester.takeException(), isNull);
        } finally {
          await disposeWidgetAndDb(tester, db);
        }
      },
    );
  });
}
