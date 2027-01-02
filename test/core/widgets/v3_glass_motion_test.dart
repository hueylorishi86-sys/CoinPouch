import 'package:coinpouch/app/l10n/app_localizations.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/core/widgets/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrapApp({
  required Widget child,
  ThemeData? theme,
  bool disableAnimations = false,
  bool highContrast = false,
  double textScale = 1.0,
  double width = 360,
  double height = 800,
  Locale locale = const Locale('en'),
}) {
  return MaterialApp(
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
          disableAnimations: disableAnimations,
          highContrast: highContrast,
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
  group('V3 Theme, Offline Fonts, Glass Tokens & Haptics', () {
    test('wires CoinPouchNum + CoinPouchSans fallback across TextTheme and registers CoinPouchGlassTokens', () {
      for (final theme in <ThemeData>[CoinPouchTheme.light, CoinPouchTheme.dark]) {
        final textTheme = theme.textTheme;
        final styles = <TextStyle?>[
          textTheme.displaySmall,
          textTheme.headlineMedium,
          textTheme.headlineSmall,
          textTheme.titleLarge,
          textTheme.titleMedium,
          textTheme.titleSmall,
          textTheme.bodyLarge,
          textTheme.bodyMedium,
          textTheme.bodySmall,
          textTheme.labelLarge,
          textTheme.labelMedium,
          textTheme.labelSmall,
        ];
        for (final style in styles) {
          expect(style, isNotNull);
          expect(style!.fontFamily, CoinPouchTypography.primaryFontFamily);
          expect(style.fontFamilyFallback, isNotNull);
          expect(style.fontFamilyFallback!.first, 'CoinPouchSans');
        }

        // No permanent AppBar bottom hairline at scroll offset 0.
        expect(theme.appBarTheme.shape, isNull);
        expect(theme.appBarTheme.elevation, 0);
        expect(theme.appBarTheme.scrolledUnderElevation, greaterThan(0));

        // CoinPouchGlassTokens extension is registered with Impeller-safe sigmas.
        final glass = theme.extension<CoinPouchGlassTokens>();
        expect(glass, isNotNull);
        expect(glass!.navBarBlurSigma, 18.0);
        expect(glass.sheetBlurSigma, 16.0);
        expect(glass.pillBlurSigma, 12.0);
        expect(glass.heroPillBlurSigma, 12.0);
        expect(glass.glassShadows, isNotEmpty);
        expect(glass.secondaryGlassFill, glass.pillFill);
      }

      // CopyWith and lerp transition cleanly between Light and Dark glass tokens.
      final copied = CoinPouchGlassTokens.light.copyWith(navBarBlurSigma: 15.0);
      expect(copied.navBarBlurSigma, 15.0);
      final lerped = CoinPouchGlassTokens.light.lerp(CoinPouchGlassTokens.dark, 0.5);
      expect(lerped.navBarBlurSigma, 18.0);
      expect(lerped.sheetBlurSigma, 16.0);

      // Motion durations strictly bounded <= 450ms.
      expect(CoinPouchMotion.counterRoll.inMilliseconds, lessThanOrEqualTo(450));
      expect(CoinPouchMotion.sheetEnter.inMilliseconds, lessThanOrEqualTo(450));
      expect(CoinPouchMotion.sheetExit.inMilliseconds, lessThanOrEqualTo(450));
      expect(CoinPouchMotion.celebrationBurst.inMilliseconds, lessThanOrEqualTo(450));
      expect(CoinPouchMotion.maxOneShot.inMilliseconds, 450);
    });

    testWidgets('CoinPouchHaptics gates all slots and never uses heavyImpact for errors', (
      tester,
    ) async {
      final calls = <Object?>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          calls.add(call.arguments);
        }
        return null;
      });
      addTearDown(() {
        CoinPouchHaptics.enabled = true;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      CoinPouchHaptics.enabled = true;
      await CoinPouchHaptics.selection();
      await CoinPouchHaptics.lightTap();
      await CoinPouchHaptics.confirm();
      await CoinPouchHaptics.error();
      await CoinPouchHaptics.heavy();

      expect(calls, <Object?>[
        'HapticFeedbackType.selectionClick',
        'HapticFeedbackType.lightImpact',
        'HapticFeedbackType.mediumImpact',
        'HapticFeedbackType.lightImpact', // error MUST NOT use heavyImpact
        'HapticFeedbackType.heavyImpact',
      ]);

      // Central toggle disables all haptics immediately.
      calls.clear();
      CoinPouchHaptics.enabled = false;
      await CoinPouchHaptics.selection();
      await CoinPouchHaptics.confirm();
      await CoinPouchHaptics.error();
      await CoinPouchHaptics.trigger(CoinPouchHapticSlot.heavy);
      expect(calls, isEmpty);
    });

    testWidgets('invoiceCode and tabular extension bind bundled CoinPouchNum font', (
      tester,
    ) async {
      late TextStyle invoiceStyle;
      late TextStyle adHocTabular;
      await tester.pumpWidget(
        _wrapApp(
          child: Builder(
            builder: (context) {
              invoiceStyle = CoinPouchTypography.invoiceCode(context);
              adHocTabular = const TextStyle(fontSize: 18).tabular;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(invoiceStyle.fontFamily, 'CoinPouchNum');
      expect(invoiceStyle.fontFamilyFallback, contains('CoinPouchSans'));
      expect(invoiceStyle.fontFeatures, contains(const FontFeature.tabularFigures()));
      expect(adHocTabular.fontFamily, 'CoinPouchNum');
      expect(adHocTabular.fontFamilyFallback, contains('CoinPouchSans'));
    });
  });

  group('GlassSurface', () {
    testWidgets('renders BackdropFilter + RepaintBoundary across Light/Dark & all variants', (
      tester,
    ) async {
      for (final theme in <ThemeData>[CoinPouchTheme.light, CoinPouchTheme.dark]) {
        await tester.pumpWidget(
          _wrapApp(
            theme: theme,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final variant in GlassSurfaceVariant.values) ...<Widget>[
                  GlassSurface(
                    variant: variant,
                    padding: const EdgeInsets.all(12),
                    child: Text('Glass ${variant.name}'),
                  ),
                  const SizedBox(height: 8),
                ],
                const Wrap(
                  spacing: 8,
                  children: <Widget>[
                    GlassSurface(
                      variant: GlassSurfaceVariant.pill,
                      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      child: Text('ShrinkWrapped'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.byType(BackdropFilter),
          findsNWidgets(GlassSurfaceVariant.values.length + 1),
        );
        expect(find.text('Glass navBar'), findsOneWidget);
        expect(find.text('Glass card'), findsOneWidget);
        expect(find.text('ShrinkWrapped'), findsOneWidget);
      }
    });

    testWidgets('degrades gracefully without BackdropFilter when enableBlur is false or highContrast is true', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapApp(
          child: const GlassSurface(
            variant: GlassSurfaceVariant.sheet,
            enableBlur: false,
            padding: EdgeInsets.all(12),
            child: Text('Opaque Fallback'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.text('Opaque Fallback'), findsOneWidget);

      await tester.pumpWidget(
        _wrapApp(
          highContrast: true,
          child: const Column(
            children: <Widget>[
              GlassSurface(
                variant: GlassSurfaceVariant.navBar,
                enableBlur: true,
                padding: EdgeInsets.all(12),
                child: Text('High Contrast Nav'),
              ),
              SizedBox(height: 8),
              GlassSurface(
                variant: GlassSurfaceVariant.heroPill,
                enableBlur: true,
                padding: EdgeInsets.all(12),
                child: Text('High Contrast Hero Pill'),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.text('High Contrast Nav'), findsOneWidget);
      expect(find.text('High Contrast Hero Pill'), findsOneWidget);
    });
  });

  group('AnimatedMoneyText', () {
    testWidgets('interpolates integer amountMinor smoothly, handles negatives, and snaps on currency change', (
      tester,
    ) async {
      var money = Money(amountMinor: 1000, currencyCode: 'CNY');
      late StateSetter updateState;

      await tester.pumpWidget(
        _wrapApp(
          child: StatefulBuilder(
            builder: (context, setState) {
              updateState = setState;
              return AnimatedMoneyText(
                money,
                duration: const Duration(milliseconds: 300),
              );
            },
          ),
        ),
      );

      // Default animateOnMount: false renders initial value immediately.
      expect(find.text('¥10.00'), findsOneWidget);

      // Trigger roll 1000 -> 5000 (CNY).
      updateState(() {
        money = Money(amountMinor: 5000, currencyCode: 'CNY');
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      // Mid-animation must display an intermediate value (neither start nor end).
      final midText = tester.widget<Text>(find.byType(Text).first).data!;
      expect(midText, isNot('¥10.00'));
      expect(midText, isNot('¥50.00'));
      expect(midText.startsWith('¥'), isTrue);

      await tester.pumpAndSettle();
      expect(find.text('¥50.00'), findsOneWidget);

      // Verify tabularFigures is enabled on the rendered TextStyle.
      final renderedText = tester.widget<Text>(find.byType(Text).first);
      expect(
        renderedText.style?.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );

      // Negative value transition settles accurately.
      updateState(() {
        money = Money(amountMinor: -2450, currencyCode: 'CNY');
      });
      await tester.pumpAndSettle();
      expect(find.text('-¥24.50'), findsOneWidget);

      // Currency change snaps immediately on first frame (no rolling across currencies).
      updateState(() {
        money = Money(amountMinor: 8900, currencyCode: 'USD');
      });
      await tester.pump();
      expect(find.text(r'$89.00'), findsOneWidget);
    });

    testWidgets('snaps immediately when disableAnimations is true', (tester) async {
      var money = Money(amountMinor: 1000, currencyCode: 'CNY');
      late StateSetter updateState;

      await tester.pumpWidget(
        _wrapApp(
          disableAnimations: true,
          child: StatefulBuilder(
            builder: (context, setState) {
              updateState = setState;
              return AnimatedMoneyText(
                money,
                animateOnMount: true,
              );
            },
          ),
        ),
      );
      expect(find.text('¥10.00'), findsOneWidget);

      updateState(() {
        money = Money(amountMinor: 9999, currencyCode: 'CNY');
      });
      await tester.pump();
      expect(find.text('¥99.99'), findsOneWidget);
    });
  });

  group('TactilePressScale, StaggeredEntrance & AnimatedPillToggle', () {
    testWidgets('TactilePressScale scales on press, reverses on release, and never swallows onTap', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        _wrapApp(
          child: TactilePressScale(
            pressedScale: 0.95,
            child: ElevatedSurfaceCard(
              onTap: () => tapped = true,
              enablePressScale: false,
              padding: const EdgeInsets.all(16),
              child: const Text('Press Me'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final target = find.text('Press Me');
      final gesture = await tester.startGesture(tester.getCenter(target));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final pressedTransform = tester.widget<Transform>(
        find
            .descendant(
              of: find.byType(TactilePressScale),
              matching: find.byType(Transform),
            )
            .first,
      );
      expect(pressedTransform.transform.storage[0], lessThan(1.0));
      await tester.pumpAndSettle();
      final settledPressedTransform = tester.widget<Transform>(
        find
            .descendant(
              of: find.byType(TactilePressScale),
              matching: find.byType(Transform),
            )
            .first,
      );
      expect(settledPressedTransform.transform.storage[0], closeTo(0.95, 0.005));

      await gesture.up();
      await tester.pumpAndSettle();
      expect(tapped, isTrue);

      final releasedTransform = tester.widget<Transform>(
        find
            .descendant(
              of: find.byType(TactilePressScale),
              matching: find.byType(Transform),
            )
            .first,
      );
      expect(releasedTransform.transform.storage[0], closeTo(1.0, 0.005));
    });

    testWidgets('TactilePressScale suppresses transform under disableAnimations while keeping tap', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        _wrapApp(
          disableAnimations: true,
          child: TactilePressScale(
            pressedScale: 0.95,
            child: GestureDetector(
              onTap: () => tapped = true,
              child: const SizedBox(
                width: 120,
                height: 48,
                child: Center(child: Text('Reduced Motion Press')),
              ),
            ),
          ),
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Reduced Motion Press')),
      );
      await tester.pump();
      final reducedTransform = tester.widget<Transform>(
        find
            .descendant(
              of: find.byType(TactilePressScale),
              matching: find.byType(Transform),
            )
            .first,
      );
      expect(reducedTransform.transform.storage[0], 1.0);
      await gesture.up();
      await tester.pump();
      expect(tapped, isTrue);
    });

    testWidgets('StaggeredEntrance settles cleanly in <= 320ms with zero pending timers on early dispose', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapApp(
          child: Column(
            children: <Widget>[
              for (var i = 0; i < 8; i++)
                StaggeredEntrance(
                  index: i,
                  child: Text('Row $i'),
                ),
            ],
          ),
        ),
      );

      // Early unmount mid-animation must leave ZERO pending timers or exceptions.
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpWidget(_wrapApp(child: const Text('Replaced')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Replaced'), findsOneWidget);

      // Normal mount settles completely via pumpAndSettle().
      await tester.pumpWidget(
        _wrapApp(
          child: Column(
            children: <Widget>[
              for (var i = 0; i < 6; i++)
                StaggeredEntrance(
                  index: i,
                  child: Text('Settled $i'),
                ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Settled 5'), findsOneWidget);
      expect(find.byType(Opacity), findsNothing); // Dropped once settled!
    });

    testWidgets('AnimatedPillToggle switches options cleanly across styles, triggers selectionClick, and handles 2.0x text', (
      tester,
    ) async {
      final haptics = <Object?>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      var selected = 'timeline';
      late StateSetter updateState;

      for (final theme in <ThemeData>[CoinPouchTheme.light, CoinPouchTheme.dark]) {
        selected = 'timeline';
        haptics.clear();
        await tester.pumpWidget(
          _wrapApp(
            theme: theme,
            textScale: 2.0,
            child: StatefulBuilder(
              builder: (context, setState) {
                updateState = setState;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    AnimatedPillToggle<String>(
                      selected: selected,
                      onChanged: (value) => updateState(() => selected = value),
                      options: const <AnimatedPillOption<String>>[
                        AnimatedPillOption<String>(
                          key: ValueKey('pill_timeline'),
                          value: 'timeline',
                          label: 'Timeline',
                          icon: Icons.list_rounded,
                        ),
                        AnimatedPillOption<String>(
                          key: ValueKey('pill_calendar'),
                          value: 'calendar',
                          label: 'Calendar',
                          icon: Icons.calendar_month_rounded,
                        ),
                        AnimatedPillOption<String>(
                          key: ValueKey('pill_charts'),
                          value: 'charts',
                          label: 'Charts',
                          icon: Icons.pie_chart_rounded,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    GradientHeroCard(
                      child: AnimatedPillToggle<String>(
                        style: AnimatedPillStyle.glassOnHero,
                        selected: selected,
                        compact: true,
                        onChanged: (value) => updateState(() => selected = value),
                        options: const <AnimatedPillOption<String>>[
                          AnimatedPillOption<String>(
                            value: 'timeline',
                            label: 'Timeline',
                          ),
                          AnimatedPillOption<String>(
                            value: 'calendar',
                            label: 'Calendar',
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const ValueKey('pill_calendar')));
        await tester.pumpAndSettle();
        expect(selected, 'calendar');
        expect(haptics, <Object?>['HapticFeedbackType.selectionClick']);

        // Re-tapping already selected segment does NOT re-trigger haptic.
        haptics.clear();
        await tester.tap(find.byKey(const ValueKey('pill_calendar')));
        await tester.pumpAndSettle();
        expect(haptics, isEmpty);
      }
    });
  });

  group('ReimburseCelebrationOverlay', () {
    testWidgets('plays bounded burst, auto-removes OverlayEntry, shows SnackBar, and skips particles under disableAnimations', (
      tester,
    ) async {
      final haptics = <Object?>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      await tester.pumpWidget(
        _wrapApp(
          child: Builder(
            builder: (context) => FilledButton(
              onPressed: () => showReimburseCelebration(
                context,
                title: 'Recovered ¥320.00!',
                subtitle: 'Added to your CoinPouch Shield',
              ),
              child: const Text('Celebrate'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Celebrate'));
      await tester.pump();
      expect(haptics, <Object?>['HapticFeedbackType.mediumImpact']);

      // Mid-burst frame paints cleanly and auto-removes on completion.
      await tester.pump(const Duration(milliseconds: 180));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(find.text('Recovered ¥320.00!'), findsOneWidget);
      expect(find.text('Added to your CoinPouch Shield'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Under disableAnimations: true, skips particle overlay and shows SnackBar cleanly.
      haptics.clear();
      await tester.pumpWidget(
        _wrapApp(
          disableAnimations: true,
          child: Builder(
            builder: (context) => FilledButton(
              onPressed: () => ReimburseCelebrationOverlay.show(
                context,
                title: 'Recovered ¥500.00!',
              ),
              child: const Text('Celebrate Reduced'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Celebrate Reduced'));
      await tester.pumpAndSettle();
      expect(haptics, <Object?>['HapticFeedbackType.mediumImpact']);
      expect(find.text('Recovered ¥500.00!'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Early host unmount mid-burst disposes cleanly with zero leaked tickers.
      await tester.pumpWidget(
        _wrapApp(
          child: Builder(
            builder: (context) => FilledButton(
              onPressed: () => showReimburseCelebration(
                context,
                title: 'Early Unmount Check',
              ),
              child: const Text('Trigger Early Unmount'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Trigger Early Unmount'));
      await tester.pump(const Duration(milliseconds: 90));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('Upgraded V3 Charts, Hero, Card & StatusBadge', () {
    testWidgets('MiniCategoryRing displays integer top-% center readout & settles cleanly at 60dp + 2.0x text', (
      tester,
    ) async {
      final slices = <DonutSliceData>[
        DonutSliceData(
          key: 'food',
          label: 'Food',
          amount: Money(amountMinor: 64000, currencyCode: 'CNY'),
          shareBps: 6400,
          color: CoinPouchCategoryColors.light.food.chart,
        ),
        DonutSliceData(
          key: 'transport',
          label: 'Transport',
          amount: Money(amountMinor: 36000, currencyCode: 'CNY'),
          shareBps: 3600,
          color: CoinPouchCategoryColors.light.transport.chart,
        ),
      ];

      await tester.pumpWidget(
        _wrapApp(
          textScale: 2.0,
          child: Row(
            children: <Widget>[
              MiniCategoryRing(
                slices: slices,
                size: 60,
                strokeWidth: 8,
              ),
              const SizedBox(width: 12),
              MiniCategoryRing(
                slices: slices,
                size: 60,
                strokeWidth: 8,
                showCenterPercentage: false,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('64%'), findsOneWidget);
    });

    testWidgets('HeroMetricPill uses GlassSurface, HeroBudgetProgressBar animates, and StatusBadge uses soft pill radius', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapApp(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              GradientHeroCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    HeroMetricPill(
                      label: 'Income',
                      amount: Money(amountMinor: 120000, currencyCode: 'CNY'),
                    ),
                    const SizedBox(height: 12),
                    const HeroBudgetProgressBar(consumedBps: 7200),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const StatusBadge(
                label: 'Active',
                icon: Icons.check_circle_rounded,
                tone: StatusBadgeTone.success,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(GlassSurface), findsOneWidget);

      final badgeContainer = tester.widget<Container>(
        find.descendant(
          of: find.byType(StatusBadge),
          matching: find.byType(Container),
        ),
      );
      final decoration = badgeContainer.decoration! as BoxDecoration;
      expect(decoration.borderRadius, CoinPouchRadius.pillBorderRadius);
    });

    testWidgets('SevenDaySparkline, CategoryDonutChart, and DailySpendingBarChart animate & fire selectionClick only on index change', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final haptics = <Object?>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      final points = <SparklinePoint>[
        SparklinePoint(label: 'M', amount: Money(amountMinor: 1200, currencyCode: 'CNY')),
        SparklinePoint(label: 'T', amount: Money(amountMinor: 8400, currencyCode: 'CNY')),
        SparklinePoint(label: 'W', amount: Money.zero('CNY')),
        SparklinePoint(
          label: 'T',
          amount: Money(amountMinor: 3500, currencyCode: 'CNY'),
          isToday: true,
        ),
      ];
      final slices = <DonutSliceData>[
        DonutSliceData(
          key: 'food',
          label: 'Food',
          amount: Money(amountMinor: 70000, currencyCode: 'CNY'),
          shareBps: 7000,
          color: CoinPouchCategoryColors.light.food.chart,
          categoryToken: CoinPouchCategoryColors.light.food,
        ),
        DonutSliceData(
          key: 'transport',
          label: 'Transport',
          amount: Money(amountMinor: 30000, currencyCode: 'CNY'),
          shareBps: 3000,
          color: CoinPouchCategoryColors.light.transport.chart,
          categoryToken: CoinPouchCategoryColors.light.transport,
        ),
      ];
      final bars = List<DailyBarData>.generate(
        7,
        (i) => DailyBarData(
          dayNumber: i + 1,
          dateLabel: '12/${i + 1}',
          amount: Money(amountMinor: (i + 1) * 4000, currencyCode: 'CNY'),
          isToday: i == 6,
        ),
      );

      await tester.pumpWidget(
        _wrapApp(
          child: Column(
            children: <Widget>[
              SevenDaySparkline(points: points),
              const SizedBox(height: 12),
              CategoryDonutChart(
                slices: slices,
                totalAmount: Money(amountMinor: 100000, currencyCode: 'CNY'),
                centerLabel: 'Spend',
                emptyMessage: 'Empty',
              ),
              const SizedBox(height: 12),
              DailySpendingBarChart(
                bars: bars,
                dailyAverage: Money(amountMinor: 12000, currencyCode: 'CNY'),
                title: 'Daily',
                averageLabel: 'Avg ¥120.00',
                emptyMessage: 'Empty',
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Donut legend tap triggers selectionClick haptic + AnimatedSwitcher center update.
      await tester.tap(find.text('Transport'));
      await tester.pumpAndSettle();
      expect(haptics, <Object?>['HapticFeedbackType.selectionClick']);
      expect(find.byType(AnimatedFractionallySizedBox), findsNWidgets(2));

      // Horizontal scrub across bar chart fires selectionClick ONLY when bar index changes.
      haptics.clear();
      final barRect = tester.getRect(find.byType(DailySpendingBarChart));
      final gesture = await tester.startGesture(
        Offset(barRect.left + 64, barRect.bottom - 50),
      );
      // Cross horizontal drag slop into bar 1.
      await gesture.moveBy(const Offset(24, 0));
      await tester.pump();
      expect(haptics.length, 1);

      // Tiny movement within the same bar must NOT fire haptic repeatedly.
      await gesture.moveBy(const Offset(2, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(2, 0));
      await tester.pump();
      expect(haptics.length, 1);

      // Scrubbing across further bars triggers additional selection clicks.
      await gesture.moveBy(const Offset(60, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(60, 0));
      await tester.pump();
      expect(haptics.length, greaterThan(1));

      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('v2.0 DynamicGlassBackdrop, Translucent Cards & Expandable Donut Drill-Down', () {
    test('CoinPouchGlassTokens exposes translucent card & aurora mesh tokens with copyWith and lerp', () {
      for (final tokens in <CoinPouchGlassTokens>[
        CoinPouchGlassTokens.light,
        CoinPouchGlassTokens.dark,
      ]) {
        expect(tokens.cardGlassFill.a, lessThan(1.0));
        expect(tokens.cardGlassFillBottom.a, lessThan(1.0));
        expect(tokens.cardGlassBlurSigma, inInclusiveRange(8.0, 24.0));
        expect(tokens.cardGlassBorderTop.a, greaterThan(0.0));
        expect(tokens.cardGlassBorderBottom.a, greaterThan(0.0));
        expect(tokens.auroraColors.length, greaterThanOrEqualTo(3));
      }

      final copied = CoinPouchGlassTokens.light.copyWith(
        cardGlassBlurSigma: 10.0,
      );
      expect(copied.cardGlassBlurSigma, 10.0);

      final lerped = CoinPouchGlassTokens.light.lerp(
        CoinPouchGlassTokens.dark,
        0.5,
      );
      expect(lerped.auroraColors.length, CoinPouchGlassTokens.light.auroraColors.length);
      expect(lerped.cardGlassFill.a, lessThan(1.0));
    });

    testWidgets('DynamicGlassBackdrop renders Light/Dark/HighContrast, settles cleanly, and handles scroll parallax', (
      tester,
    ) async {
      expect(DynamicGlassBackdrop.isTestBinding, isTrue);

      for (final theme in <ThemeData>[CoinPouchTheme.light, CoinPouchTheme.dark]) {
        Color? nestedScaffoldBg;
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey<Brightness>(theme.brightness),
            theme: theme,
            home: DynamicGlassBackdrop(
              accentSeed: 2,
              scrollProgress: 0.25,
              child: Builder(
                builder: (context) {
                  nestedScaffoldBg = Theme.of(context).scaffoldBackgroundColor;
                  return Scaffold(
                    body: ListView.builder(
                      itemCount: 30,
                      itemBuilder: (context, index) => Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        child: ElevatedSurfaceCard(
                          padding: const EdgeInsets.all(14),
                          child: Text('Glass Row $index'),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );

        // Must settle cleanly with ZERO pending ambient animation frames/timers!
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(nestedScaffoldBg, Colors.transparent);
        expect(find.byType(DynamicGlassBackdrop), findsOneWidget);
        expect(find.text('Glass Row 0'), findsOneWidget);

        // Scroll ListView to trigger ScrollNotification parallax refraction.
        await tester.drag(find.byType(ListView), const Offset(0, -420));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      // High-contrast fallback renders solid surface cleanly without exceptions.
      await tester.pumpWidget(
        MaterialApp(
          theme: CoinPouchTheme.light,
          builder: (context, home) => MediaQuery(
            data: MediaQuery.of(context).copyWith(highContrast: true),
            child: home!,
          ),
          home: const DynamicGlassBackdrop(
            child: Scaffold(body: Center(child: Text('High Contrast Aurora'))),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('High Contrast Aurora'), findsOneWidget);
    });

    testWidgets('ElevatedSurfaceCard defaults to 120fps translucent glass without BackdropFilter and supports opt-in enableBlur', (
      tester,
    ) async {
      for (final theme in <ThemeData>[CoinPouchTheme.light, CoinPouchTheme.dark]) {
        var tapped = false;
        await tester.pumpWidget(
          _wrapApp(
            theme: theme,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                ElevatedSurfaceCard(
                  onTap: () => tapped = true,
                  padding: const EdgeInsets.all(16),
                  child: const Text('Translucent Fast Card'),
                ),
                const SizedBox(height: 12),
                const ElevatedSurfaceCard(
                  enableBlur: true,
                  padding: EdgeInsets.all(16),
                  child: Text('Blurred Hero Glass Card'),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        // Only the opt-in enableBlur: true card creates a BackdropFilter.
        expect(find.byType(BackdropFilter), findsOneWidget);

        await tester.tap(find.text('Translucent Fast Card'));
        await tester.pumpAndSettle();
        expect(tapped, isTrue);
      }

      // High-contrast disables opt-in blur gracefully.
      await tester.pumpWidget(
        _wrapApp(
          highContrast: true,
          child: const ElevatedSurfaceCard(
            enableBlur: true,
            padding: EdgeInsets.all(16),
            child: Text('High Contrast Card'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('CategoryDonutChart expands and collapses inline drill-down panel via expandedDetailBuilder', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final haptics = <Object?>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      final catColors = CoinPouchTheme.light.categoryColors;
      final slices = <CategoryChartSlice>[
        CategoryChartSlice(
          key: 'shopping',
          label: 'Shopping',
          amount: Money(amountMinor: 62000, currencyCode: 'CNY'),
          shareBps: 6200,
          color: catColors.shopping.chart,
          categoryToken: catColors.shopping,
          entryCount: 2,
        ),
        CategoryChartSlice(
          key: 'food',
          label: 'Food',
          amount: Money(amountMinor: 38000, currencyCode: 'CNY'),
          shareBps: 3800,
          color: catColors.food.chart,
          categoryToken: catColors.food,
          entryCount: 1,
        ),
      ];
      expect(slices.first.id, 'shopping');

      for (final theme in <ThemeData>[CoinPouchTheme.light, CoinPouchTheme.dark]) {
        haptics.clear();
        await tester.pumpWidget(
          _wrapApp(
            theme: theme,
            child: CategoryDonutChart(
              slices: slices,
              totalAmount: Money(amountMinor: 100000, currencyCode: 'CNY'),
              centerLabel: 'Spend',
              emptyMessage: 'Empty',
              expandedDetailBuilder: (context, slice) {
                if (slice.id == 'shopping') {
                  return const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('Headphones · ¥420.00'),
                      Text('Desk Lamp · ¥200.00'),
                    ],
                  );
                }
                return const Text('Noodles · ¥380.00');
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Both legend rows have stable keys and expand chevron indicators.
        expect(find.byKey(const ValueKey<String>('donut_legend_shopping')), findsOneWidget);
        expect(find.byKey(const ValueKey<String>('donut_legend_food')), findsOneWidget);
        expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsNWidgets(2));

        // Initially collapsed: no detail items visible.
        expect(find.text('Headphones · ¥420.00'), findsNothing);
        expect(find.text('Noodles · ¥380.00'), findsNothing);

        // Tap Shopping row -> expands inline Shopping detail list & fires haptic.
        await tester.tap(find.byKey(const ValueKey<String>('donut_legend_shopping')));
        await tester.pumpAndSettle();
        expect(haptics, <Object?>['HapticFeedbackType.selectionClick']);
        expect(find.byKey(const ValueKey<String>('donut_detail_shopping')), findsOneWidget);
        expect(find.text('Headphones · ¥420.00'), findsOneWidget);
        expect(find.text('Desk Lamp · ¥200.00'), findsOneWidget);
        expect(find.text('Noodles · ¥380.00'), findsNothing);

        // Tap Food row -> collapses Shopping and expands Food details.
        await tester.tap(find.byKey(const ValueKey<String>('donut_legend_food')));
        await tester.pumpAndSettle();
        expect(find.text('Headphones · ¥420.00'), findsNothing);
        expect(find.byKey(const ValueKey<String>('donut_detail_food')), findsOneWidget);
        expect(find.text('Noodles · ¥380.00'), findsOneWidget);

        // Tap Food row again -> collapses back to total readout cleanly.
        await tester.tap(find.byKey(const ValueKey<String>('donut_legend_food')));
        await tester.pumpAndSettle();
        expect(find.text('Noodles · ¥380.00'), findsNothing);
        expect(find.text('Spend'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      // Verify zero overflow at 2.0x text scale with an expanded category row.
      await tester.pumpWidget(
        _wrapApp(
          textScale: 2.0,
          child: CategoryDonutChart(
            slices: slices,
            selectedKey: 'shopping',
            totalAmount: Money(amountMinor: 100000, currencyCode: 'CNY'),
            centerLabel: 'Spend',
            emptyMessage: 'Empty',
            expandedDetailBuilder: (context, slice) =>
                Text('${slice.label} detail row'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Shopping detail row'), findsOneWidget);
    });
  });
}
