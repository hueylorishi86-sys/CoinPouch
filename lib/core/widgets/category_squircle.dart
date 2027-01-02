import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_tokens.dart';
import '../../app/theme/coinpouch_category_colors.dart';

/// Standard sizing presets for [CategorySquircle] (`docs/UI_V2_UPGRADE_SPEC.md` §1.4).
enum CategorySquircleSize {
  /// `32×32dp` squircle (`9dp` radius, `16dp` icon) — chart legends & compact rows.
  compact(dimension: 32, borderRadius: 9, iconSize: 16),

  /// `40×40dp` squircle (`12dp` radius, `20dp` icon) — ledger & settings rows.
  standard(dimension: 40, borderRadius: 12, iconSize: 20),

  /// `44×44dp` squircle (`14dp` radius, `22dp` icon) — category picker & sub cards.
  picker(dimension: 44, borderRadius: 14, iconSize: 22);

  const CategorySquircleSize({
    required this.dimension,
    required this.borderRadius,
    required this.iconSize,
  });

  final double dimension;
  final double borderRadius;
  final double iconSize;
}

/// Harmonious rounded category icon squircle with WCAG-verified tinted well and
/// Material Rounded vector icon (`docs/UI_V2_UPGRADE_SPEC.md` §1.4).
///
/// Works cleanly both with an explicit [CategoryStyleToken] or via
/// [CategorySquircle.byKey] using a `categoryDbValue` string (zero coupling to
/// feature/domain enum types).
class CategorySquircle extends StatelessWidget {
  const CategorySquircle({
    super.key,
    required CategoryStyleToken this.token,
    this.iconOverride,
    this.iconBuilder,
    this.size = CategorySquircleSize.standard,
    this.selected = false,
    this.semanticLabel,
  }) : categoryKey = null;

  /// Resolves the matching [CategoryStyleToken] from
  /// `Theme.of(context).categoryColors.forDbValue(categoryKey)`.
  const CategorySquircle.byKey({
    super.key,
    required String this.categoryKey,
    this.iconOverride,
    this.iconBuilder,
    this.size = CategorySquircleSize.standard,
    this.selected = false,
    this.semanticLabel,
  }) : token = null;

  final CategoryStyleToken? token;
  final String? categoryKey;
  final IconData? iconOverride;
  final Widget Function(double iconSize, Color iconColor)? iconBuilder;
  final CategorySquircleSize size;
  final bool selected;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final resolvedToken =
        token ?? Theme.of(context).categoryColors.forDbValue(categoryKey!);
    final iconData = iconOverride ?? resolvedToken.icon;
    final effectiveBg = selected
        ? Color.alphaBlend(
            resolvedToken.foreground.withValues(alpha: 0.14),
            resolvedToken.background,
          )
        : resolvedToken.background;

    final box = AnimatedContainer(
      duration: CoinPouchMotion.resolveDuration(
        context,
        CoinPouchMotion.exitStandard,
      ),
      curve: CoinPouchMotion.enterCurve,
      width: size.dimension,
      height: size.dimension,
      decoration: BoxDecoration(
        color: effectiveBg,
        borderRadius: BorderRadius.all(Radius.circular(size.borderRadius)),
        border: Border.all(
          color: selected ? resolvedToken.foreground : Colors.transparent,
          width: 2,
        ),
      ),
      child: Center(
        child: ExcludeSemantics(
          child: iconBuilder != null
              ? iconBuilder!(size.iconSize, resolvedToken.foreground)
              : Icon(
                  iconData,
                  size: size.iconSize,
                  color: resolvedToken.foreground,
                ),
        ),
      ),
    );

    if (semanticLabel != null) {
      return Semantics(
        label: semanticLabel,
        selected: selected,
        image: true,
        child: box,
      );
    }

    return box;
  }
}
