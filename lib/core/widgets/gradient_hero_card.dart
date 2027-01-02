import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_tokens.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/coinpouch_hero_tokens.dart';
import '../money/money.dart';
import 'glass_surface.dart';
import 'money_text.dart';
import 'motion_primitives.dart';

/// Visual palette variants for [GradientHeroCard].
enum GradientHeroVariant {
  /// Unified Cobalt -> Royal Sapphire -> Deep Emerald-Teal signature hero
  /// (Dashboard Overview, Quick Note, and Daily Ledger).
  cashflow,

  /// Unified Cobalt -> Royal Sapphire -> Deep Emerald-Teal signature hero
  /// shared across Subscription Radar Card 1 for consistent brand cohesion.
  subscription,
}

/// Signature focal gradient hero card with GPU-light radial glow orbs painted
/// via [CustomPainter] inside a [RepaintBoundary] (zero scrolling backdrop blur)
/// (`docs/UI_V2_UPGRADE_SPEC.md` §1.3 & v3.1 translucent 50% glass update).
class GradientHeroCard extends StatelessWidget {
  const GradientHeroCard({
    super.key,
    required this.child,
    this.variant = GradientHeroVariant.cashflow,
    this.gradient,
    this.opacity = 0.50,
    this.padding = const EdgeInsets.all(CoinPouchSpacing.lg),
    this.borderRadius = CoinPouchRadius.hero,
    this.onTap,
    this.semanticLabel,
    this.enablePressScale = true,
    this.translucentGlassTint = false,
  });

  final Widget child;
  final GradientHeroVariant variant;
  final Gradient? gradient;

  /// Translucent fill opacity multiplier applied to every stop of the hero
  /// gradient (defaults to `0.50` so all hero cards share unified 50% glass).
  final double opacity;

  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final bool enablePressScale;

  /// When `true`, softens the hero gradient into a crystal-translucent tint
  /// veil and omits duplicate outer shadows so an outer [GlassSurface] /
  /// `AdaptiveGlass` refraction layer and specular rim shine through clearly.
  final bool translucentGlassTint;

  static Gradient _applyOpacityToGradient(Gradient source, double opacity) {
    final factor = opacity.clamp(0.0, 1.0);
    final scaledColors = source.colors
        .map((c) => c.withValues(alpha: c.a * factor))
        .toList(growable: false);
    if (source is LinearGradient) {
      return LinearGradient(
        begin: source.begin,
        end: source.end,
        colors: scaledColors,
        stops: source.stops,
        tileMode: source.tileMode,
        transform: source.transform,
      );
    }
    if (source is RadialGradient) {
      return RadialGradient(
        center: source.center,
        radius: source.radius,
        colors: scaledColors,
        stops: source.stops,
        tileMode: source.tileMode,
        focal: source.focal,
        focalRadius: source.focalRadius,
        transform: source.transform,
      );
    }
    if (source is SweepGradient) {
      return SweepGradient(
        center: source.center,
        startAngle: source.startAngle,
        endAngle: source.endAngle,
        colors: scaledColors,
        stops: source.stops,
        tileMode: source.tileMode,
        transform: source.transform,
      );
    }
    return LinearGradient(
      begin: const Alignment(-1.0, -0.85),
      end: const Alignment(1.0, 0.95),
      colors: scaledColors,
      stops: source.stops,
    );
  }

  @override
  Widget build(BuildContext context) {
    final heroTokens = Theme.of(context).heroTokens;
    final radius = BorderRadius.all(Radius.circular(borderRadius));
    final clampedOpacity = (translucentGlassTint ? opacity * 0.68 : opacity)
        .clamp(0.0, 1.0);
    final baseGradient =
        gradient ??
        switch (variant) {
          GradientHeroVariant.cashflow ||
          GradientHeroVariant.subscription => heroTokens.cashflowGradient,
        };
    final resolvedGradient = _applyOpacityToGradient(
      baseGradient,
      clampedOpacity,
    );

    final orbScale = clampedOpacity <= 0.0
        ? 0.0
        : (0.35 + 0.65 * clampedOpacity);
    final primaryOrbColor = heroTokens.orbPrimaryColor.withValues(
      alpha: heroTokens.orbPrimaryColor.a * orbScale,
    );
    final secondaryOrbColor = heroTokens.orbSecondaryColor.withValues(
      alpha: heroTokens.orbSecondaryColor.a * orbScale,
    );

    final shadowScale = clampedOpacity >= 0.999
        ? 1.0
        : (0.45 + 0.55 * clampedOpacity);
    final resolvedShadows = translucentGlassTint
        ? const <BoxShadow>[]
        : (clampedOpacity >= 0.999
              ? heroTokens.heroShadows
              : heroTokens.heroShadows
                    .map(
                      (shadow) => BoxShadow(
                        color: shadow.color.withValues(
                          alpha: shadow.color.a * shadowScale,
                        ),
                        offset: shadow.offset,
                        blurRadius: shadow.blurRadius,
                        spreadRadius: shadow.spreadRadius,
                        blurStyle: shadow.blurStyle,
                      ),
                    )
                    .toList(growable: false));

    Widget body = Padding(
      padding: padding,
      child: child,
    );

    if (onTap != null) {
      body = Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          splashColor: heroTokens.onHeroPrimary.withValues(alpha: 0.14),
          highlightColor: heroTokens.onHeroPrimary.withValues(alpha: 0.08),
          child: body,
        ),
      );
    }

    Widget hero = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: resolvedShadows,
      ),
      child: ClipRRect(
        borderRadius: radius,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: resolvedGradient,
                    borderRadius: radius,
                  ),
                  child: Stack(
                    children: <Widget>[
                      Positioned.fill(
                        child: IgnorePointer(
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: _HeroOrbsPainter(
                                primaryOrbColor: primaryOrbColor,
                                secondaryOrbColor: secondaryOrbColor,
                                borderRadius: borderRadius,
                                heroBorderColor: heroTokens.heroBorder,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 0,
                        left: borderRadius * 0.55,
                        right: borderRadius * 0.55,
                        height: 1.5,
                        child: const IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: <Color>[
                                  Colors.transparent,
                                  Color(0x99FFFFFF),
                                  Color(0x557DD3FC),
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
                        child: const IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: <Color>[
                                  Colors.transparent,
                                  Color(0x556EE7B7),
                                  Color(0x4438BDF8),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      body,
                    ],
                  ),
                ),
      ),
    );

    if (onTap != null && enablePressScale) {
      hero = TactilePressScale(
        pressedScale: 0.988,
        child: hero,
      );
    }

    if (semanticLabel != null) {
      hero = Semantics(
        label: semanticLabel,
        button: onTap != null,
        child: hero,
      );
    }

    return hero;
  }
}

/// Luminous frosted Liquid Glass metric pill designed to sit cleanly inside
/// [GradientHeroCard] with WCAG AA/AAA white tabular text contrast
/// (`docs/UI_V3_SPEC.md` §2.2 & §7.1).
class HeroMetricPill extends StatelessWidget {
  const HeroMetricPill({
    super.key,
    required this.label,
    this.amount,
    this.valueText,
    this.forcePlusSign = false,
    this.leadingIcon,
    this.trailingIcon,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    this.enableBlur = true,
    this.animateAmount = true,
  }) : assert(
         amount != null || valueText != null,
         'Provide either amount or valueText to HeroMetricPill.',
       );

  final String label;
  final Money? amount;
  final String? valueText;
  final bool forcePlusSign;
  final IconData? leadingIcon;
  final IconData? trailingIcon;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final bool enableBlur;
  final bool animateAmount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heroTokens = theme.heroTokens;
    final textTheme = theme.textTheme;
    const radius = BorderRadius.all(Radius.circular(CoinPouchRadius.md));

    final valueStyle = (textTheme.titleSmall ?? const TextStyle(fontSize: 14)).tabular.copyWith(
      color: heroTokens.onHeroPrimary,
      fontWeight: FontWeight.w600,
    );

    final labelStyle = (textTheme.labelSmall ?? const TextStyle(fontSize: 11)).copyWith(
      color: heroTokens.onHeroSecondary,
    );

    Widget content = Padding(
      padding: padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (leadingIcon != null) ...<Widget>[
                ExcludeSemantics(
                  child: Icon(
                    leadingIcon,
                    size: 12,
                    color: heroTokens.onHeroSecondary,
                  ),
                ),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  label,
                  style: labelStyle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (trailingIcon != null) ...<Widget>[
                const SizedBox(width: 2),
                ExcludeSemantics(
                  child: Icon(
                    trailingIcon,
                    size: 13,
                    color: heroTokens.onHeroSecondary,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 3),
          if (amount != null)
            animateAmount
                ? AnimatedMoneyText(
                    amount!,
                    style: valueStyle,
                    forcePlusSign: forcePlusSign,
                    scaleDown: true,
                    animateOnMount: false,
                  )
                : MoneyText(
                    amount!,
                    style: valueStyle,
                    forcePlusSign: forcePlusSign,
                    scaleDown: true,
                  )
          else
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                valueText!,
                style: valueStyle,
                maxLines: 1,
              ),
            ),
        ],
      ),
    );

    if (onTap != null) {
      content = ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: CoinPouchSpacing.minTouchTarget,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            splashColor: heroTokens.onHeroPrimary.withValues(alpha: 0.16),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: content,
            ),
          ),
        ),
      );
    }

    final pill = GlassSurface(
      variant: GlassSurfaceVariant.heroPill,
      borderRadius: radius,
      borderColor: heroTokens.pillBorder,
      enableBlur: enableBlur,
      child: content,
    );

    if (onTap != null) {
      return TactilePressScale(
        pressedScale: 0.975,
        child: pill,
      );
    }
    return pill;
  }
}

/// High-contrast budget progress bar designed for [GradientHeroCard], driven
/// strictly by integer basis points (`0..10000+`, zero floating-point money)
/// with smooth color-lerp and bounded sweep animation.
class HeroBudgetProgressBar extends StatelessWidget {
  const HeroBudgetProgressBar({
    super.key,
    required this.consumedBps,
    this.height = 6,
    this.semanticLabel,
    this.animateOnMount = true,
  });

  /// Consumed budget percentage in integer basis points (`8000` == `80%`,
  /// `> 10000` == over budget).
  final int consumedBps;
  final double height;
  final String? semanticLabel;
  final bool animateOnMount;

  @override
  Widget build(BuildContext context) {
    final heroTokens = Theme.of(context).heroTokens;
    final clampedBps = consumedBps.clamp(0, 10000);
    final fillFraction = clampedBps / 10000.0;

    final Color fillColor;
    if (consumedBps > 10000) {
      fillColor = heroTokens.progressOverBudget;
    } else if (consumedBps >= 8000) {
      fillColor = heroTokens.progressWarning;
    } else {
      fillColor = heroTokens.progressSafe;
    }

    final sweepDuration = CoinPouchMotion.resolveDuration(
      context,
      CoinPouchMotion.counterRoll,
    );
    final colorDuration = CoinPouchMotion.resolveDuration(
      context,
      CoinPouchMotion.enterStandard,
    );
    final radius = BorderRadius.all(Radius.circular(height));

    final bar = ClipRRect(
      borderRadius: radius,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(color: heroTokens.progressTrack),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(
                begin: animateOnMount ? 0.0 : fillFraction,
                end: fillFraction,
              ),
              duration: sweepDuration,
              curve: CoinPouchMotion.emphasizedDecel,
              builder: (context, animatedFraction, _) {
                return FractionallySizedBox(
                  widthFactor: animatedFraction.clamp(0.0, 1.0),
                  heightFactor: 1,
                  child: AnimatedContainer(
                    duration: colorDuration,
                    curve: CoinPouchMotion.enterCurve,
                    decoration: BoxDecoration(
                      color: fillColor,
                      borderRadius: radius,
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: <Color>[
                          fillColor.withValues(alpha: 0.88),
                          fillColor,
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );

    if (semanticLabel != null) {
      return Semantics(
        label: semanticLabel,
        child: bar,
      );
    }
    return bar;
  }
}

class _HeroOrbsPainter extends CustomPainter {
  const _HeroOrbsPainter({
    required this.primaryOrbColor,
    required this.secondaryOrbColor,
    required this.borderRadius,
    required this.heroBorderColor,
  });

  final Color primaryOrbColor;
  final Color secondaryOrbColor;
  final double borderRadius;
  final Color heroBorderColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }

    // 1. Multi-layer upper-right silk glow orb.
    final topRightCenter = Offset(size.width * 0.90, -size.height * 0.14);
    final topRightRadius = size.width * 0.62;
    if (topRightRadius > 0) {
      final paint1 = Paint()
        ..shader = RadialGradient(
          stops: const <double>[0.0, 0.38, 0.72, 1.0],
          colors: <Color>[
            primaryOrbColor,
            primaryOrbColor.withValues(alpha: primaryOrbColor.a * 0.44),
            primaryOrbColor.withValues(alpha: primaryOrbColor.a * 0.14),
            primaryOrbColor.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: topRightCenter, radius: topRightRadius));
      canvas.drawCircle(topRightCenter, topRightRadius, paint1);
    }

    // 2. Soft lower-left emerald-teal silk orb.
    final bottomLeftCenter = Offset(size.width * 0.08, size.height * 1.08);
    final bottomLeftRadius = size.width * 0.52;
    if (bottomLeftRadius > 0) {
      final paint2 = Paint()
        ..shader = RadialGradient(
          stops: const <double>[0.0, 0.42, 0.76, 1.0],
          colors: <Color>[
            secondaryOrbColor,
            secondaryOrbColor.withValues(alpha: secondaryOrbColor.a * 0.46),
            secondaryOrbColor.withValues(alpha: secondaryOrbColor.a * 0.12),
            secondaryOrbColor.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: bottomLeftCenter, radius: bottomLeftRadius));
      canvas.drawCircle(bottomLeftCenter, bottomLeftRadius, paint2);
    }

    // 3. Soft center-left translucent silk mist to create optical depth.
    final topLeftMistCenter = Offset(size.width * 0.18, size.height * 0.12);
    final topLeftMistRadius = size.width * 0.38;
    if (topLeftMistRadius > 0) {
      final paintMist = Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            primaryOrbColor.withValues(alpha: primaryOrbColor.a * 0.36),
            primaryOrbColor.withValues(alpha: 0),
          ],
        ).createShader(
          Rect.fromCircle(center: topLeftMistCenter, radius: topLeftMistRadius),
        );
      canvas.drawCircle(topLeftMistCenter, topLeftMistRadius, paintMist);
    }

    // 4. Mid-right diagonal specular mesh orb bridging blue & teal stops.
    final midMeshCenter = Offset(size.width * 0.68, size.height * 0.42);
    final midMeshRadius = size.width * 0.40;
    if (midMeshRadius > 0) {
      final midColor = Color.lerp(primaryOrbColor, secondaryOrbColor, 0.45)!;
      final paint3 = Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            midColor.withValues(alpha: midColor.a * 0.50),
            midColor.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: midMeshCenter, radius: midMeshRadius));
      canvas.drawCircle(midMeshCenter, midMeshRadius, paint3);
    }

    // 5. Refined diagonal crystal glaze sheen band sweeping across the card.
    final glazeRect = Offset.zero & size;
    final glazePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment(-1.0, -0.8),
        end: Alignment(1.0, 0.8),
        stops: <double>[0.0, 0.24, 0.38, 0.52, 0.66, 1.0],
        colors: <Color>[
          Color(0x22FFFFFF),
          Color(0x0AFFFFFF),
          Color(0x1CFFFFFF),
          Color(0x05FFFFFF),
          Color(0x00FFFFFF),
          Color(0x106EE7B7),
        ],
      ).createShader(glazeRect);
    canvas.drawRect(glazeRect, glazePaint);

    // 6. Dual-side Fresnel highlight arcs framing top-left key & bottom-right bounce.
    const inset = 0.75;
    final rimRect = Rect.fromLTWH(
      inset,
      inset,
      (size.width - inset * 2).clamp(0.0, size.width),
      (size.height - inset * 2).clamp(0.0, size.height),
    );
    final rimRadius = (borderRadius - inset).clamp(0.0, borderRadius);
    final rimRRect = RRect.fromRectAndRadius(rimRect, Radius.circular(rimRadius));
    final fresnelPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const <double>[0.0, 0.30, 0.55, 0.78, 1.0],
        colors: <Color>[
          const Color(0xB8FFFFFF),
          heroBorderColor.withValues(alpha: (heroBorderColor.a * 0.62).clamp(0.0, 1.0)),
          const Color(0x14FFFFFF),
          const Color(0x5238BDF8),
          const Color(0x886EE7B7),
        ],
      ).createShader(rimRect);
    canvas.drawRRect(rimRRect, fresnelPaint);
  }

  @override
  bool shouldRepaint(_HeroOrbsPainter oldDelegate) {
    return oldDelegate.primaryOrbColor != primaryOrbColor ||
        oldDelegate.secondaryOrbColor != secondaryOrbColor ||
        oldDelegate.borderRadius != borderRadius ||
        oldDelegate.heroBorderColor != heroBorderColor;
  }
}
