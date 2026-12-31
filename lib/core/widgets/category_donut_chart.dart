import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_tokens.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/coinpouch_category_colors.dart';
import '../../app/theme/coinpouch_glass_tokens.dart';
import '../money/money.dart';
import 'category_squircle.dart';
import 'money_text.dart';

/// Pure-Flutter data model for a single slice of [CategoryDonutChart] or
/// [MiniCategoryRing]. Decoupled from domain enums so charts stay reusable.
@immutable
final class DonutSliceData {
  const DonutSliceData({
    required this.key,
    required this.label,
    required this.amount,
    required this.shareBps,
    required this.color,
    this.icon,
    this.categoryToken,
    this.entryCount = 0,
  });

  final String key;
  final String label;
  final Money amount;

  /// Proportion in integer basis points (`0..10000`, e.g., `2840` == `28.4%`).
  final int shareBps;
  final Color color;
  final IconData? icon;
  final CategoryStyleToken? categoryToken;
  final int entryCount;

  /// Alias for [key] supporting semantic slice identifiers.
  String get id => key;
}

/// Alias for [DonutSliceData] for ergonomic chart drill-down callbacks.
typedef CategoryChartSlice = DonutSliceData;

/// Formats integer basis points (`0..10000`) into an exact 1-decimal percentage
/// string (e.g., `2840 -> '28.4%'`) using strictly integer division/modulo.
String formatBasisPointsPercent(int shareBps) {
  final safeBps = shareBps < 0 ? 0 : shareBps;
  final tenths = (safeBps + 5) ~/ 10;
  final whole = tenths ~/ 10;
  final frac = tenths % 10;
  return '$whole.$frac%';
}

/// Builds a harmonious stepped tonal palette from a rich [seed] color (index 0,
/// largest slice at 12 o'clock) smoothly fading toward lighter mint/sky pastel
/// steps across [count] slices while preserving crisp separation on both Light
/// and Dark Liquid Glass surfaces.
List<Color> buildSteppedTonalPalette(
  Color seed,
  int count, {
  required bool isDark,
}) {
  if (count <= 0) {
    return const <Color>[];
  }
  if (count == 1) {
    return <Color>[seed];
  }

  final baseHsl = HSLColor.fromColor(seed);
  final targetLightness = isDark
      ? math.max(baseHsl.lightness + 0.28, 0.76).clamp(0.68, 0.82)
      : math.max(baseHsl.lightness + 0.36, 0.86).clamp(0.76, 0.88);
  final targetSaturation = isDark
      ? (baseHsl.saturation * 0.74).clamp(0.32, 0.78)
      : (baseHsl.saturation * 0.68).clamp(0.26, 0.72);

  return List<Color>.generate(count, (index) {
    if (index == 0) {
      return seed;
    }
    final t = index / (count - 1);
    final hue = (baseHsl.hue + (5.0 * t)) % 360.0;
    final saturation = lerpDouble(baseHsl.saturation, targetSaturation, t)!;
    final lightness = lerpDouble(baseHsl.lightness, targetLightness, t)!;
    return HSLColor.fromAHSL(1.0, hue, saturation, lightness).toColor();
  }, growable: false);
}

Color _tonalIconForeground(Color fill) {
  if (fill.computeLuminance() > 0.44) {
    final hsl = HSLColor.fromColor(fill);
    return hsl
        .withLightness(0.18)
        .withSaturation((hsl.saturation * 0.75).clamp(0.25, 0.65))
        .toColor();
  }
  return Colors.white;
}

Color _readableAccentTextColor(
  Color sliceColor, {
  required Color? seedColor,
  required bool isDark,
}) {
  if (seedColor == null) {
    return sliceColor;
  }
  if (isDark) {
    final hsl = HSLColor.fromColor(sliceColor);
    return hsl.withLightness(hsl.lightness.clamp(0.58, 0.82)).toColor();
  }
  final blended = Color.lerp(sliceColor, seedColor, 0.65)!;
  final hsl = HSLColor.fromColor(blended);
  return hsl.withLightness(hsl.lightness.clamp(0.24, 0.40)).toColor();
}

/// Computes visual sweep angles (in radians) summing to `2π` for [slices].
///
/// When there are multiple positive slices, applies a subtle minimum sweep
/// floor ([minVisualSweep]) so tiny expense shares remain visible and tappable,
/// proportionally scaling down larger slices so the full ring stays closed.
/// Display percentage labels remain strictly tied to exact integer `shareBps`.
List<double> _computeVisualSweeps(
  List<DonutSliceData> slices, {
  double minVisualSweep = 0.055,
}) {
  const fullCircle = 2 * math.pi;
  final count = slices.length;
  if (count == 0) {
    return const <double>[];
  }
  final totalMinor = slices.fold<int>(
    0,
    (acc, slice) =>
        acc + (slice.amount.amountMinor > 0 ? slice.amount.amountMinor : 0),
  );
  if (totalMinor <= 0) {
    return List<double>.filled(count, 0.0, growable: false);
  }
  if (count == 1) {
    return const <double>[fullCircle];
  }

  final effectiveMin = math.min(minVisualSweep, fullCircle / (count * 1.5));
  final raw = List<double>.generate(
    count,
    (i) => slices[i].amount.amountMinor > 0
        ? (slices[i].amount.amountMinor / totalMinor) * fullCircle
        : 0.0,
    growable: false,
  );
  final locked = List<bool>.filled(count, false);
  final sweeps = List<double>.from(raw, growable: false);

  while (true) {
    var lockedSum = 0.0;
    var freeRawSum = 0.0;
    var newlyLocked = false;

    for (var i = 0; i < count; i++) {
      if (raw[i] <= 0) {
        sweeps[i] = 0.0;
        locked[i] = true;
        continue;
      }
      if (locked[i]) {
        lockedSum += sweeps[i];
      } else {
        freeRawSum += raw[i];
      }
    }

    if (freeRawSum <= 0) {
      break;
    }

    final remainingAngle = fullCircle - lockedSum;
    for (var i = 0; i < count; i++) {
      if (locked[i]) {
        continue;
      }
      final scaled = (raw[i] / freeRawSum) * remainingAngle;
      if (scaled < effectiveMin) {
        sweeps[i] = effectiveMin;
        locked[i] = true;
        newlyLocked = true;
      } else {
        sweeps[i] = scaled;
      }
    }

    if (!newlyLocked) {
      break;
    }
  }

  return sweeps;
}

/// Animated, interactive pure-Flutter [CustomPainter] flat-segmented Category
/// Donut Chart wrapped in [RepaintBoundary].
///
/// - Renders clean architectural flat butt-ended segments (`StrokeCap.butt`)
///   meeting seamlessly edge-to-edge (zero radial divider gaps), an airy hollow
///   center, distinct per-category colors by default, and an optional stepped
///   tonal palette via [tonalSeedColor].
/// - Starts at **12 o'clock (`-π/2`)** and sweeps clockwise.
/// - Supports polar tap hit-testing on the ring AND interactive ranked legend
///   rows (`Key('donut_legend_${slice.id}')`).
/// - Supports inline expandable category drill-down via [expandedDetailBuilder]:
///   tapping a category row (or donut slice) smoothly expands an inline frosted
///   glass detail panel right beneath that category row.
class CategoryDonutChart extends StatefulWidget {
  const CategoryDonutChart({
    super.key,
    required this.slices,
    required this.totalAmount,
    required this.centerLabel,
    required this.emptyMessage,
    this.entryCountFormatter,
    this.sliceSemanticsFormatter,
    this.selectedKey,
    this.onSliceSelected,
    this.onSliceConfirmed,
    this.expandedDetailBuilder,
    this.tonalSeedColor,
    this.chartSize = 248,
    this.showLegend = true,
  });

  final List<DonutSliceData> slices;
  final Money totalAmount;
  final String centerLabel;
  final String emptyMessage;
  final String Function(int count)? entryCountFormatter;
  final String Function(DonutSliceData slice, String percentText)?
      sliceSemanticsFormatter;

  /// Optional externally controlled selected slice key. When `null` and
  /// [onSliceSelected] is not strictly controlling state, internal state tracks
  /// selection cleanly.
  final String? selectedKey;
  final ValueChanged<String?>? onSliceSelected;
  final ValueChanged<DonutSliceData>? onSliceConfirmed;

  /// Optional builder rendering an inline frosted glass drill-down panel right
  /// underneath the currently selected category legend row (e.g., individual
  /// transactions belonging to that category). When non-null, each legend row
  /// also displays a rotating chevron affordance.
  final Widget Function(BuildContext context, DonutSliceData slice)?
      expandedDetailBuilder;

  /// Optional seed color enabling a stepped monochromatic tonal palette across
  /// the donut segments, circular legend icon badges, horizontal bars, and
  /// expanded detail accents. When `null`, each slice's own [DonutSliceData.color]
  /// is used directly.
  final Color? tonalSeedColor;

  final double chartSize;
  final bool showLegend;

  @override
  State<CategoryDonutChart> createState() => _CategoryDonutChartState();
}

class _CategoryDonutChartState extends State<CategoryDonutChart> {
  static const double _baseStrokeWidth = 44.0;
  static const double _selectedStrokeWidth = 50.0;
  static const double _outerInset = 10.0;
  static const double _minVisualSweep = 0.055;

  String? _internalSelectedKey;
  String? _animatingSelectedKey;

  String? get _effectiveSelectedKey =>
      widget.selectedKey ?? _internalSelectedKey;

  List<DonutSliceData> get _positiveSlices => widget.slices
      .where((slice) => slice.amount.amountMinor > 0)
      .toList(growable: false);

  @override
  void initState() {
    super.initState();
    _animatingSelectedKey = widget.selectedKey;
  }

  @override
  void didUpdateWidget(covariant CategoryDonutChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_internalSelectedKey != null &&
        !widget.slices.any((slice) => slice.key == _internalSelectedKey)) {
      _internalSelectedKey = null;
    }
    if (widget.selectedKey != null) {
      _animatingSelectedKey = widget.selectedKey;
    }
  }

  void _selectKey(String? key, {DonutSliceData? tappedSlice}) {
    final current = _effectiveSelectedKey;
    final next = current == key ? null : key;

    if (next != current || tappedSlice != null) {
      CoinPouchHaptics.selection();
    }

    if (current != null && current == key && tappedSlice != null) {
      widget.onSliceConfirmed?.call(tappedSlice);
    }

    if (next != null) {
      _animatingSelectedKey = next;
    }

    if (widget.selectedKey == null) {
      setState(() {
        _internalSelectedKey = next;
      });
    }
    widget.onSliceSelected?.call(next);
  }

  void _handleRingTap(TapUpDetails details, List<DonutSliceData> activeSlices) {
    if (activeSlices.isEmpty) {
      return;
    }
    final size = widget.chartSize;
    final center = Offset(size / 2, size / 2);
    final dx = details.localPosition.dx - center.dx;
    final dy = details.localPosition.dy - center.dy;
    final distance = math.sqrt(dx * dx + dy * dy);

    final outerRadius = (size / 2) - _outerInset;
    final innerRadius = outerRadius - _baseStrokeWidth;

    if (distance < innerRadius - 14 || distance > outerRadius + 14) {
      if (_effectiveSelectedKey != null) {
        _selectKey(null);
      }
      return;
    }

    var theta = math.atan2(dy, dx) + (math.pi / 2);
    if (theta < 0) {
      theta += 2 * math.pi;
    }

    final visualSweeps = _computeVisualSweeps(
      activeSlices,
      minVisualSweep: _minVisualSweep,
    );
    var cursor = 0.0;
    for (var i = 0; i < activeSlices.length; i++) {
      final sweep = visualSweeps[i];
      if (sweep <= 0) {
        continue;
      }
      final end = cursor + sweep;
      if (theta >= cursor && theta <= end) {
        _selectKey(activeSlices[i].key, tappedSlice: activeSlices[i]);
        return;
      }
      cursor = end;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final isDark = theme.brightness == Brightness.dark;
    final activeSlices = _positiveSlices;
    final isEmpty = activeSlices.isEmpty || widget.totalAmount.amountMinor <= 0;
    final isTonal = widget.tonalSeedColor != null;

    final tonalColors = isTonal
        ? buildSteppedTonalPalette(
            widget.tonalSeedColor!,
            activeSlices.length,
            isDark: isDark,
          )
        : const <Color>[];

    final paintedSlices = isTonal
        ? <DonutSliceData>[
            for (var i = 0; i < activeSlices.length; i++)
              DonutSliceData(
                key: activeSlices[i].key,
                label: activeSlices[i].label,
                amount: activeSlices[i].amount,
                shareBps: activeSlices[i].shareBps,
                color: tonalColors[i],
                icon: activeSlices[i].icon,
                categoryToken: activeSlices[i].categoryToken,
                entryCount: activeSlices[i].entryCount,
              ),
          ]
        : activeSlices;

    final maxSliceMinor = activeSlices.fold<int>(
      0,
      (acc, slice) => math.max(acc, slice.amount.amountMinor),
    );

    DonutSliceData? selectedSlice;
    Color? selectedEffectiveColor;
    final selectedKey = _effectiveSelectedKey;
    if (selectedKey != null) {
      for (var i = 0; i < activeSlices.length; i++) {
        if (activeSlices[i].key == selectedKey) {
          selectedSlice = activeSlices[i];
          selectedEffectiveColor = paintedSlices[i].color;
          break;
        }
      }
    }

    final centerTitle = selectedSlice?.label ?? widget.centerLabel;
    final centerAmount = selectedSlice?.amount ?? widget.totalAmount;
    final centerPercent = selectedSlice != null
        ? formatBasisPointsPercent(selectedSlice.shareBps)
        : null;
    final centerTitleColor = selectedSlice != null
        ? (isTonal
              ? _readableAccentTextColor(
                  selectedEffectiveColor!,
                  seedColor: widget.tonalSeedColor,
                  isDark: isDark,
                )
              : (selectedSlice.categoryToken?.foreground ??
                    selectedSlice.color))
        : colorScheme.onSurfaceVariant;

    final innerRadius = math.max(
      24.0,
      (widget.chartSize / 2) - _outerInset - _baseStrokeWidth,
    );
    final hollowContentDiameter = math.max(68.0, (innerRadius * 2) - 10.0);
    final selectionDuration = CoinPouchMotion.resolveDuration(
      context,
      CoinPouchMotion.stateChange,
    );
    final ringSelectedKey = selectedSlice?.key ?? _animatingSelectedKey;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Center(
          child: SizedBox(
            width: widget.chartSize,
            height: widget.chartSize,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: isEmpty
                  ? null
                  : (details) => _handleRingTap(details, activeSlices),
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: 1),
                    duration: CoinPouchMotion.resolveDuration(
                      context,
                      CoinPouchMotion.chartSweep,
                    ),
                    curve: CoinPouchMotion.emphasizedDecel,
                    builder: (context, progress, _) {
                      return TweenAnimationBuilder<double>(
                        tween: Tween<double>(
                          end: selectedSlice != null ? 1.0 : 0.0,
                        ),
                        duration: selectionDuration,
                        curve: CoinPouchMotion.springPop,
                        builder: (context, selectionEmphasis, _) {
                          return RepaintBoundary(
                            child: CustomPaint(
                              size: Size.square(widget.chartSize),
                              painter: _DonutRingPainter(
                                slices: paintedSlices,
                                selectedKey: selectionEmphasis > 0.001
                                    ? ringSelectedKey
                                    : null,
                                selectionEmphasis: selectionEmphasis,
                                progress: progress,
                                trackColor: colorScheme.surfaceContainerHighest,
                                isDark: isDark,
                                baseStrokeWidth: _baseStrokeWidth,
                                selectedStrokeWidth: _selectedStrokeWidth,
                                outerInset: _outerInset,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                  IgnorePointer(
                    child: Semantics(
                      liveRegion: selectedSlice != null,
                      child: SizedBox.square(
                        dimension: hollowContentDiameter,
                        child: Center(
                          child: AnimatedSwitcher(
                            duration: selectionDuration,
                            switchInCurve: CoinPouchMotion.emphasizedDecel,
                            switchOutCurve: CoinPouchMotion.exitCurve,
                            transitionBuilder: (child, animation) {
                              return FadeTransition(
                                opacity: animation,
                                child: ScaleTransition(
                                  scale: Tween<double>(
                                    begin: 0.94,
                                    end: 1.0,
                                  ).animate(animation),
                                  child: child,
                                ),
                              );
                            },
                            child: FittedBox(
                              key: ValueKey<String>(
                                selectedSlice?.key ?? '__total__',
                              ),
                              fit: BoxFit.scaleDown,
                              child: SizedBox(
                                width: hollowContentDiameter,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Text(
                                      centerTitle,
                                      style: textTheme.labelMedium?.copyWith(
                                        color: centerTitleColor,
                                        fontWeight: selectedSlice != null
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    MoneyText(
                                      centerAmount,
                                      style: textTheme.titleLarge?.tabular
                                          .copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                      textAlign: TextAlign.center,
                                      scaleDown: true,
                                    ),
                                    if (centerPercent != null) ...<Widget>[
                                      const SizedBox(height: 2),
                                      Text(
                                        centerPercent,
                                        style: textTheme.labelSmall?.tabular
                                            .copyWith(
                                              color: centerTitleColor,
                                              fontWeight: FontWeight.w700,
                                            ),
                                        textAlign: TextAlign.center,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (isEmpty) ...<Widget>[
          const SizedBox(height: CoinPouchSpacing.sm),
          Text(
            widget.emptyMessage,
            style: textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ] else if (widget.showLegend) ...<Widget>[
          const SizedBox(height: CoinPouchSpacing.md),
          for (var i = 0; i < activeSlices.length; i++) ...<Widget>[
            _DonutLegendSection(
              slice: activeSlices[i],
              effectiveColor: paintedSlices[i].color,
              tonalSeedColor: widget.tonalSeedColor,
              maxSliceMinor: maxSliceMinor,
              selected: activeSlices[i].key == selectedSlice?.key,
              entryCountText:
                  activeSlices[i].entryCount > 0 &&
                      widget.entryCountFormatter != null
                  ? widget.entryCountFormatter!(activeSlices[i].entryCount)
                  : null,
              semanticsLabel: widget.sliceSemanticsFormatter?.call(
                activeSlices[i],
                formatBasisPointsPercent(activeSlices[i].shareBps),
              ),
              expandedDetailBuilder: widget.expandedDetailBuilder,
              onTap: () => _selectKey(
                activeSlices[i].key,
                tappedSlice: activeSlices[i],
              ),
            ),
            if (i < activeSlices.length - 1) const SizedBox(height: 6),
          ],
        ],
      ],
    );
  }
}

class _DonutLegendSection extends StatelessWidget {
  const _DonutLegendSection({
    required this.slice,
    required this.effectiveColor,
    required this.tonalSeedColor,
    required this.maxSliceMinor,
    required this.selected,
    required this.onTap,
    this.entryCountText,
    this.semanticsLabel,
    this.expandedDetailBuilder,
  });

  final DonutSliceData slice;
  final Color effectiveColor;
  final Color? tonalSeedColor;
  final int maxSliceMinor;
  final bool selected;
  final VoidCallback onTap;
  final String? entryCountText;
  final String? semanticsLabel;
  final Widget Function(BuildContext context, DonutSliceData slice)?
      expandedDetailBuilder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final glassTokens = theme.glassTokens;
    final isDark = theme.brightness == Brightness.dark;
    final expandable = expandedDetailBuilder != null;
    final expandDuration = CoinPouchMotion.resolveDuration(
      context,
      CoinPouchMotion.enterStandard,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _DonutLegendRow(
          key: ValueKey<String>('donut_legend_${slice.id}'),
          slice: slice,
          effectiveColor: effectiveColor,
          tonalSeedColor: tonalSeedColor,
          maxSliceMinor: maxSliceMinor,
          selected: selected,
          expandable: expandable,
          entryCountText: entryCountText,
          semanticsLabel: semanticsLabel,
          onTap: onTap,
        ),
        if (expandable)
          AnimatedSize(
            duration: expandDuration,
            curve: CoinPouchMotion.emphasizedDecel,
            alignment: Alignment.topCenter,
            clipBehavior: Clip.hardEdge,
            child: selected
                ? Padding(
                    padding: const EdgeInsets.only(top: 6, left: 6, right: 2),
                    child: Container(
                      key: ValueKey<String>('donut_detail_${slice.id}'),
                      decoration: BoxDecoration(
                        borderRadius: const BorderRadius.all(
                          Radius.circular(CoinPouchRadius.md),
                        ),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: <Color>[
                            Color.alphaBlend(
                              effectiveColor.withValues(
                                alpha: isDark ? 0.14 : 0.08,
                              ),
                              glassTokens.cardGlassFill,
                            ),
                            glassTokens.cardGlassFillBottom,
                          ],
                        ),
                        border: Border.all(
                          color: effectiveColor.withValues(
                            alpha: isDark ? 0.36 : 0.24,
                          ),
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: const BorderRadius.all(
                          Radius.circular(CoinPouchRadius.md),
                        ),
                        child: Stack(
                          children: <Widget>[
                            Positioned(
                              top: 8,
                              bottom: 8,
                              left: 0,
                              width: 3,
                              child: IgnorePointer(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: effectiveColor,
                                    borderRadius: const BorderRadius.horizontal(
                                      right: Radius.circular(3),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
                              child: expandedDetailBuilder!(context, slice),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
      ],
    );
  }
}

class _DonutLegendRow extends StatelessWidget {
  const _DonutLegendRow({
    super.key,
    required this.slice,
    required this.effectiveColor,
    required this.tonalSeedColor,
    required this.maxSliceMinor,
    required this.selected,
    required this.expandable,
    required this.onTap,
    this.entryCountText,
    this.semanticsLabel,
  });

  final DonutSliceData slice;
  final Color effectiveColor;
  final Color? tonalSeedColor;
  final int maxSliceMinor;
  final bool selected;
  final bool expandable;
  final VoidCallback onTap;
  final String? entryCountText;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final isDark = theme.brightness == Brightness.dark;
    final isTonal = tonalSeedColor != null;
    final percentText = formatBasisPointsPercent(slice.shareBps);
    final double barFraction =
        maxSliceMinor > 0 && slice.amount.amountMinor > 0
            ? (slice.amount.amountMinor / maxSliceMinor).clamp(0.04, 1.0)
            : 0.0;
    const rowRadius = BorderRadius.all(Radius.circular(CoinPouchRadius.md));
    final chevronDuration = CoinPouchMotion.resolveDuration(
      context,
      CoinPouchMotion.stateChange,
    );
    final accentTextColor = isTonal
        ? _readableAccentTextColor(
            effectiveColor,
            seedColor: tonalSeedColor,
            isDark: isDark,
          )
        : (slice.categoryToken?.foreground ?? effectiveColor);

    final IconData badgeIcon =
        slice.icon ?? slice.categoryToken?.icon ?? Icons.circle_rounded;

    final Widget leading = isTonal
        ? Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: effectiveColor,
              border: selected
                  ? Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.72)
                          : tonalSeedColor!.withValues(alpha: 0.85),
                      width: 1.6,
                    )
                  : null,
            ),
            child: Center(
              child: ExcludeSemantics(
                child: Icon(
                  badgeIcon,
                  size: 17,
                  color: _tonalIconForeground(effectiveColor),
                ),
              ),
            ),
          )
        : (slice.categoryToken != null
              ? CategorySquircle(
                  token: slice.categoryToken!,
                  iconOverride: slice.icon,
                  size: CategorySquircleSize.compact,
                  selected: selected,
                )
              : Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: effectiveColor.withValues(alpha: 0.16),
                    border: Border.all(
                      color: selected ? effectiveColor : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: Center(
                    child: ExcludeSemantics(
                      child: Icon(
                        badgeIcon,
                        size: 17,
                        color: effectiveColor,
                      ),
                    ),
                  ),
                ));

    return Semantics(
      button: true,
      selected: selected,
      label: semanticsLabel,
      child: Material(
        color: selected
            ? effectiveColor.withValues(alpha: isDark ? 0.18 : 0.11)
            : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: rowRadius,
          side: BorderSide(
            color: selected
                ? effectiveColor.withValues(alpha: isDark ? 0.48 : 0.36)
                : Colors.transparent,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: rowRadius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: CoinPouchSpacing.xs,
                vertical: CoinPouchSpacing.xs,
              ),
              child: Row(
                children: <Widget>[
                  leading,
                  const SizedBox(width: CoinPouchSpacing.sm),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Wrap(
                          spacing: 6,
                          runSpacing: 2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            Text(
                              slice.label,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (entryCountText != null)
                              Text(
                                entryCountText!,
                                style: textTheme.labelSmall?.tabular.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: const BorderRadius.all(
                            Radius.circular(3),
                          ),
                          child: SizedBox(
                            height: 6,
                            width: double.infinity,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: colorScheme.surfaceContainerHighest
                                    .withValues(alpha: isDark ? 0.45 : 0.65),
                              ),
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: AnimatedFractionallySizedBox(
                                  duration: CoinPouchMotion.resolveDuration(
                                    context,
                                    CoinPouchMotion.enterStandard,
                                  ),
                                  curve: CoinPouchMotion.emphasizedDecel,
                                  widthFactor: barFraction,
                                  heightFactor: 1,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: effectiveColor,
                                      borderRadius: const BorderRadius.all(
                                        Radius.circular(3),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: CoinPouchSpacing.sm),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 108),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        MoneyText(
                          slice.amount,
                          style: textTheme.titleSmall?.tabular.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          textAlign: TextAlign.end,
                          scaleDown: true,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          percentText,
                          style: textTheme.labelSmall?.tabular.copyWith(
                            color: selected
                                ? accentTextColor
                                : colorScheme.onSurfaceVariant,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (expandable) ...<Widget>[
                    const SizedBox(width: 4),
                    ExcludeSemantics(
                      child: AnimatedRotation(
                        turns: selected ? 0.5 : 0.0,
                        duration: chevronDuration,
                        curve: CoinPouchMotion.emphasizedDecel,
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 20,
                          color: selected
                              ? accentTextColor
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact non-interactive flat-segmented category donut ring (`64×64dp`
/// default) designed for the Dashboard Analytics Strip.
///
/// Renders flat butt-ended arcs meeting seamlessly edge-to-edge, a bounded
/// `380ms` sweep entrance, and a centered top-category percentage readout
/// (strictly integer arithmetic).
class MiniCategoryRing extends StatelessWidget {
  const MiniCategoryRing({
    super.key,
    required this.slices,
    this.size = 64,
    this.strokeWidth = 9,
    this.semanticLabel,
    this.showCenterPercentage = true,
    this.animateOnMount = true,
  });

  final List<DonutSliceData> slices;
  final double size;
  final double strokeWidth;
  final String? semanticLabel;
  final bool showCenterPercentage;
  final bool animateOnMount;

  static const Duration _sweepDuration = Duration(milliseconds: 380);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final trackColor = theme.colorScheme.surfaceContainerHighest;
    final isDark = theme.brightness == Brightness.dark;
    final positive = slices
        .where((slice) => slice.amount.amountMinor > 0)
        .toList(growable: false);

    int? topPercent;
    if (showCenterPercentage && positive.isNotEmpty) {
      var topSlice = positive.first;
      var totalMinor = 0;
      for (final slice in positive) {
        totalMinor += slice.amount.amountMinor;
        if (slice.amount.amountMinor > topSlice.amount.amountMinor) {
          topSlice = slice;
        }
      }
      if (topSlice.shareBps > 0) {
        topPercent = ((topSlice.shareBps + 50) ~/ 100).clamp(1, 100);
      } else if (totalMinor > 0) {
        topPercent =
            ((topSlice.amount.amountMinor * 100 + (totalMinor ~/ 2)) ~/
                    totalMinor)
                .clamp(1, 100);
      }
    }

    final innerDiameter = math.max(16.0, size - (strokeWidth * 2) - 8);
    final duration = CoinPouchMotion.resolveDuration(context, _sweepDuration);

    final ring = SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          TweenAnimationBuilder<double>(
            tween: Tween<double>(
              begin: animateOnMount ? 0.0 : 1.0,
              end: 1.0,
            ),
            duration: duration,
            curve: CoinPouchMotion.emphasizedDecel,
            builder: (context, progress, _) {
              return RepaintBoundary(
                child: CustomPaint(
                  size: Size.square(size),
                  painter: _DonutRingPainter(
                    slices: positive,
                    selectedKey: null,
                    selectionEmphasis: 0.0,
                    progress: progress,
                    trackColor: trackColor,
                    isDark: isDark,
                    baseStrokeWidth: strokeWidth,
                    selectedStrokeWidth: strokeWidth,
                    outerInset: 2,
                    isMini: true,
                  ),
                ),
              );
            },
          ),
          if (topPercent != null)
            SizedBox.square(
              dimension: innerDiameter,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$topPercent%',
                    style: theme.textTheme.labelSmall?.tabular.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurface,
                      letterSpacing: -0.2,
                    ),
                    maxLines: 1,
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    if (semanticLabel != null) {
      return Semantics(
        label: semanticLabel,
        image: true,
        child: ExcludeSemantics(child: ring),
      );
    }
    return ExcludeSemantics(child: ring);
  }
}

class _DonutRingPainter extends CustomPainter {
  const _DonutRingPainter({
    required this.slices,
    required this.selectedKey,
    required this.selectionEmphasis,
    required this.progress,
    required this.trackColor,
    required this.isDark,
    this.baseStrokeWidth = 44,
    this.selectedStrokeWidth = 50,
    this.outerInset = 10,
    this.isMini = false,
  });

  final List<DonutSliceData> slices;
  final String? selectedKey;
  final double selectionEmphasis;
  final double progress;
  final Color trackColor;
  final bool isDark;
  final double baseStrokeWidth;
  final double selectedStrokeWidth;
  final double outerInset;
  final bool isMini;

  static const double _minVisualSweep = 0.055;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = math.max(
      8.0,
      (math.min(size.width, size.height) / 2) - outerInset,
    );
    final radius = math.max(4.0, outerR - (baseStrokeWidth / 2));
    final baseRect = Rect.fromCircle(center: center, radius: radius);

    final totalMinor = slices.fold<int>(
      0,
      (acc, slice) =>
          acc + (slice.amount.amountMinor > 0 ? slice.amount.amountMinor : 0),
    );
    if (slices.isEmpty || totalMinor <= 0) {
      final emptyPaint = Paint()
        ..color = trackColor.withValues(alpha: isDark ? 0.28 : 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = baseStrokeWidth
        ..strokeCap = StrokeCap.butt;
      canvas.drawCircle(center, radius, emptyPaint);
      return;
    }

    final clampedProgress = progress.clamp(0.0, 1.0);
    if (clampedProgress <= 0.0) {
      return;
    }
    final clampedEmphasis = selectionEmphasis.clamp(0.0, 1.0);
    final totalSweepBudget = 2 * math.pi * clampedProgress;
    final visualSweeps = _computeVisualSweeps(
      slices,
      minVisualSweep: _minVisualSweep,
    );

    var startAngle = -math.pi / 2;
    var sweptSoFar = 0.0;

    // Defer the selected arc so its wider stroke renders cleanly on top of
    // adjacent flat-ended segments without being clipped on its clockwise edge.
    ({
      DonutSliceData slice,
      double startAngle,
      double animatedSweep,
    })?
    deferredSelected;

    for (var i = 0; i < slices.length; i++) {
      final slice = slices[i];
      final visualSweep = visualSweeps[i];
      if (slice.amount.amountMinor <= 0 || visualSweep <= 0) {
        continue;
      }
      final remainingBudget = totalSweepBudget - sweptSoFar;
      if (remainingBudget <= 0) {
        break;
      }

      final animatedSweep = math.min(visualSweep, remainingBudget);
      final isSelected = selectedKey != null && slice.key == selectedKey;

      if (isSelected) {
        deferredSelected = (
          slice: slice,
          startAngle: startAngle,
          animatedSweep: animatedSweep,
        );
      } else {
        final isDimmed = selectedKey != null && clampedEmphasis > 0.001;
        final sliceColor = isDimmed
            ? slice.color.withValues(
                alpha: lerpDouble(1.0, 0.34, clampedEmphasis)!,
              )
            : slice.color;

        final paint = Paint()
          ..color = sliceColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = baseStrokeWidth
          ..strokeCap = StrokeCap.butt;

        if (slices.length == 1 && clampedProgress >= 0.999) {
          canvas.drawCircle(center, radius, paint);
        } else {
          canvas.drawArc(baseRect, startAngle, animatedSweep, false, paint);
        }
      }

      startAngle += visualSweep;
      sweptSoFar += visualSweep;
    }

    if (deferredSelected != null) {
      final stroke = lerpDouble(
        baseStrokeWidth,
        selectedStrokeWidth,
        clampedEmphasis,
      )!;
      final sliceRadius = radius + (3.5 * clampedEmphasis);
      final sliceRect = Rect.fromCircle(center: center, radius: sliceRadius);
      final paint = Paint()
        ..color = deferredSelected.slice.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt;

      if (slices.length == 1 && clampedProgress >= 0.999) {
        canvas.drawCircle(center, sliceRadius, paint);
      } else {
        canvas.drawArc(
          sliceRect,
          deferredSelected.startAngle,
          deferredSelected.animatedSweep,
          false,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_DonutRingPainter oldDelegate) {
    return oldDelegate.slices != slices ||
        oldDelegate.selectedKey != selectedKey ||
        oldDelegate.selectionEmphasis != selectionEmphasis ||
        oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.isDark != isDark ||
        oldDelegate.baseStrokeWidth != baseStrokeWidth ||
        oldDelegate.selectedStrokeWidth != selectedStrokeWidth ||
        oldDelegate.outerInset != outerInset ||
        oldDelegate.isMini != isMini;
  }
}
