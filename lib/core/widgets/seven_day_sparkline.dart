import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_tokens.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/coinpouch_semantic_colors.dart';
import '../money/money.dart';

/// Pure-Flutter data point representing one day inside [SevenDaySparkline].
/// Strictly stores integer [Money] (`amountMinor`).
@immutable
final class SparklinePoint {
  const SparklinePoint({
    required this.label,
    required this.amount,
    this.isToday = false,
  });

  final String label;
  final Money amount;
  final bool isToday;
}

/// Compact 7-day capsule mini-bar sparkline strip for Dashboard's Analytics
/// Strip (`docs/UI_V3_SPEC.md` §7.3).
///
/// Wrapped in [RepaintBoundary] and draws vibrant vertical-gradient capsule
/// bars, peak-day accent, today ring highlight, subtle dashed 7-day average
/// guideline, and bounded one-shot mount growth (`320ms`).
class SevenDaySparkline extends StatelessWidget {
  const SevenDaySparkline({
    super.key,
    required this.points,
    this.averageAmount,
    this.height = 88,
    this.accentColor,
    this.emptyLabel,
    this.semanticLabel,
    this.animateOnMount = true,
  });

  final List<SparklinePoint> points;

  /// Optional precomputed average. When `null`, computed via conservative
  /// integer floor division (`sumPositiveMinor ~/ points.length`).
  final Money? averageAmount;
  final double height;
  final Color? accentColor;
  final String? emptyLabel;
  final String? semanticLabel;
  final bool animateOnMount;

  static const Duration _growthDuration = Duration(milliseconds: 320);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;
    final textTheme = theme.textTheme;
    final resolvedAccent = accentColor ?? colorScheme.primary;
    final resolvedPeak = colorScheme.secondary;

    if (points.isEmpty) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
            emptyLabel ?? '',
            style: textTheme.bodySmall,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    }

    final int avgMinor;
    if (averageAmount != null) {
      avgMinor = averageAmount!.amountMinor > 0 ? averageAmount!.amountMinor : 0;
    } else {
      final totalMinor = points.fold<int>(
        0,
        (acc, pt) => acc + (pt.amount.amountMinor > 0 ? pt.amount.amountMinor : 0),
      );
      avgMinor = totalMinor ~/ points.length;
    }

    final duration = CoinPouchMotion.resolveDuration(context, _growthDuration);

    final chart = TweenAnimationBuilder<double>(
      tween: Tween<double>(
        begin: animateOnMount ? 0.0 : 1.0,
        end: 1.0,
      ),
      duration: duration,
      curve: CoinPouchMotion.emphasizedDecel,
      builder: (context, growth, _) {
        return RepaintBoundary(
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: CustomPaint(
              painter: _SevenDaySparklinePainter(
                points: points,
                averageMinor: avgMinor,
                growth: growth,
                accentColor: resolvedAccent,
                peakColor: resolvedPeak,
                todayRingColor: resolvedAccent,
                emptyDotColor: colorScheme.outlineVariant,
                averageLineColor: semantic.warning.withValues(alpha: 0.78),
                labelColor: colorScheme.onSurfaceVariant,
                todayLabelColor: resolvedAccent,
                labelStyle: textTheme.labelSmall?.tabular ?? const TextStyle(fontSize: 11),
              ),
            ),
          ),
        );
      },
    );

    if (semanticLabel != null) {
      return Semantics(
        label: semanticLabel,
        image: true,
        child: ExcludeSemantics(child: chart),
      );
    }
    return ExcludeSemantics(child: chart);
  }
}

class _SevenDaySparklinePainter extends CustomPainter {
  const _SevenDaySparklinePainter({
    required this.points,
    required this.averageMinor,
    required this.growth,
    required this.accentColor,
    required this.peakColor,
    required this.todayRingColor,
    required this.emptyDotColor,
    required this.averageLineColor,
    required this.labelColor,
    required this.todayLabelColor,
    required this.labelStyle,
  });

  static const double _topPad = 9;
  static const double _bottomLabelSpace = 20;

  final List<SparklinePoint> points;
  final int averageMinor;
  final double growth;
  final Color accentColor;
  final Color peakColor;
  final Color todayRingColor;
  final Color emptyDotColor;
  final Color averageLineColor;
  final Color labelColor;
  final Color todayLabelColor;
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || points.isEmpty) {
      return;
    }

    final plotHeight = size.height - _topPad - _bottomLabelSpace;
    if (plotHeight <= 4) {
      return;
    }

    var maxMinor = averageMinor;
    var maxBarMinor = 0;
    var peakIndex = -1;
    for (var i = 0; i < points.length; i++) {
      final minor = points[i].amount.amountMinor;
      if (minor > maxBarMinor) {
        maxBarMinor = minor;
        peakIndex = i;
      }
      if (minor > maxMinor) {
        maxMinor = minor;
      }
    }

    final baselineY = _topPad + plotHeight;
    final slotWidth = size.width / points.length;
    final barWidth = (slotWidth * 0.52).clamp(6.0, 14.0);
    final barRadius = Radius.circular(math.min(6.0, barWidth / 2));
    final clampedGrowth = growth.clamp(0.0, 1.0);

    // Subtle baseline hairline.
    canvas.drawLine(
      Offset(0, baselineY),
      Offset(size.width, baselineY),
      Paint()
        ..color = emptyDotColor.withValues(alpha: 0.72)
        ..strokeWidth = 0.75,
    );

    // Dashed 7-day average guideline when spending exists.
    if (averageMinor > 0 && maxMinor > 0) {
      final avgY = baselineY - ((averageMinor / maxMinor) * plotHeight);
      final dashPaint = Paint()
        ..color = averageLineColor.withValues(alpha: averageLineColor.a * clampedGrowth)
        ..strokeWidth = 1.0;
      var x = 0.0;
      while (x < size.width) {
        final next = math.min(x + 3.5, size.width);
        canvas.drawLine(Offset(x, avgY), Offset(next, avgY), dashPaint);
        x = next + 3.5;
      }
    }

    final emptyStubPaint = Paint()..color = emptyDotColor.withValues(alpha: 0.85);
    final todayRingPaint = Paint()
      ..color = todayRingColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    // Vibrant vertical-gradient capsule bars + peak dot + today ring + centered labels.
    for (var i = 0; i < points.length; i++) {
      final pt = points[i];
      final centerX = (i * slotWidth) + (slotWidth / 2);
      final minor = pt.amount.amountMinor;
      final isPeak = i == peakIndex && maxBarMinor > 0;

      if (minor <= 0 || maxMinor <= 0) {
        final stubRect = Rect.fromLTWH(
          centerX - (barWidth / 2),
          baselineY - 3.5,
          barWidth,
          3.5,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(stubRect, const Radius.circular(1.75)),
          emptyStubPaint,
        );
        if (pt.isToday) {
          canvas.drawCircle(
            Offset(centerX, baselineY - 8.5),
            2.4,
            todayRingPaint,
          );
        }
      } else {
        final targetHeight = math.max(7.0, (minor / maxMinor) * plotHeight);
        final barHeight = math.max(3.5, targetHeight * clampedGrowth);
        final barRect = Rect.fromLTWH(
          centerX - (barWidth / 2),
          baselineY - barHeight,
          barWidth,
          barHeight,
        );

        final Color topColor;
        final Color bottomColor;
        if (isPeak) {
          topColor = accentColor;
          bottomColor = Color.lerp(accentColor, peakColor, 0.35)!;
        } else if (pt.isToday) {
          topColor = accentColor;
          bottomColor = accentColor.withValues(alpha: 0.84);
        } else {
          topColor = accentColor.withValues(alpha: 0.92);
          bottomColor = accentColor.withValues(alpha: 0.72);
        }

        final barPaint = Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[topColor, bottomColor],
          ).createShader(barRect);

        final rrect = RRect.fromRectAndRadius(barRect, barRadius);
        canvas.drawRRect(rrect, barPaint);

        if (pt.isToday) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              barRect.inflate(1.5),
              Radius.circular(barRadius.x + 1.5),
            ),
            todayRingPaint..color = todayRingColor.withValues(alpha: 0.55),
          );
        }

        if (isPeak && clampedGrowth >= 0.7) {
          final dotAlpha = ((clampedGrowth - 0.7) / 0.3).clamp(0.0, 1.0);
          canvas.drawCircle(
            Offset(centerX, math.max(3.0, barRect.top - 4.5)),
            2.2,
            Paint()..color = peakColor.withValues(alpha: dotAlpha),
          );
        }
      }

      final tp = TextPainter(
        text: TextSpan(
          text: pt.label,
          style: labelStyle.copyWith(
            color: pt.isToday ? todayLabelColor : labelColor,
            fontWeight: pt.isToday ? FontWeight.w700 : FontWeight.w500,
            fontSize: 10,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: math.max(8, slotWidth));
      tp.paint(canvas, Offset(centerX - tp.width / 2, baselineY + 5));
    }
  }

  @override
  bool shouldRepaint(_SevenDaySparklinePainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.averageMinor != averageMinor ||
        oldDelegate.growth != growth ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.peakColor != peakColor ||
        oldDelegate.emptyDotColor != emptyDotColor;
  }
}
