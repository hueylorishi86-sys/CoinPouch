import 'package:flutter_test/flutter_test.dart';
import 'package:leakguard/app/l10n/app_localizations.dart';
import 'package:leakguard/app/theme/leakguard_theme.dart';
import 'package:leakguard/core/domain/domain.dart';
import 'package:leakguard/core/money/money.dart';
import 'package:leakguard/core/widgets/widgets.dart';
import 'package:leakguard/features/ledger/domain/radar_calendar_service.dart';
import 'package:leakguard/features/ledger/presentation/radar_calendar_view.dart';
import 'package:material_ui/material_ui.dart';

RadarCalendarMonth _buildSampleMonth() {
  final day10 = DateTime.utc(2026, 12, 10);
  final day11 = DateTime.utc(2026, 12, 11);

  final txLunchAmount = Money(amountMinor: 4250, currencyCode: 'CNY');
  final txIncomeAmount = Money(amountMinor: 50000, currencyCode: 'CNY');

  final txLunch = LedgerTransaction(
    id: 'tx-lunch',
    type: LedgerTransactionType.expense,
    amount: txLunchAmount,
    convertedAmount: txLunchAmount,
    exchangeRate: ExchangeRate.identity('CNY'),
    category: LedgerCategory.food,
    account: PaymentAccount.wechat,
    occurredAtUtc: day10,
    merchant: 'Blue Bottle Coffee',
    notes: 'Team catch-up',
    isReimbursable: false,
    createdAtUtc: day10,
    updatedAtUtc: day10,
  );
  final txIncome = LedgerTransaction(
    id: 'tx-bonus',
    type: LedgerTransactionType.income,
    amount: txIncomeAmount,
    convertedAmount: txIncomeAmount,
    exchangeRate: ExchangeRate.identity('CNY'),
    category: LedgerCategory.bonus,
    account: PaymentAccount.bankCard,
    occurredAtUtc: day10,
    merchant: 'Spot Bonus',
    notes: '',
    isReimbursable: false,
    createdAtUtc: day10,
    updatedAtUtc: day10,
  );

  final subEvent = CalendarSubEvent(
    subscriptionId: 'sub-icloud',
    name: 'iCloud+ 2TB',
    originalAmount: Money(amountMinor: 6800, currencyCode: 'CNY'),
    convertedAmount: Money(amountMinor: 6800, currencyCode: 'CNY'),
    dateUtc: day10,
    kind: CalendarSubMarkerKind.scheduled,
  );

  final claimEvent = CalendarClaimEvent(
    projectId: 'proj-shanghai',
    title: 'Shanghai Summit Trip',
    dateUtc: day10,
    kind: CalendarClaimMarkerKind.deadline,
    status: ProjectStatus.pending,
    amount: Money(amountMinor: 128000, currencyCode: 'CNY'),
  );

  final days = List<RadarCalendarDayCell>.generate(31, (index) {
    final dayNumber = index + 1;
    final dateUtc = DateTime.utc(2026, 12, dayNumber);
    if (dayNumber == 10) {
      return RadarCalendarDayCell(
        dateUtc: day10,
        dayOfMonth: 10,
        isToday: false,
        isFuture: false,
        grossExpense: txLunchAmount,
        personalNetExpense: txLunchAmount,
        income: txIncomeAmount,
        transactions: <LedgerTransaction>[txLunch, txIncome],
        subEvents: <CalendarSubEvent>[subEvent],
        claimEvents: <CalendarClaimEvent>[claimEvent],
        heatLevel: CalendarHeatLevel.safe,
      );
    }
    if (dayNumber == 11) {
      return RadarCalendarDayCell(
        dateUtc: day11,
        dayOfMonth: 11,
        isToday: true,
        isFuture: false,
        grossExpense: Money.zero('CNY'),
        personalNetExpense: Money.zero('CNY'),
        income: Money.zero('CNY'),
        transactions: const <LedgerTransaction>[],
        subEvents: const <CalendarSubEvent>[],
        claimEvents: const <CalendarClaimEvent>[],
        heatLevel: CalendarHeatLevel.noSpend,
      );
    }
    if (dayNumber == 9) {
      return RadarCalendarDayCell(
        dateUtc: dateUtc,
        dayOfMonth: dayNumber,
        isToday: false,
        isFuture: false,
        grossExpense: Money(amountMinor: 28000, currencyCode: 'CNY'),
        personalNetExpense: Money(amountMinor: 28000, currencyCode: 'CNY'),
        income: Money.zero('CNY'),
        transactions: const <LedgerTransaction>[],
        subEvents: const <CalendarSubEvent>[],
        claimEvents: const <CalendarClaimEvent>[],
        heatLevel: CalendarHeatLevel.overPace,
      );
    }
    if (dayNumber == 8) {
      return RadarCalendarDayCell(
        dateUtc: dateUtc,
        dayOfMonth: dayNumber,
        isToday: false,
        isFuture: false,
        grossExpense: Money(amountMinor: 12000, currencyCode: 'CNY'),
        personalNetExpense: Money(amountMinor: 12000, currencyCode: 'CNY'),
        income: Money.zero('CNY'),
        transactions: const <LedgerTransaction>[],
        subEvents: const <CalendarSubEvent>[],
        claimEvents: const <CalendarClaimEvent>[],
        heatLevel: CalendarHeatLevel.caution,
      );
    }
    if (dayNumber == 7) {
      return RadarCalendarDayCell(
        dateUtc: dateUtc,
        dayOfMonth: dayNumber,
        isToday: false,
        isFuture: false,
        grossExpense: Money.zero('CNY'),
        personalNetExpense: Money.zero('CNY'),
        income: Money(amountMinor: 20000, currencyCode: 'CNY'),
        transactions: const <LedgerTransaction>[],
        subEvents: const <CalendarSubEvent>[],
        claimEvents: const <CalendarClaimEvent>[],
        heatLevel: CalendarHeatLevel.noSpend,
      );
    }
    final isFuture = dayNumber > 11;
    return RadarCalendarDayCell(
      dateUtc: dateUtc,
      dayOfMonth: dayNumber,
      isToday: false,
      isFuture: isFuture,
      grossExpense: Money.zero('CNY'),
      personalNetExpense: Money.zero('CNY'),
      income: Money.zero('CNY'),
      transactions: const <LedgerTransaction>[],
      subEvents: const <CalendarSubEvent>[],
      claimEvents: const <CalendarClaimEvent>[],
      heatLevel: isFuture ? CalendarHeatLevel.future : CalendarHeatLevel.noSpend,
    );
  });

  return RadarCalendarMonth(
    year: 2026,
    month: 12,
    displayCurrency: 'CNY',
    leadingEmptySlots: DateTime.utc(2026, 12, 1).weekday - 1,
    days: days,
    dailyBaseline: Money(amountMinor: 10000, currencyCode: 'CNY'),
    hasBudgetBaseline: true,
    elapsedDaysCount: 11,
    noSpendDaysCount: 8,
    safeDaysCount: 9,
    overPaceDaysCount: 1,
    currentSafeStreakDays: 2,
    longestSafeStreakDays: 7,
    subscriptionEventCount: 1,
    claimEventCount: 1,
  );
}

Widget _wrapCalendarApp({
  required Widget child,
  ThemeData? theme,
  double width = 390,
  double height = 844,
  double textScale = 1.0,
  Locale locale = const Locale('en'),
}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: theme ?? LeakGuardTheme.light,
    builder: (context, home) {
      final base = MediaQuery.of(context);
      return MediaQuery(
        data: base.copyWith(
          size: Size(width, height),
          textScaler: TextScaler.linear(textScale),
        ),
        child: home ?? const SizedBox.shrink(),
      );
    },
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: child,
      ),
    ),
  );
}

void main() {
  group('RadarCalendarView', () {
    testWidgets(
      'renders streak strip, legend, Monday-first grid without BackdropFilter in cells, opens frosted day sheet and backfills exact UTC date',
      (tester) async {
        DateTime? backfilledDate;
        LedgerTransaction? tappedTx;
        String? openedProjectId;
        String? openedSubId;

        final month = _buildSampleMonth();

        await tester.pumpWidget(
          _wrapCalendarApp(
            child: RadarCalendarView(
              month: month,
              onBackfillDate: (date) => backfilledDate = date,
              onTapTransaction: (tx) => tappedTx = tx,
              onOpenProject: (id) => openedProjectId = id,
              onOpenSubscription: (id) => openedSubId = id,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Top safe-streak summary strip & dual-color intensity legend copy.
        expect(find.text('9 safe days'), findsOneWidget);
        expect(find.text('8 no-spend'), findsOneWidget);
        expect(find.text('2-day streak'), findsOneWidget);
        expect(
          find.byKey(const Key('flow_calendar_expense_legend')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('flow_calendar_income_legend')),
          findsOneWidget,
        );
        expect(find.text('Expense light→deep'), findsOneWidget);
        expect(find.text('Income light→deep'), findsOneWidget);
        expect(find.text('Sub due'), findsOneWidget);
        expect(find.text('Claim'), findsOneWidget);

        // Dual-color intensity cells:
        // Day 7 = income-only (+¥200), Day 8 = lighter expense (-¥120),
        // Day 9 = peak expense (-¥280), Day 10 = dual income & expense.
        expect(find.text('+¥200'), findsOneWidget);
        expect(find.text('-¥120'), findsOneWidget);
        expect(find.text('-¥280'), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('flow_calendar_dual_10')),
          findsOneWidget,
        );
        expect(find.text('+¥500'), findsOneWidget);
        expect(find.text('-¥42'), findsOneWidget);

        final day8Mat = tester.widget<Material>(
          find.byKey(const ValueKey<String>('radar_calendar_day_8')),
        );
        final day9Mat = tester.widget<Material>(
          find.byKey(const ValueKey<String>('radar_calendar_day_9')),
        );
        expect(day9Mat.color!.a, greaterThan(day8Mat.color!.a));

        // Monday-first weekday headers.
        expect(find.text('Mon'), findsOneWidget);
        expect(find.text('Sun'), findsOneWidget);

        // Impeller 120fps rule: zero BackdropFilter inside calendar grid!
        expect(
          find.descendant(
            of: find.byType(RadarCalendarView),
            matching: find.byType(BackdropFilter),
          ),
          findsNothing,
        );

        // Tap day 10 (has transactions, subscription event & claim event).
        await tester.tap(find.byKey(const ValueKey<String>('radar_calendar_day_10')));
        await tester.pumpAndSettle();

        // Frosted sheet opens with GlassSurface(variant: GlassSurfaceVariant.sheet)
        // and displays Day Net metric alongside expense & income.
        final sheetGlass = tester.widget<GlassSurface>(find.byType(GlassSurface));
        expect(sheetGlass.variant, GlassSurfaceVariant.sheet);
        expect(find.text('Day Net'), findsOneWidget);

        expect(find.text('Subscriptions on This Day'), findsOneWidget);
        expect(find.text('iCloud+ 2TB'), findsOneWidget);
        expect(find.text('Claim Milestones'), findsOneWidget);
        expect(find.text('Shanghai Summit Trip'), findsOneWidget);
        expect(find.text('Ledger Entries (2)'), findsOneWidget);
        expect(find.text('Blue Bottle Coffee'), findsOneWidget);
        expect(find.text('Spot Bonus'), findsOneWidget);

        // Tap Backfill This Day CTA -> closes sheet & calls onBackfillDate with exact UTC date.
        final backfillBtn = find.byKey(const Key('radar_calendar_backfill_button'));
        expect(backfillBtn, findsOneWidget);
        await tester.tap(backfillBtn);
        await tester.pumpAndSettle();

        expect(backfilledDate, DateTime.utc(2026, 12, 10));
        expect(find.byKey(const Key('radar_calendar_backfill_button')), findsNothing);

        // Re-open day 10 and verify subscription/claim/tx tap callbacks.
        await tester.tap(find.byKey(const ValueKey<String>('radar_calendar_day_10')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('iCloud+ 2TB'));
        await tester.pumpAndSettle();
        expect(openedSubId, 'sub-icloud');

        await tester.tap(find.byKey(const ValueKey<String>('radar_calendar_day_10')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Shanghai Summit Trip'));
        await tester.pumpAndSettle();
        expect(openedProjectId, 'proj-shanghai');

        await tester.tap(find.byKey(const ValueKey<String>('radar_calendar_day_10')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Blue Bottle Coffee'));
        await tester.pumpAndSettle();
        expect(tappedTx?.id, 'tx-lunch');

        // Tap empty day 11 (today) -> shows friendly empty state + Today badge.
        await tester.tap(find.byKey(const ValueKey<String>('radar_calendar_day_11')));
        await tester.pumpAndSettle();
        expect(find.text('Today'), findsOneWidget);
        expect(find.text('No entries on this day'), findsOneWidget);
        await tester.tap(find.byKey(const Key('radar_calendar_backfill_button')));
        await tester.pumpAndSettle();
        expect(backfilledDate, DateTime.utc(2026, 12, 11));
      },
    );

    testWidgets(
      'renders cleanly in Light and Dark themes at 360dp + 2.0x text scale with zero overflow',
      (tester) async {
        final month = _buildSampleMonth();

        for (final theme in <ThemeData>[LeakGuardTheme.light, LeakGuardTheme.dark]) {
          tester.view.physicalSize = const Size(360, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(
            _wrapCalendarApp(
              theme: theme,
              width: 360,
              height: 800,
              textScale: 2.0,
              child: RadarCalendarView(
                month: month,
                onBackfillDate: (_) {},
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Also verify frosted day sheet renders with zero overflow at 360dp + 2.0x.
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('radar_calendar_day_10')),
          );
          await tester.tap(find.byKey(const ValueKey<String>('radar_calendar_day_10')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await tester.tap(find.byKey(const Key('radar_calendar_backfill_button')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
