import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/l10n_extensions.dart';
import '../../../app/theme/coinpouch_icons.dart';
import '../../../app/theme/coinpouch_theme.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/widgets.dart';
import '../../ledger/data/ledger_providers.dart' show ledgerBaseCurrencyProvider;
import '../data/piggy_bank_providers.dart';
import '../domain/piggy_bank_models.dart';
import 'piggy_bank_sheets.dart';
import 'piggy_bank_visuals.dart';

/// Full Piggy Bank (`存钱罐` / 小钱兜) screen wrapped in [DynamicGlassBackdrop].
///
/// Features:
/// - Hero card showing total saved balance in exact integer [Money] via
///   [AnimatedMoneyText], jar count pill, and quick `+ New Jar` glass pill.
/// - Interactive translucent [ElevatedSurfaceCard] jar cards with bounded
///   liquid-fill goal progress (`320ms`, zero infinite loops) and 1-tap
///   **Deposit** & **Spend / Withdraw** actions.
/// - Frosted [GlassSurfaceVariant.sheet] modal drawers for jar creation,
///   deposit, spend/withdraw, and jar activity timeline.
class PiggyBankScreen extends ConsumerWidget {
  const PiggyBankScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final overviewAsync = ref.watch(piggyBankOverviewProvider);
    final baseCurrency = ref.watch(ledgerBaseCurrencyProvider);

    return DynamicGlassBackdrop(
      accentSeed: 0x059669,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.piggyTitle),
          actions: <Widget>[
            IconButton(
              key: const Key('piggy_new_jar_button'),
              tooltip: l10n.piggyNewJar,
              onPressed: () {
                CoinPouchHaptics.selection();
                unawaited(showPiggyJarEditorSheet(context));
              },
              icon: const Icon(CoinPouchIcons.add),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: CoinPouchBreakpoints.tabletContentMaxWidth,
              ),
              child: overviewAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(CoinPouchSpacing.lg),
                    child: EmptyStateCard(
                      icon: CoinPouchIcons.warning,
                      title: l10n.errorDatabaseLoad,
                      description: l10n.piggySubtitle,
                      primaryActionLabel: l10n.actionRetry,
                      primaryActionIcon: CoinPouchIcons.subscription,
                      onPrimaryAction: () =>
                          ref.invalidate(piggyBankOverviewProvider),
                    ),
                  ),
                ),
                data: (overview) => _PiggyBankBody(
                  overview: overview,
                  baseCurrency: baseCurrency,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PiggyBankBody extends StatelessWidget {
  const _PiggyBankBody({
    required this.overview,
    required this.baseCurrency,
  });

  final PiggyBankOverview overview;
  final String baseCurrency;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final heroTokens = theme.heroTokens;
    final primaryTotal = overview.totalSavedIn(baseCurrency);
    final extraCurrencies = overview.totalSavedByCurrency.entries
        .where((e) => e.key != primaryTotal.currencyCode && !e.value.isZero)
        .toList(growable: false);

    return ListView(
      key: const Key('piggy_bank_list'),
      padding: const EdgeInsets.fromLTRB(
        CoinPouchSpacing.md,
        CoinPouchSpacing.sm,
        CoinPouchSpacing.md,
        CoinPouchSpacing.xl,
      ),
      children: <Widget>[
        StaggeredEntrance(
          index: 0,
          child: GradientHeroCard(
            key: const Key('piggy_hero_card'),
            variant: GradientHeroVariant.cashflow,
            padding: const EdgeInsets.all(CoinPouchSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            l10n.piggyTotalSaved,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: heroTokens.onHeroSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          AnimatedMoneyText(
                            primaryTotal,
                            key: const Key('piggy_total_saved_amount'),
                            scaleDown: true,
                            style: theme.textTheme.displaySmall?.tabular
                                .copyWith(
                                  color: heroTokens.onHeroPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: CoinPouchSpacing.xs),
                    ExcludeSemantics(
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: CoinPouchRadius.squircleBorderRadius,
                          border: Border.all(color: heroTokens.pillBorder),
                        ),
                        child: Icon(
                          CoinPouchIcons.piggyBank,
                          color: heroTokens.onHeroPrimary,
                          size: 24,
                        ),
                      ),
                    ),
                  ],
                ),
                if (extraCurrencies.isNotEmpty) ...<Widget>[
                  const SizedBox(height: CoinPouchSpacing.xs),
                  Wrap(
                    spacing: CoinPouchSpacing.xs,
                    runSpacing: CoinPouchSpacing.xxs,
                    children: <Widget>[
                      for (final entry in extraCurrencies)
                        GlassSurface(
                          variant: GlassSurfaceVariant.heroPill,
                          borderRadius: CoinPouchRadius.pillBorderRadius,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          child: MoneyText(
                            entry.value,
                            showCode: true,
                            style: theme.textTheme.labelMedium?.tabular
                                .copyWith(
                                  color: heroTokens.onHeroPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: CoinPouchSpacing.md),
                Wrap(
                  spacing: CoinPouchSpacing.xs,
                  runSpacing: CoinPouchSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    GlassSurface(
                      variant: GlassSurfaceVariant.heroPill,
                      borderRadius: CoinPouchRadius.pillBorderRadius,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          ExcludeSemantics(
                            child: Icon(
                              CoinPouchIcons.coins,
                              size: 15,
                              color: heroTokens.onHeroPrimary,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              l10n.piggyJarCount(overview.totalJarCount),
                              style: theme.textTheme.labelMedium?.tabular
                                  .copyWith(
                                    color: heroTokens.onHeroPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    TactilePressScale(
                      pressedScale: 0.97,
                      child: GlassSurface(
                        variant: GlassSurfaceVariant.heroPill,
                        borderRadius: CoinPouchRadius.pillBorderRadius,
                        child: Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            key: const Key('piggy_hero_new_jar_pill'),
                            borderRadius: CoinPouchRadius.pillBorderRadius,
                            onTap: () {
                              CoinPouchHaptics.selection();
                              unawaited(showPiggyJarEditorSheet(context));
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Icon(
                                    CoinPouchIcons.add,
                                    size: 16,
                                    color: heroTokens.onHeroPrimary,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      l10n.piggyNewJar,
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                            color: heroTokens.onHeroPrimary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: CoinPouchSpacing.md),
        if (overview.jars.isEmpty)
          StaggeredEntrance(
            index: 1,
            child: EmptyStateCard(
              key: const Key('piggy_empty_state'),
              icon: CoinPouchIcons.piggyBank,
              title: l10n.piggyEmptyTitle,
              description: l10n.piggyEmptyDesc,
              primaryActionLabel: l10n.piggyNewJar,
              primaryActionIcon: CoinPouchIcons.add,
              onPrimaryAction: () {
                CoinPouchHaptics.selection();
                unawaited(showPiggyJarEditorSheet(context));
              },
            ),
          )
        else
          for (var i = 0; i < overview.jars.length; i++) ...<Widget>[
            StaggeredEntrance(
              index: i + 1,
              child: _PiggyJarCard(summary: overview.jars[i]),
            ),
            if (i < overview.jars.length - 1)
              const SizedBox(height: CoinPouchSpacing.sm),
          ],
      ],
    );
  }
}

class _PiggyJarCard extends StatelessWidget {
  const _PiggyJarCard({required this.summary});

  final SavingsJarSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;
    final l10n = context.l10n;
    final brightness = theme.brightness;
    final jar = summary.jar;
    final jarColor = resolvePiggyJarColor(jar.colorKey);
    final accentColor = jarColor.accentFor(brightness);
    final containerColor = jarColor.containerFor(brightness);
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';

    final int progressPercent = summary.progressPermille ~/ 10;
    final double fillFraction = (summary.progressPermille / 1000.0).clamp(
      0.0,
      1.0,
    );
    final String goalLabel = !summary.hasGoal
        ? l10n.piggyNoGoalSet
        : (summary.isGoalReached
              ? l10n.piggyGoalReached
              : l10n.piggyGoalProgress(progressPercent));

    final isLargeText = MediaQuery.textScalerOf(context).scale(14) >= 21;

    return ElevatedSurfaceCard(
      key: Key('piggy_jar_card_${jar.id}'),
      enableRefraction: false,
      padding: const EdgeInsets.all(CoinPouchSpacing.md),
      onTap: () {
        CoinPouchHaptics.selection();
        unawaited(showPiggyJarDetailSheet(context, summary: summary));
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: containerColor,
                  borderRadius: CoinPouchRadius.squircleBorderRadius,
                ),
                child: Icon(
                  resolvePiggyJarIcon(jar.iconKey),
                  color: accentColor,
                  size: 22,
                ),
              ),
              const SizedBox(width: CoinPouchSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      jar.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      summary.hasGoal && summary.targetAmount != null
                          ? '$goalLabel · ${summary.targetAmount!.format(locale: locale)}'
                          : goalLabel,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.tabular.copyWith(
                        color: summary.isGoalReached
                            ? semantic.success
                            : colorScheme.onSurfaceVariant,
                        fontWeight: summary.isGoalReached
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (!isLargeText) ...<Widget>[
                const SizedBox(width: CoinPouchSpacing.xs),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: AnimatedMoneyText(
                    summary.balance,
                    key: Key('piggy_balance_${jar.id}'),
                    scaleDown: true,
                    textAlign: TextAlign.end,
                    style: theme.textTheme.titleLarge?.tabular.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (isLargeText) ...<Widget>[
            const SizedBox(height: CoinPouchSpacing.xs),
            AnimatedMoneyText(
              summary.balance,
              key: Key('piggy_balance_${jar.id}'),
              scaleDown: true,
              style: theme.textTheme.headlineSmall?.tabular.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (summary.hasGoal) ...<Widget>[
            const SizedBox(height: CoinPouchSpacing.sm),
            _LiquidProgressBar(
              fraction: fillFraction,
              fillColor: summary.isGoalReached ? semantic.success : accentColor,
              trackColor: colorScheme.surfaceContainerHighest.withValues(
                alpha: brightness == Brightness.dark ? 0.55 : 0.72,
              ),
            ),
          ],
          const SizedBox(height: CoinPouchSpacing.md),
          LayoutBuilder(
            builder: (context, constraints) {
              final stackButtons = constraints.maxWidth < 260 || isLargeText;
              final depositBtn = FilledButton.tonalIcon(
                key: Key('piggy_deposit_${jar.id}'),
                onPressed: () {
                  CoinPouchHaptics.selection();
                  unawaited(showPiggyDepositSheet(context, summary: summary));
                },
                icon: const Icon(CoinPouchIcons.add, size: 18),
                label: Text(
                  l10n.piggyDepositAction,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              );
              final spendBtn = OutlinedButton.icon(
                key: Key('piggy_spend_${jar.id}'),
                onPressed: () {
                  CoinPouchHaptics.selection();
                  unawaited(
                    showPiggySpendWithdrawSheet(context, summary: summary),
                  );
                },
                icon: const Icon(CoinPouchIcons.transfer, size: 18),
                label: Text(
                  '${l10n.piggySpendAction} / ${l10n.piggyWithdrawAction}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              );

              if (stackButtons) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    depositBtn,
                    const SizedBox(height: CoinPouchSpacing.xs),
                    spendBtn,
                  ],
                );
              }
              return Row(
                children: <Widget>[
                  Expanded(child: depositBtn),
                  const SizedBox(width: CoinPouchSpacing.xs),
                  Expanded(child: spendBtn),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Bounded one-shot liquid progress bar (`320ms`, honoring reduced motion).
class _LiquidProgressBar extends StatelessWidget {
  const _LiquidProgressBar({
    required this.fraction,
    required this.fillColor,
    required this.trackColor,
  });

  final double fraction;
  final Color fillColor;
  final Color trackColor;

  @override
  Widget build(BuildContext context) {
    final duration = CoinPouchMotion.resolveDuration(
      context,
      const Duration(milliseconds: 320),
    );
    const radius = BorderRadius.all(Radius.circular(999));

    return ClipRRect(
      borderRadius: radius,
      child: SizedBox(
        height: 8,
        width: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(color: trackColor),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0.0, end: fraction.clamp(0.0, 1.0)),
              duration: duration,
              curve: CoinPouchMotion.emphasizedDecel,
              builder: (context, animatedFraction, _) {
                return FractionallySizedBox(
                  widthFactor: animatedFraction.clamp(0.0, 1.0),
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: radius,
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: <Color>[
                          fillColor.withValues(alpha: 0.80),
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
  }
}
