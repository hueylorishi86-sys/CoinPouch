import 'package:coinpouch/app/app.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/core/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrapTestApp({
  required Widget child,
  ThemeData? theme,
  bool disableAnimations = false,
  bool highContrast = false,
}) {
  return MaterialApp(
    theme: theme ?? CoinPouchTheme.light,
    builder: (context, home) {
      final base = MediaQuery.of(context);
      return MediaQuery(
        data: base.copyWith(
          disableAnimations: disableAnimations,
          highContrast: highContrast,
        ),
        child: home ?? const SizedBox.shrink(),
      );
    },
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  group('v3.2 Liquid Glass Shader Cache & Backdrop gating', () {
    tearDown(() {
      LiquidGlassShaderCache.instance.resetForTest();
    });

    test('shouldUseShader gates cleanly on Impeller, test binding, highContrast, and program', () {
      expect(
        LiquidGlassBackdrop.shouldUseShader(
          enableRefraction: true,
          highContrast: false,
          program: null,
          shaderFilterSupported: true,
          isTestBinding: false,
        ),
        isFalse,
      );
      expect(
        LiquidGlassBackdrop.shouldUseShader(
          enableRefraction: false,
          highContrast: false,
          program: null,
          shaderFilterSupported: true,
          isTestBinding: false,
        ),
        isFalse,
      );
      expect(
        LiquidGlassBackdrop.shouldUseShader(
          enableRefraction: true,
          highContrast: true,
          program: null,
          shaderFilterSupported: true,
          isTestBinding: false,
        ),
        isFalse,
      );
      expect(
        LiquidGlassBackdrop.shouldUseShader(
          enableRefraction: true,
          highContrast: false,
          program: null,
          shaderFilterSupported: false,
          isTestBinding: false,
        ),
        isFalse,
      );
    });

    testWidgets('LiquidGlassShaderCache.preload degrades gracefully in widget tests', (
      tester,
    ) async {
      LiquidGlassShaderCache.instance.resetForTest();
      await tester.runAsync(() => LiquidGlassShaderCache.instance.preload());
      expect(tester.takeException(), isNull);
    });

    testWidgets('LiquidGlassBackdrop falls back smoothly with and without blur sigma', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapTestApp(
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              LiquidGlassBackdrop(
                borderRadius: BorderRadius.all(Radius.circular(16)),
                fallbackBlurSigma: 0.0,
                child: SizedBox(width: 120, height: 60, child: Text('Vector Glass')),
              ),
              LiquidGlassBackdrop(
                borderRadius: BorderRadius.all(Radius.circular(16)),
                fallbackBlurSigma: 12.0,
                child: SizedBox(width: 120, height: 60, child: Text('Blurred Fallback')),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(BackdropFilter), findsOneWidget);
      expect(find.text('Vector Glass'), findsOneWidget);
      expect(find.text('Blurred Fallback'), findsOneWidget);

      // High contrast removes fallback BackdropFilter cleanly.
      await tester.pumpWidget(
        _wrapTestApp(
          highContrast: true,
          child: const LiquidGlassBackdrop(
            borderRadius: BorderRadius.all(Radius.circular(16)),
            fallbackBlurSigma: 12.0,
            child: Text('High Contrast Glass'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(BackdropFilter), findsNothing);
    });
  });

  group('v3.2 Transparent Liquid Glass Tokens & Soft Motion', () {
    test('exposes crystal-clear glass tokens and softened motion curves/durations', () {
      const light = CoinPouchGlassTokens.light;
      const dark = CoinPouchGlassTokens.dark;

      expect(light.cardGlassFill, const Color(0x6EFFFFFF));
      expect(light.cardGlassFillBottom, const Color(0x4DEAF4FF));
      expect(light.cardGlassBorderTop, const Color(0xFAFFFFFF));
      expect(light.cardGlassBorderBottom, const Color(0x7893C5FD));
      expect(light.navBarFill, const Color(0x38FFFFFF));

      expect(dark.cardGlassFill, const Color(0x5E1C2F52));
      expect(dark.cardGlassFillBottom, const Color(0x450E1B34));
      expect(dark.cardGlassBorderTop, const Color(0x9CE0F2FE));
      expect(dark.cardGlassBorderBottom, const Color(0x5960A5FA));
      expect(dark.navBarFill, const Color(0x380A1428));

      expect(CoinPouchMotion.fluidSpring, const Cubic(0.22, 1.0, 0.36, 1.0));
      expect(CoinPouchMotion.softSpring, const Cubic(0.16, 1.0, 0.3, 1.0));
      expect(CoinPouchMotion.stateChange, const Duration(milliseconds: 240));
      expect(CoinPouchMotion.sheetEnter, const Duration(milliseconds: 340));
      expect(CoinPouchMotion.sheetExit, const Duration(milliseconds: 240));
      expect(CoinPouchMotion.counterRoll, const Duration(milliseconds: 420));
    });

    testWidgets('ElevatedSurfaceCard defaults to enableRefraction=true and supports opt-out', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapTestApp(
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ElevatedSurfaceCard(
                key: ValueKey('card_refract_default'),
                padding: EdgeInsets.all(16),
                child: Text('Refract Default'),
              ),
              SizedBox(height: 12),
              ElevatedSurfaceCard(
                key: ValueKey('card_refract_off'),
                enableRefraction: false,
                padding: EdgeInsets.all(16),
                child: Text('Refract Off'),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final defaultCard = tester.widget<ElevatedSurfaceCard>(
        find.byKey(const ValueKey('card_refract_default')),
      );
      final offCard = tester.widget<ElevatedSurfaceCard>(
        find.byKey(const ValueKey('card_refract_off')),
      );
      expect(defaultCard.enableRefraction, isTrue);
      expect(offCard.enableRefraction, isFalse);
      // Only the default card mounts LiquidGlassBackdrop; zero BackdropFilter widgets created.
      expect(find.byType(LiquidGlassBackdrop), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('TactilePressScale defaults to 0.97 with liquid touch glow and disposes cleanly', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        _wrapTestApp(
          child: TactilePressScale(
            child: GestureDetector(
              onTap: () => tapped = true,
              child: const SizedBox(
                width: 140,
                height: 60,
                child: Center(child: Text('Liquid Press')),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final scaleWidget = tester.widget<TactilePressScale>(
        find.byType(TactilePressScale),
      );
      expect(scaleWidget.pressedScale, 0.97);
      expect(scaleWidget.enableTouchGlow, isTrue);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Liquid Press')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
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
      expect(settledPressedTransform.transform.storage[0], closeTo(0.97, 0.005));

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

      // Early dispose mid-bloom must leave zero leaked tickers.
      final gesture2 = await tester.startGesture(
        tester.getCenter(find.text('Liquid Press')),
      );
      await tester.pump(const Duration(milliseconds: 40));
      await tester.pumpWidget(const SizedBox.shrink());
      await gesture2.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('GradientHeroCard preserves 50% opacity and renders upgraded Fresnel lighting in Light & Dark', (
      tester,
    ) async {
      for (final theme in <ThemeData>[CoinPouchTheme.light, CoinPouchTheme.dark]) {
        await tester.pumpWidget(
          _wrapTestApp(
            theme: theme,
            child: const GradientHeroCard(
              child: SizedBox(width: 280, height: 120, child: Text('Hero Glass')),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final hero = tester.widget<GradientHeroCard>(
          find.byType(GradientHeroCard),
        );
        expect(hero.opacity, 0.50);
      }
    });

    testWidgets('AnimatedPillToggle uses translucent liquid glass track and fluidSpring thumb', (
      tester,
    ) async {
      var selected = 'a';
      await tester.pumpWidget(
        _wrapTestApp(
          child: StatefulBuilder(
            builder: (context, setState) {
              return SizedBox(
                width: 280,
                child: AnimatedPillToggle<String>(
                  selected: selected,
                  onChanged: (next) => setState(() => selected = next),
                  options: const <AnimatedPillOption<String>>[
                    AnimatedPillOption<String>(
                      key: ValueKey('toggle_a'),
                      value: 'a',
                      label: 'First',
                    ),
                    AnimatedPillOption<String>(
                      key: ValueKey('toggle_b'),
                      value: 'b',
                      label: 'Second',
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final positioned = tester.widget<AnimatedPositionedDirectional>(
        find.byType(AnimatedPositionedDirectional),
      );
      expect(positioned.curve, CoinPouchMotion.fluidSpring);

      await tester.tap(find.byKey(const ValueKey('toggle_b')));
      await tester.pumpAndSettle();
      expect(selected, 'b');
    });
  });

  group('v3.2.1 Liquid Glass Hotfix Regressions', () {
    test('localClipRRectForBounds anchors at Offset.zero to prevent 2*offset double clip', () {
      const cardSize = Size(320, 140);
      const radius = BorderRadius.all(Radius.circular(24));
      const paintOffset = Offset(180, 240);

      final localRRect = localClipRRectForBounds(cardSize, radius);
      expect(localRRect.left, 0.0);
      expect(localRRect.top, 0.0);
      expect(localRRect.width, cardSize.width);
      expect(localRRect.height, cardSize.height);

      // Mirrors PaintingContext.pushClipRRect internal clipRRect.shift(offset).
      final shiftedRRect = localRRect.shift(paintOffset);
      expect(shiftedRRect.left, 180.0);
      expect(shiftedRRect.top, 240.0);
      expect(shiftedRRect.right, 500.0);
      expect(shiftedRRect.bottom, 380.0);

      const defaultBackdrop = LiquidGlassBackdrop(child: SizedBox.shrink());
      expect(defaultBackdrop.bezelWidth, 18.0);
      expect(defaultBackdrop.refractionStrength, 12.5);
    });

    testWidgets('CoinPouchScrollBehavior removes StretchingOverscrollIndicator and uses BouncingScrollPhysics', (
      tester,
    ) async {
      const behavior = CoinPouchScrollBehavior();
      const child = Text('Glass Scroll Child');
      final controller = ScrollController();
      addTearDown(controller.dispose);
      late Widget indicatorResult;
      late ScrollPhysics physicsResult;

      await tester.pumpWidget(
        MaterialApp(
          scrollBehavior: behavior,
          home: Scaffold(
            body: Builder(
              builder: (context) {
                indicatorResult = behavior.buildOverscrollIndicator(
                  context,
                  child,
                  ScrollableDetails.vertical(controller: controller),
                );
                physicsResult = behavior.getScrollPhysics(context);
                return ListView(
                  controller: controller,
                  children: const <Widget>[
                    SizedBox(height: 1200, child: Text('Scroll Content')),
                  ],
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(identical(indicatorResult, child), isTrue);
      expect(find.byType(StretchingOverscrollIndicator), findsNothing);
      expect(physicsResult, isA<BouncingScrollPhysics>());
      expect(physicsResult.parent, isA<AlwaysScrollableScrollPhysics>());
    });
  });

  group('v3.2.2 Tactile Frosted Glass Texture', () {
    test('LiquidGlassBackdrop exposes frosted defaults', () {
      const backdrop = LiquidGlassBackdrop(child: SizedBox.shrink());
      expect(backdrop.frostRadius, 6.5);
      expect(backdrop.frostGrain, 0.85);
    });

    testWidgets('ElevatedSurfaceCard.enableFrost defaults to true and forwards frost uniforms', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapTestApp(
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ElevatedSurfaceCard(
                key: ValueKey('card_frost_default'),
                padding: EdgeInsets.all(16),
                child: Text('Frosted Default'),
              ),
              SizedBox(height: 12),
              ElevatedSurfaceCard(
                key: ValueKey('card_frost_off'),
                enableFrost: false,
                padding: EdgeInsets.all(16),
                child: Text('Frosted Off'),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final defaultCard = tester.widget<ElevatedSurfaceCard>(
        find.byKey(const ValueKey('card_frost_default')),
      );
      final offCard = tester.widget<ElevatedSurfaceCard>(
        find.byKey(const ValueKey('card_frost_off')),
      );
      expect(defaultCard.enableFrost, isTrue);
      expect(offCard.enableFrost, isFalse);

      final defaultBackdrop = tester.widget<LiquidGlassBackdrop>(
        find.descendant(
          of: find.byKey(const ValueKey('card_frost_default')),
          matching: find.byType(LiquidGlassBackdrop),
        ),
      );
      expect(defaultBackdrop.bezelWidth, 16.0);
      expect(defaultBackdrop.refractionStrength, 10.5);
      expect(defaultBackdrop.chromaticDispersion, 1.5);
      expect(defaultBackdrop.tintAlpha, 0.26);
      expect(defaultBackdrop.frostRadius, 7.5);
      expect(defaultBackdrop.frostGrain, 1.0);

      final offBackdrop = tester.widget<LiquidGlassBackdrop>(
        find.descendant(
          of: find.byKey(const ValueKey('card_frost_off')),
          matching: find.byType(LiquidGlassBackdrop),
        ),
      );
      expect(offBackdrop.frostRadius, 1.5);
      expect(offBackdrop.frostGrain, 0.0);
      expect(offBackdrop.tintAlpha, 0.12);
    });

    testWidgets('ElevatedSurfaceCard degrades cleanly under High Contrast in Light & Dark', (
      tester,
    ) async {
      for (final theme in <ThemeData>[CoinPouchTheme.light, CoinPouchTheme.dark]) {
        await tester.pumpWidget(
          _wrapTestApp(
            theme: theme,
            highContrast: true,
            child: const ElevatedSurfaceCard(
              padding: EdgeInsets.all(16),
              child: Text('HC Frosted Card'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(LiquidGlassBackdrop), findsNothing);
        expect(find.byType(BackdropFilter), findsNothing);
        expect(find.text('HC Frosted Card'), findsOneWidget);
      }
    });
  });
}
