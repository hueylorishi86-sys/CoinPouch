import 'package:coinpouch/app/l10n/app_localizations.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/core/database/app_database.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/exchange_rate_repository.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/core/widgets/widgets.dart';
import 'package:coinpouch/features/ledger/data/drift_ledger_repository.dart';
import 'package:coinpouch/features/ledger/data/ledger_providers.dart';
import 'package:coinpouch/features/ledger/data/ledger_subscription_bridge_impl.dart';
import 'package:coinpouch/features/ledger/domain/ledger_repository.dart';
import 'package:coinpouch/features/subscriptions/data/drift_subscription_repository.dart';
import 'package:coinpouch/features/subscriptions/domain/subscription_repository.dart';
import 'package:coinpouch/features/subscriptions/presentation/presentation.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _RecordingNotificationScheduler implements NotificationSchedulerPort {
  int reconcileCalls = 0;
  bool exactAlarmGranted = true;

  @override
  Future<bool> hasExactAlarmPermission() async => exactAlarmGranted;

  @override
  Future<bool> requestPermissions() async => exactAlarmGranted;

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
  }) {
    return ProviderScope(
      retry: (retryCount, error) => null,
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        subscriptionsClockProvider.overrideWithValue(() => fixedNowUtc),
        subscriptionsBaseCurrencyProvider.overrideWithValue('CNY'),
        ledgerClockProvider.overrideWithValue(() => fixedNowUtc),
        ledgerBaseCurrencyProvider.overrideWithValue('CNY'),
        notificationSchedulerProvider.overrideWithValue(
          schedulerPort ?? _RecordingNotificationScheduler(),
        ),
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

  Future<void> disposeWidgetAndDb(WidgetTester tester, AppDatabase db) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    await tester.runAsync(db.close);
  }

  group('Subscriptions presentation widget tests', () {
    testWidgets('toggles Monthly/Annual normalized integer costs and filters subscriptions', (
      tester,
    ) async {
      final db = AppDatabase.inMemory();

      final fakeScheduler = _RecordingNotificationScheduler();
      final repo = DriftSubscriptionRepository(db, clockUtc: () => fixedNowUtc);

      // 1. Active monthly ¥25.00 due in 1 day
      await repo.createSubscription(
        SubscriptionDraft(
          name: 'Bilibili Big Member',
          providerChannel: BillingChannel.alipay,
          category: SubscriptionCategory.streaming,
          amount: Money(amountMinor: 2500, currencyCode: 'CNY'),
          billingCycle: BillingCycle.monthly,
          nextBillingAtUtc: DateTime.utc(2026, 12, 29),
          cancelGuideNote: 'Alipay -> Settings -> Auto-Debit -> Bilibili',
        ),
      );

      // 2. Trial monthly ¥19.00 ending in 4 days
      await repo.createSubscription(
        SubscriptionDraft(
          name: 'WeRead Unlimited',
          providerChannel: BillingChannel.wechatPay,
          category: SubscriptionCategory.reading,
          amount: Money(amountMinor: 1900, currencyCode: 'CNY'),
          billingCycle: BillingCycle.monthly,
          nextBillingAtUtc: DateTime.utc(2027, 1, 1),
          isTrial: true,
          trialEndsAtUtc: DateTime.utc(2027, 1, 1),
        ),
      );

      // 3. Pending Cancel yearly ¥240.00 (= ¥20.00/mo) due in 15 days
      await repo.createSubscription(
        SubscriptionDraft(
          name: 'iQIYI Gold VIP',
          providerChannel: BillingChannel.alipay,
          category: SubscriptionCategory.streaming,
          amount: Money(amountMinor: 24000, currencyCode: 'CNY'),
          billingCycle: BillingCycle.yearly,
          nextBillingAtUtc: DateTime.utc(2027, 1, 12),
          status: SubscriptionStatus.pendingCancel,
        ),
      );

      // 4. Cancelled monthly ¥100.00 (excluded from totals!)
      await repo.createSubscription(
        SubscriptionDraft(
          name: 'Old Music Plan',
          providerChannel: BillingChannel.appleIap,
          category: SubscriptionCategory.music,
          amount: Money(amountMinor: 10000, currencyCode: 'CNY'),
          billingCycle: BillingCycle.monthly,
          nextBillingAtUtc: DateTime.utc(2027, 1, 20),
          status: SubscriptionStatus.cancelled,
        ),
      );

      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        buildHarness(
          db: db,
          schedulerPort: fakeScheduler,
          child: const SubscriptionsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Monthly normalized cost: ¥25.00 + ¥19.00 + ¥20.00 = ¥64.00
      expect(find.text('Monthly Fixed Spend'), findsOneWidget);
      expect(find.text('¥64.00'), findsOneWidget);
      expect(find.text('Active: 3'), findsOneWidget);
      expect(find.text('Free Trials: 1'), findsOneWidget);
      expect(find.text('Can save ¥20.00/mo'), findsOneWidget);

      // Verify tabular figures on hero total
      final heroText = tester.widget<Text>(find.text('¥64.00'));
      expect(heroText.style?.fontFeatures, contains(const FontFeature.tabularFigures()));

      // Switch to Annual view: ¥300.00 + ¥228.00 + ¥240.00 = ¥768.00
      await tester.tap(find.text('Annual'));
      await tester.pumpAndSettle();
      expect(find.text('Annualized Spend'), findsOneWidget);
      expect(find.text('¥768.00'), findsOneWidget);

      // Filter: Free Trial -> shows only WeRead Unlimited
      await tester.ensureVisible(find.byKey(const ValueKey('subs_filter_trials')));
      await tester.tap(find.byKey(const ValueKey('subs_filter_trials')));
      await tester.pumpAndSettle();
      expect(find.text('WeRead Unlimited'), findsOneWidget);
      expect(find.text('Bilibili Big Member'), findsNothing);
      expect(find.text('iQIYI Gold VIP'), findsNothing);

      // Filter: Due <= 7d -> shows Bilibili (1d) & WeRead (4d)
      await tester.ensureVisible(find.byKey(const ValueKey('subs_filter_dueSoon')));
      await tester.tap(find.byKey(const ValueKey('subs_filter_dueSoon')));
      await tester.pumpAndSettle();
      expect(find.text('Bilibili Big Member'), findsOneWidget);
      expect(find.text('WeRead Unlimited'), findsOneWidget);
      expect(find.text('iQIYI Gold VIP'), findsNothing);

      // Filter: Pending Cancel -> shows iQIYI Gold VIP
      await tester.ensureVisible(find.byKey(const ValueKey('subs_filter_pendingCancel')));
      await tester.tap(find.byKey(const ValueKey('subs_filter_pendingCancel')));
      await tester.pumpAndSettle();
      expect(find.text('iQIYI Gold VIP'), findsOneWidget);
      expect(find.text('Bilibili Big Member'), findsNothing);

      // Filter: Cancelled -> shows Old Music Plan
      await tester.ensureVisible(find.byKey(const ValueKey('subs_filter_cancelled')));
      await tester.tap(find.byKey(const ValueKey('subs_filter_cancelled')));
      await tester.pumpAndSettle();
      expect(find.text('Old Music Plan'), findsOneWidget);
      expect(find.text('iQIYI Gold VIP'), findsNothing);

      // Switch back to Due Soon and trigger Advance Cycle ("Renewed")
      await tester.ensureVisible(find.byKey(const ValueKey('subs_filter_dueSoon')));
      await tester.tap(find.byKey(const ValueKey('subs_filter_dueSoon')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Renewed').first);
      await tester.pumpAndSettle();
      expect(fakeScheduler.reconcileCalls, greaterThanOrEqualTo(1));
      await disposeWidgetAndDb(tester, db);
    });

    testWidgets(
      'SubscriptionFormScreen picks curated template, creates subscription, and reconciles reminders',
      (tester) async {
        final db = AppDatabase.inMemory();

        final fakeScheduler = _RecordingNotificationScheduler();
        Subscription? savedSub;

        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          buildHarness(
            db: db,
            schedulerPort: fakeScheduler,
            child: SubscriptionFormScreen(
              onSaved: (sub) => savedSub = sub,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Validate error summary when submitting empty required fields
        await tester.tap(find.byKey(const ValueKey('sub_form_save')));
        await tester.pumpAndSettle();
        expect(find.text('Please fix the highlighted fields'), findsOneWidget);
        expect(find.text('Enter a name'), findsWidgets);
        expect(find.text('Enter an amount greater than 0'), findsWidgets);

        // 2. Open searchable curated template picker sheet and pick Bilibili
        await tester.tap(find.byKey(const ValueKey('sub_form_open_templates')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey('template_picker_search')),
          'Bilibili',
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('template_sheet_item_bilibili_vip')));
        await tester.pumpAndSettle();

        // Verify template auto-populated Name, Amount, and Cancel Guide
        final nameField = tester.widget<TextFormField>(find.byKey(const ValueKey('sub_form_name')));
        final amountField = tester.widget<TextFormField>(
          find.byKey(const ValueKey('sub_form_amount')),
        );
        expect(nameField.controller?.text, 'Bilibili Big Member');
        expect(amountField.controller?.text, '25.00');

        // 3. Toggle Free Trial ON & enable 7d reminder offset
        final formScrollable = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('sub_form_trial_switch')),
          200,
          scrollable: formScrollable,
        );
        await tester.tap(find.byKey(const ValueKey('sub_form_trial_switch')));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('sub_form_remind_7')),
          200,
          scrollable: formScrollable,
        );
        await tester.tap(find.byKey(const ValueKey('sub_form_remind_7')));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('sub_form_cancel_guide')),
          200,
          scrollable: formScrollable,
        );
        final cancelField = tester.widget<TextFormField>(
          find.byKey(const ValueKey('sub_form_cancel_guide')),
        );
        expect(cancelField.controller?.text, contains('Alipay'));

        // 4. Save subscription
        await tester.tap(find.byKey(const ValueKey('sub_form_save')));
        await tester.pumpAndSettle();

        expect(savedSub, isNotNull);
        expect(savedSub!.name, 'Bilibili Big Member');
        expect(savedSub!.amount, Money(amountMinor: 2500, currencyCode: 'CNY'));
        expect(savedSub!.isTrial, isTrue);
        expect(savedSub!.remindDays, containsAll([7, 3, 1, 0]));
        expect(fakeScheduler.reconcileCalls, 1);

        // Verify persisted in Drift database
        final persisted = await DriftSubscriptionRepository(db).getAllSubscriptions();
        expect(persisted, hasLength(1));
        expect(persisted.first.amount.amountMinor, 2500);
        await disposeWidgetAndDb(tester, db);
      },
    );

    testWidgets(
      'SubscriptionDetailScreen displays cancel guide, scheduled reminders preview, and status actions',
      (tester) async {
        final db = AppDatabase.inMemory();

        final fakeScheduler = _RecordingNotificationScheduler();
        final repo = DriftSubscriptionRepository(db, clockUtc: () => fixedNowUtc);
        final created = await repo.createSubscription(
          SubscriptionDraft(
            name: 'ChatGPT Plus',
            providerChannel: BillingChannel.webStripe,
            category: SubscriptionCategory.ai,
            amount: Money(amountMinor: 2000, currencyCode: 'USD'),
            billingCycle: BillingCycle.monthly,
            nextBillingAtUtc: DateTime.utc(2027, 1, 10),
            remindDays: const [7, 3, 1],
            cancelGuideNote: 'chatgpt.com -> Settings -> Subscription -> Cancel',
          ),
        );

        await tester.pumpWidget(
          buildHarness(
            db: db,
            schedulerPort: fakeScheduler,
            child: SubscriptionDetailScreen(subscriptionId: created.id),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('ChatGPT Plus'), findsOneWidget);
        expect(find.text(r'$20.00 USD'), findsOneWidget);
        expect(find.text('chatgpt.com -> Settings -> Subscription -> Cancel'), findsOneWidget);

        // Scheduled reminders preview rendered for 7d, 3d, 1d offsets
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('sub_detail_reminders_card')),
          200,
        );
        expect(find.text('2027-01-03 09:00'), findsOneWidget);
        expect(find.text('2027-01-07 09:00'), findsOneWidget);
        expect(find.text('2027-01-09 09:00'), findsOneWidget);

        // Mark Pending Cancel updates status & reconciles reminders
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('sub_detail_pending_cancel')),
          200,
        );
        await tester.tap(find.byKey(const ValueKey('sub_detail_pending_cancel')));
        await tester.pumpAndSettle();

        final updated = await repo.getSubscription(created.id);
        expect(updated?.status, SubscriptionStatus.pendingCancel);
        expect(fakeScheduler.reconcileCalls, 1);
        await disposeWidgetAndDb(tester, db);
      },
    );

    testWidgets(
      'renders ZH locale across Light & Dark themes at 360dp width and 2.0x text scale with zero overflow',
      (tester) async {
        final db = AppDatabase.inMemory();

        final repo = DriftSubscriptionRepository(db, clockUtc: () => fixedNowUtc);
        await repo.createSubscription(
          SubscriptionDraft(
            name: 'B站大会员',
            providerChannel: BillingChannel.alipay,
            category: SubscriptionCategory.streaming,
            amount: Money(amountMinor: 2500, currencyCode: 'CNY'),
            billingCycle: BillingCycle.monthly,
            nextBillingAtUtc: DateTime.utc(2026, 12, 30),
            cancelGuideNote: '支付宝 -> 设置 -> 支付设置 -> 自动扣款',
          ),
        );

        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        for (final mode in [ThemeMode.light, ThemeMode.dark]) {
          await tester.pumpWidget(
            buildHarness(
              db: db,
              locale: const Locale('zh'),
              themeMode: mode,
              textScale: 2.0,
              child: const SubscriptionsScreen(),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(BrandAppBar), findsOneWidget);
          expect(find.text('小钱兜'), findsOneWidget);
          expect(find.text('B站大会员'), findsOneWidget);
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(
            buildHarness(
              db: db,
              locale: const Locale('zh'),
              themeMode: mode,
              textScale: 2.0,
              child: const SubscriptionFormScreen(),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('新增订阅'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
        await disposeWidgetAndDb(tester, db);
      },
    );

    testWidgets(
      'displays GradientHeroCard with live subscription share HeroMetricPill and 1-tap Charged · Log to Ledger idempotency',
      (tester) async {
        final db = AppDatabase.inMemory();
        final fakeScheduler = _RecordingNotificationScheduler();
        final subRepo = DriftSubscriptionRepository(db, clockUtc: () => fixedNowUtc);
        final ledgerRepo = DriftLedgerRepository(
          db: db,
          exchangeRateRepository: DriftExchangeRateRepository(db),
          clockUtc: () => fixedNowUtc,
        );

        final activeSub = await subRepo.createSubscription(
          SubscriptionDraft(
            name: 'iCloud+ 200GB',
            providerChannel: BillingChannel.alipay,
            category: SubscriptionCategory.cloud,
            amount: Money(amountMinor: 2500, currencyCode: 'CNY'),
            billingCycle: BillingCycle.monthly,
            nextBillingAtUtc: DateTime.utc(2026, 12, 28),
          ),
        );

        // Seed monthly ledger spend: ¥150.00 food + ¥50.00 existing subscription = ¥200.00 gross (25% fixed subs)
        await ledgerRepo.addTransaction(
          LedgerTransactionDraft(
            type: LedgerTransactionType.expense,
            category: LedgerCategory.food,
            amount: Money(amountMinor: 15000, currencyCode: 'CNY'),
            account: PaymentAccount.wechat,
            occurredAtUtc: DateTime.utc(2026, 12, 10),
            merchant: 'Lunch',
          ),
        );
        await ledgerRepo.addTransaction(
          LedgerTransactionDraft(
            type: LedgerTransactionType.expense,
            category: LedgerCategory.subscription,
            amount: Money(amountMinor: 5000, currencyCode: 'CNY'),
            account: PaymentAccount.alipay,
            occurredAtUtc: DateTime.utc(2026, 12, 5),
            merchant: 'Existing Plan',
          ),
        );

        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          buildHarness(
            db: db,
            schedulerPort: fakeScheduler,
            child: const SubscriptionsScreen(),
          ),
        );
        await tester.pumpAndSettle();

        // GradientHeroCard + live HeroMetricPill showing 25% of monthly spend
        final heroCard = tester.widget<GradientHeroCard>(
          find.byKey(const ValueKey('subs_spend_health_banner')),
        );
        expect(heroCard.variant, GradientHeroVariant.subscription);
        expect(find.byKey(const ValueKey('subs_ledger_share_pill')), findsOneWidget);
        expect(find.text('25% of monthly spend'), findsOneWidget);
        expect(find.byType(ElevatedSurfaceCard), findsWidgets);
        expect(find.byType(CategorySquircle), findsWidgets);

        // 1-tap "Charged · Log to Ledger" logs billing cycle & advances nextBillingAtUtc
        await tester.tap(
          find.byKey(ValueKey('sub_log_and_advance_${activeSub.id}')),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Logged ¥25.00 & updated next renewal'),
          findsOneWidget,
        );
        final monthTxs = await ledgerRepo.getTransactionsForMonth(2026, 12);
        final loggedHistory = monthTxs
            .where((tx) => tx.linkedSubscriptionId == activeSub.id)
            .toList(growable: false);
        expect(loggedHistory, hasLength(1));
        expect(loggedHistory.first.amount, Money(amountMinor: 2500, currencyCode: 'CNY'));

        final advancedSub = await subRepo.getSubscription(activeSub.id);
        expect(advancedSub?.nextBillingAtUtc, DateTime.utc(2027, 1, 28));
        expect(fakeScheduler.reconcileCalls, greaterThanOrEqualTo(1));

        // Verify idempotent already-logged feedback when same cycle is already present
        await subRepo.updateSubscription(
          advancedSub!.copyWith(nextBillingAtUtc: DateTime.utc(2026, 12, 28)),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(ValueKey('sub_log_and_advance_${activeSub.id}')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Logged This Cycle'), findsOneWidget);
        final monthTxsAfter = await ledgerRepo.getTransactionsForMonth(2026, 12);
        final historyAfterDuplicateTap = monthTxsAfter
            .where((tx) => tx.linkedSubscriptionId == activeSub.id)
            .toList(growable: false);
        expect(historyAfterDuplicateTap, hasLength(1));

        await disposeWidgetAndDb(tester, db);
      },
    );

    testWidgets(
      'SubscriptionDetailScreen logs billing cycle to ledger and reactively shows logged history + cumulative total',
      (tester) async {
        final db = AppDatabase.inMemory();
        final fakeScheduler = _RecordingNotificationScheduler();
        final subRepo = DriftSubscriptionRepository(db, clockUtc: () => fixedNowUtc);

        final created = await subRepo.createSubscription(
          SubscriptionDraft(
            name: 'Apple Music',
            providerChannel: BillingChannel.appleIap,
            category: SubscriptionCategory.music,
            amount: Money(amountMinor: 1100, currencyCode: 'CNY'),
            billingCycle: BillingCycle.monthly,
            nextBillingAtUtc: DateTime.utc(2026, 12, 28),
          ),
        );

        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          buildHarness(
            db: db,
            schedulerPort: fakeScheduler,
            child: SubscriptionDetailScreen(subscriptionId: created.id),
          ),
        );
        await tester.pumpAndSettle();

        // Initially empty history
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('sub_detail_logged_history_card')),
          200,
        );
        expect(find.byKey(const ValueKey('sub_detail_history_empty')), findsOneWidget);

        // Scroll back to top CTA and tap "Charged · Log to Ledger"
        await tester.ensureVisible(
          find.byKey(const ValueKey('sub_detail_log_and_advance')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('sub_detail_log_and_advance')));
        await tester.pumpAndSettle();

        expect(
          find.text('Logged ¥11.00 & updated next renewal'),
          findsOneWidget,
        );

        // Reactive history section shows 1 entry + cumulative total ¥11.00
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('sub_detail_history_summary')),
          200,
        );
        expect(find.text('1 entries · ¥11.00'), findsOneWidget);
        expect(find.text('Cycle 2026-12-28'), findsOneWidget);

        // Log the next advanced cycle (2027-01-28) -> cumulative total ¥22.00
        await tester.ensureVisible(
          find.byKey(const ValueKey('sub_detail_log_and_advance')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('sub_detail_log_and_advance')));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('sub_detail_history_summary')),
          200,
        );
        expect(find.text('2 entries · ¥22.00'), findsOneWidget);
        expect(find.text('Cycle 2027-01-28'), findsOneWidget);

        await disposeWidgetAndDb(tester, db);
      },
    );

    testWidgets(
      'SubscriptionFormScreen prefills fields from SubscriptionPrefillFromLedger and back-links ledger transaction on save',
      (tester) async {
        final db = AppDatabase.inMemory();
        final fakeScheduler = _RecordingNotificationScheduler();
        final fxRepo = DriftExchangeRateRepository(db);
        final ledgerRepo = DriftLedgerRepository(
          db: db,
          exchangeRateRepository: fxRepo,
          clockUtc: () => fixedNowUtc,
        );
        final bridge = LedgerSubscriptionBridgeServiceImpl(
          db: db,
          exchangeRateRepository: fxRepo,
          clockUtc: () => fixedNowUtc,
        );

        final sourceTx = await ledgerRepo.addTransaction(
          LedgerTransactionDraft(
            type: LedgerTransactionType.expense,
            category: LedgerCategory.entertainment,
            amount: Money(amountMinor: 1800, currencyCode: 'CNY'),
            account: PaymentAccount.wechat,
            occurredAtUtc: DateTime.utc(2026, 12, 15),
            merchant: 'Spotify Premium',
            notes: 'Family music plan',
          ),
        );
        final prefill = bridge.buildSubscriptionPrefill(sourceTx);

        Subscription? savedSub;
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          buildHarness(
            db: db,
            schedulerPort: fakeScheduler,
            child: SubscriptionFormScreen(
              prefill: prefill,
              onSaved: (sub) => savedSub = sub,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Verify all fields prefilled from Ledger transaction
        final nameField = tester.widget<TextFormField>(
          find.byKey(const ValueKey('sub_form_name')),
        );
        final amountField = tester.widget<TextFormField>(
          find.byKey(const ValueKey('sub_form_amount')),
        );
        expect(nameField.controller?.text, 'Spotify Premium');
        expect(amountField.controller?.text, '18.00');
        expect(find.text('2027-01-15'), findsOneWidget);

        final formScrollable = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('sub_form_notes')),
          200,
          scrollable: formScrollable,
        );
        final notesField = tester.widget<TextFormField>(
          find.byKey(const ValueKey('sub_form_notes')),
        );
        expect(notesField.controller?.text, 'Family music plan');

        // Save and verify subscription + back-link to source ledger tx
        await tester.tap(find.byKey(const ValueKey('sub_form_save')));
        await tester.pumpAndSettle();

        expect(savedSub, isNotNull);
        expect(savedSub!.name, 'Spotify Premium');
        expect(savedSub!.amount, Money(amountMinor: 1800, currencyCode: 'CNY'));
        expect(savedSub!.category, SubscriptionCategory.streaming);
        expect(savedSub!.providerChannel, BillingChannel.wechatPay);
        expect(savedSub!.nextBillingAtUtc, DateTime.utc(2027, 1, 15));
        expect(savedSub!.notes, 'Family music plan');

        final linkedTx = await ledgerRepo.getTransactionById(sourceTx.id);
        expect(linkedTx?.linkedSubscriptionId, savedSub!.id);
        expect(linkedTx?.subscriptionCycleDateUtc, DateTime.utc(2026, 12, 15));

        await disposeWidgetAndDb(tester, db);
      },
    );

    testWidgets(
      'V3.2 keeps hero banner as GradientHeroCard and sets enableRefraction=false on list cards',
      (tester) async {
        final db = AppDatabase.inMemory();
        final repo = DriftSubscriptionRepository(db);
        final created = await repo.createSubscription(
          SubscriptionDraft(
            name: 'iCloud+',
            category: SubscriptionCategory.cloud,
            amount: Money(amountMinor: 2100, currencyCode: 'CNY'),
            billingCycle: BillingCycle.monthly,
            nextBillingAtUtc: fixedNowUtc.add(const Duration(days: 5)),
            remindDays: const <int>[1, 3],
            providerChannel: BillingChannel.appleIap,
            status: SubscriptionStatus.active,
          ),
        );

        await tester.pumpWidget(
          buildHarness(
            db: db,
            locale: const Locale('zh'),
            child: const SubscriptionsScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(GradientHeroCard), findsOneWidget);
        final cardFinder = find.descendant(
          of: find.byKey(ValueKey('sub_card_${created.id}')),
          matching: find.byType(ElevatedSurfaceCard),
        );
        expect(cardFinder, findsOneWidget);
        expect(
          tester.widget<ElevatedSurfaceCard>(cardFinder).enableRefraction,
          isFalse,
        );

        // Switching filter tabs animates smoothly with AnimatedSwitcher.
        final cancelledFilter = find.byKey(
          const ValueKey('subs_filter_cancelled'),
        );
        await tester.ensureVisible(cancelledFilter);
        await tester.pumpAndSettle();
        await tester.tap(cancelledFilter);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('subs_filter_empty_cancelled')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await disposeWidgetAndDb(tester, db);
      },
    );
  });
}
