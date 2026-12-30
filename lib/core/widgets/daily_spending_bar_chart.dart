import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_tokens.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/leakguard_semantic_colors.dart';
import '../money/money.dart';

/// Pure-Flutter data point representing one day's total spending in
/// [DailySpendingBarChart]. Strictly stores integer [Money] (`amountMinor`).
@immutable
final class DailyBarData {
  const DailyBarData({
    required this.dayNumber,
    required this.dateLabel,
    required this.amount,
    this.entryCount = 0,
    this.isToday = false,
  });

  final int dayNumber;
  final String dateLabel;
  final Money amount;
  final int entryCount;
  final bool isToday;
}

/// Interactive pure-Flutter [CustomPainter] Daily Spending Bar Chart wrapped in
/// [RepaintBoundary] (`docs/UI_V2_UPGRADE_SPEC.md` §3.1 D).
///
/// - Renders rounded vertical bars with a dashed horizontal average reference
///   line and sparse non-overlapping X-axis ticks.
/// - Supports tap and horizontal scrub selection with a live tabular tooltip
///   callout in the chart header.
/// - Performs all ceiling & axis calculations strictly on integer minor units.
class DailySpendingBarChart extends StatefulWidget {
  const DailySpendingBarChart({
    super.key,
    required this.bars,
    required this.dailyAverage,
    required this.title,
    required this.averageLabel,
    required this.emptyMessage,
    this.tooltipFormatter,
    this.barSemanticsFormatter,
    this.selectedIndex,
    this.onBarSelected,
    this.height = 196,
    this.animateOnMount = true,
  });

  final List<DailyBarData> bars;
  final Money dailyAverage;
  final String title;
  final String averageLabel;
  final String emptyMessage;
  final String Function(DailyBarData bar)? tooltipFormatter;
  final String Function(DailyBarData bar)? barSemanticsFormatter;
  final int? selectedIndex;
  final ValueChanged<int?>? onBarSelected;
  final double height;
  final bool animateOnMount;

  @override
  State<DailySpendingBarChart> createState() => _DailySpendingBarChartState();
}

class _DailySpendingBarChartState extends State<DailySpendingBarChart> {
  static const double _plotLeft = 46;
  static const double _plotRight = 12;
  static const Duration _growthDuration = Duration(milliseconds: 340);

  int? _internalSelectedIndex;

  int? get _effectiveSelectedIndex {
    final idx = widget.selectedIndex ?? _internalSelectedIndex;
    if (idx == null || idx < 0 || idx >= widget.bars.length) {
      return null;
    }
    return idx;
  }

  void _selectIndex(int? index, {bool toggleSame = false, bool haptic = false}) {
    final current = _effectiveSelectedIndex;
    final next = (toggleSame && current == index) ? null : index;
    if (haptic && next != current) {
      LeakGuardHaptics.selection();
    }
    if (widget.selectedIndex == null) {
      setState(() {
        _internalSelectedIndex = next;
      });
    }
    widget.onBarSelected?.call(next);
  }

  int? _hitTestBarIndex(double localDx, double chartWidth) {
    if (widget.bars.isEmpty) {
      return null;
    }
    final plotWidth = chartWidth - _plotLeft - _plotRight;
    if (plotWidth <= 0) {
      return null;
    }
    final relativeX = localDx - _plotLeft;
    if (relativeX < -8 || relativeX > plotWidth + 8) {
      return null;
    }
    final slotWidth = plotWidth / widget.bars.length;
    final rawIndex = (relativeX / slotWidth).floor();
    return rawIndex.clamp(0, widget.bars.length - 1);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;
    final textTheme = theme.textTheme;
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';

    final maxMinor = widget.bars.fold<int>(
      0,
      (acc, bar) => bar.amount.amountMinor > acc ? bar.amount.amountMinor : acc,
    );
    final isEmpty = widget.bars.isEmpty || maxMinor <= 0;

    final selectedIdx = _effectiveSelectedIndex;
    final selectedBar = selectedIdx != null ? widget.bars[selectedIdx] : null;
    final calloutText = selectedBar != null
        ? (widget.tooltipFormatter?.call(selectedBar) ??
            '${selectedBar.dateLabel} · ${selectedBar.amount.format(locale: locale)}')
        : widget.averageLabel;

    final calloutBg = selectedBar != null
        ? colorScheme.primaryContainer
        : colorScheme.surfaceContainerLow;
    final calloutFg = selectedBar != null
        ? colorScheme.onPrimaryContainer
        : colorScheme.onSurfaceVariant;

    final calloutDuration = LeakGuardMotion.resolveDuration(
      context,
      LeakGuardMotion.stateChange,
    );
    final growthDuration = LeakGuardMotion.resolveDuration(
      context,
      _growthDuration,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: LeakGuardSpacing.xs,
          runSpacing: LeakGuardSpacing.xs,
          children: <Widget>[
            Text(
              widget.title,
              style: textTheme.titleSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Semantics(
              liveRegion: true,
              label: selectedBar != null
                  ? widget.barSemanticsFormatter?.call(selectedBar) ?? calloutText
                  : calloutText,
              child: AnimatedContainer(
                duration: calloutDuration,
                curve: LeakGuardMotion.emphasizedDecel,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: calloutBg,
                  borderRadius: LeakGuardRadius.pillBorderRadius,
                ),
                child: AnimatedSwitcher(
                  duration: calloutDuration,
                  switchInCurve: LeakGuardMotion.emphasizedDecel,
                  switchOutCurve: LeakGuardMotion.exitCurve,
                  child: Text(
                    calloutText,
                    key: ValueKey<String>(calloutText),
                    style: textTheme.labelSmall?.tabular.copyWith(
                      color: calloutFg,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: LeakGuardSpacing.sm),
        if (isEmpty)
          SizedBox(
            height: math.min(widget.height, 112),
            child: Center(
              child: Text(
                widget.emptyMessage,
                style: textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth.isFinite ? constraints.maxWidth : 320.0;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) {
                  final hit = _hitTestBarIndex(details.localPosition.dx, width);
                  _selectIndex(hit, toggleSame: true, haptic: true);
                },
                onHorizontalDragStart: (details) {
                  final hit = _hitTestBarIndex(details.localPosition.dx, width);
                  if (hit != null && hit != _effectiveSelectedIndex) {
                    _selectIndex(hit, haptic: true);
                  }
                },
                onHorizontalDragUpdate: (details) {
                  final hit = _hitTestBarIndex(details.localPosition.dx, width);
                  if (hit != null && hit != _effectiveSelectedIndex) {
                    _selectIndex(hit, haptic: true);
                  }
                },
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(
                    begin: widget.animateOnMount ? 0.0 : 1.0,
                    end: 1.0,
                  ),
                  duration: growthDuration,
                  curve: LeakGuardMotion.emphasizedDecel,
                  builder: (context, growth, _) {
                    return RepaintBoundary(
                      child: SizedBox(
                        width: width,
                        height: widget.height,
                        child: CustomPaint(
                          painter: _DailySpendingBarPainter(
                            bars: widget.bars,
                            dailyAverage: widget.dailyAverage,
                            averageLabel: widget.averageLabel,
                            selectedIndex: selectedIdx,
                            growth: growth,
                            primaryColor: colorScheme.primary,
                            secondaryAccentColor: colorScheme.secondary,
                            selectedColumnColor:
                                colorScheme.primaryContainer.withValues(alpha: 0.42),
                            gridColor: colorScheme.outlineVariant,
                            labelColor: colorScheme.onSurfaceVariant,
                            averageLineColor: semantic.warning,
                            averagePillBg: semantic.warningContainer,
                            averagePillFg: semantic.onWarningContainer,
                            labelTextStyle: textTheme.labelSmall?.tabular ??
                                const TextStyle(fontSize: 11),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
      ],
    );
  }
}

class _DailySpendingBarPainter extends CustomPainter {
  const _DailySpendingBarPainter({
    required this.bars,
    required this.dailyAverage,
    required this.averageLabel,
    required this.selectedIndex,
    required this.growth,
    required this.primaryColor,
    required this.secondaryAccentColor,
    required this.selectedColumnColor,
    required this.gridColor,
    required this.labelColor,
    required this.averageLineColor,
    required this.averagePillBg,
    required this.averagePillFg,
    required this.labelTextStyle,
  });

  static const double _plotLeft = 46;
  static const double _plotRight = 12;
  static const double _plotTop = 18;
  static const double _plotBottom = 24;

  final List<DailyBarData> bars;
  final Money dailyAverage;
  final String averageLabel;
  final int? selectedIndex;
  final double growth;
  final Color primaryColor;
  final Color secondaryAccentColor;
  final Color selectedColumnColor;
  final Color gridColor;
  final Color labelColor;
  final Color averageLineColor;
  final Color averagePillBg;
  final Color averagePillFg;
  final TextStyle labelTextStyle;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || bars.isEmpty) {
      return;
    }

    final plotWidth = size.width - _plotLeft - _plotRight;
    final plotHeight = size.height - _plotTop - _plotBottom;
    if (plotWidth <= 0 || plotHeight <= 0) {
      return;
    }

    final currency = dailyAverage.currency;
    var peakMinor = dailyAverage.amountMinor;
    var peakIndex = -1;
    var maxBarMinor = 0;

    for (var i = 0; i < bars.length; i++) {
      final minor = bars[i].amount.amountMinor;
      if (minor > maxBarMinor) {
        maxBarMinor = minor;
        peakIndex = i;
      }
      if (minor > peakMinor) {
        peakMinor = minor;
      }
    }

    final niceMaxMinor = _computeNiceMaxMinor(peakMinor, currency.scaleFactor);
    final plotBottomY = _plotTop + plotHeight;

    // 1. Horizontal Y-axis dashed gridlines & compact tabular Y-axis labels.
    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.7)
      ..strokeWidth = 0.75;

    final tickValues = <int>[0, niceMaxMinor ~/ 2, niceMaxMinor];
    for (var i = 0; i < tickValues.length; i++) {
      final valueMinor = tickValues[i];
      final fraction = niceMaxMinor > 0 ? valueMinor / niceMaxMinor : 0.0;
      final y = plotBottomY - (fraction * plotHeight);

      if (i == 0) {
        canvas.drawLine(
          Offset(_plotLeft, y),
          Offset(_plotLeft + plotWidth, y),
          gridPaint,
        );
      } else {
        _drawDashedLine(
          canvas,
          start: Offset(_plotLeft, y),
          end: Offset(_plotLeft + plotWidth, y),
          paint: gridPaint,
          dashWidth: 3,
          gapWidth: 4,
        );
      }

      final yLabel = _formatAxisMoney(valueMinor, currency);
      final tp = TextPainter(
        text: TextSpan(
          text: yLabel,
          style: labelTextStyle.copyWith(color: labelColor, fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: _plotLeft - 6);
      tp.paint(canvas, Offset(_plotLeft - tp.width - 6, y - tp.height / 2));
    }

    // 2. Rounded gradient bars & selected highlight column.
    final slotWidth = plotWidth / bars.length;
    final barWidth = (slotWidth * 0.62).clamp(4.0, 14.0);
    final topCapRadius = Radius.circular(math.min(6.0, barWidth / 2));
    final clampedGrowth = growth.clamp(0.0, 1.0);
    final zeroTickPaint = Paint()..color = gridColor;

    for (var i = 0; i < bars.length; i++) {
      final centerX = _plotLeft + (i * slotWidth) + (slotWidth / 2);
      final isSelected = selectedIndex == i;
      final isPeak = i == peakIndex && maxBarMinor > 0;
      final hasSelection = selectedIndex != null;

      if (isSelected) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              centerX - (slotWidth / 2),
              _plotTop,
              slotWidth,
              plotHeight,
            ),
            const Radius.circular(8),
          ),
          Paint()..color = selectedColumnColor,
        );
      }

      final minor = bars[i].amount.amountMinor;
      if (minor <= 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              centerX - (barWidth / 2),
              plotBottomY - 2,
              barWidth,
              2,
            ),
            const Radius.circular(1),
          ),
          zeroTickPaint,
        );
        continue;
      }

      final targetBarHeight = math.max(
        4.0,
        (minor / niceMaxMinor) * plotHeight,
      );
      final barHeight = math.max(2.5, targetBarHeight * clampedGrowth);
      final barTop = plotBottomY - barHeight;
      final barRect = Rect.fromLTWH(
        centerX - (barWidth / 2),
        barTop,
        barWidth,
        barHeight,
      );

      final Color topColor;
      final Color bottomColor;
      if (isSelected) {
        topColor = primaryColor;
        bottomColor = Color.lerp(primaryColor, secondaryAccentColor, 0.35)!;
      } else if (isPeak && !hasSelection) {
        topColor = primaryColor;
        bottomColor = primaryColor.withValues(alpha: 0.78);
      } else if (hasSelection) {
        topColor = primaryColor.withValues(alpha: 0.42);
        bottomColor = primaryColor.withValues(alpha: 0.24);
      } else {
        topColor = primaryColor.withValues(alpha: 0.88);
        bottomColor = primaryColor.withValues(alpha: 0.58);
      }

      final barPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[topColor, bottomColor],
        ).createShader(barRect);

      canvas.drawRRect(
        RRect.fromRectAndCorners(
          barRect,
          topLeft: topCapRadius,
          topRight: topCapRadius,
        ),
        barPaint,
      );

      if ((isSelected || (isPeak && !hasSelection)) && clampedGrowth >= 0.7) {
        final dotAlpha = ((clampedGrowth - 0.7) / 0.3).clamp(0.0, 1.0);
        canvas.drawCircle(
          Offset(centerX, math.max(_plotTop - 4, barTop - 5)),
          isSelected ? 3.0 : 2.5,
          Paint()
            ..color = (isSelected ? secondaryAccentColor : primaryColor)
                .withValues(alpha: dotAlpha),
        );
      }
    }

    // 3. Horizontal dashed average reference line + compact pill tag.
    if (dailyAverage.amountMinor > 0 && niceMaxMinor > 0) {
      final clampedAvg = dailyAverage.amountMinor.clamp(0, niceMaxMinor);
      final avgY = plotBottomY - ((clampedAvg / niceMaxMinor) * plotHeight);
      final avgPaint = Paint()
        ..color = averageLineColor
        ..strokeWidth = 1.25;

      _drawDashedLine(
        canvas,
        start: Offset(_plotLeft, avgY),
        end: Offset(_plotLeft + plotWidth, avgY),
        paint: avgPaint,
        dashWidth: 4,
        gapWidth: 4,
      );

      final pillTp = TextPainter(
        text: TextSpan(
          text: averageLabel,
          style: labelTextStyle.copyWith(
            color: averagePillFg,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: plotWidth * 0.55);

      final pillWidth = pillTp.width + 10;
      final pillHeight = pillTp.height + 4;
      final pillLeft = _plotLeft + plotWidth - pillWidth;
      final preferredTop = avgY - pillHeight - 3;
      final pillTop = preferredTop < 0 ? avgY + 3 : preferredTop;

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(pillLeft, pillTop, pillWidth, pillHeight),
          const Radius.circular(6),
        ),
        Paint()..color = averagePillBg.withValues(alpha: 0.92),
      );
      pillTp.paint(canvas, Offset(pillLeft + 5, pillTop + 2));
    }

    // 4. Sparse non-overlapping X-axis day ticks.
    for (var i = 0; i < bars.length; i++) {
      final day = bars[i].dayNumber;
      final showTick = bars.length <= 7 ||
          i == 0 ||
          i == bars.length - 1 ||
          day == 5 ||
          day == 10 ||
          day == 15 ||
          day == 20 ||
          day == 25;
      if (!showTick) {
        continue;
      }
      // Avoid collision between day 25 and last day on short months (e.g. Feb 28).
      if (bars.length > 7 && i != bars.length - 1 && i >= bars.length - 2) {
        continue;
      }

      final centerX = _plotLeft + (i * slotWidth) + (slotWidth / 2);
      final isHighlighted = selectedIndex == i;
      final tp = TextPainter(
        text: TextSpan(
          text: '$day',
          style: labelTextStyle.copyWith(
            color: isHighlighted ? primaryColor : labelColor,
            fontWeight: isHighlighted ? FontWeight.w700 : FontWeight.w500,
            fontSize: 10,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final dx = (centerX - tp.width / 2).clamp(_plotLeft, size.width - tp.width);
      tp.paint(canvas, Offset(dx, plotBottomY + 6));
    }
  }

  /// Pure integer ceiling into clean axis steps (`2, 4, 6, 8, 10 × 10^k`) so
  /// both `max` and `max ~/ 2` are exact clean integers with ZERO doubles.
  static int _computeNiceMaxMinor(int maxMinor, int scaleFactor) {
    final safeScale = scaleFactor > 0 ? scaleFactor : 1;
    if (maxMinor <= 0) {
      return 100 * safeScale;
    }
    final whole = (maxMinor + safeScale - 1) ~/ safeScale;
    if (whole <= 2) {
      return 2 * safeScale;
    }

    var pow10 = 1;
    while (pow10 * 10 < whole) {
      pow10 *= 10;
    }

    const candidates = <int>[1, 2, 4, 5, 6, 8, 10];
    for (final factor in candidates) {
      final candidateWhole = factor * pow10;
      if (candidateWhole >= whole && (candidateWhole % 2 == 0 || candidateWhole == 1)) {
        return candidateWhole * safeScale;
      }
    }
    return 10 * pow10 * safeScale;
  }

  /// Pure integer compact axis formatter (e.g., `¥0`, `¥250`, `¥1k`).
  static String _formatAxisMoney(int amountMinor, CurrencyInfo currency) {
    final safeScale = currency.scaleFactor > 0 ? currency.scaleFactor : 1;
    final whole = amountMinor ~/ safeScale;
    if (whole >= 10000) {
      return '${currency.symbol}${whole ~/ 1000}k';
    }
    if (whole >= 1000 && whole % 1000 == 0) {
      return '${currency.symbol}${whole ~/ 1000}k';
    }
    return '${currency.symbol}$whole';
  }

  static void _drawDashedLine(
    Canvas canvas, {
    required Offset start,
    required Offset end,
    required Paint paint,
    required double dashWidth,
    required double gapWidth,
  }) {
    var currentX = start.dx;
    while (currentX < end.dx) {
      final nextX = math.min(currentX + dashWidth, end.dx);
      canvas.drawLine(
        Offset(currentX, start.dy),
        Offset(nextX, start.dy),
        paint,
      );
      currentX = nextX + gapWidth;
    }
  }

  @override
  bool shouldRepaint(_DailySpendingBarPainter oldDelegate) {
    return oldDelegate.bars != bars ||
        oldDelegate.dailyAverage != dailyAverage ||
        oldDelegate.averageLabel != averageLabel ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.growth != growth ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.secondaryAccentColor != secondaryAccentColor ||
        oldDelegate.gridColor != gridColor;
  }
}
