import 'package:coinpouch/app/l10n/app_localizations.dart';
import 'package:coinpouch/app/providers/app_preferences_provider.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/core/database/app_database.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/core/widgets/widgets.dart';
import 'package:coinpouch/features/claims/presentation/claims_list_screen.dart';
import 'package:coinpouch/features/settlements/presentation/quick_settlement_sheet.dart';
import 'package:coinpouch/features/settlements/presentation/settlement_payment_sheet.dart';
import 'package:coinpouch/features/settlements/settlements.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

class _FixedThemeModeNotifier extends AppThemeModeNotifier {
  _FixedThemeModeNotifier(this._mode);
  final ThemeMode _mode;

  @override
  ThemeMode build() => _mode;
}

class _FixedLocaleNotifier extends AppLocaleNotifier {
  _FixedLocaleNotifier(this._locale);
  final Locale _locale;

  @override
  Locale? build() => _locale;
}

Widget _wrapApp({
  required Widget child,
  required List<Override> overrides,
  ThemeMode themeMode = ThemeMode.light,
  Locale locale = const Locale('zh'),
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return ProviderScope(
    retry: (retryCount, error) => null,
    overrides: [
      notificationSchedulerProvider.overrideWithValue(
        const _NoopNotificationScheduler(),
      ),
      appThemeModeProvider.overrideWith(() => _FixedThemeModeNotifier(themeMode)),
      appLocaleProvider.overrideWith(() => _FixedLocaleNotifier(locale)),
      ...overrides,
    ],
    child: MaterialApp(
      theme: CoinPouchTheme.light,
      darkTheme: CoinPouchTheme.dark,
      themeMode: themeMode,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: (context, appChild) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: textScaler),
        child: appChild!,
      ),
      home: child,
    ),
  );
}

Future<void> _closeDbAndUnmount(
  WidgetTester tester,
  AppDatabase db,
  VoidCallback markClosed,
) async {
  markClosed();
  final closeFuture = db.close();
  await tester.pump(Duration.zero);
  await closeFuture;
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(Duration.zero);
}

void main() {
  group('v3.2 Claims hero & SettlementPaymentSheet widget tests', () {
    late AppDatabase db;
    late bool dbClosed;
    late DriftSettlementRepository repo;

    setUp(() {
      db = AppDatabase.inMemory();
      dbClosed = false;
      repo = DriftSettlementRepository(
        db: db,
        clockUtc: () => DateTime.utc(2026, 12, 30),
      );
    });

    tearDown(() async {
      if (!dbClosed) {
        await db.close();
      }
    });

    testWidgets(
      'Hero card uses GradientHeroCard, computes netReceivable from remainingAmount, and provides 3 direct kind buttons + pill filtering',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final reimburse = await repo.add(
          SettlementDraft(
            kind: SettlementKind.reimburse,
            title: '出差高铁票',
            amount: Money(amountMinor: 50000, currencyCode: 'CNY'),
            occurredAtUtc: DateTime.utc(2026, 12, 20),
          ),
        );
        // Partially reimburse ¥200 -> remaining ¥300.
        await repo.recordPayment(
          settlementId: reimburse.id,
          amount: Money(amountMinor: 20000, currencyCode: 'CNY'),
        );

        final lend = await repo.add(
          SettlementDraft(
            kind: SettlementKind.lend,
            title: '借给阿杰',
            amount: Money(amountMinor: 100000, currencyCode: 'CNY'),
            occurredAtUtc: DateTime.utc(2026, 12, 22),
          ),
        );
        await repo.recordPayment(
          settlementId: lend.id,
          amount: Money(amountMinor: 40000, currencyCode: 'CNY'),
        );

        final borrow = await repo.add(
          SettlementDraft(
            kind: SettlementKind.borrow,
            title: '还房东水电',
            amount: Money(amountMinor: 25000, currencyCode: 'CNY'),
            occurredAtUtc: DateTime.utc(2026, 12, 25),
          ),
        );
        await repo.recordPayment(
          settlementId: borrow.id,
          amount: Money(amountMinor: 5000, currencyCode: 'CNY'),
        );

        await tester.pumpWidget(
          _wrapApp(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              settlementRepositoryProvider.overrideWithValue(repo),
              settlementClockProvider.overrideWithValue(
                () => DateTime.utc(2026, 12, 30),
              ),
            ],
            child: const Scaffold(
              body: ClaimsListScreen(embeddedInHub: true),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Hero card is a GradientHeroCard with opacity 0.50.
        final heroFinder = find.byKey(const ValueKey('claims_summary_hero_card'));
        expect(heroFinder, findsOneWidget);
        final heroWidget = tester.widget<GradientHeroCard>(heroFinder);
        expect(heroWidget.variant, GradientHeroVariant.cashflow);
        expect(heroWidget.opacity, 0.50);

        // Embedded mode merges title & search toggle inside hero card (no double title).
        expect(find.text('往来账'), findsOneWidget);
        expect(
          find.descendant(
            of: heroFinder,
            matching: find.byKey(const ValueKey('claims_search_toggle')),
          ),
          findsOneWidget,
        );

        // Remaining totals: reimburse ¥300, lend ¥600, borrow ¥200 -> net +¥700.00!
        expect(find.text('+¥700.00'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('settlement_summary_reimburse')),
            matching: find.text('¥300.00'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('settlement_summary_lend')),
            matching: find.text('¥600.00'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('settlement_summary_borrow')),
            matching: find.text('¥200.00'),
          ),
          findsOneWidget,
        );

        // Partially settled badge & progress text visible on cards.
        expect(find.text('部分已结'), findsAtLeastNWidgets(2));
        final reimburseProgressFinder = find.text(
          '已结 ¥200.00 / 共 ¥500.00 · 剩 ¥300.00',
        );
        await tester.scrollUntilVisible(
          reimburseProgressFinder,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(reimburseProgressFinder, findsOneWidget);

        // Scroll back to hero and tap Borrow metric pill -> filters to borrow items only.
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('settlement_summary_borrow')),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byKey(const ValueKey('settlement_summary_borrow')));
        await tester.pumpAndSettle();
        expect(find.text('还房东水电'), findsOneWidget);
        expect(find.text('借给阿杰'), findsNothing);
        expect(find.text('出差高铁票'), findsNothing);

        // Verify quick-borrow button opens QuickSettlementSheet with borrow selected.
        await tester.tap(find.byKey(const ValueKey('claims_hero_quick_borrow')));
        await tester.pumpAndSettle();
        expect(find.byType(QuickSettlementSheet), findsOneWidget);
        final toggle = tester.widget<AnimatedPillToggle<SettlementKind>>(
          find.byKey(const ValueKey('settlement_kind_toggle')),
        );
        expect(toggle.selected, SettlementKind.borrow);
        await tester.tap(find.byTooltip('关闭'));
        await tester.pumpAndSettle();

        // Verify quick-lend button opens QuickSettlementSheet with lend selected.
        await tester.tap(find.byKey(const ValueKey('claims_hero_quick_lend')));
        await tester.pumpAndSettle();
        final lendToggle = tester.widget<AnimatedPillToggle<SettlementKind>>(
          find.byKey(const ValueKey('settlement_kind_toggle')),
        );
        expect(lendToggle.selected, SettlementKind.lend);

        await tester.pump(const Duration(seconds: 5));
        await _closeDbAndUnmount(tester, db, () => dbClosed = true);
      },
    );

    testWidgets(
      'Partial payment sheet supports quick ratio chips, validation, auto-settle, adjust tab, and payment deletion reopen',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final record = await repo.add(
          SettlementDraft(
            kind: SettlementKind.borrow,
            title: '欠室友房租',
            counterparty: '小王',
            amount: Money(amountMinor: 10000, currencyCode: 'CNY'),
            occurredAtUtc: DateTime.utc(2026, 12, 28),
          ),
        );

        await tester.pumpWidget(
          _wrapApp(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              settlementRepositoryProvider.overrideWithValue(repo),
              settlementClockProvider.overrideWithValue(
                () => DateTime.utc(2026, 12, 30),
              ),
            ],
            child: const ClaimsListScreen(),
          ),
        );
        await tester.pumpAndSettle();

        // Open partial payment sheet via borrow card's "记一笔还款" button.
        expect(find.text('记一笔还款'), findsOneWidget);
        await tester.tap(
          find.byKey(ValueKey('settlement_partial_pay_${record.id}')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(SettlementPaymentSheet), findsOneWidget);
        expect(find.text('暂无分次记录，支持随时分笔更新'), findsOneWidget);

        // Quick ratio 25% -> 25.00, preview remaining ¥75.00.
        await tester.tap(find.byKey(const ValueKey('settlement_quick_pay_quarter')));
        await tester.pumpAndSettle();
        expect(find.text('操作后剩余 ¥75.00'), findsOneWidget);

        // Quick ratio 50% -> 50.00, preview remaining ¥50.00.
        await tester.tap(find.byKey(const ValueKey('settlement_quick_pay_half')));
        await tester.pumpAndSettle();
        expect(find.text('操作后剩余 ¥50.00'), findsOneWidget);

        // Over-remaining validation.
        await tester.enterText(
          find.byKey(const ValueKey('settlement_payment_amount_field')),
          '120',
        );
        await tester.pumpAndSettle();
        expect(find.text('本次金额不能大于剩余未结金额'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('settlement_payment_save_button')));
        await tester.pumpAndSettle();
        expect(find.byType(SettlementPaymentSheet), findsOneWidget);

        // Save 40.00 partial repayment.
        await tester.enterText(
          find.byKey(const ValueKey('settlement_payment_amount_field')),
          '40',
        );
        await tester.pumpAndSettle();
        expect(find.text('操作后剩余 ¥60.00'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('settlement_payment_save_button')));
        await tester.pumpAndSettle();
        expect(find.byType(SettlementPaymentSheet), findsNothing);
        expect(find.text('已记录 ¥40.00'), findsOneWidget);

        // Card updates to remaining ¥60.00 and shows partial badge.
        expect(find.text('部分已结'), findsOneWidget);
        expect(find.text('已结 ¥40.00 / 共 ¥100.00 · 剩 ¥60.00'), findsOneWidget);

        // Reopen sheet, tap "全部结清" -> preview auto-settle -> save!
        await tester.tap(
          find.byKey(ValueKey('settlement_partial_pay_${record.id}')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('settlement_quick_pay_all')));
        await tester.pumpAndSettle();
        expect(find.text('操作后自动结清'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('settlement_payment_save_button')));
        await tester.pumpAndSettle();

        final settled = await repo.getById(record.id);
        expect(settled!.status, SettlementStatus.settled);
        expect(settled.remainingAmount.amountMinor, 0);

        // Open history from settled card and delete latest ¥60 payment -> auto-reopens!
        await tester.tap(find.byKey(ValueKey('settlement_history_${record.id}')));
        await tester.pumpAndSettle();
        final payments = await repo.getPayments(record.id);
        expect(payments.length, 2);
        final latestPayment = payments.first;

        final deleteBtn = find.byKey(
          ValueKey('settlement_payment_delete_${latestPayment.id}'),
        );
        await tester.ensureVisible(deleteBtn);
        await tester.tap(deleteBtn);
        await tester.pumpAndSettle();
        expect(find.text('已撤回该笔记录'), findsOneWidget);

        final reopened = await repo.getById(record.id);
        expect(reopened!.status, SettlementStatus.open);
        expect(reopened.settledAmount.amountMinor, 4000);
        expect(reopened.remainingAmount.amountMinor, 6000);

        // Switch to Adjust Amounts tab: test validation & real-time edit.
        await tester.ensureVisible(
          find.byKey(const ValueKey('settlement_tab_adjust')),
        );
        await tester.tap(find.byKey(const ValueKey('settlement_tab_adjust')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey('settlement_adjust_total_field')),
          '80',
        );
        await tester.enterText(
          find.byKey(const ValueKey('settlement_adjust_settled_field')),
          '90',
        );
        await tester.pumpAndSettle();
        expect(find.text('已结金额不能大于总金额'), findsOneWidget);

        await tester.enterText(
          find.byKey(const ValueKey('settlement_adjust_settled_field')),
          '50',
        );
        await tester.pumpAndSettle();
        expect(find.text('操作后剩余 ¥30.00'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('settlement_adjust_save_button')));
        await tester.pumpAndSettle();
        expect(find.text('金额已实时更新'), findsOneWidget);

        final adjusted = await repo.getById(record.id);
        expect(adjusted!.amount.amountMinor, 8000);
        expect(adjusted.settledAmount.amountMinor, 5000);
        expect(adjusted.remainingAmount.amountMinor, 3000);
        expect(adjusted.status, SettlementStatus.open);

        await tester.pump(const Duration(seconds: 5));
        await _closeDbAndUnmount(tester, db, () => dbClosed = true);
      },
    );

    testWidgets(
      'QuickSettlementSheet edit mode exposes shortcut button to open SettlementPaymentSheet',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final record = await repo.add(
          SettlementDraft(
            kind: SettlementKind.lend,
            title: '垫付机票',
            amount: Money(amountMinor: 120000, currencyCode: 'CNY'),
            occurredAtUtc: DateTime.utc(2026, 12, 29),
          ),
        );

        await tester.pumpWidget(
          _wrapApp(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              settlementRepositoryProvider.overrideWithValue(repo),
            ],
            child: Scaffold(
              body: QuickSettlementSheet(editing: record),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final shortcutBtn = find.byKey(
          const ValueKey('settlement_open_payment_sheet_button'),
        );
        expect(shortcutBtn, findsOneWidget);
        await tester.ensureVisible(shortcutBtn);
        await tester.tap(shortcutBtn);
        await tester.pumpAndSettle();
        expect(find.byType(SettlementPaymentSheet), findsOneWidget);

        await _closeDbAndUnmount(tester, db, () => dbClosed = true);
      },
    );

    testWidgets(
      'ClaimsListScreen hero and SettlementPaymentSheet render with zero overflow at 2.0x text scale on 320dp narrow screen',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final record = await repo.add(
          SettlementDraft(
            kind: SettlementKind.reimburse,
            title: '超长出差报销事项测试零溢出标题文本',
            counterparty: '公司财务部门',
            amount: Money(amountMinor: 98765, currencyCode: 'CNY'),
            occurredAtUtc: DateTime.utc(2026, 12, 29),
          ),
        );
        await repo.recordPayment(
          settlementId: record.id,
          amount: Money(amountMinor: 20000, currencyCode: 'CNY'),
        );

        await tester.pumpWidget(
          _wrapApp(
            textScaler: const TextScaler.linear(2.0),
            themeMode: ThemeMode.dark,
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              settlementRepositoryProvider.overrideWithValue(repo),
              settlementClockProvider.overrideWithValue(
                () => DateTime.utc(2026, 12, 30),
              ),
            ],
            child: const Scaffold(
              body: ClaimsListScreen(embeddedInHub: true),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final partialBtn = find.byKey(
          ValueKey('settlement_partial_pay_${record.id}'),
        );
        await tester.scrollUntilVisible(
          partialBtn,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(partialBtn);
        await tester.pumpAndSettle();
        await tester.tap(partialBtn);
        await tester.pumpAndSettle();
        expect(find.byType(SettlementPaymentSheet), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pump(const Duration(seconds: 5));
        await _closeDbAndUnmount(tester, db, () => dbClosed = true);
      },
    );
  });
}
