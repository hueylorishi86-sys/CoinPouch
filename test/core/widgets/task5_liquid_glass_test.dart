import 'dart:math' as math;

import 'package:coinpouch/app/l10n/app_localizations.dart';
import 'package:coinpouch/app/providers/visual_preferences_provider.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/core/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrapTestApp({
  required Widget child,
  ThemeData? theme,
  bool disableAnimations = false,
  bool highContrast = false,
  bool glassEffectEnabled = true,
  bool bookingSuccessFeedbackEnabled = true,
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
          disableAnimations: disableAnimations,
          highContrast: highContrast,
        ),
        child: LiquidGlassWidgets.wrap(
          brightnessResolver: Theme.maybeBrightnessOf,
          respectSystemAccessibility: true,
          child: CoinPouchGlassScope(
            glassEffectEnabled: glassEffectEnabled,
            bookingSuccessFeedbackEnabled: bookingSuccessFeedbackEnabled,
            child: home ?? const SizedBox.shrink(),
          ),
        ),
      );
    },
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  group('Task 5 — iOS 26 / Glisse Liquid Glass optical tuning & quality', () {
    test('resolves GlassQuality.premium for navBar, card, and appBar', () {
      expect(GlassSurface.adaptiveGlassQuality, GlassQuality.premium);
      expect(ElevatedSurfaceCard.adaptiveGlassQuality, GlassQuality.premium);
      expect(BrandAppBar.adaptiveGlassQuality, GlassQuality.premium);
    });

    test('calibrates navBar LiquidGlassSettings for Light & Dark modes', () {
      final light = GlassSurface.adaptiveGlassSettings(
        variant: GlassSurfaceVariant.navBar,
        isDark: false,
      );
      expect(light.thickness, 28);
      expect(light.refractiveIndex, 1.32);
      expect(light.blur, 6);
      expect(light.frost, 3.0);
      expect(light.frostOpacity, 0.72);
      expect(light.chromaticAberration, 0.06);
      expect(light.lightIntensity, 0.78);
      expect(light.fresnelStrength, 1.0);
      expect(light.rimLight, 0.85);
      expect(light.saturation, 1.65);
      expect(light.glassColor, const Color(0x46FFFFFF));

      final dark = GlassSurface.adaptiveGlassSettings(
        variant: GlassSurfaceVariant.navBar,
        isDark: true,
      );
      expect(dark.thickness, 28);
      expect(dark.refractiveIndex, 1.32);
      expect(dark.blur, 6);
      expect(dark.frost, 3.0);
      expect(dark.frostOpacity, 0.72);
      expect(dark.chromaticAberration, 0.06);
      expect(dark.lightIntensity, 0.65);
      expect(dark.fresnelStrength, 1.0);
      expect(dark.rimLight, 0.45);
      expect(dark.saturation, 1.45);
      expect(dark.glassColor, const Color(0x380F1E3A));
    });

    test('calibrates appBar LiquidGlassSettings for Light & Dark modes', () {
      final light = BrandAppBar.adaptiveGlassSettings(isDark: false);
      expect(light.thickness, 22);
      expect(light.refractiveIndex, 1.24);
      expect(light.blur, 8);
      expect(light.frost, 3.0);
      expect(light.chromaticAberration, 0.03);
      expect(light.lightIntensity, 0.58);
      expect(light.fresnelStrength, 0.75);
      expect(light.rimLight, 0.65);
      expect(light.saturation, 1.35);
      expect(light.glassColor, const Color(0x52FFFFFF));

      final dark = BrandAppBar.adaptiveGlassSettings(isDark: true);
      expect(dark.thickness, 22);
      expect(dark.refractiveIndex, 1.24);
      expect(dark.blur, 8);
      expect(dark.frost, 3.0);
      expect(dark.chromaticAberration, 0.03);
      expect(dark.lightIntensity, 0.45);
      expect(dark.fresnelStrength, 0.75);
      expect(dark.rimLight, 0.30);
      expect(dark.saturation, 1.35);
      expect(dark.glassColor, const Color(0x440A1428));
    });

    test('calibrates card LiquidGlassSettings for Light & Dark modes', () {
      for (final settings in <LiquidGlassSettings>[
        GlassSurface.adaptiveGlassSettings(
          variant: GlassSurfaceVariant.card,
          isDark: false,
        ),
        ElevatedSurfaceCard.adaptiveGlassSettings(isDark: false),
      ]) {
        expect(settings.thickness, 24);
        expect(settings.refractiveIndex, 1.28);
        expect(settings.blur, 6);
        expect(settings.frost, 3.5);
        expect(settings.frostOpacity, 0.75);
        expect(settings.chromaticAberration, 0.045);
        expect(settings.lightIntensity, 0.72);
        expect(settings.fresnelStrength, 0.95);
        expect(settings.rimLight, 0.80);
        expect(settings.saturation, 1.50);
        expect(settings.glassColor, const Color(0x5CFFFFFF));
      }

      for (final settings in <LiquidGlassSettings>[
        GlassSurface.adaptiveGlassSettings(
          variant: GlassSurfaceVariant.card,
          isDark: true,
        ),
        ElevatedSurfaceCard.adaptiveGlassSettings(isDark: true),
      ]) {
        expect(settings.thickness, 24);
        expect(settings.refractiveIndex, 1.28);
        expect(settings.blur, 6);
        expect(settings.frost, 3.5);
        expect(settings.frostOpacity, 0.75);
        expect(settings.chromaticAberration, 0.045);
        expect(settings.lightIntensity, 0.58);
        expect(settings.fresnelStrength, 0.95);
        expect(settings.rimLight, 0.40);
        expect(settings.saturation, 1.35);
        expect(settings.glassColor, const Color(0x4A12223E));
      }
    });

    test('gates AdaptiveGlass cleanly on glassEnabled, highContrast, and useLiquidGlass', () {
      expect(
        GlassSurface.shouldUseAdaptiveGlass(
          variant: GlassSurfaceVariant.navBar,
          glassEnabled: true,
          enableBlur: true,
          enableRefraction: true,
          highContrast: false,
          isTestBinding: false,
        ),
        isTrue,
      );
      expect(
        GlassSurface.shouldUseAdaptiveGlass(
          variant: GlassSurfaceVariant.navBar,
          glassEnabled: false,
          enableBlur: true,
          enableRefraction: true,
          highContrast: false,
          isTestBinding: false,
        ),
        isFalse,
      );
      expect(
        GlassSurface.shouldUseAdaptiveGlass(
          variant: GlassSurfaceVariant.card,
          glassEnabled: true,
          enableBlur: true,
          enableRefraction: true,
          highContrast: true,
          isTestBinding: false,
        ),
        isFalse,
      );

      expect(
        ElevatedSurfaceCard.shouldUseAdaptiveGlass(
          useLiquidGlass: true,
          glassEnabled: true,
          highContrast: false,
          isTestBinding: false,
        ),
        isTrue,
      );
      expect(
        ElevatedSurfaceCard.shouldUseAdaptiveGlass(
          useLiquidGlass: false,
          glassEnabled: true,
          highContrast: false,
          isTestBinding: false,
        ),
        isFalse,
      );
      expect(
        ElevatedSurfaceCard.shouldUseAdaptiveGlass(
          useLiquidGlass: true,
          glassEnabled: false,
          highContrast: false,
          isTestBinding: false,
        ),
        isFalse,
      );
      expect(
        ElevatedSurfaceCard.shouldUseAdaptiveGlass(
          useLiquidGlass: true,
          glassEnabled: true,
          highContrast: true,
          isTestBinding: false,
        ),
        isFalse,
      );

      expect(
        BrandAppBar.shouldUseAdaptiveGlass(
          glassEnabled: true,
          highContrast: false,
          isTestBinding: false,
        ),
        isTrue,
      );
      expect(
        BrandAppBar.shouldUseAdaptiveGlass(
          glassEnabled: false,
          highContrast: false,
          isTestBinding: false,
        ),
        isFalse,
      );
      expect(
        BrandAppBar.shouldUseAdaptiveGlass(
          glassEnabled: true,
          highContrast: true,
          isTestBinding: false,
        ),
        isFalse,
      );
    });
  });

  group('Task 5 — Frosted fallback & translucent GradientHeroCard', () {
    testWidgets(
      'degrades cleanly to frosted fallback when glassEffectEnabled is false or highContrast is true',
      (tester) async {
        // 1. glassEffectEnabled == false -> zero AdaptiveGlass, frosted fallback renders.
        await tester.pumpWidget(
          _wrapTestApp(
            glassEffectEnabled: false,
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                GlassSurface(
                  variant: GlassSurfaceVariant.navBar,
                  padding: EdgeInsets.all(12),
                  child: Text('Frosted Nav Fallback'),
                ),
                SizedBox(height: 12),
                ElevatedSurfaceCard(
                  useLiquidGlass: true,
                  padding: EdgeInsets.all(16),
                  child: Text('Frosted Card Fallback'),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(AdaptiveGlass), findsNothing);
        expect(find.text('Frosted Nav Fallback'), findsOneWidget);
        expect(find.text('Frosted Card Fallback'), findsOneWidget);

        // 2. highContrast == true -> zero AdaptiveGlass and zero BackdropFilter.
        await tester.pumpWidget(
          _wrapTestApp(
            highContrast: true,
            glassEffectEnabled: true,
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                GlassSurface(
                  variant: GlassSurfaceVariant.card,
                  padding: EdgeInsets.all(12),
                  child: Text('HC Glass Card'),
                ),
                SizedBox(height: 12),
                ElevatedSurfaceCard(
                  useLiquidGlass: true,
                  padding: EdgeInsets.all(16),
                  child: Text('HC Elevated Card'),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(AdaptiveGlass), findsNothing);
        expect(find.byType(BackdropFilter), findsNothing);
        expect(find.text('HC Glass Card'), findsOneWidget);
        expect(find.text('HC Elevated Card'), findsOneWidget);
      },
    );

    testWidgets(
      'GradientHeroCard supports translucentGlassTint mode in Light & Dark while preserving 0.50 default',
      (tester) async {
        for (final theme in <ThemeData>[CoinPouchTheme.light, CoinPouchTheme.dark]) {
          await tester.pumpWidget(
            _wrapTestApp(
              theme: theme,
              child: const GlassSurface(
                variant: GlassSurfaceVariant.card,
                child: GradientHeroCard(
                  translucentGlassTint: true,
                  child: SizedBox(
                    width: 260,
                    height: 100,
                    child: Text('Translucent Hero Glass'),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          final hero = tester.widget<GradientHeroCard>(
            find.byType(GradientHeroCard),
          );
          expect(hero.opacity, 0.50);
          expect(hero.translucentGlassTint, isTrue);
          expect(find.text('Translucent Hero Glass'), findsOneWidget);
        }
      },
    );
  });

  group('Task 5 — iOS Spring Physics Motion & Booking Feedback', () {
    test('TactilePressScale uses underdamped iOS SpringDescription for crisp overshoot', () {
      const spring = TactilePressScale.pressSpring;
      final dampingRatio =
          spring.damping / (2 * math.sqrt(spring.mass * spring.stiffness));
      expect(spring.mass, greaterThan(0));
      expect(spring.stiffness, greaterThanOrEqualTo(300));
      expect(dampingRatio, lessThan(1.0));
      expect(dampingRatio, greaterThan(0.4));
    });

    testWidgets(
      'TactilePressScale animates to 0.97 on press and snaps cleanly to 1.0 when disableAnimations is true',
      (tester) async {
        await tester.pumpWidget(
          _wrapTestApp(
            child: const TactilePressScale(
              child: SizedBox(
                key: ValueKey('spring_target'),
                width: 140,
                height: 52,
                child: Center(child: Text('Spring Tap')),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final gesture = await tester.startGesture(
          tester.getCenter(find.byKey(const ValueKey('spring_target'))),
        );
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pumpAndSettle();

        final pressedTransform = tester.widget<Transform>(
          find
              .descendant(
                of: find.byType(TactilePressScale),
                matching: find.byType(Transform),
              )
              .first,
        );
        expect(pressedTransform.transform.storage[0], closeTo(0.97, 0.005));

        await gesture.up();
        await tester.pumpAndSettle();
        final releasedTransform = tester.widget<Transform>(
          find
              .descendant(
                of: find.byType(TactilePressScale),
                matching: find.byType(Transform),
              )
              .first,
        );
        expect(releasedTransform.transform.storage[0], closeTo(1.0, 0.005));

        // Reduced motion keeps scale snapped at 1.0 during press.
        await tester.pumpWidget(
          _wrapTestApp(
            disableAnimations: true,
            child: const TactilePressScale(
              child: SizedBox(
                key: ValueKey('spring_reduced'),
                width: 140,
                height: 52,
                child: Center(child: Text('Reduced Tap')),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final reducedGesture = await tester.startGesture(
          tester.getCenter(find.byKey(const ValueKey('spring_reduced'))),
        );
        await tester.pump(const Duration(milliseconds: 50));
        final reducedTransform = tester.widget<Transform>(
          find
              .descendant(
                of: find.byType(TactilePressScale),
                matching: find.byType(Transform),
              )
              .first,
        );
        expect(reducedTransform.transform.storage[0], 1.0);
        await reducedGesture.up();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'showBookingSuccessFeedback is gated by bookingSuccessFeedbackEnabled',
      (tester) async {
        // Disabled -> no overlay rendered.
        await tester.pumpWidget(
          _wrapTestApp(
            bookingSuccessFeedbackEnabled: false,
            child: Builder(
              builder: (context) => FilledButton(
                onPressed: () => showBookingSuccessFeedback(
                  context,
                  label: 'Saved!',
                  allowInTests: true,
                ),
                child: const Text('Save Off'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Save Off'));
        await tester.pump();
        expect(find.text('Saved!'), findsNothing);

        // Enabled -> overlay renders and auto-dismisses cleanly.
        await tester.pumpWidget(
          _wrapTestApp(
            bookingSuccessFeedbackEnabled: true,
            child: Builder(
              builder: (context) => FilledButton(
                onPressed: () => showBookingSuccessFeedback(
                  context,
                  label: 'Saved!',
                  allowInTests: true,
                ),
                child: const Text('Save On'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Save On'));
        await tester.pump(const Duration(milliseconds: 160));
        expect(find.text('Saved!'), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 1400));
        await tester.pumpAndSettle();
        expect(find.text('Saved!'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
