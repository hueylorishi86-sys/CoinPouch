import 'dart:typed_data';

import 'package:coinpouch/app/l10n/app_localizations.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/features/dashboard/presentation/coinpouch_shield_screen.dart';
import 'package:coinpouch/features/dashboard/presentation/thermal_receipt_sheet.dart';
import 'package:coinpouch/features/ledger/data/monthly_goals_provider.dart';
import 'package:coinpouch/features/ledger/data/v3_insights_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

CoinPouchShieldSummary _buildSampleShieldSummary() {
  final receipt = ThermalReceiptSnapshot(
    year: 2026,
    month: 12,
    displayCurrency: 'CNY',
    personalNetExpense: Money(amountMinor: 245600, currencyCode: 'CNY'),
    totalIncome: Money(amountMinor: 1200000, currencyCode: 'CNY'),
    monthClaimsRecovered: Money(amountMinor: 185000, currencyCode: 'CNY'),
    annualizedSubsSaved: Money(amountMinor: 81600, currencyCode: 'CNY'),
    safeDaysCount: 19,
    elapsedDaysCount: 24,
    topCategory: LedgerCategory.food,
    topCategoryAmount: Money(amountMinor: 92000, currencyCode: 'CNY'),
    totalValueRescued: Money(amountMinor: 391600, currencyCode: 'CNY'),
    grade: GuardRatingGrade.master,
    transactionCount: 18,
    receiptSerial: 'LG-202612-0042',
    monthReimbursedCount: 2,
  );

  return CoinPouchShieldSummary(
    displayCurrency: 'CNY',
    claimsRecoveredTotal: Money(amountMinor: 185000, currencyCode: 'CNY'),
    reimbursedProjectCount: 2,
    cancelledSubsAnnualSaved: Money(amountMinor: 81600, currencyCode: 'CNY'),
    cancelledSubCount: 2,
    cancelledTrialCount: 1,
    currentMonthBudgetRemaining: Money(amountMinor: 125000, currencyCode: 'CNY'),
    totalValueRescued: Money(amountMinor: 391600, currencyCode: 'CNY'),
    currentSafeStreakDays: 5,
    longestSafeStreakDays: 7,
    badges: const <GuardBadgeStatus>[
      GuardBadgeStatus(
        id: GuardBadgeId.trialSlayer,
        unlocked: true,
        currentProgress: 1,
        targetProgress: 1,
      ),
      GuardBadgeStatus(
        id: GuardBadgeId.ghostHunter,
        unlocked: true,
        currentProgress: 1,
        targetProgress: 1,
      ),
      GuardBadgeStatus(
        id: GuardBadgeId.onTimeClaimer,
        unlocked: true,
        currentProgress: 1,
        targetProgress: 1,
      ),
      GuardBadgeStatus(
        id: GuardBadgeId.sevenDayGuardian,
        unlocked: true,
        currentProgress: 7,
        targetProgress: 7,
      ),
      GuardBadgeStatus(
        id: GuardBadgeId.billDetective,
        unlocked: false,
        currentProgress: 0,
        targetProgress: 1,
      ),
      GuardBadgeStatus(
        id: GuardBadgeId.ledgerStarter,
        unlocked: false,
        currentProgress: 6,
        targetProgress: 10,
      ),
    ],
    unlockedBadgeCount: 4,
    grade: GuardRatingGrade.master,
    monthlyReceipt: receipt,
  );
}

MonthlyGoalsSummary _buildSampleGoalsSummary() {
  const defs = kDefaultMonthlyGoalDefinitions;
  return MonthlyGoalsSummary(
    year: 2026,
    month: 12,
    goals: <MonthlyGoalProgress>[
      MonthlyGoalProgress(
        definition: defs[0],
        currentValue: 14,
        targetValue: 20,
        remainingValue: 6,
        progressBps: 7000,
        isCompleted: false,
      ),
      MonthlyGoalProgress(
        definition: defs[1],
        currentValue: 7,
        targetValue: 7,
        remainingValue: 0,
        progressBps: 10000,
        isCompleted: true,
      ),
      MonthlyGoalProgress(
        definition: defs[2],
        currentValue: 1,
        targetValue: 1,
        remainingValue: 0,
        progressBps: 10000,
        isCompleted: true,
      ),
      MonthlyGoalProgress(
        definition: defs[3],
        currentValue: 2,
        targetValue: 3,
        remainingValue: 1,
        progressBps: 6666,
        isCompleted: false,
      ),
    ],
    completedCount: 2,
    totalCount: 4,
    overallProgressBps: 8416,
    isMonthSettled: false,
    daysRemainingInMonth: 7,
  );
}

Widget _wrapShieldApp({
  required CoinPouchShieldSummary summary,
  MonthlyGoalsSummary? goalsSummary,
  ReceiptImageShareHandler? shareHandler,
  ThemeData? theme,
  double width = 390,
  double height = 844,
  double textScale = 1.0,
  Locale locale = const Locale('en'),
}) {
  const period = (year: 2026, month: 12);
  final resolvedGoals = goalsSummary ?? _buildSampleGoalsSummary();

  return ProviderScope(
    retry: (_, _) => null,
    overrides: [
      coinPouchShieldSummaryProvider(period).overrideWithValue(
        AsyncValue<CoinPouchShieldSummary>.data(summary),
      ),
      currentMonthShieldSummaryProvider.overrideWithValue(
        AsyncValue<CoinPouchShieldSummary>.data(summary),
      ),
      monthlyGoalConfigStorageProvider.overrideWithValue(
        InMemoryMonthlyGoalConfigStorage(),
      ),
      monthlyGoalsSummaryProvider(period).overrideWithValue(
        AsyncValue<MonthlyGoalsSummary>.data(resolvedGoals),
      ),
      currentMonthGoalsSummaryProvider.overrideWithValue(
        AsyncValue<MonthlyGoalsSummary>.data(resolvedGoals),
      ),
      if (shareHandler != null)
        receiptImageShareHandlerProvider.overrideWithValue(shareHandler),
    ],
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: theme ?? CoinPouchTheme.light,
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
      home: const CoinPouchShieldScreen(
        initialYear: 2026,
        initialMonth: 12,
      ),
    ),
  );
}

void main() {
  group('CoinPouchShieldScreen & ThermalReceiptSheet', () {
    testWidgets(
      'displays total rescued, 3 metric pills, monthly goals, masks amounts on receipt toggle, and exports valid PNG bytes',
      (tester) async {
        final summary = _buildSampleShieldSummary();
        Uint8List? capturedBytes;
        String? capturedFilename;
        String? capturedSubject;

        await tester.pumpWidget(
          _wrapShieldApp(
            summary: summary,
            shareHandler: ({
              required Uint8List pngBytes,
              required String filename,
              required String subject,
            }) async {
              capturedBytes = pngBytes;
              capturedFilename = filename;
              capturedSubject = subject;
            },
          ),
        );
        await tester.pumpAndSettle();

        // AppBar title, rolling total, grade badge, and 3 metric pills.
        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.text('Monthly Goals'),
          ),
          findsOneWidget,
        );
        expect(find.byKey(const Key('shield_total_rescued_amount')), findsOneWidget);
        expect(find.textContaining('3,916.00'), findsWidgets);
        expect(find.text('S · Vault Guardian'), findsWidgets);
        expect(find.text('Claims Recovered'), findsOneWidget);
        expect(find.text('Cancelled Subs Saved'), findsOneWidget);
        expect(find.text('Budget Remaining'), findsOneWidget);

        // Monthly goals section (2 completed + 2 in progress, zero-penalty reset).
        expect(find.text('2/4'), findsOneWidget);
        expect(find.text('Customize'), findsOneWidget);
        expect(
          find.text('Settles month-end · Resets next month · Zero penalty'),
          findsOneWidget,
        );
        expect(find.text('Log expenses on 20 days'), findsOneWidget);
        expect(find.text('7-day under-budget streak'), findsOneWidget);
        expect(find.text('Complete 1 encrypted backup'), findsOneWidget);
        expect(find.text('Make 3 piggy bank deposits'), findsOneWidget);
        expect(find.text('6d left'), findsOneWidget);
        expect(find.text('1 left'), findsOneWidget);
        expect(find.text('14/20'), findsOneWidget);
        expect(find.text('7/7'), findsOneWidget);
        expect(find.text('1/1'), findsOneWidget);
        expect(find.text('2/3'), findsOneWidget);
        expect(find.text('Completed'), findsWidgets);

        // Open Monthly Thermal Receipt sheet.
        await tester.tap(find.byKey(const Key('shield_open_receipt_button')));
        await tester.pumpAndSettle();

        expect(find.text('COINPOUCH · LOCAL ENCRYPTED RECEIPT'), findsWidgets);
        expect(find.text('LG-202612-0042'), findsWidgets);
        expect(find.text('19/24 days'), findsWidgets);
        expect(find.text('Food'), findsWidgets);

        // Locate the ThermalReceiptCard inside the modal sheet (last in tree).
        final modalReceiptFinder = find.byType(ThermalReceiptCard).last;
        expect(
          find.descendant(of: modalReceiptFinder, matching: find.textContaining('2,456.00')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: modalReceiptFinder, matching: find.text('••••')),
          findsNothing,
        );

        // Toggle privacy mask -> hides all amounts on the modal receipt card.
        await tester.tap(find.byKey(const Key('receipt_mask_toggle')));
        await tester.pumpAndSettle();

        expect(
          find.descendant(of: modalReceiptFinder, matching: find.textContaining('2,456.00')),
          findsNothing,
        );
        expect(
          find.descendant(of: modalReceiptFinder, matching: find.text('••••')),
          findsWidgets,
        );

        // Tap Share Receipt Image -> captures PNG via RenderRepaintBoundary.toImage.
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const Key('receipt_share_button')));
          // Allow Skia/Impeller rasterization and PNG encoding to finish.
          for (var i = 0; i < 40 && capturedBytes == null; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 25));
          }
        });
        await tester.pumpAndSettle();

        expect(capturedBytes, isNotNull);
        expect(capturedBytes!.length, greaterThan(100));
        // Verify PNG magic signature: 89 50 4E 47
        expect(capturedBytes!.sublist(0, 4), <int>[0x89, 0x50, 0x4E, 0x47]);
        expect(capturedFilename, 'coinpouch_receipt_2026-12.png');
        expect(capturedSubject, 'CoinPouch Monthly Receipt (2026-12)');
      },
    );

    testWidgets(
      'shows error SnackBar gracefully when share handler fails',
      (tester) async {
        final summary = _buildSampleShieldSummary();
        var threw = false;

        await tester.pumpWidget(
          _wrapShieldApp(
            summary: summary,
            shareHandler: ({
              required Uint8List pngBytes,
              required String filename,
              required String subject,
            }) async {
              threw = true;
              throw StateError('Disk full');
            },
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('shield_open_receipt_button')));
        await tester.pumpAndSettle();

        await tester.runAsync(() async {
          await tester.tap(find.byKey(const Key('receipt_share_button')));
          for (var i = 0; i < 40 && !threw; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 25));
          }
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pumpAndSettle();

        expect(threw, isTrue);
        expect(
          find.text('Could not export receipt image. Please try again.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'renders cleanly in Light and Dark themes at 360dp + 2.0x text scale with zero overflow',
      (tester) async {
        final summary = _buildSampleShieldSummary();

        for (final theme in <ThemeData>[CoinPouchTheme.light, CoinPouchTheme.dark]) {
          tester.view.physicalSize = const Size(360, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(
            _wrapShieldApp(
              summary: summary,
              theme: theme,
              width: 360,
              height: 800,
              textScale: 2.0,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Open receipt sheet and verify zero overflow at 360dp + 2.0x.
          await tester.ensureVisible(
            find.byKey(const Key('shield_open_receipt_button')),
          );
          await tester.tap(find.byKey(const Key('shield_open_receipt_button')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Toggle privacy mask inside sheet at 2.0x scale.
          await tester.tap(find.byKey(const Key('receipt_mask_toggle')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Close sheet cleanly before next theme pass.
          await tester.tap(find.byTooltip('Close'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
