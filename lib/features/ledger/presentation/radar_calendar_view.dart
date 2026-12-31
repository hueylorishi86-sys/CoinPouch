import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/l10n_extensions.dart';
import '../../../app/theme/coinpouch_theme.dart';
import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/widgets.dart';
import '../domain/radar_calendar_service.dart';
import 'ledger_ui_helpers.dart';

/// Monthly 流水日历 / 收支雷达日历 (Cashflow Dual-Color Intensity Calendar) view
/// unifying 4-tier coral-expense & emerald-income intensity heatmaps,
/// safe-day streak metrics, subscription billing/trial dots, reimbursement
/// claim milestone dots, and an iOS frosted day-detail drawer with 1-tap
/// date backfill (`docs/UI_V3_SPEC.md` §4.5).
///
/// Impeller 120fps Guardrail:
/// - Zero `BackdropFilter` inside per-day grid cells or list items.
/// - `GlassSurface(variant: GlassSurfaceVariant.sheet)` is reserved strictly
///   for the modal day-detail drawer.
/// - Zero floating-point monetary arithmetic: all 4-tier intensity scaling uses
///   pure `BigInt` ratios against the month's integer `maxExpenseMinor` and
///   `maxIncomeMinor`.
class RadarCalendarView extends StatelessWidget {
  const RadarCalendarView({
    super.key,
    required this.month,
    required this.onBackfillDate,
    this.onTapTransaction,
    this.onOpenProject,
    this.onOpenSubscription,
  });

  final RadarCalendarMonth month;
  final ValueChanged<DateTime> onBackfillDate;
  final ValueChanged<LedgerTransaction>? onTapTransaction;
  final ValueChanged<String>? onOpenProject;
  final ValueChanged<String>? onOpenSubscription;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _SafeStreakSummaryCard(month: month),
        const SizedBox(height: CoinPouchSpacing.sm),
        _RadarCalendarGridCard(
          month: month,
          onSelectDay: (cell) {
            CoinPouchHaptics.selection();
            showRadarDayDetailSheet(
              context,
              cell: cell,
              onBackfillDate: onBackfillDate,
              onTapTransaction: onTapTransaction,
              onOpenProject: onOpenProject,
              onOpenSubscription: onOpenSubscription,
            );
          },
        ),
      ],
    );
  }
}

/// Opens the frosted iOS Liquid Glass day-detail bottom sheet for [cell],
/// presenting daily personal expense/income totals, subscription & claim
/// milestones, ledger entries, and the primary **Backfill This Day** CTA.
Future<void> showRadarDayDetailSheet(
  BuildContext context, {
  required RadarCalendarDayCell cell,
  required ValueChanged<DateTime> onBackfillDate,
  ValueChanged<LedgerTransaction>? onTapTransaction,
  ValueChanged<String>? onOpenProject,
  ValueChanged<String>? onOpenSubscription,
}) {
  final enterDuration = CoinPouchMotion.resolveDuration(
    context,
    CoinPouchMotion.sheetEnter,
  );
  final exitDuration = CoinPouchMotion.resolveDuration(
    context,
    CoinPouchMotion.sheetExit,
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
      curve: CoinPouchMotion.emphasizedDecel,
    ),
    builder: (sheetContext) {
      return _RadarDayDetailSheet(
        cell: cell,
        onBackfillDate: onBackfillDate,
        onTapTransaction: onTapTransaction,
        onOpenProject: onOpenProject,
        onOpenSubscription: onOpenSubscription,
      );
    },
  );
}

class _SafeStreakSummaryCard extends StatelessWidget {
  const _SafeStreakSummaryCard({required this.month});

  final RadarCalendarMonth month;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;
    final l10n = context.l10n;
    final isDark = theme.brightness == Brightness.dark;
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';

    return ElevatedSurfaceCard(
      padding: const EdgeInsets.all(CoinPouchSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: CoinPouchSpacing.xs,
            runSpacing: CoinPouchSpacing.xs,
            children: <Widget>[
              _SummaryStatPill(
                icon: Icons.verified_rounded,
                label: l10n.radarCalendarSafeDaysPill(month.safeDaysCount),
                foreground: semantic.onSuccessContainer,
                background: semantic.successContainer,
              ),
              _SummaryStatPill(
                icon: Icons.spa_rounded,
                label: l10n.radarCalendarNoSpendDaysPill(month.noSpendDaysCount),
                foreground: semantic.success,
                background: semantic.successContainer.withValues(
                  alpha: isDark ? 0.55 : 0.65,
                ),
              ),
              _SummaryStatPill(
                icon: Icons.local_fire_department_rounded,
                label: l10n.radarCalendarStreakPill(month.currentSafeStreakDays),
                foreground: month.currentSafeStreakDays > 0
                    ? colorScheme.onPrimaryContainer
                    : colorScheme.onSurfaceVariant,
                background: month.currentSafeStreakDays > 0
                    ? colorScheme.primaryContainer
                    : colorScheme.surfaceContainerHigh,
              ),
              if (month.dailyBaseline.isPositive)
                _SummaryStatPill(
                  icon: Icons.speed_rounded,
                  label: l10n.radarCalendarDailyPaceHint(
                    month.dailyBaseline.format(locale: locale),
                  ),
                  foreground: colorScheme.onSurfaceVariant,
                  background: colorScheme.surfaceContainerLow,
                ),
            ],
          ),
          const SizedBox(height: CoinPouchSpacing.sm),
          Divider(
            height: 1,
            color: colorScheme.outlineVariant.withValues(alpha: 0.6),
          ),
          const SizedBox(height: CoinPouchSpacing.sm),
          Wrap(
            spacing: CoinPouchSpacing.sm,
            runSpacing: CoinPouchSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              _IntensityScaleLegend(
                key: const Key('flow_calendar_expense_legend'),
                label: l10n.flowCalendarExpenseLegend,
                swatches: <Color>[
                  for (var tier = 1; tier <= 4; tier++)
                    _expenseIntensityFill(tier, isDark: isDark),
                ],
                borderColor: _expenseBaseColor(isDark: isDark).withValues(
                  alpha: 0.35,
                ),
              ),
              _IntensityScaleLegend(
                key: const Key('flow_calendar_income_legend'),
                label: l10n.flowCalendarIncomeLegend,
                swatches: <Color>[
                  for (var tier = 1; tier <= 4; tier++)
                    _incomeIntensityFill(tier, isDark: isDark),
                ],
                borderColor: _incomeBaseColor(isDark: isDark).withValues(
                  alpha: 0.35,
                ),
              ),
              _LegendItem(
                swatchColor: colorScheme.secondary,
                isDot: true,
                label: l10n.radarCalendarLegendSubDue,
              ),
              _LegendItem(
                swatchColor: colorScheme.primary,
                isDot: true,
                label: l10n.radarCalendarLegendClaim,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryStatPill extends StatelessWidget {
  const _SummaryStatPill({
    required this.icon,
    required this.label,
    required this.foreground,
    required this.background,
  });

  final IconData icon;
  final String label;
  final Color foreground;
  final Color background;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: CoinPouchRadius.pillBorderRadius,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ExcludeSemantics(
              child: Icon(icon, size: 14, color: foreground),
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                style: textTheme.labelMedium?.tabular.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IntensityScaleLegend extends StatelessWidget {
  const _IntensityScaleLegend({
    super.key,
    required this.label,
    required this.swatches,
    required this.borderColor,
  });

  final String label;
  final List<Color> swatches;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ExcludeSemantics(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (var i = 0; i < swatches.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 2),
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: swatches[i],
                    borderRadius: const BorderRadius.all(Radius.circular(2.5)),
                    border: Border.all(color: borderColor, width: 0.6),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.swatchColor,
    required this.label,
    this.isDot = false,
  });

  final Color swatchColor;
  final String label;
  final bool isDot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ExcludeSemantics(
          child: Container(
            width: isDot ? 7 : 11,
            height: isDot ? 7 : 11,
            decoration: BoxDecoration(
              color: swatchColor,
              shape: isDot ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: isDot
                  ? null
                  : const BorderRadius.all(Radius.circular(3)),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _RadarCalendarGridCard extends StatelessWidget {
  const _RadarCalendarGridCard({
    required this.month,
    required this.onSelectDay,
  });

  final RadarCalendarMonth month;
  final ValueChanged<RadarCalendarDayCell> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = context.l10n;

    final weekdays = <String>[
      l10n.radarCalendarWeekdayMon,
      l10n.radarCalendarWeekdayTue,
      l10n.radarCalendarWeekdayWed,
      l10n.radarCalendarWeekdayThu,
      l10n.radarCalendarWeekdayFri,
      l10n.radarCalendarWeekdaySat,
      l10n.radarCalendarWeekdaySun,
    ];

    final leadingSlots = month.leadingEmptySlots.clamp(0, 6);
    final totalCells = leadingSlots + month.days.length;
    final rowCount = (totalCells + 6) ~/ 7;

    // Pure-integer monthly peaks across all days for 4-tier dual-color depth.
    var maxExpenseMinor = 0;
    var maxIncomeMinor = 0;
    for (final day in month.days) {
      if (day.personalNetExpense.amountMinor > maxExpenseMinor) {
        maxExpenseMinor = day.personalNetExpense.amountMinor;
      }
      if (day.income.amountMinor > maxIncomeMinor) {
        maxIncomeMinor = day.income.amountMinor;
      }
    }

    return ElevatedSurfaceCard(
      padding: const EdgeInsets.fromLTRB(
        CoinPouchSpacing.xs,
        CoinPouchSpacing.sm,
        CoinPouchSpacing.xs,
        CoinPouchSpacing.sm,
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              for (var i = 0; i < weekdays.length; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 4,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        weekdays[i],
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: i >= 5
                              ? colorScheme.primary.withValues(alpha: 0.8)
                              : colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          for (var row = 0; row < rowCount; row++) ...<Widget>[
            if (row > 0) const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: _buildSlot(
                        slotIndex: row * 7 + col,
                        leadingSlots: leadingSlots,
                        maxExpenseMinor: maxExpenseMinor,
                        maxIncomeMinor: maxIncomeMinor,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSlot({
    required int slotIndex,
    required int leadingSlots,
    required int maxExpenseMinor,
    required int maxIncomeMinor,
  }) {
    final dayIndex = slotIndex - leadingSlots;
    if (dayIndex < 0 || dayIndex >= month.days.length) {
      return const SizedBox(height: 58);
    }
    final cell = month.days[dayIndex];
    final expenseTier = _computeIntensityTier(
      cell.personalNetExpense.amountMinor,
      maxExpenseMinor,
    );
    final incomeTier = _computeIntensityTier(
      cell.income.amountMinor,
      maxIncomeMinor,
    );
    return _RadarDayCellTile(
      cell: cell,
      expenseTier: expenseTier,
      incomeTier: incomeTier,
      onTap: () => onSelectDay(cell),
    );
  }
}

class _RadarDayCellTile extends StatelessWidget {
  const _RadarDayCellTile({
    required this.cell,
    required this.expenseTier,
    required this.incomeTier,
    required this.onTap,
  });

  final RadarCalendarDayCell cell;
  final int expenseTier;
  final int incomeTier;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);
    final l10n = context.l10n;
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';

    final hasExpense = expenseTier > 0;
    final hasIncome = incomeTier > 0;
    final isDual = hasExpense && hasIncome;

    final Color expenseFill = hasExpense
        ? _expenseIntensityFill(expenseTier, isDark: isDark)
        : Colors.transparent;
    final Color incomeFill = hasIncome
        ? _incomeIntensityFill(incomeTier, isDark: isDark)
        : Colors.transparent;

    final Color singleFillColor;
    if (cell.isFuture && !hasExpense && !hasIncome) {
      singleFillColor = colorScheme.surfaceContainerLow.withValues(
        alpha: isDark ? 0.28 : 0.42,
      );
    } else if (hasExpense && !hasIncome) {
      singleFillColor = expenseFill;
    } else if (hasIncome && !hasExpense) {
      singleFillColor = incomeFill;
    } else {
      singleFillColor = colorScheme.surfaceContainerLowest.withValues(
        alpha: isDark ? 0.35 : 0.58,
      );
    }

    final Color borderColor;
    final double borderWidth;
    if (cell.isToday) {
      borderColor = colorScheme.primary;
      borderWidth = 1.75;
    } else if (highContrast) {
      borderColor = colorScheme.outline;
      borderWidth = 1.0;
    } else if (isDual) {
      borderColor = colorScheme.outlineVariant.withValues(
        alpha: isDark ? 0.65 : 0.75,
      );
      borderWidth = 0.85;
    } else if (hasExpense) {
      borderColor = _expenseBaseColor(isDark: isDark).withValues(
        alpha: isDark ? 0.38 : 0.28,
      );
      borderWidth = 0.8;
    } else if (hasIncome) {
      borderColor = _incomeBaseColor(isDark: isDark).withValues(
        alpha: isDark ? 0.38 : 0.28,
      );
      borderWidth = 0.8;
    } else {
      borderColor = Colors.transparent;
      borderWidth = 0.8;
    }

    final dayNumberColor = cell.isFuture && !hasExpense && !hasIncome
        ? colorScheme.onSurfaceVariant.withValues(alpha: 0.55)
        : (cell.isToday ? colorScheme.primary : colorScheme.onSurface);

    final expenseTextColor = _expenseTextColor(expenseTier, isDark: isDark);
    final incomeTextColor = _incomeTextColor(incomeTier, isDark: isDark);

    final a11yDate = formatLedgerShortDate(context, cell.dateUtc);
    final a11yExpense = cell.personalNetExpense.format(locale: locale);
    final a11yIncome = cell.income.format(locale: locale);

    const cellRadius = BorderRadius.all(Radius.circular(10));

    return Semantics(
      button: true,
      selected: cell.isToday,
      label: l10n.a11yRadarCalendarCell(a11yDate, a11yExpense, a11yIncome),
      child: TactilePressScale(
        pressedScale: 0.94,
        child: Material(
          key: ValueKey<String>('radar_calendar_day_${cell.dayOfMonth}'),
          color: isDual ? Colors.transparent : singleFillColor,
          shape: RoundedRectangleBorder(
            borderRadius: cellRadius,
            side: BorderSide(color: borderColor, width: borderWidth),
          ),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: isDual
                ? BoxDecoration(
                    borderRadius: cellRadius,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      stops: const <double>[0.0, 0.48, 0.52, 1.0],
                      colors: <Color>[
                        incomeFill,
                        incomeFill,
                        expenseFill,
                        expenseFill,
                      ],
                    ),
                  )
                : null,
            child: InkWell(
              onTap: onTap,
              borderRadius: cellRadius,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 58),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 4,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${cell.dayOfMonth}',
                          style: theme.textTheme.labelMedium?.tabular.copyWith(
                            color: dayNumberColor,
                            fontWeight: cell.isToday
                                ? FontWeight.w700
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 1),
                      SizedBox(
                        height: isDual ? 22 : 16,
                        child: Center(
                          child: _buildFlowIndicator(
                            context,
                            hasExpense: hasExpense,
                            hasIncome: hasIncome,
                            expenseTextColor: expenseTextColor,
                            incomeTextColor: incomeTextColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      SizedBox(
                        height: 6,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            if (cell.hasSubscriptionMarker)
                              Container(
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: colorScheme.secondary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            if (cell.hasSubscriptionMarker &&
                                cell.hasClaimMarker)
                              const SizedBox(width: 3),
                            if (cell.hasClaimMarker)
                              Container(
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: colorScheme.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFlowIndicator(
    BuildContext context, {
    required bool hasExpense,
    required bool hasIncome,
    required Color expenseTextColor,
    required Color incomeTextColor,
  }) {
    final baseStyle = Theme.of(context).textTheme.labelSmall?.tabular;

    if (hasExpense && hasIncome) {
      return Column(
        key: ValueKey<String>('flow_calendar_dual_${cell.dayOfMonth}'),
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _formatCompactSignedFlow(cell.income, isIncome: true),
                maxLines: 1,
                style: baseStyle?.copyWith(
                  fontSize: 9,
                  height: 1.05,
                  color: incomeTextColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _formatCompactSignedFlow(
                  cell.personalNetExpense,
                  isIncome: false,
                ),
                maxLines: 1,
                style: baseStyle?.copyWith(
                  fontSize: 9,
                  height: 1.05,
                  color: expenseTextColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (hasExpense) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          _formatCompactSignedFlow(cell.personalNetExpense, isIncome: false),
          maxLines: 1,
          style: baseStyle?.copyWith(
            fontSize: 10,
            height: 1.1,
            color: expenseTextColor,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }

    if (hasIncome) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          _formatCompactSignedFlow(cell.income, isIncome: true),
          maxLines: 1,
          style: baseStyle?.copyWith(
            fontSize: 10,
            height: 1.1,
            color: incomeTextColor,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }
}

class _RadarDayDetailSheet extends StatelessWidget {
  const _RadarDayDetailSheet({
    required this.cell,
    required this.onBackfillDate,
    this.onTapTransaction,
    this.onOpenProject,
    this.onOpenSubscription,
  });

  final RadarCalendarDayCell cell;
  final ValueChanged<DateTime> onBackfillDate;
  final ValueChanged<LedgerTransaction>? onTapTransaction;
  final ValueChanged<String>? onOpenProject;
  final ValueChanged<String>? onOpenSubscription;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;
    final l10n = context.l10n;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;
    final dateTitle = formatLedgerDayHeader(context, cell.dateUtc);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: maxHeight,
        maxWidth: CoinPouchBreakpoints.tabletSheetMaxWidth,
      ),
      child: GlassSurface(
        variant: GlassSurfaceVariant.sheet,
        borderRadius: CoinPouchRadius.sheetTopBorderRadius,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              CoinPouchSpacing.md,
              CoinPouchSpacing.xs,
              CoinPouchSpacing.md,
              CoinPouchSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: CoinPouchSpacing.sm),
                    decoration: BoxDecoration(
                      color: colorScheme.onSurfaceVariant.withValues(alpha: 0.35),
                      borderRadius: CoinPouchRadius.pillBorderRadius,
                    ),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    Expanded(
                      child: Wrap(
                        spacing: CoinPouchSpacing.xs,
                        runSpacing: CoinPouchSpacing.xxs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          Text(
                            l10n.radarCalendarDaySheetTitle(dateTitle),
                            style: theme.textTheme.titleMedium,
                          ),
                          if (cell.isToday)
                            StatusBadge(
                              label: l10n.radarCalendarTodayBadge,
                              icon: Icons.today_rounded,
                              tone: StatusBadgeTone.info,
                              compact: true,
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      tooltip: l10n.actionClose,
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: CoinPouchSpacing.xs),
                _DaySummaryTotalsStrip(cell: cell),
                const SizedBox(height: CoinPouchSpacing.sm),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        if (cell.subEvents.isNotEmpty) ...<Widget>[
                          _SheetSectionLabel(
                            icon: Icons.autorenew_rounded,
                            color: colorScheme.secondary,
                            label: l10n.radarCalendarSubEventsHeader,
                          ),
                          const SizedBox(height: CoinPouchSpacing.xs),
                          for (final sub in cell.subEvents) ...<Widget>[
                            _SubEventTile(
                              event: sub,
                              onTap: onOpenSubscription == null
                                  ? null
                                  : () {
                                      CoinPouchHaptics.selection();
                                      Navigator.of(context).pop();
                                      onOpenSubscription!(sub.subscriptionId);
                                    },
                            ),
                            const SizedBox(height: CoinPouchSpacing.xs),
                          ],
                          const SizedBox(height: CoinPouchSpacing.xs),
                        ],
                        if (cell.claimEvents.isNotEmpty) ...<Widget>[
                          _SheetSectionLabel(
                            icon: Icons.receipt_long_rounded,
                            color: colorScheme.primary,
                            label: l10n.radarCalendarClaimEventsHeader,
                          ),
                          const SizedBox(height: CoinPouchSpacing.xs),
                          for (final claim in cell.claimEvents) ...<Widget>[
                            _ClaimEventTile(
                              event: claim,
                              onTap: onOpenProject == null
                                  ? null
                                  : () {
                                      CoinPouchHaptics.selection();
                                      Navigator.of(context).pop();
                                      onOpenProject!(claim.projectId);
                                    },
                            ),
                            const SizedBox(height: CoinPouchSpacing.xs),
                          ],
                          const SizedBox(height: CoinPouchSpacing.xs),
                        ],
                        if (cell.transactions.isNotEmpty) ...<Widget>[
                          _SheetSectionLabel(
                            icon: Icons.list_alt_rounded,
                            color: colorScheme.onSurfaceVariant,
                            label: l10n.radarCalendarTransactionsHeader(
                              cell.transactions.length,
                            ),
                          ),
                          const SizedBox(height: CoinPouchSpacing.xs),
                          for (final tx in cell.transactions) ...<Widget>[
                            _DayTransactionRow(
                              transaction: tx,
                              semantic: semantic,
                              onTap: onTapTransaction == null
                                  ? null
                                  : () {
                                      CoinPouchHaptics.selection();
                                      Navigator.of(context).pop();
                                      onTapTransaction!(tx);
                                    },
                            ),
                            const SizedBox(height: CoinPouchSpacing.xs),
                          ],
                        ],
                        if (!cell.hasAnyActivity)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: CoinPouchSpacing.md,
                              vertical: CoinPouchSpacing.lg,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerLowest.withValues(
                                alpha: 0.75,
                              ),
                              borderRadius: CoinPouchRadius.cardBorderRadius,
                              border: Border.all(
                                color: colorScheme.outlineVariant.withValues(alpha: 0.6),
                              ),
                            ),
                            child: Column(
                              children: <Widget>[
                                Icon(
                                  Icons.event_available_rounded,
                                  size: 30,
                                  color: colorScheme.primary.withValues(alpha: 0.75),
                                ),
                                const SizedBox(height: CoinPouchSpacing.xs),
                                Text(
                                  l10n.radarCalendarDayEmptyTitle,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.titleSmall,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  l10n.radarCalendarDayEmptySub,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: CoinPouchSpacing.sm),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const Key('radar_calendar_backfill_button'),
                    onPressed: () {
                      CoinPouchHaptics.confirm();
                      Navigator.of(context).pop();
                      onBackfillDate(cell.dateUtc);
                    },
                    icon: const Icon(Icons.add_rounded),
                    label: Text(l10n.radarCalendarBackfillCta),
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

class _DaySummaryTotalsStrip extends StatelessWidget {
  const _DaySummaryTotalsStrip({required this.cell});

  final RadarCalendarDayCell cell;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;
    final l10n = context.l10n;

    final dayNet = cell.income - cell.personalNetExpense;
    final isDark = theme.brightness == Brightness.dark;
    final expenseAccent = _expenseBaseColor(isDark: isDark);

    final metrics = <Widget>[
      _DayMetricChip(
        label: l10n.radarCalendarDayNetLabel,
        money: cell.personalNetExpense,
        valueColor: cell.personalNetExpense.isPositive
            ? expenseAccent
            : colorScheme.onSurfaceVariant,
      ),
      if (cell.reimbursableExpense.isPositive)
        _DayMetricChip(
          label: l10n.radarCalendarDayExpenseLabel,
          money: cell.grossExpense,
          valueColor: colorScheme.onSurfaceVariant,
        ),
      _DayMetricChip(
        label: l10n.radarCalendarDayIncomeLabel,
        money: cell.income,
        forcePlusSign: cell.income.isPositive,
        valueColor: cell.income.isPositive
            ? semantic.success
            : colorScheme.onSurfaceVariant,
      ),
      _DayMetricChip(
        label: l10n.flowCalendarDayNet,
        money: dayNet,
        forcePlusSign: dayNet.isPositive,
        valueColor: dayNet.isPositive
            ? semantic.success
            : (dayNet.isNegative ? expenseAccent : colorScheme.onSurfaceVariant),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final scaledBody = MediaQuery.textScalerOf(context).scale(14);
        final stackVertically = constraints.maxWidth < 300 || scaledBody > 22;

        if (stackVertically) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (var i = 0; i < metrics.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(height: CoinPouchSpacing.xs),
                metrics[i],
              ],
            ],
          );
        }

        return Row(
          children: <Widget>[
            for (var i = 0; i < metrics.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(width: CoinPouchSpacing.xs),
              Expanded(child: metrics[i]),
            ],
          ],
        );
      },
    );
  }
}

class _DayMetricChip extends StatelessWidget {
  const _DayMetricChip({
    required this.label,
    required this.money,
    required this.valueColor,
    this.forcePlusSign = false,
  });

  final String label;
  final Money money;
  final Color valueColor;
  final bool forcePlusSign;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest.withValues(alpha: 0.8),
        borderRadius: CoinPouchRadius.cardBorderRadius,
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.65),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: CoinPouchSpacing.sm,
          vertical: CoinPouchSpacing.xs,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 2),
            MoneyText(
              money,
              forcePlusSign: forcePlusSign,
              scaleDown: true,
              style: theme.textTheme.titleSmall?.tabular.copyWith(
                color: valueColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetSectionLabel extends StatelessWidget {
  const _SheetSectionLabel({
    required this.icon,
    required this.color,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: <Widget>[
        ExcludeSemantics(
          child: Icon(icon, size: 15, color: color),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _SubEventTile extends StatelessWidget {
  const _SubEventTile({
    required this.event,
    this.onTap,
  });

  final CalendarSubEvent event;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = context.l10n;

    final (String kindLabel, StatusBadgeTone tone, IconData kindIcon) =
        switch (event.kind) {
          CalendarSubMarkerKind.logged => (
            l10n.radarCalendarSubEventLogged,
            StatusBadgeTone.success,
            Icons.check_circle_outline_rounded,
          ),
          CalendarSubMarkerKind.scheduled => (
            l10n.radarCalendarSubEventScheduled,
            StatusBadgeTone.info,
            Icons.schedule_rounded,
          ),
          CalendarSubMarkerKind.trialEnd => (
            l10n.radarCalendarSubEventTrial,
            StatusBadgeTone.warning,
            Icons.timer_outlined,
          ),
        };

    return ElevatedSurfaceCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(
        horizontal: CoinPouchSpacing.sm,
        vertical: CoinPouchSpacing.xs,
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: colorScheme.secondaryContainer,
              borderRadius: const BorderRadius.all(Radius.circular(9)),
            ),
            child: Icon(
              Icons.autorenew_rounded,
              size: 16,
              color: colorScheme.onSecondaryContainer,
            ),
          ),
          const SizedBox(width: CoinPouchSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  event.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: StatusBadge(
                    label: kindLabel,
                    icon: kindIcon,
                    tone: tone,
                    compact: true,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: CoinPouchSpacing.xs),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 124),
            child: MoneyText(
              event.convertedAmount,
              scaleDown: true,
              textAlign: TextAlign.end,
              style: theme.textTheme.titleSmall?.tabular.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ClaimEventTile extends StatelessWidget {
  const _ClaimEventTile({
    required this.event,
    this.onTap,
  });

  final CalendarClaimEvent event;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = context.l10n;

    final isReimbursed = event.kind == CalendarClaimMarkerKind.reimbursed;
    final badgeLabel = isReimbursed
        ? l10n.radarCalendarClaimEventReimbursed
        : l10n.radarCalendarClaimEventDeadline;
    final badgeTone = isReimbursed
        ? StatusBadgeTone.success
        : StatusBadgeTone.warning;
    final badgeIcon = isReimbursed
        ? Icons.check_circle_rounded
        : Icons.event_note_rounded;

    return ElevatedSurfaceCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(
        horizontal: CoinPouchSpacing.sm,
        vertical: CoinPouchSpacing.xs,
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer,
              borderRadius: const BorderRadius.all(Radius.circular(9)),
            ),
            child: Icon(
              Icons.receipt_long_rounded,
              size: 16,
              color: colorScheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(width: CoinPouchSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  event.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: StatusBadge(
                    label: badgeLabel,
                    icon: badgeIcon,
                    tone: badgeTone,
                    compact: true,
                  ),
                ),
              ],
            ),
          ),
          if (event.amount != null) ...<Widget>[
            const SizedBox(width: CoinPouchSpacing.xs),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 124),
              child: MoneyText(
                event.amount!,
                scaleDown: true,
                textAlign: TextAlign.end,
                style: theme.textTheme.titleSmall?.tabular.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DayTransactionRow extends StatelessWidget {
  const _DayTransactionRow({
    required this.transaction,
    required this.semantic,
    this.onTap,
  });

  final LedgerTransaction transaction;
  final CoinPouchSemanticColors semantic;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = context.l10n;

    final title = transaction.merchant.trim().isNotEmpty
        ? transaction.merchant.trim()
        : ledgerCategoryLabel(l10n, transaction.category);
    final subtitleParts = <String>[
      paymentAccountLabel(l10n, transaction.account),
      if (transaction.notes.trim().isNotEmpty) transaction.notes.trim(),
    ];
    final isIncome = transaction.type == LedgerTransactionType.income;

    return ElevatedSurfaceCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(
        horizontal: CoinPouchSpacing.sm,
        vertical: CoinPouchSpacing.xs,
      ),
      child: Row(
        children: <Widget>[
          CategorySquircle.byKey(
            categoryKey: transaction.category.dbValue,
            size: CategorySquircleSize.compact,
          ),
          const SizedBox(width: CoinPouchSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitleParts.join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: CoinPouchSpacing.xs),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 124),
            child: MoneyText(
              transaction.amount,
              forcePlusSign: isIncome,
              prefix: isIncome ? '' : '-',
              scaleDown: true,
              textAlign: TextAlign.end,
              style: theme.textTheme.titleSmall?.tabular.copyWith(
                color: isIncome ? semantic.success : colorScheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pure-integer 4-tier intensity scaler (`0` = none, `1..4` = light -> deep)
/// comparing [amountMinor] against the monthly peak [maxMinor] strictly via
/// [BigInt] ratios (ZERO floating-point math).
int _computeIntensityTier(int amountMinor, int maxMinor) {
  if (amountMinor <= 0 || maxMinor <= 0) {
    return 0;
  }
  final scaled = BigInt.from(amountMinor) * BigInt.from(4);
  final maxBig = BigInt.from(maxMinor);
  if (scaled <= maxBig) {
    return 1;
  }
  if (scaled <= maxBig * BigInt.from(2)) {
    return 2;
  }
  if (scaled <= maxBig * BigInt.from(3)) {
    return 3;
  }
  return 4;
}

const List<double> _kIntensityAlphas = <double>[0.12, 0.24, 0.38, 0.54];

Color _expenseBaseColor({required bool isDark}) =>
    isDark ? const Color(0xFFF43F5E) : const Color(0xFFE11D48);

Color _incomeBaseColor({required bool isDark}) =>
    isDark ? const Color(0xFF10B981) : const Color(0xFF059669);

Color _expenseIntensityFill(int tier, {required bool isDark}) {
  final index = (tier - 1).clamp(0, 3);
  return _expenseBaseColor(isDark: isDark).withValues(
    alpha: _kIntensityAlphas[index],
  );
}

Color _incomeIntensityFill(int tier, {required bool isDark}) {
  final index = (tier - 1).clamp(0, 3);
  return _incomeBaseColor(isDark: isDark).withValues(
    alpha: _kIntensityAlphas[index],
  );
}

Color _expenseTextColor(int tier, {required bool isDark}) {
  if (isDark) {
    return tier >= 3 ? const Color(0xFFFFE4E6) : const Color(0xFFFDA4AF);
  }
  return tier >= 3 ? const Color(0xFF881337) : const Color(0xFFBE123C);
}

Color _incomeTextColor(int tier, {required bool isDark}) {
  if (isDark) {
    return tier >= 3 ? const Color(0xFFD1FAE5) : const Color(0xFF6EE7B7);
  }
  return tier >= 3 ? const Color(0xFF064E3B) : const Color(0xFF047857);
}

/// Pure-integer compact signed formatter for tight calendar cells
/// (`360dp / 7` width), e.g. `-¥42` / `+¥500`. Strictly uses integer division
/// (`~/`) and modulo (`%`) — ZERO `double` math.
String _formatCompactSignedFlow(Money money, {required bool isIncome}) {
  final info = CurrencyRegistry.of(money.currencyCode);
  final sign = isIncome ? '+' : '-';
  final compact = _formatCompactIntegerSpend(money);
  return '$sign${info.symbol}$compact';
}

/// Pure-integer compact formatter for tight calendar cells (`360dp / 7` width).
/// Strictly uses integer division (`~/`) and modulo (`%`) — ZERO `double` math.
String _formatCompactIntegerSpend(Money money) {
  final info = CurrencyRegistry.of(money.currencyCode);
  final absMinor = money.amountMinor.abs();
  final scale = info.scaleFactor;
  final whole = absMinor ~/ scale;
  final frac = absMinor % scale;

  if (whole >= 10000) {
    return '${whole ~/ 1000}k';
  }
  if (whole >= 1000) {
    final tenths = (whole % 1000) ~/ 100;
    return tenths == 0 ? '${whole ~/ 1000}k' : '${whole ~/ 1000}.${tenths}k';
  }
  if (whole > 0) {
    if (whole < 10 && frac > 0 && info.minorUnits > 0) {
      final firstDecimal = (frac * 10) ~/ scale;
      if (firstDecimal > 0) {
        return '$whole.$firstDecimal';
      }
    }
    return '$whole';
  }
  if (frac > 0 && info.minorUnits > 0) {
    final firstDecimal = (frac * 10) ~/ scale;
    return '0.${firstDecimal == 0 ? 1 : firstDecimal}';
  }
  return '0';
}
