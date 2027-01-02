import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers/visual_preferences_provider.dart';
import '../../app/theme/app_tokens.dart';
import '../../app/theme/coinpouch_glass_tokens.dart';
import '../../app/theme/coinpouch_hero_tokens.dart';
import 'dynamic_glass_backdrop.dart';
import 'liquid_glass_shader.dart';
import 'motion_primitives.dart';

/// Tactile transparent Liquid Glass surface card (`docs/UI_V2_UPGRADE_SPEC.md`
/// §1.2 & v3.2 optical refraction upgrade).
///
/// - **Default optical mode (`enableRefraction: true`)**: Activates the
///   single-pass GLSL curved-bezel refraction filter via [LiquidGlassBackdrop]
///   on Impeller devices, seamlessly degrading to crystal-clear vector liquid
///   glass gradient + dual-side Fresnel specular rim on Skia/tests (with zero
///   `BackdropFilter` overhead unless [enableBlur] is also `true`).
/// - **Dense list opt-out (`enableRefraction: false`)**: Skips GPU shader
///   refraction while preserving identical translucent glass styling and rim.
/// - **High Contrast mode**: Degrades cleanly to a crisp opaque surface with
///   high-visibility border and zero blur/refraction.
/// - **Interactive mode**: When [onTap] or [onLongPress] is set, wraps content
///   in a clipped transparent [Material] + [InkWell] with `>= 48dp` minimum
///   touch height, zero layout shift, and elastic [TactilePressScale].
class ElevatedSurfaceCard extends StatelessWidget {
  const ElevatedSurfaceCard({
    super.key,
    required this.child,
    this.padding,
    this.margin = EdgeInsets.zero,
    this.onTap,
    this.onLongPress,
    this.borderRadius = CoinPouchRadius.card,
    this.backgroundColor,
    this.borderColor,
    this.borderWidth = 1,
    this.showTopSheen = true,
    this.shadows,
    this.clipBehavior = Clip.antiAlias,
    this.semanticLabel,
    this.enablePressScale = true,
    this.enableHaptic = false,
    this.enableBlur = false,
    this.enableRefraction = true,
    this.enableFrost = true,
    this.useLiquidGlass = false,
    this.blurSigma,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry margin;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double borderRadius;
  final Color? backgroundColor;
  final Color? borderColor;
  final double borderWidth;
  final bool showTopSheen;
  final List<BoxShadow>? shadows;
  final Clip clipBehavior;
  final String? semanticLabel;
  final bool enablePressScale;
  final bool enableHaptic;

  /// Enables opt-in real-time [BackdropFilter] blur fallback on Skia/test
  /// environments when true (keep <= 3 simultaneous blur regions on screen).
  final bool enableBlur;

  /// Enables the pixel-aligned GLSL optical refraction shader on Impeller.
  /// Defaults to `true`; dense scrolling lists can explicitly pass `false`
  /// for pure lightweight translucent glass with identical visual framing.
  final bool enableRefraction;

  /// Enables tactile frosted-glass diffusion, satin veil, and micro-grain
  /// across both shader-refracted and lightweight list cards.
  final bool enableFrost;

  /// Opts this featured card into real-time [AdaptiveGlass] liquid glass when
  /// [CoinPouchGlassScope.glassEnabledOf] is active. Keep `false` (default)
  /// on scrolling list rows to preserve 120fps scrolling performance.
  final bool useLiquidGlass;

  /// Optional custom blur sigma when [enableBlur] is `true` (clamped `0..24`).
  final double? blurSigma;

  /// Quality tier used by [AdaptiveGlass] on Impeller for featured glass cards.
  static const GlassQuality adaptiveGlassQuality = GlassQuality.premium;

  /// Determines whether [ElevatedSurfaceCard] should mount [AdaptiveGlass].
  static bool shouldUseAdaptiveGlass({
    required bool useLiquidGlass,
    required bool glassEnabled,
    required bool highContrast,
    bool? isTestBinding,
  }) {
    return useLiquidGlass &&
        glassEnabled &&
        !highContrast &&
        !(isTestBinding ?? DynamicGlassBackdrop.isTestBinding);
  }

  /// Resolves the iOS 26 / Glisse-calibrated [LiquidGlassSettings] for
  /// featured [ElevatedSurfaceCard] surfaces (`useLiquidGlass: true`).
  static LiquidGlassSettings adaptiveGlassSettings({
    required bool isDark,
    bool enableFrost = true,
    Color? backgroundColor,
  }) {
    return LiquidGlassSettings(
      thickness: 24,
      refractiveIndex: 1.28,
      blur: 6,
      frost: enableFrost ? 3.5 : 0.8,
      frostOpacity: 0.75,
      chromaticAberration: 0.045,
      lightIntensity: isDark ? 0.58 : 0.72,
      fresnelStrength: 0.95,
      rimLight: isDark ? 0.40 : 0.80,
      saturation: isDark ? 1.35 : 1.50,
      glassColor:
          backgroundColor ??
          (isDark ? const Color(0x4A12223E) : const Color(0x5CFFFFFF)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final heroTokens = theme.heroTokens;
    final glassTokens = theme.glassTokens;
    final isDark = theme.brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);
    final glassEnabled = CoinPouchGlassScope.glassEnabledOf(context);
    final radius = BorderRadius.all(Radius.circular(borderRadius));

    final useAdaptiveGlass = shouldUseAdaptiveGlass(
      useLiquidGlass: useLiquidGlass,
      glassEnabled: glassEnabled,
      highContrast: highContrast,
    );

    final effectiveSigma = (blurSigma ?? glassTokens.cardGlassBlurSigma).clamp(
      0.0,
      24.0,
    );
    final useFallbackBlur = enableBlur && !highContrast && effectiveSigma > 0;
    final useLiquidGlassFill = backgroundColor == null && !highContrast;
    final effectiveRefraction = enableRefraction && glassEnabled;
    final useRefractionLayer =
        !highContrast &&
        !useAdaptiveGlass &&
        (useFallbackBlur || (effectiveRefraction && useLiquidGlassFill));
    final useSpecularRim =
        borderWidth > 0 && borderColor == null && !highContrast;

    final Color? solidColor;
    final Gradient? glassGradient;
    if (highContrast) {
      solidColor = backgroundColor ??
          (isDark
              ? colorScheme.surfaceContainerHigh
              : colorScheme.surfaceContainerLowest);
      glassGradient = null;
    } else if (useLiquidGlassFill) {
      solidColor = null;
      final midFill = Color.lerp(
        glassTokens.cardGlassFill,
        glassTokens.cardGlassFillBottom,
        0.45,
      )!;
      final frostScale = enableFrost ? 1.0 : 0.72;
      glassGradient = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const <double>[0.0, 0.45, 1.0],
        colors: <Color>[
          glassTokens.cardGlassFill.withValues(
            alpha: (glassTokens.cardGlassFill.a * frostScale).clamp(0.0, 1.0),
          ),
          midFill.withValues(
            alpha: (midFill.a * frostScale).clamp(0.0, 1.0),
          ),
          glassTokens.cardGlassFillBottom.withValues(
            alpha:
                (glassTokens.cardGlassFillBottom.a * frostScale).clamp(0.0, 1.0),
          ),
        ],
      );
    } else {
      solidColor = backgroundColor;
      glassGradient = null;
    }

    final resolvedSolidBorder = borderColor ??
        (highContrast ? colorScheme.outline : heroTokens.cardBorder);
    final resolvedShadows = shadows ?? heroTokens.cardShadows;
    final interactive = onTap != null || onLongPress != null;

    Widget content =
        padding != null ? Padding(padding: padding!, child: child) : child;

    if (interactive) {
      content = ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: CoinPouchSpacing.minTouchTarget,
        ),
        child: content,
      );
    }

    final topSheenColor = !highContrast && showTopSheen
        ? (isDark
              ? glassTokens.cardGlassBorderTop
              : glassTokens.specularRimTop)
        : Colors.transparent;

    if (topSheenColor.a > 0) {
      content = Stack(
        fit: StackFit.passthrough,
        children: <Widget>[
          content,
          Positioned(
            top: 0,
            left: borderRadius * 0.45,
            right: borderRadius * 0.45,
            height: 1.25,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: <Color>[
                      Colors.transparent,
                      topSheenColor,
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            left: borderRadius * 0.75,
            right: borderRadius * 0.75,
            height: 1.0,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: <Color>[
                      Colors.transparent,
                      glassTokens.cardGlassBorderBottom.withValues(
                        alpha: (glassTokens.cardGlassBorderBottom.a * 0.55)
                            .clamp(0.0, 1.0),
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

    if (interactive) {
      content = Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: radius,
          child: content,
        ),
      );
    }

    if (useAdaptiveGlass) {
      final adaptiveCard = Container(
        margin: margin,
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: resolvedShadows,
        ),
        child: AdaptiveGlass(
          shape: LiquidRoundedSuperellipse(borderRadius: borderRadius),
          quality: adaptiveGlassQuality,
          useOwnLayer: true,
          settings: adaptiveGlassSettings(
            isDark: isDark,
            enableFrost: enableFrost,
            backgroundColor: backgroundColor,
          ),
          child: content,
        ),
      );
      Widget wrapped = RepaintBoundary(child: adaptiveCard);
      if (interactive && enablePressScale) {
        wrapped = TactilePressScale(
          pressedScale: 0.97,
          enableHaptic: enableHaptic,
          child: wrapped,
        );
      }
      if (semanticLabel != null) {
        wrapped = Semantics(
          label: semanticLabel,
          button: interactive,
          child: wrapped,
        );
      }
      return wrapped;
    }

    Widget surfaceBody = DecoratedBox(
      decoration: BoxDecoration(
        color: solidColor,
        gradient: glassGradient,
        borderRadius: radius,
        border: borderWidth > 0 && !useSpecularRim
            ? Border.all(color: resolvedSolidBorder, width: borderWidth)
            : null,
      ),
      child: content,
    );

    if (useSpecularRim) {
      surfaceBody = CustomPaint(
        foregroundPainter: _GlassCardSpecularRimPainter(
          borderRadius: borderRadius,
          strokeWidth: borderWidth,
          topLeftColor: glassTokens.cardGlassBorderTop,
          bottomRightColor: glassTokens.cardGlassBorderBottom,
          innerCausticColor: topSheenColor.withValues(
            alpha: (topSheenColor.a * (isDark ? 0.22 : 0.34)).clamp(0.0, 1.0),
          ),
          enableFrostSatin: enableFrost && useLiquidGlassFill && !highContrast,
          isDark: isDark,
        ),
        child: surfaceBody,
      );
    }

    if (useRefractionLayer) {
      surfaceBody = LiquidGlassBackdrop(
        borderRadius: radius,
        bezelWidth: 16.0,
        refractionStrength: 10.5,
        chromaticDispersion: 1.5,
        tintAlpha: enableFrost ? (isDark ? 0.24 : 0.26) : (isDark ? 0.14 : 0.12),
        frostRadius: enableFrost ? 7.5 : 1.5,
        frostGrain: enableFrost ? 1.0 : 0.0,
        fallbackBlurSigma: useFallbackBlur ? effectiveSigma : 0.0,
        enableRefraction: effectiveRefraction,
        child: surfaceBody,
      );
    }

    Widget card = Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: resolvedShadows,
      ),
      child: ClipRRect(
        borderRadius: radius,
        clipBehavior: clipBehavior,
        child: surfaceBody,
      ),
    );

    if (useFallbackBlur) {
      card = RepaintBoundary(child: card);
    }

    if (interactive && enablePressScale) {
      card = TactilePressScale(
        pressedScale: 0.975,
        enableHaptic: enableHaptic,
        child: card,
      );
    }

    if (semanticLabel != null) {
      card = Semantics(
        label: semanticLabel,
        button: interactive,
        child: card,
      );
    }

    return card;
  }
}

class _GlassCardSpecularRimPainter extends CustomPainter {
  const _GlassCardSpecularRimPainter({
    required this.borderRadius,
    required this.strokeWidth,
    required this.topLeftColor,
    required this.bottomRightColor,
    required this.innerCausticColor,
    this.enableFrostSatin = false,
    this.isDark = false,
  });

  final double borderRadius;
  final double strokeWidth;
  final Color topLeftColor;
  final Color bottomRightColor;
  final Color innerCausticColor;
  final bool enableFrostSatin;
  final bool isDark;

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
    final effectiveRadius = (borderRadius - inset).clamp(0.0, borderRadius);
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(effectiveRadius),
    );

    if (enableFrostSatin) {
      final sheenColor = isDark ? const Color(0xFFE0F2FE) : Colors.white;
      final diagonalVeil = Paint()
        ..style = PaintingStyle.fill
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const <double>[0.0, 0.42, 0.78, 1.0],
          colors: <Color>[
            sheenColor.withValues(alpha: isDark ? 0.05 : 0.09),
            sheenColor.withValues(alpha: isDark ? 0.02 : 0.04),
            Colors.transparent,
            sheenColor.withValues(alpha: isDark ? 0.015 : 0.025),
          ],
        ).createShader(rect);
      canvas.drawRRect(rrect, diagonalVeil);

      final radialSatin = Paint()
        ..style = PaintingStyle.fill
        ..shader = RadialGradient(
          center: const Alignment(-0.82, -0.88),
          radius: 1.15,
          colors: <Color>[
            sheenColor.withValues(alpha: isDark ? 0.055 : 0.10),
            Colors.transparent,
          ],
        ).createShader(rect);
      canvas.drawRRect(rrect, radialSatin);
    }

    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const <double>[0.0, 0.36, 0.68, 1.0],
        colors: <Color>[
          topLeftColor,
          Color.lerp(topLeftColor, bottomRightColor, 0.45)!,
          bottomRightColor.withValues(alpha: (bottomRightColor.a * 0.48).clamp(0.0, 1.0)),
          bottomRightColor,
        ],
      ).createShader(rect);

    canvas.drawRRect(rrect, rimPaint);

    if (innerCausticColor.a > 0 && size.width > 16 && size.height > 16) {
      final innerInset = strokeWidth + 0.85;
      final innerRect = Rect.fromLTWH(
        innerInset,
        innerInset,
        (size.width - innerInset * 2).clamp(0.0, size.width),
        (size.height - innerInset * 2).clamp(0.0, size.height),
      );
      final innerRadius = (borderRadius - innerInset).clamp(0.0, borderRadius);
      final innerRRect = RRect.fromRectAndRadius(
        innerRect,
        Radius.circular(innerRadius),
      );
      final innerPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = enableFrostSatin ? 0.95 : 0.75
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const <double>[0.0, 0.45, 1.0],
          colors: <Color>[
            enableFrostSatin
                ? innerCausticColor.withValues(
                    alpha: (innerCausticColor.a * 1.2).clamp(0.0, 1.0),
                  )
                : innerCausticColor,
            enableFrostSatin
                ? innerCausticColor.withValues(
                    alpha: (innerCausticColor.a * 0.16).clamp(0.0, 1.0),
                  )
                : Colors.transparent,
            innerCausticColor.withValues(
              alpha: (innerCausticColor.a * (enableFrostSatin ? 0.55 : 0.45))
                  .clamp(0.0, 1.0),
            ),
          ],
        ).createShader(innerRect);
      canvas.drawRRect(innerRRect, innerPaint);
    }
  }

  @override
  bool shouldRepaint(_GlassCardSpecularRimPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.topLeftColor != topLeftColor ||
        oldDelegate.bottomRightColor != bottomRightColor ||
        oldDelegate.innerCausticColor != innerCausticColor ||
        oldDelegate.enableFrostSatin != enableFrostSatin ||
        oldDelegate.isDark != isDark;
  }
}
