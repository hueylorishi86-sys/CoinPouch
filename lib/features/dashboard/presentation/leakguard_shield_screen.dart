import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/app_localizations.dart';
import '../../../app/l10n/l10n_extensions.dart';
import '../../../app/theme/leakguard_theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../ledger/data/v3_insights_providers.dart';
import 'thermal_receipt_sheet.dart';

/// Offline 护财战果盾 (LeakGuard Shield) screen displaying Total Value Rescued,
/// 3-pillar breakdown (Claims Recovered, Cancelled Subs Saved, Budget Remaining),
/// 6 collectible Guard Badges, and an instant Monthly Thermal Receipt preview
/// & shareable drawer (`docs/UI_V3_SPEC.md` §5).
class LeakGuardShieldScreen extends ConsumerWidget {
  const LeakGuardShieldScreen({
    super.key,
    this.initialYear,
    this.initialMonth,
  });

  final int? initialYear;
  final int? initialMonth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final hasExplicitPeriod = initialYear != null && initialMonth != null;
    final summaryAsync = hasExplicitPeriod
        ? ref.watch(
            leakGuardShieldSummaryProvider((
              year: initialYear!,
              month: initialMonth!,
            )),
          )
        : ref.watch(currentMonthShieldSummaryProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.shieldTitle),
        actions: <Widget>[
          if (summaryAsync.value case final summary?)
            IconButton(
              tooltip: l10n.shieldMonthlyReceiptCta,
              onPressed: () {
                LeakGuardHaptics.lightTap();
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
            padding: const EdgeInsets.all(LeakGuardSpacing.lg),
            child: EmptyStateCard(
              icon: Icons.shield_outlined,
              title: l10n.shieldTitle,
              description: l10n.receiptCardShareError,
              primaryActionLabel: l10n.actionRetry,
              primaryActionIcon: Icons.refresh_rounded,
              onPrimaryAction: () {
                if (hasExplicitPeriod) {
                  ref.invalidate(
                    leakGuardShieldSummaryProvider((
                      year: initialYear!,
                      month: initialMonth!,
                    )),
                  );
                } else {
                  ref.invalidate(currentMonthShieldSummaryProvider);
                }
              },
            ),
          ),
        ),
        data: (summary) => _ShieldContentBody(summary: summary),
      ),
    );
  }
}

class _ShieldContentBody extends StatelessWidget {
  const _ShieldContentBody({required this.summary});

  final LeakGuardShieldSummary summary;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        LeakGuardSpacing.md,
        LeakGuardSpacing.sm,
        LeakGuardSpacing.md,
        LeakGuardSpacing.xxl,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: LeakGuardBreakpoints.tabletContentMaxWidth,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _ShieldHeroCard(summary: summary),
              if (summary.totalValueRescued.isZero &&
                  summary.unlockedBadgeCount == 0) ...<Widget>[
                const SizedBox(height: LeakGuardSpacing.sm),
                ElevatedSurfaceCard(
                  padding: const EdgeInsets.all(LeakGuardSpacing.sm),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(
                        Icons.tips_and_updates_rounded,
                        size: 20,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: LeakGuardSpacing.xs),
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
              const SizedBox(height: LeakGuardSpacing.lg),
              SectionHeader(
                title: l10n.shieldBadgesSectionTitle(
                  summary.unlockedBadgeCount,
                  summary.badges.length,
                ),
              ),
              const SizedBox(height: LeakGuardSpacing.sm),
              _GuardBadgesGrid(badges: summary.badges),
              const SizedBox(height: LeakGuardSpacing.lg),
              SectionHeader(
                title: l10n.receiptCardTitle,
                trailing: TextButton.icon(
                  onPressed: () {
                    LeakGuardHaptics.lightTap();
                    showThermalReceiptSheet(
                      context,
                      snapshot: summary.monthlyReceipt,
                    );
                  },
                  icon: const Icon(Icons.ios_share_rounded, size: 16),
                  label: Text(l10n.dashboardShieldBannerAction),
                ),
              ),
              const SizedBox(height: LeakGuardSpacing.xs),
              TactilePressScale(
                pressedScale: 0.985,
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    onTap: () {
                      LeakGuardHaptics.lightTap();
                      showThermalReceiptSheet(
                        context,
                        snapshot: summary.monthlyReceipt,
                      );
                    },
                    borderRadius: LeakGuardRadius.elevatedCardBorderRadius,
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

  final LeakGuardShieldSummary summary;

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
              const SizedBox(width: LeakGuardSpacing.xs),
              Expanded(
                child: Text(
                  l10n.shieldSubtitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: heroTokens.onHeroSecondary,
                  ),
                ),
              ),
              const SizedBox(width: LeakGuardSpacing.xs),
              Flexible(
                child: GlassSurface(
                  variant: GlassSurfaceVariant.heroPill,
                  borderRadius: LeakGuardRadius.pillBorderRadius,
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
          const SizedBox(height: LeakGuardSpacing.sm),
          AnimatedMoneyText(
            summary.totalValueRescued,
            key: const Key('shield_total_rescued_amount'),
            scaleDown: true,
            animateOnMount: false,
            style: LeakGuardTypography.heroMoney(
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
          const SizedBox(height: LeakGuardSpacing.md),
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
                      if (i > 0) const SizedBox(height: LeakGuardSpacing.xs),
                      metricPills[i],
                    ],
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (var i = 0; i < metricPills.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: LeakGuardSpacing.xs),
                    Expanded(child: metricPills[i]),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: LeakGuardSpacing.md),
          TactilePressScale(
            pressedScale: 0.98,
            child: GlassSurface(
              variant: GlassSurfaceVariant.heroPill,
              borderRadius: LeakGuardRadius.cardBorderRadius,
              borderColor: heroTokens.onHeroPrimary.withValues(alpha: 0.42),
              fillColor: heroTokens.onHeroPrimary.withValues(alpha: 0.2),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  key: const Key('shield_open_receipt_button'),
                  onTap: () {
                    LeakGuardHaptics.lightTap();
                    showThermalReceiptSheet(
                      context,
                      snapshot: summary.monthlyReceipt,
                    );
                  },
                  borderRadius: LeakGuardRadius.cardBorderRadius,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: LeakGuardSpacing.minTouchTarget,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: LeakGuardSpacing.md,
                        vertical: LeakGuardSpacing.sm,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Icon(
                            Icons.receipt_long_rounded,
                            size: 18,
                            color: heroTokens.onHeroPrimary,
                          ),
                          const SizedBox(width: LeakGuardSpacing.xs),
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

class _GuardBadgesGrid extends StatelessWidget {
  const _GuardBadgesGrid({required this.badges});

  final List<GuardBadgeStatus> badges;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scaledFont = MediaQuery.textScalerOf(context).scale(14);
        final singleColumn = constraints.maxWidth < 280 || scaledFont >= 26;

        if (singleColumn) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (var i = 0; i < badges.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(height: LeakGuardSpacing.sm),
                StaggeredEntrance(
                  index: i,
                  child: _GuardBadgeCard(badge: badges[i]),
                ),
              ],
            ],
          );
        }

        final rowCount = (badges.length + 1) ~/ 2;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (var row = 0; row < rowCount; row++) ...<Widget>[
              if (row > 0) const SizedBox(height: LeakGuardSpacing.sm),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(
                      child: StaggeredEntrance(
                        index: row * 2,
                        child: _GuardBadgeCard(badge: badges[row * 2]),
                      ),
                    ),
                    const SizedBox(width: LeakGuardSpacing.sm),
                    Expanded(
                      child: (row * 2 + 1) < badges.length
                          ? StaggeredEntrance(
                              index: row * 2 + 1,
                              child: _GuardBadgeCard(
                                badge: badges[row * 2 + 1],
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _GuardBadgeCard extends StatelessWidget {
  const _GuardBadgeCard({required this.badge});

  final GuardBadgeStatus badge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = context.l10n;
    final isDark = theme.brightness == Brightness.dark;
    final meta = _badgeMeta(badge.id, l10n, isDark: isDark);

    final iconWellBg = badge.unlocked
        ? meta.accent.withValues(alpha: isDark ? 0.22 : 0.14)
        : colorScheme.surfaceContainerHigh;
    final iconColor = badge.unlocked
        ? meta.accent
        : colorScheme.onSurfaceVariant.withValues(alpha: 0.72);
    final cardBorder = badge.unlocked
        ? meta.accent.withValues(alpha: isDark ? 0.45 : 0.35)
        : null;

    final progressRatio = badge.targetProgress <= 0
        ? 0.0
        : (badge.currentProgress / badge.targetProgress).clamp(0.0, 1.0);

    return ElevatedSurfaceCard(
      onTap: () => LeakGuardHaptics.selection(),
      borderColor: cardBorder,
      padding: const EdgeInsets.all(LeakGuardSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: iconWellBg,
                      borderRadius: const BorderRadius.all(Radius.circular(12)),
                    ),
                    child: Icon(
                      meta.icon,
                      size: 20,
                      color: iconColor,
                    ),
                  ),
                  const SizedBox(width: LeakGuardSpacing.xs),
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.topEnd,
                      child: StatusBadge(
                        label: badge.unlocked
                            ? l10n.shieldBadgeUnlocked
                            : l10n.shieldBadgeLocked,
                        icon: badge.unlocked
                            ? Icons.check_circle_rounded
                            : Icons.lock_outline_rounded,
                        tone: badge.unlocked
                            ? StatusBadgeTone.success
                            : StatusBadgeTone.neutral,
                        compact: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: LeakGuardSpacing.sm),
              Text(
                meta.title,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: badge.unlocked
                      ? colorScheme.onSurface
                      : colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                meta.description,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: LeakGuardSpacing.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Expanded(
                    child: ClipRRect(
                      borderRadius: LeakGuardRadius.pillBorderRadius,
                      child: Container(
                        height: 6,
                        color: colorScheme.surfaceContainerHigh,
                        alignment: AlignmentDirectional.centerStart,
                        child: FractionallySizedBox(
                          widthFactor: progressRatio,
                          child: Container(
                            decoration: BoxDecoration(
                              color: badge.unlocked
                                  ? meta.accent
                                  : colorScheme.primary.withValues(alpha: 0.55),
                              borderRadius: LeakGuardRadius.pillBorderRadius,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: LeakGuardSpacing.xs),
                  Text(
                    l10n.shieldBadgeProgress(
                      badge.currentProgress,
                      badge.targetProgress,
                    ),
                    style: theme.textTheme.labelSmall?.tabular.copyWith(
                      color: badge.unlocked
                          ? meta.accent
                          : colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

@immutable
final class _GuardBadgeMeta {
  const _GuardBadgeMeta({
    required this.title,
    required this.description,
    required this.icon,
    required this.accent,
  });

  final String title;
  final String description;
  final IconData icon;
  final Color accent;
}

_GuardBadgeMeta _badgeMeta(
  GuardBadgeId id,
  AppLocalizations l10n, {
  required bool isDark,
}) {
  return switch (id) {
    GuardBadgeId.trialSlayer => _GuardBadgeMeta(
      title: l10n.shieldBadgeTrialSlayerTitle,
      description: l10n.shieldBadgeTrialSlayerDesc,
      icon: Icons.content_cut_rounded,
      accent: isDark ? const Color(0xFFFB7185) : const Color(0xFFE11D48),
    ),
    GuardBadgeId.ghostHunter => _GuardBadgeMeta(
      title: l10n.shieldBadgeGhostHunterTitle,
      description: l10n.shieldBadgeGhostHunterDesc,
      icon: Icons.radar_rounded,
      accent: isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0D9488),
    ),
    GuardBadgeId.onTimeClaimer => _GuardBadgeMeta(
      title: l10n.shieldBadgeOnTimeClaimerTitle,
      description: l10n.shieldBadgeOnTimeClaimerDesc,
      icon: Icons.verified_rounded,
      accent: isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB),
    ),
    GuardBadgeId.sevenDayGuardian => _GuardBadgeMeta(
      title: l10n.shieldBadgeSevenDayGuardianTitle,
      description: l10n.shieldBadgeSevenDayGuardianDesc,
      icon: Icons.shield_moon_rounded,
      accent: isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
    ),
    GuardBadgeId.billDetective => _GuardBadgeMeta(
      title: l10n.shieldBadgeBillDetectiveTitle,
      description: l10n.shieldBadgeBillDetectiveDesc,
      icon: Icons.document_scanner_rounded,
      accent: isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
    ),
    GuardBadgeId.ledgerStarter => _GuardBadgeMeta(
      title: l10n.shieldBadgeLedgerStarterTitle,
      description: l10n.shieldBadgeLedgerStarterDesc,
      icon: Icons.auto_stories_rounded,
      accent: isDark ? const Color(0xFFA78BFA) : const Color(0xFF7C3AED),
    ),
  };
}
