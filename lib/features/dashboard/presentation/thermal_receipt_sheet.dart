import 'dart:async' show unawaited;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/app_localizations.dart';
import '../../../app/l10n/l10n_extensions.dart';
import '../../../app/theme/leakguard_theme.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/widgets.dart';
import '../../ledger/data/v3_insights_providers.dart';
import '../../ledger/presentation/ledger_ui_helpers.dart';

/// Localized label for [GuardRatingGrade] (`S`/`A`/`B`/`C`).
String guardRatingGradeLabel(AppLocalizations l10n, GuardRatingGrade grade) =>
    switch (grade) {
      GuardRatingGrade.master => l10n.shieldGradeMaster,
      GuardRatingGrade.steady => l10n.shieldGradeSteady,
      GuardRatingGrade.alert => l10n.shieldGradeAlert,
      GuardRatingGrade.starter => l10n.shieldGradeStarter,
    };

/// Semantic status tone for [GuardRatingGrade].
StatusBadgeTone guardRatingGradeTone(GuardRatingGrade grade) => switch (grade) {
  GuardRatingGrade.master => StatusBadgeTone.success,
  GuardRatingGrade.steady => StatusBadgeTone.info,
  GuardRatingGrade.alert => StatusBadgeTone.warning,
  GuardRatingGrade.starter => StatusBadgeTone.neutral,
};

/// Material Rounded icon for [GuardRatingGrade].
IconData guardRatingGradeIcon(GuardRatingGrade grade) => switch (grade) {
  GuardRatingGrade.master => Icons.workspace_premium_rounded,
  GuardRatingGrade.steady => Icons.verified_user_rounded,
  GuardRatingGrade.alert => Icons.shield_outlined,
  GuardRatingGrade.starter => Icons.flag_rounded,
};

/// Retro serrated-edge thermal paper receipt rendered via pure-Flutter
/// [CustomPainter] (`docs/UI_V3_SPEC.md` §5.5).
///
/// - Strictly integer [Money] rendered via [MoneyText] (`tabularFigures()`).
/// - When [maskAmounts] is `true`, every monetary figure is replaced with
///   `context.l10n.receiptCardMaskedValue` (`••••`) for safe sharing.
/// - Attach a [GlobalKey] to [repaintBoundaryKey] to capture crisp offline PNGs
///   via [RenderRepaintBoundary.toImage].
class ThermalReceiptCard extends StatelessWidget {
  const ThermalReceiptCard({
    super.key,
    required this.snapshot,
    required this.maskAmounts,
    this.repaintBoundaryKey,
    this.compact = false,
  });

  final ThermalReceiptSnapshot snapshot;
  final bool maskAmounts;
  final Key? repaintBoundaryKey;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = context.l10n;

    final paperColor = isDark
        ? const Color(0xFF151F33)
        : const Color(0xFFFFFDF7);
    final borderColor = isDark
        ? const Color(0xFF2B3A55)
        : const Color(0xFFE2D9C5);
    final inkPrimary = isDark
        ? const Color(0xFFF1F5F9)
        : const Color(0xFF1E293B);
    final inkSecondary = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);
    final dividerColor = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFCBD5E1);
    final accentColor = isDark
        ? theme.colorScheme.secondary
        : theme.colorScheme.primary;

    final period =
        '${snapshot.year.toString().padLeft(4, '0')}-${snapshot.month.toString().padLeft(2, '0')}';
    final monoStyle = LeakGuardTypography.invoiceCode(context).copyWith(
      color: inkSecondary,
      fontSize: 11,
      letterSpacing: 0.7,
    );
    final topCategoryText = snapshot.topCategory != null
        ? ledgerCategoryLabel(l10n, snapshot.topCategory!)
        : l10n.receiptCardTopCategoryNone;

    final verticalPad = compact ? 18.0 : 22.0;

    return RepaintBoundary(
      key: repaintBoundaryKey,
      child: CustomPaint(
        painter: _ThermalPaperPainter(
          paperColor: paperColor,
          borderColor: borderColor,
          shadowColor: isDark
              ? const Color(0x52000000)
              : const Color(0x160F172A),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            LeakGuardSpacing.md,
            verticalPad,
            LeakGuardSpacing.md,
            verticalPad,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                l10n.receiptCardStoreHeader,
                textAlign: TextAlign.center,
                style: monoStyle.copyWith(
                  color: inkPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  letterSpacing: 0.9,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: LeakGuardSpacing.sm,
                runSpacing: 4,
                children: <Widget>[
                  Text(
                    l10n.receiptCardPeriodLabel(period),
                    style: monoStyle,
                  ),
                  if (snapshot.receiptSerial.isNotEmpty)
                    Text(
                      snapshot.receiptSerial,
                      style: monoStyle.copyWith(fontWeight: FontWeight.w600),
                    ),
                ],
              ),
              const SizedBox(height: LeakGuardSpacing.sm),
              _DottedReceiptDivider(color: dividerColor),
              const SizedBox(height: LeakGuardSpacing.sm),
              _ReceiptMoneyRow(
                label: l10n.receiptCardRowPersonalNet,
                money: snapshot.personalNetExpense,
                maskAmounts: maskAmounts,
                inkPrimary: inkPrimary,
                inkSecondary: inkSecondary,
              ),
              const SizedBox(height: 6),
              _ReceiptMoneyRow(
                label: l10n.receiptCardRowTotalIncome,
                money: snapshot.totalIncome,
                maskAmounts: maskAmounts,
                inkPrimary: inkPrimary,
                inkSecondary: inkSecondary,
              ),
              if (!compact) ...<Widget>[
                const SizedBox(height: 6),
                _ReceiptMoneyRow(
                  label: l10n.receiptCardRowClaimsRecovered,
                  money: snapshot.monthClaimsRecovered,
                  maskAmounts: maskAmounts,
                  inkPrimary: inkPrimary,
                  inkSecondary: inkSecondary,
                ),
                const SizedBox(height: 6),
                _ReceiptMoneyRow(
                  label: l10n.receiptCardRowSubsSaved,
                  money: snapshot.annualizedSubsSaved,
                  maskAmounts: maskAmounts,
                  inkPrimary: inkPrimary,
                  inkSecondary: inkSecondary,
                ),
              ],
              const SizedBox(height: 6),
              _ReceiptTextRow(
                label: l10n.receiptCardRowSafeDays,
                value: l10n.receiptCardSafeDaysValue(
                  snapshot.safeDaysCount,
                  snapshot.elapsedDaysCount,
                ),
                inkPrimary: inkPrimary,
                inkSecondary: inkSecondary,
              ),
              const SizedBox(height: 6),
              _ReceiptTextRow(
                label: l10n.receiptCardRowTopCategory,
                value: topCategoryText,
                inkPrimary: inkPrimary,
                inkSecondary: inkSecondary,
              ),
              if (snapshot.transactionCount == 0 &&
                  snapshot.totalValueRescued.isZero) ...<Widget>[
                const SizedBox(height: LeakGuardSpacing.xs),
                Text(
                  l10n.receiptCardEmptyNote,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: inkSecondary,
                  ),
                ),
              ],
              const SizedBox(height: LeakGuardSpacing.sm),
              _DottedReceiptDivider(color: dividerColor),
              const SizedBox(height: LeakGuardSpacing.sm),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      l10n.receiptCardTotalRescuedLabel,
                      style: monoStyle.copyWith(
                        color: inkPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: LeakGuardSpacing.xs),
                  Flexible(
                    child: _ReceiptAmountDisplay(
                      money: snapshot.totalValueRescued,
                      maskAmounts: maskAmounts,
                      style: theme.textTheme.titleLarge?.tabular.copyWith(
                        color: accentColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: LeakGuardSpacing.xs),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      l10n.receiptCardRowGrade,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: inkSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: LeakGuardSpacing.xs),
                  Flexible(
                    child: StatusBadge(
                      label: guardRatingGradeLabel(l10n, snapshot.grade),
                      icon: guardRatingGradeIcon(snapshot.grade),
                      tone: guardRatingGradeTone(snapshot.grade),
                      compact: true,
                    ),
                  ),
                ],
              ),
              if (!compact) ...<Widget>[
                const SizedBox(height: LeakGuardSpacing.sm),
                _DottedReceiptDivider(color: dividerColor),
                const SizedBox(height: LeakGuardSpacing.sm),
                SizedBox(
                  height: 22,
                  child: ExcludeSemantics(
                    child: CustomPaint(
                      painter: _ReceiptBarcodePainter(
                        seed: snapshot.receiptSerial.isEmpty
                            ? period
                            : snapshot.receiptSerial,
                        color: inkPrimary.withValues(alpha: isDark ? 0.55 : 0.72),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: LeakGuardSpacing.xs),
              Text(
                l10n.receiptCardFooterMotto,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: inkSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens the frosted Liquid Glass Monthly Thermal Receipt preview sheet with
/// Privacy Mask toggle (`Key('receipt_mask_toggle')`) and offline PNG Share
/// button (`Key('receipt_share_button')`).
Future<void> showThermalReceiptSheet(
  BuildContext context, {
  required ThermalReceiptSnapshot snapshot,
}) {
  final enterDuration = LeakGuardMotion.resolveDuration(
    context,
    LeakGuardMotion.sheetEnter,
  );
  final exitDuration = LeakGuardMotion.resolveDuration(
    context,
    LeakGuardMotion.sheetExit,
  );

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    showDragHandle: false,
    sheetAnimationStyle: AnimationStyle(
      duration: enterDuration,
      reverseDuration: exitDuration,
      curve: LeakGuardMotion.emphasizedDecel,
    ),
    builder: (sheetContext) {
      return _ThermalReceiptSheetContent(snapshot: snapshot);
    },
  );
}

class _ThermalReceiptSheetContent extends ConsumerStatefulWidget {
  const _ThermalReceiptSheetContent({required this.snapshot});

  final ThermalReceiptSnapshot snapshot;

  @override
  ConsumerState<_ThermalReceiptSheetContent> createState() =>
      _ThermalReceiptSheetContentState();
}

class _ThermalReceiptSheetContentState
    extends ConsumerState<_ThermalReceiptSheetContent> {
  final GlobalKey _receiptBoundaryKey = GlobalKey();
  bool _maskAmounts = false;
  bool _isSharing = false;

  void _toggleMask(bool next) {
    if (_maskAmounts == next) return;
    LeakGuardHaptics.selection();
    setState(() {
      _maskAmounts = next;
    });
  }

  Future<void> _handleShareReceipt() async {
    if (_isSharing) return;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final shareHandler = ref.read(receiptImageShareHandlerProvider);

    unawaited(LeakGuardHaptics.confirm());
    setState(() {
      _isSharing = true;
    });

    try {
      final renderObject = _receiptBoundaryKey.currentContext?.findRenderObject();
      if (renderObject is! RenderRepaintBoundary) {
        throw StateError('Thermal receipt boundary is not attached.');
      }

      final ui.Image image = await renderObject.toImage(pixelRatio: 2.5);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();

      if (byteData == null) {
        throw StateError('Failed to encode thermal receipt PNG bytes.');
      }

      final pngBytes = byteData.buffer.asUint8List();
      final period =
          '${widget.snapshot.year.toString().padLeft(4, '0')}-${widget.snapshot.month.toString().padLeft(2, '0')}';

      await shareHandler(
        pngBytes: pngBytes,
        filename: 'leakguard_receipt_$period.png',
        subject: l10n.receiptCardShareSubject(period),
      );
    } catch (_) {
      unawaited(LeakGuardHaptics.error());
      showLeakGuardSnackBarWithMessenger(
        messenger,
        message: l10n.receiptCardShareError,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSharing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = context.l10n;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.9;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: maxHeight,
        maxWidth: LeakGuardBreakpoints.tabletSheetMaxWidth,
      ),
      child: GlassSurface(
        variant: GlassSurfaceVariant.sheet,
        borderRadius: LeakGuardRadius.sheetTopBorderRadius,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              LeakGuardSpacing.md,
              LeakGuardSpacing.xs,
              LeakGuardSpacing.md,
              LeakGuardSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: LeakGuardSpacing.sm),
                    decoration: BoxDecoration(
                      color: colorScheme.onSurfaceVariant.withValues(alpha: 0.35),
                      borderRadius: LeakGuardRadius.pillBorderRadius,
                    ),
                  ),
                ),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        l10n.receiptCardTitle,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      tooltip: l10n.actionClose,
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: LeakGuardSpacing.xs),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: LeakGuardSpacing.xxs,
                    ),
                    child: ThermalReceiptCard(
                      snapshot: widget.snapshot,
                      maskAmounts: _maskAmounts,
                      repaintBoundaryKey: _receiptBoundaryKey,
                    ),
                  ),
                ),
                const SizedBox(height: LeakGuardSpacing.sm),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerLowest.withValues(alpha: 0.8),
                    borderRadius: LeakGuardRadius.cardBorderRadius,
                    border: Border.all(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.65),
                    ),
                  ),
                  child: InkWell(
                    onTap: () => _toggleMask(!_maskAmounts),
                    borderRadius: LeakGuardRadius.cardBorderRadius,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: LeakGuardSpacing.sm,
                        vertical: LeakGuardSpacing.xxs,
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            _maskAmounts
                                ? Icons.visibility_off_rounded
                                : Icons.visibility_rounded,
                            size: 20,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(width: LeakGuardSpacing.xs),
                          Expanded(
                            child: Text(
                              l10n.receiptCardMaskToggle,
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                          Switch(
                            key: const Key('receipt_mask_toggle'),
                            value: _maskAmounts,
                            onChanged: _toggleMask,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: LeakGuardSpacing.sm),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const Key('receipt_share_button'),
                    onPressed: _isSharing ? null : _handleShareReceipt,
                    icon: _isSharing
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colorScheme.onPrimary,
                            ),
                          )
                        : const Icon(Icons.ios_share_rounded),
                    label: Text(
                      _isSharing
                          ? l10n.receiptCardSharingCta
                          : l10n.receiptCardShareCta,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReceiptMoneyRow extends StatelessWidget {
  const _ReceiptMoneyRow({
    required this.label,
    required this.money,
    required this.maskAmounts,
    required this.inkPrimary,
    required this.inkSecondary,
  });

  final String label;
  final Money money;
  final bool maskAmounts;
  final Color inkPrimary;
  final Color inkSecondary;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: textTheme.bodySmall?.copyWith(color: inkSecondary),
          ),
        ),
        const SizedBox(width: LeakGuardSpacing.xs),
        Flexible(
          child: _ReceiptAmountDisplay(
            money: money,
            maskAmounts: maskAmounts,
            style: textTheme.titleSmall?.tabular.copyWith(
              color: inkPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _ReceiptTextRow extends StatelessWidget {
  const _ReceiptTextRow({
    required this.label,
    required this.value,
    required this.inkPrimary,
    required this.inkSecondary,
  });

  final String label;
  final String value;
  final Color inkPrimary;
  final Color inkSecondary;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: textTheme.bodySmall?.copyWith(color: inkSecondary),
          ),
        ),
        const SizedBox(width: LeakGuardSpacing.xs),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleSmall?.tabular.copyWith(
              color: inkPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _ReceiptAmountDisplay extends StatelessWidget {
  const _ReceiptAmountDisplay({
    required this.money,
    required this.maskAmounts,
    required this.style,
  });

  final Money money;
  final bool maskAmounts;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    if (maskAmounts) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerEnd,
        child: Text(
          context.l10n.receiptCardMaskedValue,
          textAlign: TextAlign.end,
          style: style?.tabular,
        ),
      );
    }

    return MoneyText(
      money,
      textAlign: TextAlign.end,
      scaleDown: true,
      style: style,
    );
  }
}

class _DottedReceiptDivider extends StatelessWidget {
  const _DottedReceiptDivider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 1,
      width: double.infinity,
      child: CustomPaint(
        painter: _DottedLinePainter(color: color),
      ),
    );
  }
}

class _DottedLinePainter extends CustomPainter {
  const _DottedLinePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    const dashWidth = 4.0;
    const dashGap = 3.0;
    var x = 0.0;
    final y = size.height * 0.5;
    while (x < size.width) {
      final endX = (x + dashWidth).clamp(0.0, size.width);
      canvas.drawLine(Offset(x, y), Offset(endX, y), paint);
      x += dashWidth + dashGap;
    }
  }

  @override
  bool shouldRepaint(covariant _DottedLinePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Pure-Flutter serrated thermal receipt silhouette painter (sawtooth top &
/// bottom perforated edges with crisp border and ambient shadow).
class _ThermalPaperPainter extends CustomPainter {
  const _ThermalPaperPainter({
    required this.paperColor,
    required this.borderColor,
    required this.shadowColor,
  });

  final Color paperColor;
  final Color borderColor;
  final Color shadowColor;

  static const double _toothHeight = 6.0;
  static const double _targetToothWidth = 12.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= _toothHeight * 2) {
      return;
    }

    final toothCount = (size.width / _targetToothWidth).floor().clamp(8, 48);
    final toothWidth = size.width / toothCount;
    final path = Path();

    // Top sawtooth perforated edge (left -> right).
    path.moveTo(0, _toothHeight);
    for (var i = 0; i < toothCount; i++) {
      final peakX = (i + 0.5) * toothWidth;
      final endX = (i + 1) * toothWidth;
      path.lineTo(peakX, 0);
      path.lineTo(endX, _toothHeight);
    }

    // Right edge.
    path.lineTo(size.width, size.height - _toothHeight);

    // Bottom sawtooth perforated edge (right -> left).
    for (var i = toothCount - 1; i >= 0; i--) {
      final valleyX = (i + 0.5) * toothWidth;
      final endX = i * toothWidth;
      path.lineTo(valleyX, size.height);
      path.lineTo(endX, size.height - _toothHeight);
    }

    path.close();

    // Soft ambient paper shadow.
    canvas.drawShadow(path, shadowColor, 8.0, false);

    // Fill thermal paper surface.
    final fillPaint = Paint()
      ..color = paperColor
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, fillPaint);

    // Crisp hairline border around serrated edge.
    final strokePaint = Paint()
      ..color = borderColor
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _ThermalPaperPainter oldDelegate) =>
      oldDelegate.paperColor != paperColor ||
      oldDelegate.borderColor != borderColor ||
      oldDelegate.shadowColor != shadowColor;
}

/// Purely decorative deterministic retro barcode stripes derived from [seed].
class _ReceiptBarcodePainter extends CustomPainter {
  const _ReceiptBarcodePainter({
    required this.seed,
    required this.color,
  });

  final String seed;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 24 || size.height <= 4) {
      return;
    }

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final usableWidth = size.width * 0.68;
    var x = (size.width - usableWidth) * 0.5;
    final endX = x + usableWidth;
    var hash = 0x811c9dc5;
    for (final unit in seed.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }

    var index = 0;
    while (x < endX - 2) {
      final bits = (hash ^ (index * 2654435761)) & 0xFF;
      final barWidth = (bits % 3 == 0) ? 2.4 : 1.2;
      final gapWidth = (bits % 2 == 0) ? 2.0 : 3.2;
      if (x + barWidth <= endX) {
        canvas.drawRect(
          Rect.fromLTWH(x, 0, barWidth, size.height),
          paint,
        );
      }
      x += barWidth + gapWidth;
      index++;
    }
  }

  @override
  bool shouldRepaint(covariant _ReceiptBarcodePainter oldDelegate) =>
      oldDelegate.seed != seed || oldDelegate.color != color;
}
