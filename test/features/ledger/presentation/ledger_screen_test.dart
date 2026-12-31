import 'dart:async';

import 'package:coinpouch/app/l10n/app_localizations.dart';
import 'package:coinpouch/app/platform/speech_input_channel.dart';
import 'package:coinpouch/app/router/app_router.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/core/database/app_database.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/exchange_rate_repository.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/core/security/app_lock_service.dart'
    show SecureKeyValueStore;
import 'package:coinpouch/core/widgets/widgets.dart';
import 'package:coinpouch/features/claims/data/claims_repository_impl.dart';
import 'package:coinpouch/features/ledger/data/drift_ledger_repository.dart';
import 'package:coinpouch/features/ledger/data/ledger_providers.dart';
import 'package:coinpouch/features/ledger/domain/ledger_repository.dart';
import 'package:coinpouch/features/ledger/domain/ledger_subscription_bridge.dart';
import 'package:coinpouch/features/ledger/presentation/presentation.dart';
import 'package:coinpouch/features/ledger/presentation/radar_calendar_view.dart';
import 'package:coinpouch/features/piggy_bank/piggy_bank.dart';
import 'package:coinpouch/features/subscriptions/data/drift_subscription_repository.dart';
import 'package:coinpouch/features/subscriptions/domain/renewal_scheduler.dart';
import 'package:coinpouch/features/subscriptions/domain/subscription_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// -----------------------------------------------------------------------------
// Test Harness & Helpers
// -----------------------------------------------------------------------------

final DateTime _fixedNowUtc = DateTime.utc(2026, 12, 28, 10, 0);

final class _NoopNotificationScheduler implements NotificationSchedulerPort {
  const _NoopNotificationScheduler();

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

Widget _wrapLedgerApp({
  required AppDatabase db,
  required Widget home,
  ThemeMode themeMode = ThemeMode.light,
  Locale locale = const Locale('zh'),
  double textScale = 1.0,
  bool disableAnimations = false,
  List<Override> extraOverrides = const <Override>[],
}) {
  return ProviderScope(
    retry: (_, _) => null,
    overrides: <Override>[
      appDatabaseProvider.overrideWithValue(db),
      ledgerClockProvider.overrideWithValue(() => _fixedNowUtc),
      ledgerBaseCurrencyProvider.overrideWithValue('CNY'),
      notificationSchedulerProvider.overrideWithValue(
        const _NoopNotificationScheduler(),
      ),
      ...extraOverrides,
    ],
    child: MaterialApp(
      theme: CoinPouchTheme.light,
      darkTheme: CoinPouchTheme.dark,
      themeMode: themeMode,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: disableAnimations,
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: home,
    ),
  );
}

void _expectNoLayoutException(WidgetTester tester) {
  final error = tester.takeException();
  if (error != null) {
    // Surface full diagnostics (including the error-causing widget location).
    debugPrint(error is FlutterError ? error.toStringDeep() : '$error');
  }
  expect(error, isNull);
}

Future<void> _tearDownDriftWidgetTree(
  WidgetTester tester,
  AppDatabase db,
) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pumpAndSettle();
  await tester.runAsync(db.close);
}

void main() {
  group('LedgerScreen & Quick-Entry V2 Presentation Tests', () {
    testWidgets(
      'calculator computes 18.5+12 -> = -> 30.50 -> saves -> displays in timeline & hero',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final db = AppDatabase.inMemory();
        try {
          await tester.pumpWidget(
            _wrapLedgerApp(
              db: db,
              locale: const Locale('zh'),
              home: const LedgerScreen(),
            ),
          );
          await tester.pumpAndSettle();

          // Empty state renders cleanly.
          expect(find.text('本月还没有记账记录'), findsOneWidget);

          // Open QuickEntryCalculatorSheet via FAB.
          await tester.tap(find.byKey(const ValueKey('ledger_add_fab')));
          await tester.pumpAndSettle();
          expect(find.byType(QuickEntryCalculatorSheet), findsOneWidget);

          // V3 removed redundant 'C' and '完成' keys from the 4x4 keypad.
          expect(find.byKey(const ValueKey('calc_key_clear')), findsNothing);
          expect(find.byKey(const ValueKey('calc_key_done')), findsNothing);

          // Enter note '午餐' in dedicated note bar, then tap outside note to show keypad.
          await tester.enterText(
            find.byKey(const ValueKey('quick_entry_note_field')),
            '午餐',
          );
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await tester.pumpAndSettle();

          // Tap 1 8 . 5 + 1 2 on pure-integer arithmetic numpad.
          for (final keyId in const <String>[
            'calc_key_1',
            'calc_key_8',
            'calc_key_dot',
            'calc_key_5',
            'calc_key_plus',
            'calc_key_1',
            'calc_key_2',
          ]) {
            await tester.tap(find.byKey(ValueKey(keyId)));
            await tester.pump();
          }

          expect(
            find.byKey(const ValueKey('quick_entry_expression_text')),
            findsOneWidget,
          );
          expect(find.text('18.5 + 12'), findsOneWidget);
          expect(find.text('= ¥30.50'), findsOneWidget);

          // Pending op -> bottom-right button has key 'calc_key_confirm' ('=').
          expect(find.byKey(const ValueKey('calc_key_confirm')), findsOneWidget);
          expect(find.byKey(const ValueKey('quick_entry_save')), findsNothing);
          await tester.tap(find.byKey(const ValueKey('calc_key_confirm')));
          await tester.pumpAndSettle();
          expect(find.textContaining('30.50'), findsOneWidget);

          // After evaluation -> bottom-right button flips to 'quick_entry_save' ('保存').
          expect(find.byKey(const ValueKey('quick_entry_save')), findsOneWidget);
          await tester.tap(find.byKey(const ValueKey('quick_entry_save')));
          await tester.pumpAndSettle();

          // Sheet closes and timeline + hero card update reactively.
          expect(find.byType(QuickEntryCalculatorSheet), findsNothing);
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('ledger_mode_content_timeline')),
              matching: find.text('午餐'),
            ),
            findsOneWidget,
          );
          expect(find.text('-¥30.50'), findsWidgets);
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('ledger_hero_personal_spend')),
              matching: find.text('¥30.50'),
            ),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        } finally {
          await _tearDownDriftWidgetTree(tester, db);
        }
      },
    );

    testWidgets(
      'QuickEntryCalculatorSheet supports Save & Next and Set-as-Subscription prefill callback',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final db = AppDatabase.inMemory();
        SubscriptionPrefillFromLedger? capturedPrefill;
        try {
          await tester.pumpWidget(
            _wrapLedgerApp(
              db: db,
              locale: const Locale('en'),
              home: Scaffold(
                body: Builder(
                  builder: (context) => Center(
                    child: FilledButton(
                      onPressed: () => showQuickEntryCalculatorSheet(
                        context,
                        onPromoteToSubscription: (prefill) {
                          capturedPrefill = prefill;
                        },
                      ),
                      child: const Text('Open'),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.text('Open'));
          await tester.pumpAndSettle();

          // Select a sub-category and enter a note + amount 15, then tap Save & Next -> stays open & clears amount/note/subCategory!
          await tester.tap(find.byKey(const ValueKey('ledger_cat_food')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('calc_sub_cat_咖啡奶茶')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('quick_entry_selected_sub_badge')),
            findsOneWidget,
          );
          await tester.enterText(
            find.byKey(const ValueKey('quick_entry_note_field')),
            'Iced Latte',
          );
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('calc_key_1')));
          await tester.tap(find.byKey(const ValueKey('calc_key_5')));
          await tester.pump();
          await tester.tap(
            find.byKey(const ValueKey('quick_entry_save_and_next')),
          );
          await tester.pumpAndSettle();

          expect(find.byType(QuickEntryCalculatorSheet), findsOneWidget);
          expect(
            find.byKey(const ValueKey('quick_entry_saved_flash')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('quick_entry_selected_sub_badge')),
            findsNothing,
          );
          final noteField = tester.widget<TextField>(
            find.byKey(const ValueKey('quick_entry_note_field')),
          );
          expect(noteField.controller?.text, isEmpty);

          // Enter 68, toggle 'Set as Subscription', and Save -> invokes callback.
          final makeSubFinder = find.byKey(
            const ValueKey('quick_entry_make_sub_toggle'),
          );
          await tester.ensureVisible(makeSubFinder);
          await tester.pumpAndSettle();
          await tester.tap(makeSubFinder);
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('calc_key_6')));
          await tester.tap(find.byKey(const ValueKey('calc_key_8')));
          await tester.pump();
          await tester.tap(find.byKey(const ValueKey('quick_entry_save')));
          await tester.pumpAndSettle();

          expect(capturedPrefill, isNotNull);
          expect(
            capturedPrefill!.amount,
            equals(Money(amountMinor: 6800, currencyCode: 'CNY')),
          );
          expect(tester.takeException(), isNull);
        } finally {
          await _tearDownDriftWidgetTree(tester, db);
        }
      },
    );

    testWidgets(
      'Charts view renders CategoryDonutChart, DailySpendingBarChart & Fixed Subscription vs Discretionary card with slice interaction',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final db = AppDatabase.inMemory();
        final fxRepo = DriftExchangeRateRepository(db);
        final ledgerRepo = DriftLedgerRepository(
          db: db,
          exchangeRateRepository: fxRepo,
          clockUtc: () => _fixedNowUtc,
        );

        try {
          await tester.runAsync(() async {
            await ledgerRepo.addTransaction(
              LedgerTransactionDraft(
                type: LedgerTransactionType.expense,
                category: LedgerCategory.food,
                amount: Money(amountMinor: 60000, currencyCode: 'CNY'),
                account: PaymentAccount.wechat,
                occurredAtUtc: DateTime.utc(2026, 12, 10),
                merchant: 'Dinner',
              ),
            );
            await ledgerRepo.addTransaction(
              LedgerTransactionDraft(
                type: LedgerTransactionType.expense,
                category: LedgerCategory.subscription,
                amount: Money(amountMinor: 20000, currencyCode: 'CNY'),
                account: PaymentAccount.alipay,
                occurredAtUtc: DateTime.utc(2026, 12, 15),
                merchant: 'Cloud Suite',
              ),
            );
            await ledgerRepo.addTransaction(
              LedgerTransactionDraft(
                type: LedgerTransactionType.income,
                category: LedgerCategory.salary,
                amount: Money(amountMinor: 1000000, currencyCode: 'CNY'),
                account: PaymentAccount.bankCard,
                occurredAtUtc: DateTime.utc(2026, 12, 5),
                merchant: 'Payroll',
              ),
            );
          });

          await tester.pumpWidget(
            _wrapLedgerApp(
              db: db,
              locale: const Locale('zh'),
              home: const LedgerScreen(),
            ),
          );
          await tester.pumpAndSettle();

          // Hero card shows Fixed Subscription Share (200 / 800 = 25.0%).
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('ledger_fixed_sub_share_bar')),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('ledger_fixed_sub_share_bar')),
            findsOneWidget,
          );
          expect(find.textContaining('25.0%'), findsWidgets);

          // Switch to Charts mode.
          await tester.ensureVisible(
            find.byKey(const ValueKey('ledger_mode_charts')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('ledger_mode_charts')));
          await tester.pumpAndSettle();

          expect(find.byType(CategoryDonutChart), findsOneWidget);
          expect(find.byType(DailySpendingBarChart), findsOneWidget);
          expect(
            find.byKey(const ValueKey('charts_fixed_vs_flexible_card')),
            findsOneWidget,
          );

          // Tap a category legend row inside CategoryDonutChart.
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('donut_legend_food')),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('donut_legend_food')));
          await tester.pumpAndSettle();
          expect(find.text('75.0%'), findsWidgets);

          // Switch donut flow to Income breakdown.
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('charts_flow_income')),
            -200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('charts_flow_income')));
          await tester.pumpAndSettle();
          expect(find.text('工资'), findsWidgets);
          expect(find.text('100.0%'), findsWidgets);

          expect(tester.takeException(), isNull);
        } finally {
          await _tearDownDriftWidgetTree(tester, db);
        }
      },
    );

    testWidgets(
      'Monthly Budget sheet saves & clears overall budget and updates Daily Safe-Spend meter',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final db = AppDatabase.inMemory();
        final fxRepo = DriftExchangeRateRepository(db);
        final ledgerRepo = DriftLedgerRepository(
          db: db,
          exchangeRateRepository: fxRepo,
          clockUtc: () => _fixedNowUtc,
        );

        try {
          // Seed ¥1,000.00 personal expense on Dec 20 (remaining days on Dec 28 = 4 days).
          await tester.runAsync(() async {
            await ledgerRepo.addTransaction(
              LedgerTransactionDraft(
                type: LedgerTransactionType.expense,
                category: LedgerCategory.food,
                amount: Money(amountMinor: 100000, currencyCode: 'CNY'),
                account: PaymentAccount.wechat,
                occurredAtUtc: DateTime.utc(2026, 12, 20),
                merchant: 'Groceries',
              ),
            );
          });

          await tester.pumpWidget(
            _wrapLedgerApp(
              db: db,
              locale: const Locale('zh'),
              home: const LedgerScreen(),
            ),
          );
          await tester.pumpAndSettle();

          // Prompt shown before budget is configured.
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('ledger_budget_section')),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(find.text('设置月度预算，解锁「日均可用额度」'), findsOneWidget);

          // Tap budget section -> opens MonthlyBudgetSheet.
          await tester.tap(find.byKey(const ValueKey('ledger_budget_section')));
          await tester.pumpAndSettle();
          expect(find.byType(MonthlyBudgetSheet), findsOneWidget);

          // Enter 5000 (¥5,000.00 -> remaining ¥4,000.00 / 4 days = ¥1,000.00/day).
          await tester.enterText(
            find.byKey(const ValueKey('monthly_budget_amount_field')),
            '5000',
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('monthly_budget_safe_preview')),
            findsOneWidget,
          );
          expect(find.textContaining('¥1,000.00'), findsWidgets);

          // Save budget.
          await tester.tap(
            find.byKey(const ValueKey('monthly_budget_save_button')),
          );
          await tester.pumpAndSettle();

          // Monthly Overview card now shows budget progress bar & exact Daily Safe-Spend.
          expect(
            find.byKey(const ValueKey('ledger_budget_progress_bar')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('ledger_daily_safe_spend_text')),
            findsOneWidget,
          );
          expect(find.text('日均可用 ¥1,000.00/天'), findsOneWidget);

          // Re-open budget sheet and clear budget.
          await tester.tap(find.byKey(const ValueKey('ledger_budget_section')));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('monthly_budget_clear_button')),
          );
          await tester.pumpAndSettle();

          expect(find.text('设置月度预算，解锁「日均可用额度」'), findsOneWidget);
          expect(tester.takeException(), isNull);
        } finally {
          await _tearDownDriftWidgetTree(tester, db);
        }
      },
    );

    testWidgets(
      'Due-Subscription 1-tap sync banner logs subscription to ledger and navigates on badge tap',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final db = AppDatabase.inMemory();
        final subRepo = DriftSubscriptionRepository(
          db,
          scheduler: const DefaultRenewalScheduler(),
          clockUtc: () => _fixedNowUtc,
        );
        String? navigatedLocation;
        late Subscription createdSub;

        try {
          await tester.runAsync(() async {
            createdSub = await subRepo.createSubscription(
              SubscriptionDraft(
                name: 'iCloud+ 200GB',
                providerChannel: BillingChannel.alipay,
                category: SubscriptionCategory.cloud,
                amount: Money(amountMinor: 2100, currencyCode: 'CNY'),
                billingCycle: BillingCycle.monthly,
                anchorDayOfMonth: 28,
                nextBillingAtUtc: DateTime.utc(2026, 12, 28),
              ),
            );
          });

          await tester.pumpWidget(
            _wrapLedgerApp(
              db: db,
              locale: const Locale('zh'),
              home: LedgerScreen(
                onNavigate: (location, {push = true, extra}) {
                  navigatedLocation = location;
                },
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Banner appears for the 1 due subscription.
          expect(
            find.byKey(const ValueKey('ledger_due_subs_banner')),
            findsOneWidget,
          );
          expect(find.text('1 笔到期订阅待记入账本'), findsOneWidget);

          // Tap 1-tap sync button -> logs transaction & hides banner.
          await tester.tap(
            find.byKey(const ValueKey('ledger_sync_all_subs_button')),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('ledger_due_subs_banner')),
            findsNothing,
          );
          expect(find.text('iCloud+ 200GB'), findsOneWidget);
          expect(find.text('-¥21.00'), findsWidgets);
          expect(find.text('订阅关联'), findsWidgets);

          // Wait for transient SnackBar to clear, scroll badge into view, and tap.
          await tester.pump(const Duration(seconds: 4));
          await tester.pumpAndSettle();
          final badgeFinder = find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith(
                  'ledger_sub_badge_',
                ),
          );
          await tester.scrollUntilVisible(
            badgeFinder,
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(badgeFinder, findsOneWidget);
          await tester.tap(badgeFinder);
          await tester.pumpAndSettle();

          expect(
            navigatedLocation,
            equals(AppRoutePaths.subscriptionDetailPath(createdSub.id)),
          );
          expect(tester.takeException(), isNull);
        } finally {
          await _tearDownDriftWidgetTree(tester, db);
        }
      },
    );

    testWidgets(
      'LedgerRowActionSheet promotes expense to Claim project and promotes another expense to Subscription prefill',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final db = AppDatabase.inMemory();
        final fxRepo = DriftExchangeRateRepository(db);
        final claimsRepo = ClaimsRepositoryImpl(
          db: db,
          exchangeRateRepository: fxRepo,
        );
        final ledgerRepo = DriftLedgerRepository(
          db: db,
          exchangeRateRepository: fxRepo,
          clockUtc: () => _fixedNowUtc,
        );

        late ReimbursementProject claimProject;
        late LedgerTransaction taxiTx;
        late LedgerTransaction gymTx;
        String? pushedLocation;
        Object? pushedExtra;

        try {
          await tester.runAsync(() async {
            claimProject = await claimsRepo.createProject(
              title: 'Shanghai Biz Trip',
              baseCurrency: 'CNY',
            );
            taxiTx = await ledgerRepo.addTransaction(
              LedgerTransactionDraft(
                type: LedgerTransactionType.expense,
                category: LedgerCategory.transport,
                amount: Money(amountMinor: 6850, currencyCode: 'CNY'),
                account: PaymentAccount.creditCard,
                occurredAtUtc: DateTime.utc(2026, 12, 27),
                merchant: 'Airport Taxi',
              ),
            );
            gymTx = await ledgerRepo.addTransaction(
              LedgerTransactionDraft(
                type: LedgerTransactionType.expense,
                category: LedgerCategory.health,
                amount: Money(amountMinor: 19900, currencyCode: 'CNY'),
                account: PaymentAccount.wechat,
                occurredAtUtc: DateTime.utc(2026, 12, 26),
                merchant: 'City Gym',
              ),
            );
          });

          await tester.pumpWidget(
            _wrapLedgerApp(
              db: db,
              locale: const Locale('zh'),
              home: LedgerScreen(
                onNavigate: (location, {push = true, extra}) {
                  pushedLocation = location;
                  pushedExtra = extra;
                },
              ),
            ),
          );
          await tester.pumpAndSettle();

          // 1. Tap Taxi row -> opens LedgerRowActionSheet -> Promote to Claim.
          await tester.scrollUntilVisible(
            find.byKey(ValueKey('ledger_tx_${taxiTx.id}')),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(ValueKey('ledger_tx_${taxiTx.id}')));
          await tester.pumpAndSettle();
          expect(find.byType(LedgerRowActionSheet), findsOneWidget);

          await tester.tap(
            find.byKey(const ValueKey('ledger_action_promote_claim')),
          );
          await tester.pumpAndSettle();

          await tester.tap(
            find.byKey(ValueKey('promote_project_${claimProject.id}')),
          );
          await tester.pumpAndSettle();

          // Row now carries '已转报销' badge and Claim project received the expense.
          expect(find.text('已转报销'), findsOneWidget);
          final detail = await tester.runAsync(
            () => claimsRepo.watchProjectDetail(claimProject.id).first,
          );
          expect(detail?.expenses, hasLength(1));
          expect(
            detail!.expenses.first.expense.amount,
            equals(Money(amountMinor: 6850, currencyCode: 'CNY')),
          );

          // 2. Tap Gym row -> Set as Recurring Subscription -> navigates with prefill.
          await tester.scrollUntilVisible(
            find.byKey(ValueKey('ledger_tx_${gymTx.id}')),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.drag(
            find.byKey(const ValueKey('ledger_scroll_view')),
            const Offset(0, -160),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(ValueKey('ledger_tx_${gymTx.id}')));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('ledger_action_make_sub')),
          );
          await tester.pumpAndSettle();

          expect(pushedLocation, equals(AppRoutePaths.subscriptionNew));
          expect(pushedExtra, isA<SubscriptionPrefillFromLedger>());
          final prefill = pushedExtra! as SubscriptionPrefillFromLedger;
          expect(prefill.name, equals('City Gym'));
          expect(
            prefill.amount,
            equals(Money(amountMinor: 19900, currencyCode: 'CNY')),
          );

          // 3. Delete Gym row via LedgerRowActionSheet and undo via SnackBar.
          await tester.tap(find.byKey(ValueKey('ledger_tx_${gymTx.id}')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('ledger_action_delete')));
          await tester.pumpAndSettle();
          expect(find.byKey(ValueKey('ledger_tx_${gymTx.id}')), findsNothing);

          await tester.tap(find.text('撤销'));
          await tester.pumpAndSettle();
          expect(find.byKey(ValueKey('ledger_tx_${gymTx.id}')), findsOneWidget);

          expect(tester.takeException(), isNull);
        } finally {
          await _tearDownDriftWidgetTree(tester, db);
        }
      },
    );

    testWidgets(
      'QuickEntryCalculatorSheet inline Company Advance toggle syncs to selected Claim project & month switcher + embeddedInHub work cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final db = AppDatabase.inMemory();
        final fxRepo = DriftExchangeRateRepository(db);
        final claimsRepo = ClaimsRepositoryImpl(
          db: db,
          exchangeRateRepository: fxRepo,
        );
        late ReimbursementProject project;

        try {
          await tester.runAsync(() async {
            project = await claimsRepo.createProject(
              title: 'Q4 Summit',
              baseCurrency: 'CNY',
            );
          });

          await tester.pumpWidget(
            _wrapLedgerApp(
              db: db,
              locale: const Locale('zh'),
              home: const Scaffold(
                body: LedgerScreen(embeddedInHub: true),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // embeddedInHub omits standalone AppBar & FAB.
          expect(find.byKey(const ValueKey('ledger_add_fab')), findsNothing);

          // Open calculator sheet via EmptyStateCard CTA.
          await tester.scrollUntilVisible(
            find.text('记第一笔账'),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('记第一笔账'));
          await tester.pumpAndSettle();

          // Toggle Company Advance -> reveals inline claim project picker.
          await tester.tap(
            find.byKey(const ValueKey('quick_entry_reimbursable_toggle')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('quick_entry_claim_project_picker')),
            findsOneWidget,
          );
          await tester.tap(
            find.byKey(ValueKey('quick_claim_project_${project.id}')),
          );
          await tester.pumpAndSettle();

          // Enter 120 and save.
          await tester.tap(find.byKey(const ValueKey('calc_key_1')));
          await tester.tap(find.byKey(const ValueKey('calc_key_2')));
          await tester.tap(find.byKey(const ValueKey('calc_key_0')));
          await tester.pump();
          await tester.tap(find.byKey(const ValueKey('quick_entry_save')));
          await tester.pumpAndSettle();

          // Linked badge appears and reimbursable pill shows ¥120.00 excluded from personal net spend (¥0.00).
          expect(find.text('已转报销'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('ledger_reimbursable_pill')),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('ledger_hero_personal_spend')),
              matching: find.text('¥0.00'),
            ),
            findsOneWidget,
          );

          // Month switcher navigates to November (empty) and back to December.
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('ledger_prev_month')),
            -250,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('ledger_prev_month')));
          await tester.pumpAndSettle();
          expect(find.text('本月还没有记账记录'), findsOneWidget);

          await tester.tap(find.byKey(const ValueKey('ledger_next_month')));
          await tester.pumpAndSettle();
          await tester.scrollUntilVisible(
            find.text('已转报销'),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          expect(find.text('已转报销'), findsOneWidget);
          expect(tester.takeException(), isNull);
        } finally {
          await _tearDownDriftWidgetTree(tester, db);
        }
      },
    );

    testWidgets(
      'renders cleanly in Light & Dark themes at 360dp width and 2.0x text scale with zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final db = AppDatabase.inMemory();
        final fxRepo = DriftExchangeRateRepository(db);
        final ledgerRepo = DriftLedgerRepository(
          db: db,
          exchangeRateRepository: fxRepo,
          clockUtc: () => _fixedNowUtc,
        );
        final subRepo = DriftSubscriptionRepository(
          db,
          scheduler: const DefaultRenewalScheduler(),
          clockUtc: () => _fixedNowUtc,
        );

        try {
          await tester.runAsync(() async {
            await ledgerRepo.upsertMonthlyBudget(
              yearMonth: '2026-12',
              budget: Money(amountMinor: 500000, currencyCode: 'CNY'),
            );
            await ledgerRepo.addTransaction(
              LedgerTransactionDraft(
                type: LedgerTransactionType.expense,
                category: LedgerCategory.food,
                amount: Money(amountMinor: 4850, currencyCode: 'CNY'),
                account: PaymentAccount.wechat,
                occurredAtUtc: DateTime.utc(2026, 12, 28),
                merchant: 'Ramen',
              ),
            );
            await ledgerRepo.addTransaction(
              LedgerTransactionDraft(
                type: LedgerTransactionType.expense,
                category: LedgerCategory.travel,
                amount: Money(amountMinor: 120000, currencyCode: 'CNY'),
                account: PaymentAccount.creditCard,
                occurredAtUtc: DateTime.utc(2026, 12, 27),
                merchant: 'Flight Ticket',
                isReimbursable: true,
              ),
            );
            await ledgerRepo.addTransaction(
              LedgerTransactionDraft(
                type: LedgerTransactionType.income,
                category: LedgerCategory.salary,
                amount: Money(amountMinor: 1280000, currencyCode: 'CNY'),
                account: PaymentAccount.bankCard,
                occurredAtUtc: DateTime.utc(2026, 12, 25),
                merchant: 'Salary',
              ),
            );
            await subRepo.createSubscription(
              SubscriptionDraft(
                name: 'ChatGPT Plus',
                providerChannel: BillingChannel.creditCard,
                category: SubscriptionCategory.ai,
                amount: Money(amountMinor: 2000, currencyCode: 'USD'),
                billingCycle: BillingCycle.monthly,
                anchorDayOfMonth: 28,
                nextBillingAtUtc: DateTime.utc(2026, 12, 28),
              ),
            );
          });

          for (final themeMode in const <ThemeMode>[
            ThemeMode.light,
            ThemeMode.dark,
          ]) {
            await tester.pumpWidget(
              _wrapLedgerApp(
                db: db,
                themeMode: themeMode,
                locale: const Locale('zh'),
                textScale: 2.0,
                disableAnimations: true,
                home: const LedgerScreen(),
              ),
            );
            await tester.pumpAndSettle();
            _expectNoLayoutException(tester);

            // Switch to Charts view at 360dp + 2.0x text scale and scroll charts into view.
            await tester.scrollUntilVisible(
              find.byKey(const ValueKey('ledger_mode_charts')),
              240,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            await tester.ensureVisible(
              find.byKey(const ValueKey('ledger_mode_charts')),
            );
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(const ValueKey('ledger_mode_charts')));
            await tester.pumpAndSettle();
            await tester.scrollUntilVisible(
              find.byType(CategoryDonutChart),
              240,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            expect(find.byType(CategoryDonutChart), findsOneWidget);
            await tester.scrollUntilVisible(
              find.byType(DailySpendingBarChart),
              240,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            expect(find.byType(DailySpendingBarChart), findsOneWidget);
            _expectNoLayoutException(tester);

            // Scroll back to toggle, switch to Timeline, and open QuickEntryCalculatorSheet at 360dp + 2.0x.
            await tester.scrollUntilVisible(
              find.byKey(const ValueKey('ledger_mode_timeline')),
              -300,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            await tester.ensureVisible(
              find.byKey(const ValueKey('ledger_mode_timeline')),
            );
            await tester.pumpAndSettle();
            await tester.tap(
              find.byKey(const ValueKey('ledger_mode_timeline')),
            );
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(const ValueKey('ledger_add_fab')));
            await tester.pumpAndSettle();
            expect(find.byType(QuickEntryCalculatorSheet), findsOneWidget);
            _expectNoLayoutException(tester);

            // Close sheet.
            await tester.tap(
              find.byKey(const ValueKey('quick_entry_close_button')),
            );
            await tester.pumpAndSettle();

            // Open MonthlyBudgetSheet at 360dp + 2.0x.
            await tester.scrollUntilVisible(
              find.byKey(const ValueKey('ledger_budget_section')),
              -200,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            await tester.ensureVisible(
              find.byKey(const ValueKey('ledger_budget_section')),
            );
            await tester.pumpAndSettle();
            await tester.tap(
              find.byKey(const ValueKey('ledger_budget_section')),
            );
            await tester.pumpAndSettle();
            expect(find.byType(MonthlyBudgetSheet), findsOneWidget);
            _expectNoLayoutException(tester);

            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump(const Duration(milliseconds: 50));
            await tester.pumpAndSettle();
          }
        } finally {
          await _tearDownDriftWidgetTree(tester, db);
        }
      },
    );

    testWidgets(
      'Ledger v3 switches to Radar Calendar tab and 1-tap backfill opens QuickEntryCalculatorSheet prefilled to selected date',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final db = AppDatabase.inMemory();
        final fxRepo = DriftExchangeRateRepository(db);
        final ledgerRepo = DriftLedgerRepository(
          db: db,
          exchangeRateRepository: fxRepo,
          clockUtc: () => _fixedNowUtc,
        );

        try {
          await tester.pumpWidget(
            _wrapLedgerApp(
              db: db,
              locale: const Locale('zh'),
              home: const LedgerScreen(),
            ),
          );
          await tester.pumpAndSettle();

          // Switch to Radar Calendar mode via 3-way AnimatedPillToggle
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('ledger_mode_calendar')),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('ledger_mode_calendar')), findsOneWidget);
          await tester.tap(find.byKey(const ValueKey('ledger_mode_calendar')));
          await tester.pumpAndSettle();

          expect(find.byType(RadarCalendarView), findsOneWidget);

          // Tap Dec 15 cell -> opens frosted day detail sheet -> tap Backfill This Day
          final dec15Cell = find.byKey(const ValueKey('radar_calendar_day_15'));
          await tester.ensureVisible(dec15Cell);
          await tester.pumpAndSettle();
          await tester.tap(dec15Cell);
          await tester.pumpAndSettle();

          final backfillBtn = find.byKey(
            const ValueKey('radar_calendar_backfill_button'),
          );
          expect(backfillBtn, findsOneWidget);
          await tester.tap(backfillBtn);
          await tester.pumpAndSettle();

          // QuickEntryCalculatorSheet opens prefilled to Dec 15 (not Today Dec 28)
          expect(find.byType(QuickEntryCalculatorSheet), findsOneWidget);
          expect(find.textContaining('12/15'), findsOneWidget);

          // Empty save triggers validation error + shake safely
          await tester.tap(find.byKey(const ValueKey('quick_entry_save')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('quick_entry_error_text')),
            findsOneWidget,
          );

          // Enter 42 and save -> persisted on 2026-12-15 UTC!
          await tester.tap(find.byKey(const ValueKey('calc_key_4')));
          await tester.tap(find.byKey(const ValueKey('calc_key_2')));
          await tester.pump();
          await tester.tap(find.byKey(const ValueKey('quick_entry_save')));
          await tester.pumpAndSettle();

          final stored = await tester.runAsync<List<LedgerTransaction>>(
            () => ledgerRepo.getTransactionsForMonth(2026, 12),
          );
          expect(stored, hasLength(1));
          expect(stored!.first.occurredAtUtc, DateTime.utc(2026, 12, 15));
          expect(
            stored.first.amount,
            Money(amountMinor: 4200, currencyCode: 'CNY'),
          );
          expect(tester.takeException(), isNull);
        } finally {
          await _tearDownDriftWidgetTree(tester, db);
        }
      },
    );

    testWidgets(
      'inline 「随心记」 smart input persists "咖啡 18.5" as 1850 minor units in 1 tap and scenario chips prefill calculator',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final db = AppDatabase.inMemory();
        final fxRepo = DriftExchangeRateRepository(db);
        final ledgerRepo = DriftLedgerRepository(
          db: db,
          exchangeRateRepository: fxRepo,
          clockUtc: () => _fixedNowUtc,
        );

        try {
          await tester.pumpWidget(
            _wrapLedgerApp(
              db: db,
              locale: const Locale('zh'),
              home: const LedgerScreen(),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('ledger_free_record_dock')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('ledger_piggy_bank_strip')),
            findsOneWidget,
          );

          // Type "咖啡 18.5" and tap submit button -> saves 1850 minor units in 1 tap!
          await tester.enterText(
            find.byKey(const ValueKey('free_record_text_field')),
            '咖啡 18.5',
          );
          await tester.pump();
          await tester.tap(
            find.byKey(const ValueKey('free_record_submit_button')),
          );
          await tester.pumpAndSettle();

          final stored = await tester.runAsync<List<LedgerTransaction>>(
            () => ledgerRepo.getTransactionsForMonth(2026, 12),
          );
          expect(stored, hasLength(1));
          expect(stored!.first.amount.amountMinor, 1850);
          expect(stored.first.amount.currencyCode, 'CNY');
          expect(stored.first.category, LedgerCategory.food);
          expect(stored.first.merchant, '咖啡');

          expect(
            find.descendant(
              of: find.byKey(const ValueKey('ledger_hero_personal_spend')),
              matching: find.text('¥18.50'),
            ),
            findsOneWidget,
          );

          // Invalid input shows friendly toast and does NOT write to database
          await tester.enterText(
            find.byKey(const ValueKey('free_record_text_field')),
            '没有数字',
          );
          await tester.pump();
          await tester.tap(
            find.byKey(const ValueKey('free_record_submit_button')),
          );
          await tester.pumpAndSettle();
          final storedAfterInvalid = await tester.runAsync<List<LedgerTransaction>>(
            () => ledgerRepo.getTransactionsForMonth(2026, 12),
          );
          expect(storedAfterInvalid, hasLength(1));

          // V3.1 removed scenario chips & duplicate keypad button and "支付方式" label;
          // instead shows a 2x3 6-account grid directly above the smart input field.
          expect(
            find.byKey(const ValueKey('free_record_chip_taxi')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('free_record_open_keypad')),
            findsNothing,
          );
          expect(find.text('支付方式'), findsNothing);

          final accountGridRect = tester.getRect(
            find.byKey(const ValueKey('free_record_account_picker')),
          );
          final inputFieldRect = tester.getRect(
            find.byKey(const ValueKey('free_record_text_field')),
          );
          expect(accountGridRect.bottom, lessThanOrEqualTo(inputFieldRect.top));

          for (final account in PaymentAccount.values) {
            expect(
              find.byKey(ValueKey('free_record_account_${account.dbValue}')),
              findsOneWidget,
            );
          }
          final wechatRect = tester.getRect(
            find.byKey(const ValueKey('free_record_account_wechat')),
          );
          final alipayRect = tester.getRect(
            find.byKey(const ValueKey('free_record_account_alipay')),
          );
          final bankCardRect = tester.getRect(
            find.byKey(const ValueKey('free_record_account_bank_card')),
          );
          final creditCardRect = tester.getRect(
            find.byKey(const ValueKey('free_record_account_credit_card')),
          );
          final cashRect = tester.getRect(
            find.byKey(const ValueKey('free_record_account_cash')),
          );
          final otherRect = tester.getRect(
            find.byKey(const ValueKey('free_record_account_other')),
          );
          expect(wechatRect.top, closeTo(alipayRect.top, 0.5));
          expect(alipayRect.top, closeTo(bankCardRect.top, 0.5));
          expect(creditCardRect.top, closeTo(cashRect.top, 0.5));
          expect(cashRect.top, closeTo(otherRect.top, 0.5));
          expect(creditCardRect.top, greaterThan(wechatRect.bottom));

          expect(tester.takeException(), isNull);
        } finally {
          await _tearDownDriftWidgetTree(tester, db);
        }
      },
    );

    testWidgets(
      'Charts tab expands category breakdown inline on tap to reveal individual transactions and opens row action sheet',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final db = AppDatabase.inMemory();
        final fxRepo = DriftExchangeRateRepository(db);
        final ledgerRepo = DriftLedgerRepository(
          db: db,
          exchangeRateRepository: fxRepo,
          clockUtc: () => _fixedNowUtc,
        );

        late LedgerTransaction coatTx;
        late LedgerTransaction bookTx;
        try {
          await tester.runAsync(() async {
            coatTx = await ledgerRepo.addTransaction(
              LedgerTransactionDraft(
                type: LedgerTransactionType.expense,
                category: LedgerCategory.shopping,
                amount: Money(amountMinor: 29900, currencyCode: 'CNY'),
                account: PaymentAccount.alipay,
                occurredAtUtc: DateTime.utc(2026, 12, 20),
                merchant: '优衣库外套',
              ),
            );
            bookTx = await ledgerRepo.addTransaction(
              LedgerTransactionDraft(
                type: LedgerTransactionType.expense,
                category: LedgerCategory.shopping,
                amount: Money(amountMinor: 5800, currencyCode: 'CNY'),
                account: PaymentAccount.wechat,
                occurredAtUtc: DateTime.utc(2026, 12, 18),
                merchant: '西西弗书店',
              ),
            );
            await ledgerRepo.addTransaction(
              LedgerTransactionDraft(
                type: LedgerTransactionType.expense,
                category: LedgerCategory.food,
                amount: Money(amountMinor: 4300, currencyCode: 'CNY'),
                account: PaymentAccount.wechat,
                occurredAtUtc: DateTime.utc(2026, 12, 19),
                merchant: '兰州拉面',
              ),
            );
          });

          await tester.pumpWidget(
            _wrapLedgerApp(
              db: db,
              locale: const Locale('zh'),
              home: const LedgerScreen(),
            ),
          );
          await tester.pumpAndSettle();

          // Switch to Charts view
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('ledger_mode_charts')),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('ledger_mode_charts')));
          await tester.pumpAndSettle();

          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('donut_legend_shopping')),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('charts_tap_expand_hint')),
            findsOneWidget,
          );
          // Before tap, individual shopping items are not shown
          expect(find.text('优衣库外套'), findsNothing);
          expect(find.text('西西弗书店'), findsNothing);

          // Tap Shopping category row -> expands inline detail list!
          await tester.tap(find.byKey(const ValueKey('donut_legend_shopping')));
          await tester.pumpAndSettle();

          await tester.scrollUntilVisible(
            find.byKey(ValueKey('chart_drill_tx_${bookTx.id}')),
            160,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('donut_detail_shopping')),
            findsOneWidget,
          );
          expect(find.text('优衣库外套'), findsOneWidget);
          expect(find.text('西西弗书店'), findsOneWidget);
          expect(find.text('12-20'), findsOneWidget);
          expect(find.text('12-18'), findsOneWidget);
          expect(find.text('兰州拉面'), findsNothing);

          // Tapping an expanded drill-down item opens LedgerRowActionSheet
          await tester.tap(find.byKey(ValueKey('chart_drill_tx_${coatTx.id}')));
          await tester.pumpAndSettle();
          expect(find.byType(LedgerRowActionSheet), findsOneWidget);

          expect(tester.takeException(), isNull);
        } finally {
          await _tearDownDriftWidgetTree(tester, db);
        }
      },
    );

    testWidgets(
      'Ledger home vertical hierarchy places Quick Note -> Piggy Bank -> Monthly Overview -> Timeline content in strict order',
      (tester) async {
        tester.view.physicalSize = const Size(412, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final db = AppDatabase.inMemory();
        try {
          await tester.pumpWidget(
            _wrapLedgerApp(
              db: db,
              locale: const Locale('zh'),
              home: const LedgerScreen(),
            ),
          );
          await tester.pumpAndSettle();

          final freeRecordRect = tester.getRect(
            find.byKey(const ValueKey('ledger_free_record_dock')),
          );
          final piggyRect = tester.getRect(
            find.byKey(const ValueKey('ledger_piggy_bank_strip')),
          );
          final heroRect = tester.getRect(
            find.byKey(const ValueKey('ledger_hero_summary_card')),
          );
          final timelineTop = tester
              .getTopLeft(
                find.byKey(const ValueKey('ledger_mode_content_timeline')),
              )
              .dy;

          expect(freeRecordRect.top, lessThan(piggyRect.top));
          expect(piggyRect.top, lessThan(heroRect.top));
          expect(heroRect.top, lessThan(timelineTop));
          // V3.1 single-hero card hierarchy: Card 1 (随心记) uses GradientHeroCard,
          // while Card 2 (存钱罐) & Card 3 (月度总览) use ElevatedSurfaceCard.
          expect(freeRecordRect.height, greaterThan(heroRect.height));
          expect(freeRecordRect.height, greaterThan(piggyRect.height));
          expect(find.byType(GradientHeroCard), findsOneWidget);
          expect(
            tester.widget<GradientHeroCard>(
              find.byKey(const ValueKey('ledger_free_record_dock')),
            ),
            isA<GradientHeroCard>(),
          );
          expect(
            tester.widget<ElevatedSurfaceCard>(
              find.byKey(const ValueKey('ledger_piggy_bank_strip')),
            ),
            isA<ElevatedSurfaceCard>(),
          );
          expect(
            tester.widget<ElevatedSurfaceCard>(
              find.byKey(const ValueKey('ledger_hero_summary_card')),
            ),
            isA<ElevatedSurfaceCard>(),
          );
          expect(tester.takeException(), isNull);
        } finally {
          await _tearDownDriftWidgetTree(tester, db);
        }
      },
    );

    testWidgets(
      'V3 「随心记」 account picker persists selected account (Alipay/BankCard), shows live auto-classification preview, and saves subCategory',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final db = AppDatabase.inMemory();
        final fxRepo = DriftExchangeRateRepository(db);
        final ledgerRepo = DriftLedgerRepository(
          db: db,
          exchangeRateRepository: fxRepo,
          clockUtc: () => _fixedNowUtc,
        );
        final accountStorage = _MemoryPaymentAccountStore();

        try {
          await tester.pumpWidget(
            _wrapLedgerApp(
              db: db,
              locale: const Locale('zh'),
              extraOverrides: <Override>[
                paymentAccountStorageProvider.overrideWithValue(accountStorage),
              ],
              home: const LedgerScreen(),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('free_record_account_picker')),
            findsOneWidget,
          );

          // Select Alipay pill (should NOT fall back to default WeChat!).
          await tester.tap(
            find.byKey(const ValueKey('free_record_account_alipay')),
          );
          await tester.pumpAndSettle();
          expect(
            accountStorage.values[LastUsedPaymentAccountNotifier.storageKey],
            PaymentAccount.alipay.dbValue,
          );

          // Type "咖啡 18.5" -> verify live auto-classification preview chip appears!
          await tester.enterText(
            find.byKey(const ValueKey('free_record_text_field')),
            '咖啡 18.5',
          );
          await tester.pumpAndSettle();
          final previewFinder = find.byKey(
            const ValueKey('free_record_auto_preview'),
          );
          expect(previewFinder, findsOneWidget);
          expect(
            find.descendant(
              of: previewFinder,
              matching: find.textContaining('咖啡奶茶'),
            ),
            findsOneWidget,
          );

          // Submit -> persists Alipay + food + subCategory '咖啡奶茶' + 1850 minor!
          await tester.tap(
            find.byKey(const ValueKey('free_record_submit_button')),
          );
          await tester.pumpAndSettle();

          // Switch pill to Bank Card and submit another entry.
          final bankCardPill = find.byKey(
            const ValueKey('free_record_account_bank_card'),
          );
          await tester.ensureVisible(bankCardPill);
          await tester.pumpAndSettle();
          await tester.tap(bankCardPill);
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byKey(const ValueKey('free_record_text_field')),
            '地铁 5',
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('free_record_submit_button')),
          );
          await tester.pumpAndSettle();

          final stored = await tester.runAsync<List<LedgerTransaction>>(
            () => ledgerRepo.getTransactionsForMonth(2026, 12),
          );
          expect(stored, hasLength(2));
          final coffeeTx = stored!.firstWhere((t) => t.amount.amountMinor == 1850);
          expect(coffeeTx.account, PaymentAccount.alipay);
          expect(coffeeTx.category, LedgerCategory.food);
          expect(coffeeTx.subCategory, '咖啡奶茶');

          final metroTx = stored.firstWhere((t) => t.amount.amountMinor == 500);
          expect(metroTx.account, PaymentAccount.bankCard);
          expect(metroTx.category, LedgerCategory.transport);
          expect(tester.takeException(), isNull);
        } finally {
          await _tearDownDriftWidgetTree(tester, db);
        }
      },
    );

    testWidgets(
      'V3 Calculator renders 21-category grid, expands sub-category bubble tray, persists custom "+ 添加" sub-category in DB, and saves note',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final db = AppDatabase.inMemory();
        final fxRepo = DriftExchangeRateRepository(db);
        final ledgerRepo = DriftLedgerRepository(
          db: db,
          exchangeRateRepository: fxRepo,
          clockUtc: () => _fixedNowUtc,
        );

        try {
          await tester.pumpWidget(
            _wrapLedgerApp(
              db: db,
              locale: const Locale('zh'),
              home: const LedgerScreen(),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.byKey(const ValueKey('ledger_add_fab')));
          await tester.pumpAndSettle();
          expect(find.byType(QuickEntryCalculatorSheet), findsOneWidget);

          // Verify all 21 calculator expense categories exist in the grid.
          expect(LedgerCategory.calculatorExpenseCategories.length, 21);
          for (final cat in LedgerCategory.calculatorExpenseCategories) {
            expect(
              find.byKey(ValueKey('ledger_cat_${cat.dbValue}')),
              findsOneWidget,
              reason: 'Missing calculator category tile ${cat.dbValue}',
            );
          }

          // Tap 饮食 (food) -> expands sub-category bubble tray with '+ 添加' button.
          await tester.tap(find.byKey(const ValueKey('ledger_cat_food')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('calc_sub_cat_咖啡奶茶')),
            findsOneWidget,
          );
          final addSubBtn = find.byKey(
            const ValueKey('calc_add_sub_category_button'),
          );
          expect(addSubBtn, findsOneWidget);

          // Add a custom sub-category '手冲咖啡' via '+ 添加' dialog -> persisted in DB & auto-selected!
          await tester.tap(addSubBtn);
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byKey(const ValueKey('calc_add_sub_category_input')),
            '手冲咖啡',
          );
          await tester.tap(
            find.byKey(const ValueKey('calc_add_sub_category_confirm')),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('calc_sub_cat_手冲咖啡')),
            findsOneWidget,
          );
          final selectedSubBadge = tester.widget<Text>(
            find.byKey(const ValueKey('quick_entry_selected_sub_badge')),
          );
          expect(selectedSubBadge.data, '手冲咖啡');

          // Enter note + amount 36 and save.
          await tester.enterText(
            find.byKey(const ValueKey('quick_entry_note_field')),
            '埃塞耶加雪菲',
          );
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('calc_key_3')));
          await tester.tap(find.byKey(const ValueKey('calc_key_6')));
          await tester.pump();
          await tester.tap(find.byKey(const ValueKey('quick_entry_save')));
          await tester.pumpAndSettle();

          // Verify custom sub-category persisted in custom_sub_categories DB table.
          final customSubs = await tester.runAsync(
            () => db.ledgerDao
                .watchCustomSubCategories(category: LedgerCategory.food)
                .first,
          );
          expect(customSubs!.map((c) => c.name), contains('手冲咖啡'));

          // Verify transaction persisted with subCategory + note.
          final stored = await tester.runAsync<List<LedgerTransaction>>(
            () => ledgerRepo.getTransactionsForMonth(2026, 12),
          );
          expect(stored, hasLength(1));
          expect(stored!.first.amount.amountMinor, 3600);
          expect(stored.first.category, LedgerCategory.food);
          expect(stored.first.subCategory, '手冲咖啡');
          expect(stored.first.notes, '埃塞耶加雪菲');
          expect(tester.takeException(), isNull);
        } finally {
          await _tearDownDriftWidgetTree(tester, db);
        }
      },
    );

    testWidgets(
      'Collapsible timeline folds to 5 items initially, expands to all 8 on tap, and collapses back to 5',
      (tester) async {
        tester.view.physicalSize = const Size(412, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final db = AppDatabase.inMemory();
        final fxRepo = DriftExchangeRateRepository(db);
        final ledgerRepo = DriftLedgerRepository(
          db: db,
          exchangeRateRepository: fxRepo,
          clockUtc: () => _fixedNowUtc,
        );

        final createdTxs = <LedgerTransaction>[];
        try {
          await tester.runAsync(() async {
            for (var i = 0; i < 8; i++) {
              final tx = await ledgerRepo.addTransaction(
                LedgerTransactionDraft(
                  type: LedgerTransactionType.expense,
                  category: LedgerCategory.food,
                  amount: Money(
                    amountMinor: (i + 1) * 1000,
                    currencyCode: 'CNY',
                  ),
                  account: PaymentAccount.wechat,
                  occurredAtUtc: DateTime.utc(2026, 12, 28 - (i ~/ 2)),
                  merchant: '餐食记录 ${i + 1}',
                ),
              );
              createdTxs.add(tx);
            }
          });

          await tester.pumpWidget(
            _wrapLedgerApp(
              db: db,
              locale: const Locale('zh'),
              home: const LedgerScreen(),
            ),
          );
          await tester.pumpAndSettle();

          final txRowFinder = find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('ledger_tx_'),
          );

          // Scroll to toggle button to verify initial collapsed state (5 shown, 3 hidden).
          final toggleFinder = find.byKey(
            const ValueKey('ledger_timeline_expand_toggle'),
          );
          await tester.scrollUntilVisible(
            toggleFinder,
            240,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();

          expect(txRowFinder, findsNWidgets(5));
          expect(toggleFinder, findsOneWidget);
          expect(find.text('展开其余 3 笔明细'), findsOneWidget);

          // Tap toggle -> expands to all 8 transactions and flips label to '收起明细'.
          await tester.ensureVisible(toggleFinder);
          await tester.pumpAndSettle();
          await tester.tap(toggleFinder);
          await tester.pumpAndSettle();

          await tester.scrollUntilVisible(
            toggleFinder,
            240,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(txRowFinder, findsNWidgets(8));
          expect(find.text('收起明细'), findsOneWidget);

          // Tap toggle again -> collapses back to 5 transactions.
          await tester.ensureVisible(toggleFinder);
          await tester.pumpAndSettle();
          await tester.tap(toggleFinder);
          await tester.pumpAndSettle();

          expect(txRowFinder, findsNWidgets(5));
          expect(find.text('展开其余 3 笔明细'), findsOneWidget);
          expect(tester.takeException(), isNull);
        } finally {
          await _tearDownDriftWidgetTree(tester, db);
        }
      },
    );
    testWidgets(
      'V3.1.1 streaming voice dialog replaces hint with live partial transcript + auto preview, supports Re-record, and auto-saves on Done',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final db = AppDatabase.inMemory();
        final fxRepo = DriftExchangeRateRepository(db);
        final ledgerRepo = DriftLedgerRepository(
          db: db,
          exchangeRateRepository: fxRepo,
          clockUtc: () => _fixedNowUtc,
        );
        final accountStorage = _MemoryPaymentAccountStore();
        final fakeSpeech = _FakeSpeechInputChannel(
          startStatus: SpeechInputStatus.ok,
          availability: const SpeechAvailability(
            available: true,
            hasPermission: true,
            isOfflineEngine: true,
          ),
          finishText: '咖啡十八块五',
        );

        try {
          await tester.pumpWidget(
            _wrapLedgerApp(
              db: db,
              locale: const Locale('zh'),
              extraOverrides: <Override>[
                paymentAccountStorageProvider.overrideWithValue(accountStorage),
                speechInputChannelProvider.overrideWithValue(fakeSpeech),
              ],
              home: const LedgerScreen(),
            ),
          );
          await tester.pumpAndSettle();

          // Select Alipay payment account pill so we can verify voice auto-save uses it.
          await tester.tap(
            find.byKey(const ValueKey('free_record_account_alipay')),
          );
          await tester.pumpAndSettle();

          // 1. Tap voice button -> dialog opens & emits listening -> initially shows '试试说：' hint.
          await tester.tap(
            find.byKey(const ValueKey('free_record_voice_button')),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('voice_listening_dialog')), findsOneWidget);
          expect(fakeSpeech.startSessionCalls, 1);

          fakeSpeech.emit(
            const SpeechSessionEvent(
              type: SpeechSessionEventType.listening,
              level: 0.2,
            ),
          );
          await tester.pump();
          expect(find.textContaining('试试说：'), findsOneWidget);
          expect(
            find.byKey(const Key('voice_listening_transcript_text')),
            findsNothing,
          );

          // 2. Emit partial('咖啡十八块五') -> '试试说：' disappears, transcript & auto preview appear.
          fakeSpeech.emit(
            const SpeechSessionEvent(
              type: SpeechSessionEventType.partial,
              text: '咖啡十八块五',
              level: 0.65,
            ),
          );
          await tester.pump();

          expect(find.textContaining('试试说：'), findsNothing);
          final transcriptFinder = find.byKey(
            const Key('voice_listening_transcript_text'),
          );
          expect(transcriptFinder, findsOneWidget);
          expect(
            find.descendant(
              of: transcriptFinder,
              matching: find.text('咖啡十八块五'),
            ),
            findsOneWidget,
          );
          final autoPreviewFinder = find.byKey(
            const Key('voice_listening_auto_preview'),
          );
          expect(autoPreviewFinder, findsOneWidget);
          expect(
            find.descendant(
              of: autoPreviewFinder,
              matching: find.textContaining('咖啡奶茶'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: autoPreviewFinder,
              matching: find.textContaining('¥18.50'),
            ),
            findsOneWidget,
          );

          // 3. Tap Re-record ('重录') -> clears transcript back to '试试说：' & calls restartSession().
          await tester.tap(
            find.byKey(const Key('voice_listening_rerecord_button')),
          );
          await tester.pump();

          expect(fakeSpeech.restartSessionCalls, 1);
          expect(transcriptFinder, findsNothing);
          expect(find.textContaining('试试说：'), findsOneWidget);

          // 4. Emit partial('咖啡十八块五') again & tap Done ('完成') -> finishes session, closes dialog, auto-saves to Drift DB.
          fakeSpeech.emit(
            const SpeechSessionEvent(
              type: SpeechSessionEventType.partial,
              text: '咖啡十八块五',
              level: 0.7,
            ),
          );
          await tester.pump();
          expect(transcriptFinder, findsOneWidget);

          await tester.tap(
            find.byKey(const Key('voice_listening_done_button')),
          );
          await tester.pumpAndSettle();

          expect(fakeSpeech.finishSessionCalls, 1);
          expect(find.byKey(const Key('voice_listening_dialog')), findsNothing);

          final stored = await tester.runAsync<List<LedgerTransaction>>(
            () => ledgerRepo.getTransactionsForMonth(2026, 12),
          );
          expect(stored, hasLength(1));
          final savedTx = stored!.first;
          expect(savedTx.amount.amountMinor, 1850);
          expect(savedTx.amount.currencyCode, 'CNY');
          expect(savedTx.category, LedgerCategory.food);
          expect(savedTx.subCategory, '咖啡奶茶');
          expect(savedTx.account, PaymentAccount.alipay);

          expect(tester.takeException(), isNull);
        } finally {
          await fakeSpeech.dispose();
          await _tearDownDriftWidgetTree(tester, db);
        }
      },
    );

    testWidgets(
      'V3.1 voice button opens VoiceGuideSheet on unavailable and permissionDenied states and invokes settings / keyboard fallback',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final db = AppDatabase.inMemory();
        final fakeSpeech = _FakeSpeechInputChannel(
          startStatus: SpeechInputStatus.unavailable,
          nextResult: const SpeechInputResult.unavailable('no_service'),
          availability: const SpeechAvailability(
            available: false,
            hasPermission: false,
          ),
        );

        try {
          await tester.pumpWidget(
            _wrapLedgerApp(
              db: db,
              locale: const Locale('zh'),
              extraOverrides: <Override>[
                speechInputChannelProvider.overrideWithValue(fakeSpeech),
              ],
              home: const LedgerScreen(),
            ),
          );
          await tester.pumpAndSettle();

          // 1. Unavailable state opens VoiceGuideSheet with keyboard fallback
          await tester.tap(
            find.byKey(const ValueKey('free_record_voice_button')),
          );
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('voice_guide_sheet')), findsOneWidget);
          expect(find.text('支持键盘语音'), findsOneWidget);

          await tester.tap(find.byKey(const Key('voice_guide_open_settings')));
          await tester.pumpAndSettle();
          expect(fakeSpeech.openSettingsCalls, 1);

          await tester.tap(
            find.byKey(const Key('voice_guide_keyboard_fallback')),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('voice_guide_sheet')), findsNothing);

          // 2. PermissionDenied state also opens VoiceGuideSheet with mic-needed badge
          fakeSpeech.startStatus = SpeechInputStatus.permissionDenied;
          fakeSpeech.nextResult = const SpeechInputResult.permissionDenied(
            'denied',
          );
          fakeSpeech.availability = const SpeechAvailability(
            available: true,
            hasPermission: false,
            hasRecognitionService: true,
          );

          await tester.tap(
            find.byKey(const ValueKey('free_record_voice_button')),
          );
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('voice_guide_sheet')), findsOneWidget);
          expect(find.text('需开启麦克风'), findsOneWidget);

          await tester.tap(
            find.byKey(const Key('voice_guide_keyboard_fallback')),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('voice_guide_sheet')), findsNothing);
          expect(tester.takeException(), isNull);
        } finally {
          await fakeSpeech.dispose();
          await _tearDownDriftWidgetTree(tester, db);
        }
      },
    );

    testWidgets(
      'V3.2 piggy bank strip converts foreign currencies with zero-float rateLookup and applies layered refraction settings',
      (tester) async {
        final db = AppDatabase.inMemory();
        final fxRepo = DriftExchangeRateRepository(db);
        final ledgerRepo = DriftLedgerRepository(
          db: db,
          exchangeRateRepository: fxRepo,
          clockUtc: () => _fixedNowUtc,
        );
        final cnyJar = SavingsJar(
          id: 'jar_cny',
          name: 'RMB Goal',
          currency: 'CNY',
          createdAtUtc: _fixedNowUtc,
          updatedAtUtc: _fixedNowUtc,
        );
        final usdJar = SavingsJar(
          id: 'jar_usd',
          name: 'USD Travel',
          currency: 'USD',
          createdAtUtc: _fixedNowUtc,
          updatedAtUtc: _fixedNowUtc,
        );
        final overview = PiggyBankOverview.fromSummaries(<SavingsJarSummary>[
          SavingsJarSummary.compute(
            jar: cnyJar,
            balanceMinor: 10000, // ¥100.00
            totalDepositedMinor: 10000,
            totalOutflowMinor: 0,
            entryCount: 1,
          ),
          SavingsJarSummary.compute(
            jar: usdJar,
            balanceMinor: 1000, // $10.00
            totalDepositedMinor: 1000,
            totalOutflowMinor: 0,
            entryCount: 1,
          ),
        ]);

        try {
          await fxRepo.upsertUserRate(
            ExchangeRate(
              fromCurrency: 'USD',
              toCurrency: 'CNY',
              rateMicros: 7200000, // 1 USD = 7.20 CNY
            ),
            nowUtc: _fixedNowUtc,
          );
          await ledgerRepo.addTransaction(
            LedgerTransactionDraft(
              type: LedgerTransactionType.expense,
              category: LedgerCategory.food,
              amount: Money(amountMinor: 2500, currencyCode: 'CNY'),
              account: PaymentAccount.wechat,
              occurredAtUtc: _fixedNowUtc,
              merchant: 'Lunch',
              baseCurrency: 'CNY',
            ),
          );

          await tester.pumpWidget(
            _wrapLedgerApp(
              db: db,
              locale: const Locale('zh'),
              extraOverrides: <Override>[
                piggyBankOverviewProvider.overrideWith(
                  (_) => Stream<PiggyBankOverview>.value(overview),
                ),
              ],
              home: const LedgerScreen(),
            ),
          );
          await tester.pumpAndSettle();

          // Exact integer total: ¥100.00 + ($10.00 * 7.20) = ¥172.00 with '≈ ' prefix.
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('ledger_piggy_bank_strip')),
              matching: find.textContaining('¥172.00'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('ledger_piggy_bank_strip')),
              matching: find.textContaining('≈ '),
            ),
            findsOneWidget,
          );

          // Card 2 & Card 3 keep optical refraction enabled; scrolling day group card disables it.
          expect(
            tester
                .widget<ElevatedSurfaceCard>(
                  find.byKey(const ValueKey('ledger_piggy_bank_strip')),
                )
                .enableRefraction,
            isTrue,
          );
          expect(
            tester
                .widget<ElevatedSurfaceCard>(
                  find.byKey(const ValueKey('ledger_hero_summary_card')),
                )
                .enableRefraction,
            isTrue,
          );
          await tester.scrollUntilVisible(
            find.text('Lunch'),
            240,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          final txRowCard = tester.widget<ElevatedSurfaceCard>(
            find
                .ancestor(
                  of: find.text('Lunch'),
                  matching: find.byType(ElevatedSurfaceCard),
                )
                .first,
          );
          expect(txRowCard.enableRefraction, isFalse);
          expect(tester.takeException(), isNull);
        } finally {
          await _tearDownDriftWidgetTree(tester, db);
        }
      },
    );
  });
}

final class _FakeSpeechInputChannel implements SpeechInputChannel {
  _FakeSpeechInputChannel({
    this.nextResult = const SpeechInputResult.cancelled(),
    this.startStatus = SpeechInputStatus.ok,
    required this.availability,
    this.finishText,
  });

  SpeechInputResult nextResult;
  SpeechInputStatus startStatus;
  SpeechAvailability availability;
  String? finishText;
  final StreamController<SpeechSessionEvent> eventsController =
      StreamController<SpeechSessionEvent>.broadcast();

  int startSessionCalls = 0;
  int restartSessionCalls = 0;
  int finishSessionCalls = 0;
  int openSettingsCalls = 0;
  int cancelCalls = 0;
  String? lastLocale;

  void emit(SpeechSessionEvent event) {
    if (!eventsController.isClosed) {
      eventsController.add(event);
    }
  }

  Future<void> dispose() => eventsController.close();

  @override
  Stream<SpeechSessionEvent> watchEvents() => eventsController.stream;

  @override
  Future<SpeechInputStatus> startSession({String locale = 'zh-CN'}) async {
    startSessionCalls++;
    lastLocale = locale;
    return startStatus;
  }

  @override
  Future<void> restartSession() async {
    restartSessionCalls++;
  }

  @override
  Future<String?> finishSession() async {
    finishSessionCalls++;
    return finishText;
  }

  @override
  Future<SpeechInputResult> listen({
    String locale = 'zh-CN',
    String? prompt,
  }) async => nextResult;

  @override
  Future<SpeechAvailability> checkAvailability() async => availability;

  @override
  Future<void> cancelListen() async {
    cancelCalls++;
  }

  @override
  Future<bool> openVoiceSettings() async {
    openSettingsCalls++;
    return true;
  }
}

final class _MemoryPaymentAccountStore implements SecureKeyValueStore {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}
