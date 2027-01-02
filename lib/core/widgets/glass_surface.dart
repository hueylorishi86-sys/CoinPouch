import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers/visual_preferences_provider.dart';
import '../../app/theme/app_tokens.dart';
import '../../app/theme/coinpouch_glass_tokens.dart';
import '../../app/theme/coinpouch_hero_tokens.dart';
import 'dynamic_glass_backdrop.dart';
import 'liquid_glass_shader.dart';

/// Semantic Liquid Glass surface roles (`docs/UI_V3_SPEC.md` §2.2 & v3.2).
///
/// Impeller 120fps Guardrail: apply optical refraction & blur cleanly to
/// floating navigation docks, modal bottom sheets, hero pills, and featured
/// glass surfaces.
enum GlassSurfaceVariant {
  navBar,
  sheet,
  pill,
  heroPill,
  card,
}

/// iOS Liquid Glass translucent surface container with pixel-aligned optical
/// refraction ([LiquidGlassBackdrop]), luminous dual-side Fresnel specular
/// rim, inner caustic highlight sheen, and surgical [RepaintBoundary]
/// isolation (`docs/UI_V3_SPEC.md` §2.2 & v3.2).
///
/// Automatically degrades to a high-legibility opaque frosted fallback when
/// [enableBlur] is `false` or when the user enables platform High Contrast
/// (`MediaQuery.highContrastOf(context)`).
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.variant = GlassSurfaceVariant.pill,
    this.blurSigma,
    this.fillColor,
    this.borderColor,
    this.topSpecularColor,
    this.borderRadius = CoinPouchRadius.elevatedCardBorderRadius,
    this.padding,
    this.shadows,
    this.enableBlur = true,
    this.enableRefraction = true,
    this.wrapRepaintBoundary = true,
  });

  final Widget child;
  final GlassSurfaceVariant variant;
  final double? blurSigma;
  final Color? fillColor;
  final Color? borderColor;
  final Color? topSpecularColor;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;
  final List<BoxShadow>? shadows;
  final bool enableBlur;
  final bool enableRefraction;
  final bool wrapRepaintBoundary;

  /// Quality tier used by [AdaptiveGlass] on Impeller.
  ///
  /// Only [GlassQuality.premium] activates real 3D optical refraction,
  /// Fresnel specular rims, and chromatic dispersion on Impeller; `AdaptiveGlass`
  /// automatically falls back cleanly on Skia / non-Impeller runtimes.
  static const GlassQuality adaptiveGlassQuality = GlassQuality.premium;

  /// Determines whether [GlassSurface] should mount [AdaptiveGlass] for the
  /// given runtime and accessibility flags.
  static bool shouldUseAdaptiveGlass({
    required GlassSurfaceVariant variant,
    required bool glassEnabled,
    required bool enableBlur,
    required bool enableRefraction,
    required bool highContrast,
    bool? isTestBinding,
  }) {
    final isAdaptiveVariant =
        variant == GlassSurfaceVariant.navBar ||
        variant == GlassSurfaceVariant.card ||
        variant == GlassSurfaceVariant.sheet;
    return glassEnabled &&
        enableBlur &&
        enableRefraction &&
        !highContrast &&
        !(isTestBinding ?? DynamicGlassBackdrop.isTestBinding) &&
        isAdaptiveVariant;
  }

  /// Resolves the iOS 26 / Glisse-calibrated [LiquidGlassSettings] for a
  /// given [GlassSurfaceVariant] and brightness mode.
  static LiquidGlassSettings adaptiveGlassSettings({
    required GlassSurfaceVariant variant,
    required bool isDark,
    Color? fillOverride,
  }) {
    return switch (variant) {
      GlassSurfaceVariant.navBar => LiquidGlassSettings(
        thickness: 28,
        refractiveIndex: 1.32,
        blur: 6,
        frost: 3.0,
        frostOpacity: 0.72,
        chromaticAberration: 0.06,
        lightIntensity: isDark ? 0.65 : 0.78,
        fresnelStrength: 1.0,
        rimLight: isDark ? 0.45 : 0.85,
        saturation: isDark ? 1.45 : 1.65,
        glassColor:
            fillOverride ??
            (isDark ? const Color(0x380F1E3A) : const Color(0x46FFFFFF)),
      ),
      GlassSurfaceVariant.sheet => LiquidGlassSettings(
        thickness: 22,
        refractiveIndex: 1.22,
        blur: 12,
        frost: 4.0,
        frostOpacity: 0.85,
        chromaticAberration: 0.02,
        lightIntensity: isDark ? 0.46 : 0.56,
        fresnelStrength: 0.80,
        rimLight: isDark ? 0.32 : 0.68,
        saturation: 1.25,
        glassColor:
            fillOverride ??
            (isDark ? const Color(0xC40D172B) : const Color(0xC6FFFFFF)),
      ),
      GlassSurfaceVariant.card ||
      GlassSurfaceVariant.pill ||
      GlassSurfaceVariant.heroPill => LiquidGlassSettings(
        thickness: 24,
        refractiveIndex: 1.28,
        blur: 6,
        frost: 3.5,
        frostOpacity: 0.75,
        chromaticAberration: 0.045,
        lightIntensity: isDark ? 0.58 : 0.72,
        fresnelStrength: 0.95,
        rimLight: isDark ? 0.40 : 0.80,
        saturation: isDark ? 1.35 : 1.50,
        glassColor:
            fillOverride ??
            (isDark ? const Color(0x4A12223E) : const Color(0x5CFFFFFF)),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final glass = theme.glassTokens;
    final heroTokens = theme.heroTokens;
    final isDark = theme.brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);
    final glassEnabled = CoinPouchGlassScope.glassEnabledOf(context);

    final (
      Color variantFill,
      Color variantFillBottom,
      double variantSigma,
      List<BoxShadow> variantShadows,
      double bezelWidth,
      double refractionStrength,
      double chromaticDispersion,
      double tintAlpha,
      double frostRadius,
      double frostGrain,
    ) = switch (variant) {
      GlassSurfaceVariant.navBar => (
        glass.navBarFill,
        glass.navBarFill.withValues(alpha: (glass.navBarFill.a * 0.78).clamp(0.0, 1.0)),
        glass.navBarBlurSigma,
        glass.glassShadows,
        18.0,
        12.5,
        2.0,
        isDark ? 0.16 : 0.14,
        4.0,
        0.45,
      ),
      GlassSurfaceVariant.sheet => (
        glass.sheetFill,
        glass.sheetFill.withValues(alpha: (glass.sheetFill.a * 0.92).clamp(0.0, 1.0)),
        glass.sheetBlurSigma,
        glass.glassShadows,
        18.0,
        9.0,
        1.4,
        isDark ? 0.24 : 0.22,
        9.0,
        0.80,
      ),
      GlassSurfaceVariant.pill => (
        glass.pillFill,
        glass.pillFill.withValues(alpha: (glass.pillFill.a * 0.76).clamp(0.0, 1.0)),
        glass.pillBlurSigma,
        const <BoxShadow>[],
        12.0,
        9.0,
        1.5,
        isDark ? 0.14 : 0.12,
        5.5,
        0.70,
      ),
      GlassSurfaceVariant.heroPill => (
        glass.heroPillFill,
        glass.heroPillFill.withValues(alpha: (glass.heroPillFill.a * 0.68).clamp(0.0, 1.0)),
        glass.heroPillBlurSigma,
        const <BoxShadow>[],
        10.0,
        7.0,
        1.1,
        0.10,
        4.5,
        0.55,
      ),
      GlassSurfaceVariant.card => (
        glass.cardGlassFill,
        glass.cardGlassFillBottom,
        glass.cardGlassBlurSigma,
        heroTokens.cardShadows,
        16.0,
        11.0,
        1.7,
        isDark ? 0.24 : 0.26,
        7.5,
        1.0,
      ),
    };

    final effectiveSigma = (blurSigma ?? variantSigma).clamp(0.0, 24.0);
    final useBlur = enableBlur && !highContrast && effectiveSigma > 0;
    final useRefraction = useBlur && enableRefraction && glassEnabled;
    final useAdaptiveGlass = shouldUseAdaptiveGlass(
      variant: variant,
      glassEnabled: glassEnabled,
      enableBlur: enableBlur,
      enableRefraction: enableRefraction,
      highContrast: highContrast,
    );
    final effectiveShadows = shadows ?? variantShadows;

    if (useAdaptiveGlass) {
      final avgRadius =
          (borderRadius.topLeft.x +
              borderRadius.topRight.x +
              borderRadius.bottomLeft.x +
              borderRadius.bottomRight.x) *
          0.25;
      final adaptiveSettings = adaptiveGlassSettings(
        variant: variant,
        isDark: isDark,
        fillOverride: fillColor,
      );
      final Widget adaptiveBody = padding != null
          ? Padding(padding: padding!, child: child)
          : child;
      Widget adaptiveSurface = AdaptiveGlass(
        shape: LiquidRoundedSuperellipse(borderRadius: avgRadius),
        settings: adaptiveSettings,
        quality: adaptiveGlassQuality,
        useOwnLayer: true,
        child: adaptiveBody,
      );
      if (effectiveShadows.isNotEmpty) {
        adaptiveSurface = DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            boxShadow: effectiveShadows,
          ),
          child: adaptiveSurface,
        );
      }
      if (wrapRepaintBoundary) {
        return RepaintBoundary(child: adaptiveSurface);
      }
      return adaptiveSurface;
    }

    final Color resolvedFillTop;
    final Color resolvedFillBottom;
    final Color resolvedBorderTop;
    final Color resolvedBorderBottom;
    final double resolvedBorderWidth;
    final Color resolvedTopSpecular;

    if (highContrast) {
      resolvedBorderWidth = 1.5;
      if (variant == GlassSurfaceVariant.heroPill) {
        resolvedFillTop = fillColor ??
            (isDark ? const Color(0xEB0B1220) : const Color(0xE6172554));
        resolvedFillBottom = resolvedFillTop;
        resolvedBorderTop = borderColor ?? Colors.white;
        resolvedBorderBottom = resolvedBorderTop;
      } else {
        resolvedFillTop = fillColor ??
            (isDark
                ? colorScheme.surfaceContainerHigh
                : colorScheme.surfaceContainerLowest);
        resolvedFillBottom = resolvedFillTop;
        resolvedBorderTop = borderColor ?? colorScheme.outline;
        resolvedBorderBottom = resolvedBorderTop;
      }
      resolvedTopSpecular = Colors.transparent;
    } else if (!useBlur) {
      resolvedBorderWidth = 1.0;
      if (variant == GlassSurfaceVariant.heroPill) {
        resolvedFillTop = fillColor ?? variantFill;
        resolvedFillBottom = fillColor ?? variantFillBottom;
        resolvedBorderTop = borderColor ?? const Color(0x70FFFFFF);
        resolvedBorderBottom = borderColor ?? const Color(0x30FFFFFF);
        resolvedTopSpecular = topSpecularColor ?? const Color(0x75FFFFFF);
      } else if (variant == GlassSurfaceVariant.card) {
        resolvedFillTop = fillColor ?? glass.cardGlassFill;
        resolvedFillBottom = fillColor ?? glass.cardGlassFillBottom;
        resolvedBorderTop = borderColor ?? glass.cardGlassBorderTop;
        resolvedBorderBottom = borderColor ?? glass.cardGlassBorderBottom;
        resolvedTopSpecular = topSpecularColor ?? glass.cardGlassBorderTop;
      } else {
        final opaqueBase = isDark
            ? colorScheme.surfaceContainer
            : colorScheme.surfaceContainerLowest;
        final tintedBase = Color.alphaBlend(fillColor ?? variantFill, opaqueBase);
        resolvedFillTop = fillColor ?? tintedBase.withValues(alpha: 0.94);
        resolvedFillBottom = fillColor ?? tintedBase.withValues(alpha: 0.88);
        resolvedBorderTop = borderColor ?? glass.specularRimTop;
        resolvedBorderBottom = borderColor ?? glass.specularRimAll;
        resolvedTopSpecular = topSpecularColor ?? glass.specularRimTop;
      }
    } else {
      resolvedBorderWidth = 1.0;
      resolvedFillTop = fillColor ?? variantFill;
      resolvedFillBottom = fillColor ?? variantFillBottom;
      if (variant == GlassSurfaceVariant.heroPill) {
        resolvedBorderTop = borderColor ?? const Color(0x80FFFFFF);
        resolvedBorderBottom = borderColor ?? const Color(0x387DD3FC);
        resolvedTopSpecular = topSpecularColor ?? const Color(0x85FFFFFF);
      } else if (variant == GlassSurfaceVariant.card) {
        resolvedBorderTop = borderColor ?? glass.cardGlassBorderTop;
        resolvedBorderBottom = borderColor ?? glass.cardGlassBorderBottom;
        resolvedTopSpecular = topSpecularColor ?? glass.cardGlassBorderTop;
      } else {
        resolvedBorderTop = borderColor ?? glass.specularRimTop;
        resolvedBorderBottom = borderColor ?? glass.specularRimAll;
        resolvedTopSpecular = topSpecularColor ?? glass.specularRimTop;
      }
    }

    final topSheenFill = highContrast
        ? resolvedFillTop
        : Color.alphaBlend(
            glass.innerGlow.withValues(
              alpha: variant == GlassSurfaceVariant.heroPill
                  ? 0.14
                  : (glass.innerGlow.a * 0.65).clamp(0.0, 1.0),
            ),
            resolvedFillTop,
          );

    Widget surfaceBody = padding != null
        ? Padding(padding: padding!, child: child)
        : child;

    if (!highContrast && resolvedTopSpecular.a > 0) {
      surfaceBody = Stack(
        fit: StackFit.passthrough,
        children: <Widget>[
          surfaceBody,
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 20,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      resolvedTopSpecular.withValues(
                        alpha: (resolvedTopSpecular.a * (isDark ? 0.15 : 0.24))
                            .clamp(0.0, 1.0),
                      ),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 12,
            right: 12,
            height: 1.25,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: <Color>[
                      Colors.transparent,
                      resolvedTopSpecular,
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            left: 18,
            right: 18,
            height: 1.0,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: <Color>[
                      Colors.transparent,
                      resolvedBorderBottom.withValues(
                        alpha: (resolvedBorderBottom.a * 0.55).clamp(0.0, 1.0),
                      ),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    final useDualStopRim = !highContrast && borderColor == null;

    Widget surface = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: highContrast
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                stops: const <double>[0.0, 0.36, 1.0],
                colors: <Color>[
                  topSheenFill,
                  resolvedFillTop,
                  resolvedFillBottom,
                ],
              ),
        color: highContrast ? resolvedFillTop : null,
        border: useDualStopRim
            ? null
            : Border.all(
                color: resolvedBorderBottom,
                width: resolvedBorderWidth,
              ),
      ),
      child: surfaceBody,
    );

    if (useDualStopRim) {
      surface = CustomPaint(
        foregroundPainter: _SpecularGlassRimPainter(
          borderRadius: borderRadius,
          strokeWidth: resolvedBorderWidth,
          topLeftColor: resolvedBorderTop,
          bottomRightColor: resolvedBorderBottom,
          innerCausticColor: resolvedTopSpecular.withValues(
            alpha: (resolvedTopSpecular.a * (isDark ? 0.22 : 0.34))
                .clamp(0.0, 1.0),
          ),
        ),
        child: surface,
      );
    }

    if (useBlur) {
      surface = LiquidGlassBackdrop(
        borderRadius: borderRadius,
        bezelWidth: bezelWidth,
        refractionStrength: refractionStrength,
        chromaticDispersion: chromaticDispersion,
        tintAlpha: tintAlpha,
        frostRadius: frostRadius,
        frostGrain: frostGrain,
        fallbackBlurSigma: effectiveSigma,
        enableRefraction: useRefraction,
        child: surface,
      );
    }

    surface = ClipRRect(
      borderRadius: borderRadius,
      child: surface,
    );

    if (effectiveShadows.isNotEmpty) {
      surface = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          boxShadow: effectiveShadows,
        ),
        child: surface,
      );
    }

    if (wrapRepaintBoundary) {
      return RepaintBoundary(child: surface);
    }
    return surface;
  }
}

class _SpecularGlassRimPainter extends CustomPainter {
  const _SpecularGlassRimPainter({
    required this.borderRadius,
    required this.strokeWidth,
    required this.topLeftColor,
    required this.bottomRightColor,
    required this.innerCausticColor,
  });

  final BorderRadius borderRadius;
  final double strokeWidth;
  final Color topLeftColor;
  final Color bottomRightColor;
  final Color innerCausticColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || strokeWidth <= 0) {
      return;
    }
    final inset = strokeWidth / 2;
    final rect = Rect.fromLTWH(
      inset,
      inset,
      (size.width - strokeWidth).clamp(0.0, size.width),
      (size.height - strokeWidth).clamp(0.0, size.height),
    );
    final rrect = borderRadius.toRRect(rect);

    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const <double>[0.0, 0.34, 0.68, 1.0],
        colors: <Color>[
          topLeftColor,
          Color.lerp(topLeftColor, bottomRightColor, 0.42)!,
          bottomRightColor.withValues(alpha: (bottomRightColor.a * 0.45).clamp(0.0, 1.0)),
          bottomRightColor,
        ],
      ).createShader(rect);

    canvas.drawRRect(rrect, rimPaint);

    // Subtle inner caustic hairline offset slightly inward from the outer rim.
    if (innerCausticColor.a > 0 && size.width > 12 && size.height > 12) {
      final innerInset = strokeWidth + 0.9;
      final innerRect = Rect.fromLTWH(
        innerInset,
        innerInset,
        (size.width - innerInset * 2).clamp(0.0, size.width),
        (size.height - innerInset * 2).clamp(0.0, size.height),
      );
      final innerRRect = borderRadius.toRRect(innerRect).deflate(0);
      final innerPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.75
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const <double>[0.0, 0.42, 1.0],
          colors: <Color>[
            innerCausticColor,
            Colors.transparent,
            innerCausticColor.withValues(
              alpha: (innerCausticColor.a * 0.45).clamp(0.0, 1.0),
            ),
          ],
        ).createShader(innerRect);
      canvas.drawRRect(innerRRect, innerPaint);
    }
  }

  @override
  bool shouldRepaint(_SpecularGlassRimPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.topLeftColor != topLeftColor ||
        oldDelegate.bottomRightColor != bottomRightColor ||
        oldDelegate.innerCausticColor != innerCausticColor;
  }
}
