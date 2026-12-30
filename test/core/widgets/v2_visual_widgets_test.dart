import 'package:flutter_test/flutter_test.dart';
import 'package:leakguard/app/l10n/app_localizations.dart';
import 'package:leakguard/app/theme/leakguard_theme.dart';
import 'package:leakguard/core/money/money.dart';
import 'package:leakguard/core/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrapTestApp({
  required Widget child,
  ThemeData? theme,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  double width = 360,
  double height = 800,
}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: theme ?? LeakGuardTheme.light,
    home: MediaQuery(
      data: MediaQueryData(
        size: Size(width, height),
        textScaler: TextScaler.linear(textScale),
      ),
      child: Scaffold(
        body: SizedBox(
          width: width,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: child,
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('Theme v2 extensions & bilingual l10n', () {
    test('registers LeakGuardHeroTokens and all 29 LeakGuardCategoryColors in Light & Dark', () {
      for (final theme in <ThemeData>[LeakGuardTheme.light, LeakGuardTheme.dark]) {
        final isDark = theme.brightness == Brightness.dark;
        expect(
          theme.colorScheme.surface,
          isDark ? const Color(0xFF0B1220) : const Color(0xFFF4F7FB),
        );
        expect(
          theme.colorScheme.surfaceContainer,
          isDark ? const Color(0xFF141E33) : const Color(0xFFE6ECF5),
        );

        final hero = theme.extension<LeakGuardHeroTokens>();
        expect(hero, isNotNull);
        expect(hero!.cashflowGradientColors.length, 3);
        expect(hero.subscriptionGradientColors.length, 3);
        expect(hero.cardShadows, isNotEmpty);
        expect(hero.heroShadows, isNotEmpty);

        final categories = theme.extension<LeakGuardCategoryColors>();
        expect(categories, isNotNull);
        expect(LeakGuardCategoryColors.allCategoryKeys.length, 29);
        expect(categories!.asCanonicalMap.length, 29);

        for (final key in LeakGuardCategoryColors.allCategoryKeys) {
          final token = categories.forDbValue(key);
          expect(token.background, isNot(equals(token.foreground)));
          expect(token.icon, isA<IconData>());
        }

        // Spec aliases + Claims + Subscriptions + v3 category keys all resolve cleanly.
        for (final alias in const <String>[
          'transfer',
          'daily',
          'service',
          'consumption',
          'telecom',
          'red_packet',
          'invest_expense',
          'repayment',
          'beauty',
          'parenting',
          'pets',
          'clothing',
          'reimbursement',
          'partTime',
          'meal',
          'lodging',
          'office',
          'ai',
          'streaming',
          'cloud',
          'productivity',
          'music',
          'fitness',
          'reading',
          'unknown_fallback',
        ]) {
          final token = categories.forDbValue(alias);
          expect(token.icon, isA<IconData>());
          expect(LeakGuardCategoryColors.iconForDbValue(alias), isA<IconData>());
        }
      }

      // Verify ThemeExtension lerp transitions smoothly between Light & Dark.
      final midHero = LeakGuardHeroTokens.light.lerp(LeakGuardHeroTokens.dark, 0.5);
      expect(midHero.cashflowGradientColors.length, 3);
      final midCats = LeakGuardCategoryColors.light.lerp(LeakGuardCategoryColors.dark, 0.5);
      expect(midCats.food.icon, Icons.restaurant_rounded);
    });

    testWidgets('resolves new V2 EN & ZH localization keys with typed placeholders', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapTestApp(
          locale: const Locale('zh'),
          child: Builder(
            builder: (context) {
              final l10n = AppLocalizations.of(context)!;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(l10n.modeLedger),
                  Text(l10n.modeClaims),
                  Text(l10n.ledgerPersonalSpend),
                  Text(l10n.budgetDailySafeSpend('¥128.00')),
                  Text(l10n.chartDailyAverage('¥95.00')),
                  Text(l10n.subLedgerDueBannerTitle(3)),
                  Text(l10n.settingsGroupWorkspace),
                ],
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('日常记账'), findsOneWidget);
      expect(find.text('报销借还'), findsOneWidget);
      expect(find.text('个人净支出'), findsOneWidget);
      expect(find.text('日均可用 ¥128.00/天'), findsOneWidget);
      expect(find.text('日均 ¥95.00'), findsOneWidget);
      expect(find.text('3 笔到期订阅待记入账本'), findsOneWidget);
      expect(find.text('账本与预算'), findsOneWidget);
    });
  });

  group('ElevatedSurfaceCard, GradientHeroCard & CategorySquircle', () {
    testWidgets('renders ElevatedSurfaceCard, MetricHeroCard, and EmptyStateCard in Light & Dark at 360dp', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var cardTapped = false;
      for (final theme in <ThemeData>[LeakGuardTheme.light, LeakGuardTheme.dark]) {
        cardTapped = false;
        await tester.pumpWidget(
          _wrapTestApp(
            theme: theme,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                ElevatedSurfaceCard(
                  onTap: () => cardTapped = true,
                  padding: const EdgeInsets.all(16),
                  child: const Text('Elevated Body'),
                ),
                const SizedBox(height: 12),
                MetricHeroCard(
                  title: 'Pending Reimbursements',
                  amount: Money(amountMinor: 186000, currencyCode: 'CNY'),
                  subtitle: '2 active projects',
                  icon: Icons.receipt_long_rounded,
                  secondaryFootnote: 'Due in 3d',
                ),
                const SizedBox(height: 12),
                EmptyStateCard(
                  icon: Icons.account_balance_wallet_rounded,
                  title: 'No entries yet',
                  description: 'Log your first expense in 3 seconds.',
                  primaryActionLabel: 'Log Entry',
                  onPrimaryAction: () {},
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Elevated Body'));
        await tester.pump();
        expect(cardTapped, isTrue);
      }
    });

    testWidgets('renders GradientHeroCard variants, HeroMetricPill, and HeroBudgetProgressBar cleanly on 360dp & 2.0x text', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var pillTapped = false;
      for (final theme in <ThemeData>[LeakGuardTheme.light, LeakGuardTheme.dark]) {
        await tester.pumpWidget(
          _wrapTestApp(
            theme: theme,
            textScale: 2.0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                GradientHeroCard(
                  variant: GradientHeroVariant.cashflow,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      MoneyText(
                        Money(amountMinor: 324050, currencyCode: 'CNY'),
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                        scaleDown: true,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          HeroMetricPill(
                            label: 'Income',
                            amount: Money(amountMinor: 1280000, currencyCode: 'CNY'),
                            forcePlusSign: true,
                          ),
                          HeroMetricPill(
                            label: 'Reimb. Excl.',
                            amount: Money(amountMinor: 186000, currencyCode: 'CNY'),
                            trailingIcon: Icons.chevron_right_rounded,
                            onTap: () => pillTapped = true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const HeroBudgetProgressBar(consumedBps: 6500),
                      const SizedBox(height: 6),
                      const HeroBudgetProgressBar(consumedBps: 8800),
                      const SizedBox(height: 6),
                      const HeroBudgetProgressBar(consumedBps: 11200),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const GradientHeroCard(
                  variant: GradientHeroVariant.subscription,
                  child: HeroMetricPill(
                    label: 'Fixed Share',
                    valueText: '13.1%',
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(RepaintBoundary), findsWidgets);
        await tester.tap(find.text('Reimb. Excl.'));
        await tester.pump();
        expect(pillTapped, isTrue);
      }
    });

    testWidgets('renders CategorySquircle across sizes, selection states, and keys', (
      tester,
    ) async {
      for (final theme in <ThemeData>[LeakGuardTheme.light, LeakGuardTheme.dark]) {
        await tester.pumpWidget(
          _wrapTestApp(
            theme: theme,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                const CategorySquircle.byKey(
                  categoryKey: 'food',
                  size: CategorySquircleSize.compact,
                ),
                const CategorySquircle.byKey(
                  categoryKey: 'transport',
                  size: CategorySquircleSize.standard,
                  selected: true,
                ),
                const CategorySquircle.byKey(
                  categoryKey: 'subscription',
                  size: CategorySquircleSize.picker,
                  semanticLabel: 'Subscriptions',
                ),
                CategorySquircle(
                  token: theme.categoryColors.salary,
                  size: CategorySquircleSize.standard,
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byIcon(Icons.restaurant_rounded), findsOneWidget);
        expect(find.byIcon(Icons.directions_car_rounded), findsOneWidget);
        expect(find.byIcon(Icons.autorenew_rounded), findsOneWidget);
        expect(find.byIcon(Icons.account_balance_wallet_rounded), findsOneWidget);
      }
    });
  });

  group('Pure-Flutter CustomPainter Charts', () {
    testWidgets('CategoryDonutChart renders empty state cleanly with zero exceptions', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapTestApp(
          child: ElevatedSurfaceCard(
            padding: const EdgeInsets.all(16),
            child: CategoryDonutChart(
              slices: const <DonutSliceData>[],
              totalAmount: Money.zero('CNY'),
              centerLabel: 'Monthly Spend',
              emptyMessage: 'Add entries this month to see charts.',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Monthly Spend'), findsOneWidget);
      expect(find.text('Add entries this month to see charts.'), findsOneWidget);
    });

    testWidgets('CategoryDonutChart handles multi-slice polar tap, legend tap, and 360dp Light/Dark', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      expect(formatBasisPointsPercent(2840), '28.4%');
      expect(formatBasisPointsPercent(10000), '100.0%');
      expect(formatBasisPointsPercent(335), '3.4%');

      for (final theme in <ThemeData>[LeakGuardTheme.light, LeakGuardTheme.dark]) {
        final catColors = theme.categoryColors;
        String? lastSelected;
        final slices = <DonutSliceData>[
          DonutSliceData(
            key: 'food',
            label: 'Food',
            amount: Money(amountMinor: 50000, currencyCode: 'CNY'),
            shareBps: 5000,
            color: catColors.food.chart,
            categoryToken: catColors.food,
            entryCount: 12,
          ),
          DonutSliceData(
            key: 'transport',
            label: 'Transport',
            amount: Money(amountMinor: 30000, currencyCode: 'CNY'),
            shareBps: 3000,
            color: catColors.transport.chart,
            categoryToken: catColors.transport,
            entryCount: 6,
          ),
          DonutSliceData(
            key: 'subscription',
            label: 'Subscriptions',
            amount: Money(amountMinor: 20000, currencyCode: 'CNY'),
            shareBps: 2000,
            color: catColors.subscription.chart,
            categoryToken: catColors.subscription,
            entryCount: 3,
          ),
        ];

        await tester.pumpWidget(
          _wrapTestApp(
            theme: theme,
            child: Column(
              children: <Widget>[
                ElevatedSurfaceCard(
                  padding: const EdgeInsets.all(16),
                  child: CategoryDonutChart(
                    key: ValueKey<Brightness>(theme.brightness),
                    slices: slices,
                    totalAmount: Money(amountMinor: 100000, currencyCode: 'CNY'),
                    centerLabel: 'Monthly Spend',
                    emptyMessage: 'Empty',
                    entryCountFormatter: (count) => '$count entries',
                    onSliceSelected: (key) => lastSelected = key,
                  ),
                ),
                const SizedBox(height: 12),
                MiniCategoryRing(slices: slices),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Monthly Spend'), findsOneWidget);
        expect(find.text('50.0%'), findsOneWidget);
        expect(find.text('30.0%'), findsOneWidget);
        expect(find.text('20.0%'), findsOneWidget);

        // Verify v3 enlarged colorful gapless defaults (chartSize=248, tonalSeedColor=null).
        final chartWidget = tester.widget<CategoryDonutChart>(
          find.byType(CategoryDonutChart),
        );
        expect(chartWidget.chartSize, 248);
        expect(chartWidget.tonalSeedColor, isNull);

        // Polar tap on the right half of the enlarged 248dp donut ring (3 o'clock -> inside 50% first slice).
        final ringFinder = find.byType(CategoryDonutChart);
        final topLeft = tester.getTopLeft(ringFinder);
        final chartWidth = tester.getSize(ringFinder).width;
        final ringCenter = Offset(topLeft.dx + chartWidth / 2, topLeft.dy + 124);
        await tester.tapAt(Offset(ringCenter.dx + 92, ringCenter.dy));
        await tester.pumpAndSettle();
        expect(lastSelected, 'food');

        // Tap legend row for 'Transport' -> switches selection to 'transport'.
        await tester.tap(find.text('Transport'));
        await tester.pumpAndSettle();
        expect(lastSelected, 'transport');
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('DailySpendingBarChart renders empty & multi-day tap interaction on 360dp Light/Dark', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      // 1. Empty state
      await tester.pumpWidget(
        _wrapTestApp(
          child: ElevatedSurfaceCard(
            padding: const EdgeInsets.all(16),
            child: DailySpendingBarChart(
              bars: const <DailyBarData>[],
              dailyAverage: Money.zero('CNY'),
              title: 'Daily Spending Trend',
              averageLabel: 'Avg ¥0.00/d',
              emptyMessage: 'No daily spend yet.',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('No daily spend yet.'), findsOneWidget);

      // 2. Multi-day interactive chart across Light & Dark
      final bars = List<DailyBarData>.generate(15, (index) {
        final day = index + 1;
        final minor = day % 3 == 0 ? 0 : (day * 2500);
        return DailyBarData(
          dayNumber: day,
          dateLabel: 'Dec $day',
          amount: Money(amountMinor: minor, currencyCode: 'CNY'),
          entryCount: minor > 0 ? 2 : 0,
          isToday: day == 15,
        );
      });

      for (final theme in <ThemeData>[LeakGuardTheme.light, LeakGuardTheme.dark]) {
        int? selectedIdx;
        await tester.pumpWidget(
          _wrapTestApp(
            theme: theme,
            child: ElevatedSurfaceCard(
              padding: const EdgeInsets.all(16),
              child: DailySpendingBarChart(
                bars: bars,
                dailyAverage: Money(amountMinor: 12000, currencyCode: 'CNY'),
                title: 'Daily Spending Trend',
                averageLabel: 'Avg ¥120.00/d',
                emptyMessage: 'No daily spend yet.',
                tooltipFormatter: (bar) =>
                    '${bar.dateLabel} · ${bar.amount.format()} (${bar.entryCount})',
                onBarSelected: (index) => selectedIdx = index,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Avg ¥120.00/d'), findsOneWidget);

        // Tap inside the bar plot region to select a day and render tooltip callout.
        final chartRect = tester.getRect(find.byType(DailySpendingBarChart));
        await tester.tapAt(Offset(chartRect.left + 80, chartRect.bottom - 50));
        await tester.pumpAndSettle();
        expect(selectedIdx, isNotNull);
        expect(find.textContaining('Dec '), findsOneWidget);

        // Tapping same point again toggles selection back to default average pill.
        await tester.tapAt(Offset(chartRect.left + 80, chartRect.bottom - 50));
        await tester.pumpAndSettle();
        expect(selectedIdx, isNull);
        expect(find.text('Avg ¥120.00/d'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('SevenDaySparkline renders empty, zero, and active week on narrow 160dp & 360dp Light/Dark', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final points = <SparklinePoint>[
        SparklinePoint(label: 'M', amount: Money(amountMinor: 4200, currencyCode: 'CNY')),
        SparklinePoint(label: 'T', amount: Money(amountMinor: 12800, currencyCode: 'CNY')),
        SparklinePoint(label: 'W', amount: Money.zero('CNY')),
        SparklinePoint(label: 'T', amount: Money(amountMinor: 8600, currencyCode: 'CNY')),
        SparklinePoint(label: 'F', amount: Money(amountMinor: 19500, currencyCode: 'CNY')),
        SparklinePoint(label: 'S', amount: Money(amountMinor: 6100, currencyCode: 'CNY')),
        SparklinePoint(
          label: 'S',
          amount: Money(amountMinor: 15000, currencyCode: 'CNY'),
          isToday: true,
        ),
      ];

      for (final theme in <ThemeData>[LeakGuardTheme.light, LeakGuardTheme.dark]) {
        await tester.pumpWidget(
          _wrapTestApp(
            theme: theme,
            child: Column(
              children: <Widget>[
                ElevatedSurfaceCard(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        flex: 6,
                        child: SevenDaySparkline(
                          points: points,
                          semanticLabel: '7-day spending trend',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 4,
                        child: MiniCategoryRing(
                          slices: <DonutSliceData>[
                            DonutSliceData(
                              key: 'food',
                              label: 'Food',
                              amount: Money(amountMinor: 66200, currencyCode: 'CNY'),
                              shareBps: 10000,
                              color: theme.categoryColors.food.chart,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const SevenDaySparkline(
                  points: <SparklinePoint>[],
                  emptyLabel: 'No spend in last 7 days',
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('No spend in last 7 days'), findsOneWidget);
      }
    });

    testWidgets('charts handle 2.0x text scaling & reduced motion on 360dp with zero overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final catColors = LeakGuardTheme.dark.categoryColors;
      final slices = <DonutSliceData>[
        DonutSliceData(
          key: 'food',
          label: 'Food & Dining',
          amount: Money(amountMinor: 128050, currencyCode: 'CNY'),
          shareBps: 6400,
          color: catColors.food.chart,
          categoryToken: catColors.food,
          entryCount: 18,
        ),
        DonutSliceData(
          key: 'subscription',
          label: 'Subscriptions',
          amount: Money(amountMinor: 72000, currencyCode: 'CNY'),
          shareBps: 3600,
          color: catColors.subscription.chart,
          categoryToken: catColors.subscription,
          entryCount: 4,
        ),
      ];
      final bars = List<DailyBarData>.generate(7, (i) {
        return DailyBarData(
          dayNumber: i + 1,
          dateLabel: '12/${i + 1}',
          amount: Money(amountMinor: (i + 1) * 5000, currencyCode: 'CNY'),
          entryCount: i + 1,
          isToday: i == 6,
        );
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: LeakGuardTheme.dark,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 1000),
              textScaler: TextScaler.linear(2.0),
              disableAnimations: true,
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: <Widget>[
                    ElevatedSurfaceCard(
                      padding: const EdgeInsets.all(16),
                      child: CategoryDonutChart(
                        slices: slices,
                        totalAmount: Money(amountMinor: 200050, currencyCode: 'CNY'),
                        centerLabel: 'Monthly Spend',
                        emptyMessage: 'Empty',
                        entryCountFormatter: (c) => '$c entries',
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedSurfaceCard(
                      padding: const EdgeInsets.all(16),
                      child: DailySpendingBarChart(
                        bars: bars,
                        dailyAverage: Money(amountMinor: 20000, currencyCode: 'CNY'),
                        title: 'Daily Spending Trend',
                        averageLabel: 'Avg ¥200.00/d',
                        emptyMessage: 'Empty',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
