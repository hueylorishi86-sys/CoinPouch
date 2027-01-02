import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/app_localizations.dart';
import '../../../app/l10n/l10n_extensions.dart';
import '../../../app/theme/coinpouch_theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../ledger/data/monthly_goals_provider.dart';
import '../../ledger/data/v3_insights_providers.dart';
import 'thermal_receipt_sheet.dart';

/// Offline 护财战果盾 (CoinPouch Shield) screen displaying Total Value Rescued,
/// 3-pillar breakdown (Claims Recovered, Cancelled Subs Saved, Budget Remaining),
/// configurable Monthly Goals with zero-penalty month-end reset, and an instant
/// Monthly Thermal Receipt preview & shareable drawer (`docs/UI_V3_SPEC.md` §5).
class CoinPouchShieldScreen extends ConsumerStatefulWidget {
  const CoinPouchShieldScreen({
    super.key,
    this.initialYear,
    this.initialMonth,
  });

  final int? initialYear;
  final int? initialMonth;

  @override
  ConsumerState<CoinPouchShieldScreen> createState() =>
      _CoinPouchShieldScreenState();
}

class _CoinPouchShieldScreenState extends ConsumerState<CoinPouchShieldScreen> {
  Set<String>? _seenCompletedGoalIds;

  bool get _hasExplicitPeriod =>
      widget.initialYear != null && widget.initialMonth != null;

  void _handleGoalsUpdate(MonthlyGoalsSummary? summary) {
    if (summary == null) {
      return;
    }
    final completedIds = summary.goals
        .where((g) => g.isCompleted)
        .map((g) => g.definition.id)
        .toSet();
    final previous = _seenCompletedGoalIds;
    _seenCompletedGoalIds = completedIds;

    if (previous == null) {
      return;
    }
    final hasNewlyCompleted = completedIds.any((id) => !previous.contains(id));
    if (hasNewlyCompleted && mounted) {
      unawaited(CoinPouchHaptics.lightTap());
      showBookingSuccessFeedback(
        context,
        label: context.l10n.monthlyGoalsCelebrationToast,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final hasExplicitPeriod = _hasExplicitPeriod;
    final summaryAsync = hasExplicitPeriod
        ? ref.watch(
            coinPouchShieldSummaryProvider((
              year: widget.initialYear!,
              month: widget.initialMonth!,
            )),
          )
        : ref.watch(currentMonthShieldSummaryProvider);

    MonthlyGoalsSummary? goalsSummary;
    try {
      if (hasExplicitPeriod) {
        final period = (year: widget.initialYear!, month: widget.initialMonth!);
        ref.listen<AsyncValue<MonthlyGoalsSummary>>(
          monthlyGoalsSummaryProvider(period),
          (_, next) => _handleGoalsUpdate(next.value),
        );
        goalsSummary = ref.watch(monthlyGoalsSummaryProvider(period)).value;
      } else {
        ref.listen<AsyncValue<MonthlyGoalsSummary>>(
          currentMonthGoalsSummaryProvider,
          (_, next) => _handleGoalsUpdate(next.value),
        );
        goalsSummary = ref.watch(currentMonthGoalsSummaryProvider).value;
      }
    } catch (_) {
      goalsSummary = null;
    }

    if (_seenCompletedGoalIds == null && goalsSummary != null) {
      _seenCompletedGoalIds = goalsSummary.goals
          .where((g) => g.isCompleted)
          .map((g) => g.definition.id)
          .toSet();
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.shieldTitle),
        actions: <Widget>[
          if (summaryAsync.value case final summary?)
            IconButton(
              tooltip: l10n.shieldMonthlyReceiptCta,
              onPressed: () {
                CoinPouchHaptics.lightTap();
                showThermalReceiptSheet(
                  context,
                  snapshot: summary.monthlyReceipt,
                );
              },
              icon: const Icon(Icons.receipt_long_rounded),
            ),
        ],
      ),
      body: summaryAsync.when(
        loading: () => Center(
          child: Semantics(
            label: l10n.commonLoading,
            child: const CircularProgressIndicator(),
          ),
        ),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(CoinPouchSpacing.lg),
            child: EmptyStateCard(
              icon: Icons.shield_outlined,
              title: l10n.shieldTitle,
              description: l10n.receiptCardShareError,
              primaryActionLabel: l10n.actionRetry,
              primaryActionIcon: Icons.refresh_rounded,
              onPrimaryAction: () {
                if (hasExplicitPeriod) {
                  ref.invalidate(
                    coinPouchShieldSummaryProvider((
                      year: widget.initialYear!,
                      month: widget.initialMonth!,
                    )),
                  );
                } else {
                  ref.invalidate(currentMonthShieldSummaryProvider);
                }
              },
            ),
          ),
        ),
        data: (summary) => _ShieldContentBody(
          summary: summary,
          goalsSummary: goalsSummary,
          onOpenCustomizeGoals: () {
            CoinPouchHaptics.lightTap();
            // ignore: discarded_futures
            showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              useSafeArea: true,
              builder: (_) => const _MonthlyGoalsConfigSheet(),
            );
          },
        ),
      ),
    );
  }
}

class _ShieldContentBody extends StatelessWidget {
  const _ShieldContentBody({
    required this.summary,
    required this.goalsSummary,
    required this.onOpenCustomizeGoals,
  });

  final CoinPouchShieldSummary summary;
  final MonthlyGoalsSummary? goalsSummary;
  final VoidCallback onOpenCustomizeGoals;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final completedGoals = goalsSummary?.completedCount ?? 0;
    final totalGoals = goalsSummary?.totalCount ?? 0;
    final useStackedHeaderAction =
        MediaQuery.textScalerOf(context).scale(14) >= 20;
    final customizeGoalsButton = TextButton.icon(
      key: const ValueKey('monthly_goals_customize_button'),
      onPressed: onOpenCustomizeGoals,
      icon: const Icon(Icons.tune_rounded, size: 16),
      label: Text(l10n.monthlyGoalsCustomizeAction),
    );
    final openReceiptButton = TextButton.icon(
      onPressed: () {
        CoinPouchHaptics.lightTap();
        showThermalReceiptSheet(
          context,
          snapshot: summary.monthlyReceipt,
        );
      },
      icon: const Icon(Icons.ios_share_rounded, size: 16),
      label: Text(l10n.dashboardShieldBannerAction),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        CoinPouchSpacing.md,
        CoinPouchSpacing.sm,
        CoinPouchSpacing.md,
        CoinPouchSpacing.xxl,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: CoinPouchBreakpoints.tabletContentMaxWidth,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _ShieldHeroCard(summary: summary),
              if (summary.totalValueRescued.isZero &&
                  completedGoals == 0) ...<Widget>[
                const SizedBox(height: CoinPouchSpacing.sm),
                ElevatedSurfaceCard(
                  useLiquidGlass: false,
                  enableRefraction: false,
                  padding: const EdgeInsets.all(CoinPouchSpacing.sm),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(
                        Icons.tips_and_updates_rounded,
                        size: 20,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: CoinPouchSpacing.xs),
                      Expanded(
                        child: Text(
                          l10n.shieldEmptyHint,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: CoinPouchSpacing.lg),
              SectionHeader(
                title: l10n.monthlyGoalsCardTitle,
                badge: goalsSummary != null
                    ? StatusBadge(
                        label: '$completedGoals/$totalGoals',
                        icon: Icons.flag_rounded,
                        tone: totalGoals > 0 && completedGoals >= totalGoals
                            ? StatusBadgeTone.success
                            : StatusBadgeTone.info,
                        compact: true,
                      )
                    : null,
                trailing: useStackedHeaderAction ? null : customizeGoalsButton,
              ),
              if (useStackedHeaderAction)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: customizeGoalsButton,
                ),
              const SizedBox(height: 4),
              Row(
                children: <Widget>[
                  Icon(
                    Icons.autorenew_rounded,
                    size: 14,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.monthlyGoalsResetHint,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: CoinPouchSpacing.sm),
              if (goalsSummary != null)
                _MonthlyGoalsList(
                  summary: goalsSummary!,
                  onOpenCustomize: onOpenCustomizeGoals,
                ),
              const SizedBox(height: CoinPouchSpacing.lg),
              SectionHeader(
                title: l10n.receiptCardTitle,
                trailing: useStackedHeaderAction ? null : openReceiptButton,
              ),
              if (useStackedHeaderAction)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: openReceiptButton,
                ),
              const SizedBox(height: CoinPouchSpacing.xs),
              TactilePressScale(
                pressedScale: 0.985,
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    onTap: () {
                      CoinPouchHaptics.lightTap();
                      showThermalReceiptSheet(
                        context,
                        snapshot: summary.monthlyReceipt,
                      );
                    },
                    borderRadius: CoinPouchRadius.elevatedCardBorderRadius,
                    child: ThermalReceiptCard(
                      snapshot: summary.monthlyReceipt,
                      maskAmounts: false,
                      compact: true,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShieldHeroCard extends StatelessWidget {
  const _ShieldHeroCard({required this.summary});

  final CoinPouchShieldSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heroTokens = theme.heroTokens;
    final l10n = context.l10n;

    final metricPills = <Widget>[
      HeroMetricPill(
        label: l10n.shieldBreakdownClaims,
        amount: summary.claimsRecoveredTotal,
        leadingIcon: Icons.receipt_long_rounded,
        enableBlur: false,
      ),
      HeroMetricPill(
        label: l10n.shieldBreakdownSubs,
        amount: summary.cancelledSubsAnnualSaved,
        leadingIcon: Icons.autorenew_rounded,
        enableBlur: false,
      ),
      HeroMetricPill(
        label: l10n.shieldBreakdownBudget,
        amount: summary.currentMonthBudgetRemaining,
        leadingIcon: Icons.savings_rounded,
        enableBlur: false,
      ),
    ];

    return GradientHeroCard(
      variant: GradientHeroVariant.cashflow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: heroTokens.pillBackground,
                  borderRadius: const BorderRadius.all(Radius.circular(11)),
                  border: Border.all(color: heroTokens.pillBorder),
                ),
                child: Icon(
                  Icons.shield_rounded,
                  size: 20,
                  color: heroTokens.onHeroPrimary,
                ),
              ),
              const SizedBox(width: CoinPouchSpacing.xs),
              Expanded(
                child: Text(
                  l10n.shieldSubtitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: heroTokens.onHeroSecondary,
                  ),
                ),
              ),
              const SizedBox(width: CoinPouchSpacing.xs),
              Flexible(
                child: GlassSurface(
                  variant: GlassSurfaceVariant.heroPill,
                  borderRadius: CoinPouchRadius.pillBorderRadius,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      ExcludeSemantics(
                        child: Icon(
                          guardRatingGradeIcon(summary.grade),
                          size: 14,
                          color: heroTokens.onHeroPrimary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          guardRatingGradeLabel(l10n, summary.grade),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: heroTokens.onHeroPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: CoinPouchSpacing.sm),
          AnimatedMoneyText(
            summary.totalValueRescued,
            key: const Key('shield_total_rescued_amount'),
            scaleDown: true,
            animateOnMount: false,
            style: CoinPouchTypography.heroMoney(
              context,
              color: heroTokens.onHeroPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.shieldHeroCaption,
            style: theme.textTheme.bodySmall?.copyWith(
              color: heroTokens.onHeroSecondary,
            ),
          ),
          const SizedBox(height: CoinPouchSpacing.md),
          LayoutBuilder(
            builder: (context, constraints) {
              final scaledFont = MediaQuery.textScalerOf(context).scale(14);
              final useCompactRows =
                  constraints.maxWidth < 300 || scaledFont >= 20;

              if (useCompactRows) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (var i = 0; i < metricPills.length; i++) ...<Widget>[
                      if (i > 0) const SizedBox(height: CoinPouchSpacing.xs),
                      metricPills[i],
                    ],
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (var i = 0; i < metricPills.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: CoinPouchSpacing.xs),
                    Expanded(child: metricPills[i]),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: CoinPouchSpacing.md),
          TactilePressScale(
            pressedScale: 0.98,
            child: GlassSurface(
              variant: GlassSurfaceVariant.heroPill,
              borderRadius: CoinPouchRadius.cardBorderRadius,
              borderColor: heroTokens.onHeroPrimary.withValues(alpha: 0.42),
              fillColor: heroTokens.onHeroPrimary.withValues(alpha: 0.2),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  key: const Key('shield_open_receipt_button'),
                  onTap: () {
                    CoinPouchHaptics.lightTap();
                    showThermalReceiptSheet(
                      context,
                      snapshot: summary.monthlyReceipt,
                    );
                  },
                  borderRadius: CoinPouchRadius.cardBorderRadius,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: CoinPouchSpacing.minTouchTarget,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: CoinPouchSpacing.md,
                        vertical: CoinPouchSpacing.sm,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Icon(
                            Icons.receipt_long_rounded,
                            size: 18,
                            color: heroTokens.onHeroPrimary,
                          ),
                          const SizedBox(width: CoinPouchSpacing.xs),
                          Flexible(
                            child: Text(
                              l10n.shieldMonthlyReceiptCta,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: heroTokens.onHeroPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 16,
                            color: heroTokens.onHeroPrimary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthlyGoalsList extends StatelessWidget {
  const _MonthlyGoalsList({
    required this.summary,
    required this.onOpenCustomize,
  });

  final MonthlyGoalsSummary summary;
  final VoidCallback onOpenCustomize;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (summary.goals.isEmpty) {
      return EmptyStateCard(
        icon: Icons.flag_outlined,
        title: l10n.monthlyGoalsCardTitle,
        description: l10n.monthlyGoalsResetHint,
        primaryActionLabel: l10n.monthlyGoalsCustomizeAction,
        primaryActionIcon: Icons.tune_rounded,
        onPrimaryAction: onOpenCustomize,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (var i = 0; i < summary.goals.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: CoinPouchSpacing.sm),
          StaggeredEntrance(
            index: i,
            child: _MonthlyGoalCard(goal: summary.goals[i]),
          ),
        ],
      ],
    );
  }
}

class _MonthlyGoalCard extends StatelessWidget {
  const _MonthlyGoalCard({required this.goal});

  final MonthlyGoalProgress goal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = context.l10n;
    final isDark = theme.brightness == Brightness.dark;
    final meta = _monthlyGoalMeta(goal.definition.kind, isDark: isDark);
    final title = _monthlyGoalTitle(
      l10n,
      goal.definition.kind,
      goal.targetValue,
    );
    final remainingLabel = _monthlyGoalRemainingLabel(
      l10n,
      goal.definition.kind,
      goal.remainingValue,
    );
    final progressRatio = (goal.progressBps / 10000).clamp(0.0, 1.0);
    final successColor = isDark
        ? const Color(0xFF34D399)
        : const Color(0xFF059669);
    final barColor = goal.isCompleted ? successColor : meta.accent;
    final stackStatusTrailing =
        MediaQuery.textScalerOf(context).scale(14) >= 20;
    final statusTrailing = goal.isCompleted
        ? StatusBadge(
            label: l10n.monthlyGoalsCompletedBadge,
            icon: Icons.check_circle_rounded,
            tone: StatusBadgeTone.success,
            compact: true,
          )
        : Text(
            '${goal.currentValue}/${goal.targetValue}',
            style: theme.textTheme.labelMedium?.tabular.copyWith(
              color: meta.accent,
              fontWeight: FontWeight.w700,
            ),
          );

    return ElevatedSurfaceCard(
      key: ValueKey('monthly_goal_card_${goal.definition.id}'),
      useLiquidGlass: false,
      enableRefraction: false,
      onTap: () => CoinPouchHaptics.selection(),
      borderColor: goal.isCompleted
          ? successColor.withValues(alpha: isDark ? 0.48 : 0.35)
          : null,
      padding: const EdgeInsets.all(CoinPouchSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: barColor.withValues(alpha: isDark ? 0.22 : 0.14),
                  borderRadius: const BorderRadius.all(Radius.circular(11)),
                ),
                child: Icon(
                  meta.icon,
                  size: 20,
                  color: barColor,
                ),
              ),
              const SizedBox(width: CoinPouchSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      goal.isCompleted
                          ? l10n.monthlyGoalsCompletedBadge
                          : remainingLabel,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: goal.isCompleted
                            ? successColor
                            : colorScheme.onSurfaceVariant,
                        fontWeight: goal.isCompleted
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              if (!stackStatusTrailing) ...<Widget>[
                const SizedBox(width: CoinPouchSpacing.xs),
                statusTrailing,
              ],
            ],
          ),
          if (stackStatusTrailing) ...<Widget>[
            const SizedBox(height: CoinPouchSpacing.xs),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: statusTrailing,
            ),
          ],
          const SizedBox(height: CoinPouchSpacing.sm),
          Row(
            children: <Widget>[
              Expanded(
                child: ClipRRect(
                  borderRadius: CoinPouchRadius.pillBorderRadius,
                  child: Container(
                    height: 7,
                    color: colorScheme.surfaceContainerHigh,
                    alignment: AlignmentDirectional.centerStart,
                    child: FractionallySizedBox(
                      widthFactor: progressRatio,
                      child: Container(
                        decoration: BoxDecoration(
                          color: barColor,
                          borderRadius: CoinPouchRadius.pillBorderRadius,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (goal.isCompleted) ...<Widget>[
                const SizedBox(width: CoinPouchSpacing.xs),
                Text(
                  '${goal.currentValue}/${goal.targetValue}',
                  style: theme.textTheme.labelSmall?.tabular.copyWith(
                    color: successColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _MonthlyGoalsConfigSheet extends ConsumerWidget {
  const _MonthlyGoalsConfigSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final definitions = ref.watch(monthlyGoalConfigProvider);
    final controller = ref.read(monthlyGoalConfigProvider.notifier);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          CoinPouchSpacing.md,
          CoinPouchSpacing.sm,
          CoinPouchSpacing.md,
          CoinPouchSpacing.md,
        ),
        child: SingleChildScrollView(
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
                    color: colorScheme.outlineVariant,
                    borderRadius: CoinPouchRadius.pillBorderRadius,
                  ),
                ),
              ),
              Text(
                l10n.monthlyGoalsCustomizeAction,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.monthlyGoalsResetHint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: CoinPouchSpacing.md),
              for (var i = 0; i < definitions.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(height: CoinPouchSpacing.xs),
                _MonthlyGoalConfigRow(
                  definition: definitions[i],
                  isDark: isDark,
                  onToggle: (enabled) {
                    CoinPouchHaptics.selection();
                    // ignore: discarded_futures
                    controller.toggleGoal(definitions[i].id, enabled);
                  },
                  onDecrement: definitions[i].targetValue > 1
                      ? () {
                          CoinPouchHaptics.selection();
                          // ignore: discarded_futures
                          controller.updateTarget(
                            definitions[i].id,
                            definitions[i].targetValue - 1,
                          );
                        }
                      : null,
                  onIncrement:
                      definitions[i].targetValue <
                          _monthlyGoalMaxTarget(definitions[i].kind)
                      ? () {
                          CoinPouchHaptics.selection();
                          // ignore: discarded_futures
                          controller.updateTarget(
                            definitions[i].id,
                            definitions[i].targetValue + 1,
                          );
                        }
                      : null,
                ),
              ],
              const SizedBox(height: CoinPouchSpacing.md),
              Row(
                children: <Widget>[
                  TextButton.icon(
                    key: const ValueKey('monthly_goals_reset_defaults_button'),
                    onPressed: () {
                      CoinPouchHaptics.selection();
                      // ignore: discarded_futures
                      controller.resetDefaults();
                    },
                    icon: const Icon(Icons.restart_alt_rounded, size: 18),
                    label: Text(l10n.monthlyGoalsResetDefaults),
                  ),
                  const Spacer(),
                  FilledButton(
                    key: const ValueKey('monthly_goals_config_done_button'),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(l10n.actionDone),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthlyGoalConfigRow extends StatelessWidget {
  const _MonthlyGoalConfigRow({
    required this.definition,
    required this.isDark,
    required this.onToggle,
    required this.onDecrement,
    required this.onIncrement,
  });

  final MonthlyGoalDefinition definition;
  final bool isDark;
  final ValueChanged<bool> onToggle;
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final meta = _monthlyGoalMeta(definition.kind, isDark: isDark);
    final title = _monthlyGoalTitle(
      l10n,
      definition.kind,
      definition.targetValue,
    );

    return ElevatedSurfaceCard(
      useLiquidGlass: false,
      enableRefraction: false,
      padding: const EdgeInsets.symmetric(
        horizontal: CoinPouchSpacing.sm,
        vertical: CoinPouchSpacing.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                meta.icon,
                size: 20,
                color: definition.enabled
                    ? meta.accent
                    : colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: CoinPouchSpacing.xs),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: definition.enabled
                        ? colorScheme.onSurface
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              Switch.adaptive(
                key: ValueKey('monthly_goal_toggle_${definition.id}'),
                value: definition.enabled,
                onChanged: onToggle,
              ),
            ],
          ),
          if (definition.enabled) ...<Widget>[
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                IconButton(
                  key: ValueKey('monthly_goal_dec_${definition.id}'),
                  visualDensity: VisualDensity.compact,
                  onPressed: onDecrement,
                  icon: const Icon(Icons.remove_circle_outline_rounded),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    '${definition.targetValue}',
                    key: ValueKey('monthly_goal_target_${definition.id}'),
                    style: theme.textTheme.titleSmall?.tabular.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  key: ValueKey('monthly_goal_inc_${definition.id}'),
                  visualDensity: VisualDensity.compact,
                  onPressed: onIncrement,
                  icon: const Icon(Icons.add_circle_outline_rounded),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

@immutable
final class _MonthlyGoalMeta {
  const _MonthlyGoalMeta({
    required this.icon,
    required this.accent,
  });

  final IconData icon;
  final Color accent;
}

_MonthlyGoalMeta _monthlyGoalMeta(
  MonthlyGoalKind kind, {
  required bool isDark,
}) {
  return switch (kind) {
    MonthlyGoalKind.ledgerDaysLogged => _MonthlyGoalMeta(
      icon: Icons.edit_calendar_rounded,
      accent: isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB),
    ),
    MonthlyGoalKind.budgetSafeStreak => _MonthlyGoalMeta(
      icon: Icons.shield_moon_rounded,
      accent: isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
    ),
    MonthlyGoalKind.monthlyBackupCompleted => _MonthlyGoalMeta(
      icon: Icons.verified_user_rounded,
      accent: isDark ? const Color(0xFFA78BFA) : const Color(0xFF7C3AED),
    ),
    MonthlyGoalKind.savingsDepositCount => _MonthlyGoalMeta(
      icon: Icons.savings_rounded,
      accent: isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
    ),
  };
}

String _monthlyGoalTitle(
  AppLocalizations l10n,
  MonthlyGoalKind kind,
  int targetValue,
) {
  return switch (kind) {
    MonthlyGoalKind.ledgerDaysLogged =>
      l10n.monthlyGoalLedgerDaysTitle(targetValue),
    MonthlyGoalKind.budgetSafeStreak =>
      l10n.monthlyGoalBudgetStreakTitle(targetValue),
    MonthlyGoalKind.monthlyBackupCompleted =>
      l10n.monthlyGoalBackupTitle(targetValue),
    MonthlyGoalKind.savingsDepositCount =>
      l10n.monthlyGoalPiggyDepositsTitle(targetValue),
  };
}

String _monthlyGoalRemainingLabel(
  AppLocalizations l10n,
  MonthlyGoalKind kind,
  int remainingValue,
) {
  return switch (kind) {
    MonthlyGoalKind.ledgerDaysLogged ||
    MonthlyGoalKind.budgetSafeStreak =>
      l10n.monthlyGoalsRemainingDays(remainingValue),
    MonthlyGoalKind.monthlyBackupCompleted ||
    MonthlyGoalKind.savingsDepositCount =>
      l10n.monthlyGoalsRemainingTimes(remainingValue),
  };
}

int _monthlyGoalMaxTarget(MonthlyGoalKind kind) {
  return switch (kind) {
    MonthlyGoalKind.ledgerDaysLogged ||
    MonthlyGoalKind.budgetSafeStreak => 31,
    MonthlyGoalKind.monthlyBackupCompleted ||
    MonthlyGoalKind.savingsDepositCount => 99,
  };
}
