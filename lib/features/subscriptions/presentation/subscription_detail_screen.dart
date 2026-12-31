import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/l10n_extensions.dart';
import '../../../app/router/app_router.dart';
import '../../../app/theme/coinpouch_theme.dart';
import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/widgets.dart';
import '../../ledger/data/ledger_providers.dart';
import '../../ledger/domain/ledger_subscription_bridge.dart';
import '../data/subscription_providers.dart';
import 'subscription_ui_helpers.dart';

/// Subscription Detail screen (`/subscriptions/:subscriptionId`, `docs/UI_SPECS.md` §7.4).
class SubscriptionDetailScreen extends ConsumerWidget {
  const SubscriptionDetailScreen({
    super.key,
    required this.subscriptionId,
    this.onNavigate,
  });

  final String subscriptionId;

  /// Optional navigation override for isolated widget tests; defaults to GoRouter.
  final void Function(String location, {bool push})? onNavigate;

  void _navigate(BuildContext context, String location, {bool push = true}) {
    if (onNavigate != null) {
      onNavigate!(location, push: push);
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router == null) return;
    if (push) {
      // ignore: discarded_futures
      router.push(location);
    } else {
      router.go(location);
    }
  }

  Future<void> _updateStatus(
    BuildContext context,
    WidgetRef ref,
    Subscription sub,
    SubscriptionStatus nextStatus, {
    bool offerUndo = false,
  }) async {
    final previous = sub.status;
    final repo = ref.read(subscriptionRepositoryProvider);
    await repo.markStatus(sub.id, nextStatus);
    await reconcileSubscriptionRemindersSafely(ref);
    if (nextStatus == SubscriptionStatus.cancelled) {
      unawaited(CoinPouchHaptics.confirm());
    } else {
      unawaited(CoinPouchHaptics.selection());
    }

    if (!context.mounted || !offerUndo) return;
    final l10n = context.l10n;
    showCoinPouchSnackBar(
      context,
      message: '${sub.name} · ${l10n.statusSubCancelled}',
      action: SnackBarAction(
        label: l10n.actionUndo,
        onPressed: () async {
          await repo.markStatus(sub.id, previous);
          await reconcileSubscriptionRemindersSafely(ref);
        },
      ),
    );
  }

  Future<void> _advanceCycle(WidgetRef ref, Subscription sub) async {
    await ref.read(subscriptionRepositoryProvider).advanceBillingCycle(sub.id);
    await reconcileSubscriptionRemindersSafely(ref);
    unawaited(CoinPouchHaptics.confirm());
  }

  Future<void> _logAndAdvance(
    BuildContext context,
    WidgetRef ref,
    Subscription sub,
  ) async {
    try {
      final bridge = ref.read(ledgerSubscriptionBridgeProvider);
      final baseCurrency = CurrencyRegistry.of(
        ref.read(subscriptionsBaseCurrencyProvider),
      ).code;
      final nowUtc = ref.read(subscriptionsClockProvider)().toUtc();
      final result = await bridge.advanceAndLogSubscriptionBilling(
        subscriptionId: sub.id,
        baseCurrency: baseCurrency,
        nowUtc: nowUtc,
      );
      await reconcileSubscriptionRemindersSafely(ref);
      unawaited(CoinPouchHaptics.confirm());

      if (!context.mounted) return;
      final l10n = context.l10n;
      final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
      final message = result.wasAlreadyLogged
          ? l10n.subLedgerAlreadyLogged
          : l10n.subLedgerLoggedToast(
              result.ledgerTransaction.amount.format(locale: locale),
            );
      showCoinPouchSnackBar(
        context,
        message: message,
        duration: kCoinPouchSnackBarActionDuration,
      );
    } catch (_) {
      if (!context.mounted) return;
      showCoinPouchSnackBar(context, message: context.l10n.errorUnexpected);
    }
  }

  Future<void> _deleteSubscription(
    BuildContext context,
    WidgetRef ref,
    Subscription sub,
  ) async {
    final confirmed = await showDeleteSubscriptionDialog(context, sub);
    if (!confirmed || !context.mounted) return;
    await ref.read(subscriptionRepositoryProvider).deleteSubscription(sub.id);
    await reconcileSubscriptionRemindersSafely(ref);
    if (context.mounted) {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _resyncReminders(BuildContext context, WidgetRef ref) async {
    final ok = await reconcileSubscriptionRemindersSafely(ref);
    if (!context.mounted) return;
    final l10n = context.l10n;
    showCoinPouchSnackBar(
      context,
      message: ok ? l10n.actionDone : l10n.errorNotificationSchedule,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final subAsync = ref.watch(subscriptionByIdStreamProvider(subscriptionId));
    final scheduler = ref.watch(renewalSchedulerProvider);
    final nowUtc = ref.watch(subscriptionsClockProvider)().toUtc();
    final todayUtc = toUtcCalendarDate(nowUtc);
    final nowLocalDt = nowUtc.toLocal();
    final nowLocal = LocalWallTime(
      year: nowLocalDt.year,
      month: nowLocalDt.month,
      day: nowLocalDt.day,
      hour: nowLocalDt.hour,
      minute: nowLocalDt.minute,
    );

    return subAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: Text(l10n.subsDetailTitle)),
        body: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.all(CoinPouchSpacing.md),
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(height: CoinPouchSpacing.md),
                Container(
                  height: 120,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: CoinPouchRadius.cardBorderRadius,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(title: Text(l10n.subsDetailTitle)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(CoinPouchSpacing.md),
            child: EmptyStateCard(
              icon: Icons.error_outline_rounded,
              title: l10n.errorDatabaseLoad,
              description: l10n.errorUnexpected,
              primaryActionLabel: l10n.actionRetry,
              primaryActionIcon: Icons.refresh_rounded,
              onPrimaryAction: () =>
                  ref.invalidate(subscriptionByIdStreamProvider(subscriptionId)),
            ),
          ),
        ),
      ),
      data: (sub) {
        if (sub == null) {
          return Scaffold(
            appBar: AppBar(title: Text(l10n.subsDetailTitle)),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(CoinPouchSpacing.md),
                child: EmptyStateCard(
                  icon: Icons.event_busy_rounded,
                  title: l10n.subsEmptyTitle,
                  description: l10n.subsEmptyBody,
                  primaryActionLabel: l10n.actionBack,
                  primaryActionIcon: Icons.arrow_back_rounded,
                  onPrimaryAction: () => Navigator.of(context).maybePop(),
                ),
              ),
            ),
          );
        }

        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;
        final isCancelled = sub.status == SubscriptionStatus.cancelled;
        final daysUntil = daysUntilEffectiveBilling(sub, todayUtc);
        final monthlyCost = scheduler.normalizedMonthlyCost(sub);
        final yearlyCost = scheduler.normalizedYearlyCost(sub);
        final upcomingReminders = scheduler.buildSubscriptionReminders(
          sub,
          nowLocal: nowLocal,
        );

        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.subsDetailTitle),
            actions: [
              IconButton(
                key: const ValueKey('sub_detail_edit'),
                tooltip: l10n.actionEdit,
                onPressed: () => _navigate(
                  context,
                  AppRoutePaths.subscriptionEditPath(sub.id),
                ),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                key: const ValueKey('sub_detail_delete'),
                tooltip: l10n.actionDelete,
                onPressed: () => _deleteSubscription(context, ref, sub),
                icon: Icon(Icons.delete_outline_rounded, color: colorScheme.error),
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: CoinPouchBreakpoints.tabletContentMaxWidth,
                ),
                child: ListView(
                  padding: const EdgeInsets.all(CoinPouchSpacing.md),
                  children: [
                    // 1. Hero Header Card
                    StaggeredEntrance(
                      index: 0,
                      child: ElevatedSurfaceCard(
                        padding: const EdgeInsets.all(CoinPouchSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Opacity(
                                  opacity: isCancelled ? 0.5 : 1.0,
                                  child: CategorySquircle.byKey(
                                    categoryKey: sub.category.dbValue,
                                    size: CategorySquircleSize.picker,
                                  ),
                                ),
                                const SizedBox(width: CoinPouchSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        sub.name,
                                        style: theme.textTheme.headlineSmall,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${subscriptionCategoryLabel(sub.category, l10n)} · ${billingChannelLabel(sub.providerChannel, l10n)}',
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: CoinPouchSpacing.md),
                            AnimatedMoneyText(
                              sub.amount,
                              key: const ValueKey('sub_detail_amount'),
                              style: CoinPouchTypography.heroMoney(context),
                              showCode: true,
                              scaleDown: true,
                            ),
                          const SizedBox(height: CoinPouchSpacing.xxs),
                          Wrap(
                            spacing: CoinPouchSpacing.sm,
                            runSpacing: CoinPouchSpacing.xxs,
                            children: [
                              Text(
                                billingCycleLabel(
                                  sub.billingCycle,
                                  l10n,
                                  customDays: sub.customCycleDays,
                                ),
                                style: theme.textTheme.bodySmall,
                              ),
                              MoneyText(
                                monthlyCost,
                                style: theme.textTheme.bodySmall,
                                prefix: '${l10n.subsViewMonthly}: ',
                              ),
                              MoneyText(
                                yearlyCost,
                                style: theme.textTheme.bodySmall,
                                prefix: '${l10n.subsViewAnnual}: ',
                              ),
                            ],
                          ),
                          const SizedBox(height: CoinPouchSpacing.sm),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              StatusBadge.subscriptionStatus(sub.status, l10n),
                              if (!isCancelled)
                                StatusBadge.subscriptionCountdown(daysUntil, l10n),
                              if (sub.isTrial && !isCancelled)
                                StatusBadge.trial(l10n, urgent: daysUntil <= 1),
                            ],
                          ),
                          if (!isCancelled && sub.amount.isPositive) ...[
                            const SizedBox(height: CoinPouchSpacing.md),
                            SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: FilledButton.icon(
                                key: const ValueKey('sub_detail_log_and_advance'),
                                onPressed: () => _logAndAdvance(context, ref, sub),
                                icon: const Icon(
                                  Icons.add_task_rounded,
                                  size: CoinPouchIconSize.sm,
                                ),
                                label: Text(l10n.subLedgerLogAndAdvance),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    ),
                    const SizedBox(height: CoinPouchSpacing.md),

                    // 2. Cancel-Guide Callout Card
                    ElevatedSurfaceCard(
                      padding: const EdgeInsets.all(CoinPouchSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SectionHeader(title: l10n.subsCancelGuideLabel),
                          const SizedBox(height: CoinPouchSpacing.sm),
                          if (sub.cancelGuideNote.trim().isNotEmpty)
                            CancelGuideCallout(note: sub.cancelGuideNote.trim())
                          else
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    l10n.subsCancelGuideHint,
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                ),
                                const SizedBox(width: CoinPouchSpacing.xs),
                                OutlinedButton(
                                  onPressed: () => _navigate(
                                    context,
                                    AppRoutePaths.subscriptionEditPath(sub.id),
                                  ),
                                  child: Text(l10n.actionEdit),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: CoinPouchSpacing.md),

                    // 3. Reactive Logged Ledger History Card
                    _LoggedLedgerHistoryCard(subscriptionId: sub.id),
                    const SizedBox(height: CoinPouchSpacing.md),

                    // 4. Billing Metadata Card
                    ElevatedSurfaceCard(
                      padding: const EdgeInsets.all(CoinPouchSpacing.md),
                      child: Column(
                        children: [
                          _DetailRow(
                            label: l10n.subsNextBillingLabel,
                            value: formatCalendarDate(sub.nextBillingAtUtc),
                            tabular: true,
                          ),
                          if (sub.isTrial && sub.trialEndsAtUtc != null) ...[
                            const Divider(height: CoinPouchSpacing.lg),
                            _DetailRow(
                              label: l10n.subsTrialEndsLabel,
                              value: formatCalendarDate(sub.trialEndsAtUtc!),
                              tabular: true,
                            ),
                          ],
                          const Divider(height: CoinPouchSpacing.lg),
                          _DetailRow(
                            label: l10n.subsBillingCycleLabel,
                            value: billingCycleLabel(
                              sub.billingCycle,
                              l10n,
                              customDays: sub.customCycleDays,
                            ),
                          ),
                          const Divider(height: CoinPouchSpacing.lg),
                          _DetailRow(
                            label: l10n.subsPaymentChannelLabel,
                            value: billingChannelLabel(sub.providerChannel, l10n),
                          ),
                          if (sub.notes.trim().isNotEmpty) ...[
                            const Divider(height: CoinPouchSpacing.lg),
                            _DetailRow(
                              label: l10n.fieldNotesLabel,
                              value: sub.notes.trim(),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: CoinPouchSpacing.md),

                    // 5. Upcoming Scheduled Reminders Preview Card
                    ElevatedSurfaceCard(
                      key: const ValueKey('sub_detail_reminders_card'),
                      padding: const EdgeInsets.all(CoinPouchSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SectionHeader(
                            title: l10n.subsReminderOffsetsLabel,
                            trailing: TextButton.icon(
                              onPressed: () => _resyncReminders(context, ref),
                              icon: const Icon(
                                Icons.sync_rounded,
                                size: CoinPouchIconSize.sm,
                              ),
                              label: Text(l10n.subsResyncReminders),
                            ),
                          ),
                          const SizedBox(height: CoinPouchSpacing.xs),
                          if (upcomingReminders.isEmpty)
                            Text(
                              isCancelled
                                  ? l10n.statusSubCancelled
                                  : l10n.dashboardUrgentAllClear,
                              style: theme.textTheme.bodyMedium,
                            )
                          else
                            for (var i = 0; i < upcomingReminders.length; i++) ...[
                              if (i > 0) const Divider(height: CoinPouchSpacing.md),
                              Row(
                                children: [
                                  ExcludeSemantics(
                                    child: Icon(
                                      Icons.notifications_active_outlined,
                                      size: CoinPouchIconSize.sm,
                                      color: colorScheme.primary,
                                    ),
                                  ),
                                  const SizedBox(width: CoinPouchSpacing.sm),
                                  Expanded(
                                    child: Text(
                                      formatLocalWallTime(upcomingReminders[i].fireAtLocal),
                                      style: theme.textTheme.bodyMedium?.tabular.copyWith(
                                        color: colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: CoinPouchSpacing.xs),
                                  StatusBadge(
                                    label: remindOffsetLabel(
                                      upcomingReminders[i].offsetDays,
                                      l10n,
                                    ),
                                    icon: upcomingReminders[i].kind ==
                                            ReminderKind.subscriptionTrialEnd
                                        ? Icons.timer_outlined
                                        : Icons.alarm_rounded,
                                    tone: upcomingReminders[i].offsetDays <= 1
                                        ? StatusBadgeTone.danger
                                        : StatusBadgeTone.warning,
                                    compact: true,
                                  ),
                                ],
                              ),
                            ],
                        ],
                      ),
                    ),
                    const SizedBox(height: CoinPouchSpacing.md),

                    // 6. Status & Lifecycle Actions
                    ElevatedSurfaceCard(
                      padding: const EdgeInsets.all(CoinPouchSpacing.md),
                      child: Wrap(
                        spacing: CoinPouchSpacing.xs,
                        runSpacing: CoinPouchSpacing.xs,
                        children: [
                          if (!isCancelled)
                            OutlinedButton.icon(
                              key: const ValueKey('sub_detail_advance'),
                              onPressed: () => _advanceCycle(ref, sub),
                              icon: const Icon(
                                Icons.update_rounded,
                                size: CoinPouchIconSize.sm,
                              ),
                              label: Text(l10n.subsMarkRenewed),
                            ),
                          if (sub.status == SubscriptionStatus.active)
                            OutlinedButton.icon(
                              key: const ValueKey('sub_detail_pending_cancel'),
                              onPressed: () => _updateStatus(
                                context,
                                ref,
                                sub,
                                SubscriptionStatus.pendingCancel,
                              ),
                              icon: const Icon(
                                Icons.pause_circle_outline_rounded,
                                size: CoinPouchIconSize.sm,
                              ),
                              label: Text(l10n.subsMarkPendingCancel),
                            ),
                          if (!isCancelled)
                            OutlinedButton.icon(
                              key: const ValueKey('sub_detail_cancel'),
                              onPressed: () => _updateStatus(
                                context,
                                ref,
                                sub,
                                SubscriptionStatus.cancelled,
                                offerUndo: true,
                              ),
                              icon: const Icon(
                                Icons.cancel_outlined,
                                size: CoinPouchIconSize.sm,
                              ),
                              label: Text(l10n.subsMarkCancelled),
                            ),
                          if (sub.status != SubscriptionStatus.active)
                            FilledButton.icon(
                              key: const ValueKey('sub_detail_activate'),
                              onPressed: () => _updateStatus(
                                context,
                                ref,
                                sub,
                                SubscriptionStatus.active,
                              ),
                              icon: const Icon(
                                Icons.autorenew_rounded,
                                size: CoinPouchIconSize.sm,
                              ),
                              label: Text(l10n.statusSubActive),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LoggedLedgerHistoryCard extends ConsumerWidget {
  const _LoggedLedgerHistoryCard({required this.subscriptionId});

  final String subscriptionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
    final historyAsync = ref.watch(
      subscriptionLoggedHistoryProvider(subscriptionId),
    );

    return ElevatedSurfaceCard(
      key: const ValueKey('sub_detail_logged_history_card'),
      padding: const EdgeInsets.all(CoinPouchSpacing.md),
      child: historyAsync.when(
        loading: () => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(title: l10n.subLedgerHistoryTitle),
            const SizedBox(height: CoinPouchSpacing.sm),
            const LinearProgressIndicator(),
          ],
        ),
        error: (_, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(title: l10n.subLedgerHistoryTitle),
            const SizedBox(height: CoinPouchSpacing.xs),
            Text(
              l10n.subLedgerHistoryEmpty,
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
        data: (SubscriptionLoggedHistory history) {
          final hasEntries = history.transactions.isNotEmpty;
          final summaryLabel = l10n.subLedgerHistorySummary(
            history.count,
            history.cumulativeTotal.format(locale: locale),
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader(
                title: l10n.subLedgerHistoryTitle,
                badge: hasEntries
                    ? StatusBadge(
                        key: const ValueKey('sub_detail_history_summary'),
                        label: summaryLabel,
                        icon: Icons.receipt_long_rounded,
                        tone: StatusBadgeTone.success,
                        compact: true,
                      )
                    : null,
              ),
              const SizedBox(height: CoinPouchSpacing.sm),
              if (!hasEntries)
                Text(
                  l10n.subLedgerHistoryEmpty,
                  key: const ValueKey('sub_detail_history_empty'),
                  style: theme.textTheme.bodyMedium,
                )
              else
                for (var i = 0; i < history.transactions.length; i++) ...[
                  if (i > 0) const Divider(height: CoinPouchSpacing.md),
                  _LoggedHistoryRow(
                    transaction: history.transactions[i],
                    baseCurrency: history.baseCurrency,
                  ),
                ],
            ],
          );
        },
      ),
    );
  }
}

class _LoggedHistoryRow extends StatelessWidget {
  const _LoggedHistoryRow({
    required this.transaction,
    required this.baseCurrency,
  });

  final LedgerTransaction transaction;
  final String baseCurrency;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final isForeign = transaction.amount.currencyCode != baseCurrency;
    final cycleText = transaction.subscriptionCycleDateUtc != null
        ? l10n.subLedgerCycleTag(
            formatCalendarDate(transaction.subscriptionCycleDateUtc!),
          )
        : formatCalendarDate(transaction.occurredAtUtc);
    final accountText = paymentAccountLabel(transaction.account, l10n);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        CategorySquircle.byKey(
          categoryKey: transaction.category.dbValue,
          size: CategorySquircleSize.compact,
        ),
        const SizedBox(width: CoinPouchSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                cycleText,
                style: theme.textTheme.titleSmall?.tabular,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                '${formatCalendarDate(transaction.occurredAtUtc)} · $accountText',
                style: theme.textTheme.bodySmall?.tabular,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: CoinPouchSpacing.xs),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            MoneyText(
              transaction.amount,
              showCode: isForeign,
              style: CoinPouchTypography.ledgerMoney(context),
              textAlign: TextAlign.end,
            ),
            if (isForeign)
              MoneyText(
                transaction.convertedAmount,
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.end,
              ),
          ],
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.tabular = false,
  });

  final String label;
  final String value;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final valueStyle = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurface,
      fontWeight: FontWeight.w500,
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: theme.textTheme.bodyMedium,
          ),
        ),
        const SizedBox(width: CoinPouchSpacing.sm),
        Expanded(
          flex: 3,
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: tabular ? valueStyle?.tabular : valueStyle,
          ),
        ),
      ],
    );
  }
}
