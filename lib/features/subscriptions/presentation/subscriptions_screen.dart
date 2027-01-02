import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/app_localizations.dart';
import '../../../app/l10n/l10n_extensions.dart';
import '../../../app/platform/app_permissions_channel.dart';
import '../../../app/router/app_router.dart';
import '../../../app/theme/coinpouch_icons.dart';
import '../../../app/theme/coinpouch_theme.dart';
import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';
import '../../../core/notifications/local_notification_scheduler.dart';
import '../../../core/widgets/widgets.dart';
import '../../ledger/data/ledger_providers.dart';
import '../../ledger/data/monthly_goals_provider.dart';
import '../../ledger/data/v3_insights_providers.dart';
import '../../settings/presentation/settings_providers.dart'
    show appLockControllerProvider;
import '../data/subscription_providers.dart';
import '../domain/renewal_scheduler.dart';
import 'subscription_ui_helpers.dart';

const Duration _kFluidMotionDuration = Duration(milliseconds: 280);

/// Toggle mode for the Spend Health normalized cost banner.
enum SubscriptionBillingViewMode { monthly, annual }

/// Filter tabs matching `docs/UI_SPECS.md` §7.4.
enum SubscriptionFilterTab { all, trials, dueSoon, pendingCancel, cancelled }

enum _CardMenuAction {
  logAndAdvance,
  pendingCancel,
  cancel,
  activate,
  advanceCycle,
  edit,
  delete,
}

/// Subscription Radar screen (`/subscriptions`, `docs/UI_SPECS.md` §7.4).
class SubscriptionsScreen extends ConsumerStatefulWidget {
  const SubscriptionsScreen({
    super.key,
    this.initialFilter,
    this.onNavigate,
  });

  final String? initialFilter;

  /// Optional navigation override for isolated widget tests; defaults to GoRouter.
  final void Function(String location, {bool push})? onNavigate;

  @override
  ConsumerState<SubscriptionsScreen> createState() => _SubscriptionsScreenState();
}

class _SubscriptionsScreenState extends ConsumerState<SubscriptionsScreen>
    with AutomaticKeepAliveClientMixin<SubscriptionsScreen> {
  final ScrollController _scrollController = ScrollController();
  List<Subscription>? _lastSubscriptions;
  Map<String, ExchangeRate>? _lastRates;
  SubscriptionBillingViewMode _viewMode = SubscriptionBillingViewMode.monthly;
  late SubscriptionFilterTab _activeFilter;
  bool _showOemTips = false;
  bool _hasReminderScheduleError = false;
  final Set<String> _loggingSubscriptionIds = <String>{};

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _activeFilter = _parseInitialFilter(widget.initialFilter);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant SubscriptionsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialFilter != oldWidget.initialFilter && widget.initialFilter != null) {
      _activeFilter = _parseInitialFilter(widget.initialFilter);
    }
  }

  static SubscriptionFilterTab _parseInitialFilter(String? raw) {
    return switch (raw?.toLowerCase()) {
      'trials' || 'trial' => SubscriptionFilterTab.trials,
      'due_soon' || 'duesoon' || 'due7d' => SubscriptionFilterTab.dueSoon,
      'pending_cancel' || 'pendingcancel' => SubscriptionFilterTab.pendingCancel,
      'cancelled' || 'canceled' => SubscriptionFilterTab.cancelled,
      _ => SubscriptionFilterTab.all,
    };
  }

  void _navigate(String location, {bool push = true}) {
    if (widget.onNavigate != null) {
      widget.onNavigate!(location, push: push);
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

  Future<void> _reconcileReminders() async {
    final ok = await reconcileSubscriptionRemindersSafely(ref);
    if (mounted) {
      setState(() => _hasReminderScheduleError = !ok);
    }
  }

  Future<void> _openNotificationSettings() async {
    Future<void> perform() async {
      try {
        final scheduler = ref.read(notificationSchedulerProvider);
        await scheduler.requestPermissions();
        if (scheduler is LocalNotificationScheduler) {
          await scheduler.openAppNotificationSettings();
        }
      } catch (_) {
        if (mounted) {
          _navigate(AppRoutePaths.settings, push: false);
        }
      }
      try {
        await ref.read(appPermissionsControllerProvider.notifier).refresh();
      } catch (_) {}
      try {
        ref.invalidate(subscriptionsExactAlarmPermissionProvider);
      } catch (_) {}
    }

    try {
      await ref
          .read(appLockControllerProvider.notifier)
          .runWithLockSuppressed(perform);
    } catch (_) {
      await perform();
    }
  }

  Future<void> _handleStatusChange(
    Subscription sub,
    SubscriptionStatus nextStatus, {
    bool offerUndo = false,
  }) async {
    final previousStatus = sub.status;
    final repo = ref.read(subscriptionRepositoryProvider);
    await repo.markStatus(sub.id, nextStatus);
    await _reconcileReminders();
    if (nextStatus == SubscriptionStatus.cancelled) {
      unawaited(CoinPouchHaptics.confirm());
    } else {
      unawaited(CoinPouchHaptics.selection());
    }

    if (!mounted || !offerUndo) return;
    final l10n = context.l10n;
    showCoinPouchSnackBar(
      context,
      message: '${sub.name} · ${_statusLabel(nextStatus, l10n)}',
      action: SnackBarAction(
        label: l10n.actionUndo,
        onPressed: () async {
          await repo.markStatus(sub.id, previousStatus);
          await _reconcileReminders();
        },
      ),
    );
  }

  Future<void> _handleAdvanceCycle(Subscription sub) async {
    final repo = ref.read(subscriptionRepositoryProvider);
    await repo.advanceBillingCycle(sub.id);
    await _reconcileReminders();
    unawaited(CoinPouchHaptics.confirm());
  }

  Future<void> _handleLogAndAdvance(Subscription sub) async {
    if (_loggingSubscriptionIds.contains(sub.id)) return;
    setState(() => _loggingSubscriptionIds.add(sub.id));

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
      await _reconcileReminders();
      unawaited(CoinPouchHaptics.confirm());

      if (!mounted) return;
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
      if (!mounted) return;
      showCoinPouchSnackBar(context, message: context.l10n.errorUnexpected);
    } finally {
      if (mounted) {
        setState(() => _loggingSubscriptionIds.remove(sub.id));
      }
    }
  }

  Future<bool> _handleDelete(Subscription sub) async {
    final confirmed = await showDeleteSubscriptionDialog(context, sub);
    if (!confirmed || !mounted) return false;
    final repo = ref.read(subscriptionRepositoryProvider);
    await repo.deleteSubscription(sub.id);
    await _reconcileReminders();
    return true;
  }

  String _statusLabel(SubscriptionStatus status, AppLocalizations l10n) {
    return switch (status) {
      SubscriptionStatus.active => l10n.statusSubActive,
      SubscriptionStatus.pendingCancel => l10n.statusSubPendingCancel,
      SubscriptionStatus.cancelled => l10n.statusSubCancelled,
    };
  }

  String _filterLabel(SubscriptionFilterTab tab, AppLocalizations l10n) {
    return switch (tab) {
      SubscriptionFilterTab.all => l10n.commonAll,
      SubscriptionFilterTab.trials => l10n.statusSubTrial,
      SubscriptionFilterTab.dueSoon => l10n.subsFilterDueSoon,
      SubscriptionFilterTab.pendingCancel => l10n.statusSubPendingCancel,
      SubscriptionFilterTab.cancelled => l10n.statusSubCancelled,
    };
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = context.l10n;
    final displayCurrency = CurrencyRegistry.of(
      ref.watch(subscriptionsBaseCurrencyProvider),
    ).code;
    final subsAsync = ref.watch(subscriptionsStreamProvider);
    final ratesAsync = ref.watch(subscriptionsExchangeRatesProvider(displayCurrency));
    if (subsAsync.value != null) {
      _lastSubscriptions = subsAsync.value;
    }
    if (ratesAsync.value != null) {
      _lastRates = ratesAsync.value;
    }
    final exactAlarmAsync = ref.watch(subscriptionsExactAlarmPermissionProvider);
    final scheduler = ref.watch(renewalSchedulerProvider);
    final todayUtc = toUtcCalendarDate(ref.watch(subscriptionsClockProvider)().toUtc());
    final monthSummaryAsync = ref.watch(
      ledgerMonthSummaryProvider((year: todayUtc.year, month: todayUtc.month)),
    );
    final fixedSubscriptionShareBps =
        monthSummaryAsync.value?.fixedSubscriptionShareBps ?? 0;
    CoinPouchShieldSummary? shieldSummary;
    try {
      shieldSummary = ref.watch(currentMonthShieldSummaryProvider).value;
    } catch (_) {
      shieldSummary = null;
    }
    MonthlyGoalsSummary? goalsSummary;
    try {
      goalsSummary = ref.watch(currentMonthGoalsSummaryProvider).value;
    } catch (_) {
      goalsSummary = null;
    }

    return Scaffold(
      appBar: BrandAppBar(
        shieldLitCount:
            goalsSummary?.completedCount ?? shieldSummary?.unlockedBadgeCount,
        shieldTotalCount:
            goalsSummary?.totalCount ?? shieldSummary?.badges.length,
        onShieldPressed: () {
          CoinPouchHaptics.lightTap();
          _navigate(AppRoutePaths.shield, push: true);
        },
        extraActions: [
          IconButton(
            tooltip: l10n.subsNewTitle,
            onPressed: () => _navigate(AppRoutePaths.subscriptionNew),
            icon: const Icon(CoinPouchIcons.add),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPadding = constraints.maxWidth >= CoinPouchBreakpoints.compactMax
                ? CoinPouchSpacing.xl
                : CoinPouchSpacing.md;

            if (subsAsync.hasError && _lastSubscriptions == null) {
              return _SubscriptionsErrorView(
                horizontalPadding: horizontalPadding,
                onRetry: () => ref.invalidate(subscriptionsStreamProvider),
              );
            }
            final allSubs = subsAsync.value ?? _lastSubscriptions;
            final rates = ratesAsync.value ?? _lastRates;
            if (allSubs == null || rates == null) {
              return _SubscriptionsLoadingView(horizontalPadding: horizontalPadding);
            }

            if (allSubs.isEmpty) {
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: CoinPouchBreakpoints.tabletContentMaxWidth,
                  ),
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      CoinPouchSpacing.xl,
                      horizontalPadding,
                      CoinPouchSpacing.bottomNavClearance,
                    ),
                    child: EmptyStateCard(
                      key: const ValueKey('subs_empty_state'),
                      icon: CoinPouchIcons.subscriptionCalendar,
                      title: l10n.subsEmptyTitle,
                      description: l10n.subsEmptyBody,
                      primaryActionLabel: l10n.subsEmptyPrimaryCta,
                      primaryActionIcon: CoinPouchIcons.add,
                      onPrimaryAction: () => _navigate(AppRoutePaths.subscriptionNew),
                    ),
                  ),
                ),
              );
            }

            // Compute exact integer normalized totals (ZERO floats).
            final nonCancelled = allSubs
                .where((s) => s.status != SubscriptionStatus.cancelled)
                .toList(growable: false);
            final monthlyTotal = Money.sum(
              nonCancelled.map(
                (s) => convertMoneyExact(
                  money: scheduler.normalizedMonthlyCost(s),
                  targetCurrency: displayCurrency,
                  rates: rates,
                ),
              ),
              currencyCode: displayCurrency,
            );
            final annualTotal = Money.sum(
              nonCancelled.map(
                (s) => convertMoneyExact(
                  money: scheduler.normalizedYearlyCost(s),
                  targetCurrency: displayCurrency,
                  rates: rates,
                ),
              ),
              currencyCode: displayCurrency,
            );
            final pendingCancelSubs = allSubs
                .where((s) => s.status == SubscriptionStatus.pendingCancel)
                .toList(growable: false);
            final potentialMonthlySavings = Money.sum(
              pendingCancelSubs.map(
                (s) => convertMoneyExact(
                  money: scheduler.normalizedMonthlyCost(s),
                  targetCurrency: displayCurrency,
                  rates: rates,
                ),
              ),
              currencyCode: displayCurrency,
            );

            // Filter counts.
            final trialCount = nonCancelled.where((s) => s.isTrial).length;
            final dueSoonCount = nonCancelled
                .where((s) => daysUntilEffectiveBilling(s, todayUtc) <= 7)
                .length;
            final pendingCancelCount = pendingCancelSubs.length;
            final cancelledCount = allSubs
                .where((s) => s.status == SubscriptionStatus.cancelled)
                .length;

            final filtered = _applyFilter(allSubs, todayUtc);
            final buckets = _groupIntoBuckets(filtered, todayUtc, l10n);
            final showPermissionBanner =
                nonCancelled.isNotEmpty && exactAlarmAsync.value == false;

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: CoinPouchBreakpoints.tabletContentMaxWidth,
                ),
                child: CustomScrollView(
                  key: const PageStorageKey<String>('subscriptions_scroll_view'),
                  controller: _scrollController,
                  slivers: [
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        horizontalPadding,
                        CoinPouchSpacing.md,
                        horizontalPadding,
                        CoinPouchSpacing.sm,
                      ),
                      sliver: SliverList.list(
                        children: [
                          StaggeredEntrance(
                            index: 0,
                            child: _SpendHealthBannerCard(
                              viewMode: _viewMode,
                              onViewModeChanged: (mode) =>
                                  setState(() => _viewMode = mode),
                              monthlyTotal: monthlyTotal,
                              annualTotal: annualTotal,
                              activeCount: nonCancelled.length,
                              trialCount: trialCount,
                              potentialMonthlySavings: potentialMonthlySavings,
                              fixedSubscriptionShareBps:
                                  fixedSubscriptionShareBps,
                              onTapSavings: () {
                                CoinPouchHaptics.selection();
                                setState(
                                  () => _activeFilter =
                                      SubscriptionFilterTab.pendingCancel,
                                );
                              },
                            ),
                          ),
                          if (showPermissionBanner) ...[
                            const SizedBox(height: CoinPouchSpacing.sm),
                            StaggeredEntrance(
                              index: 1,
                              child: _NotificationPermissionBanner(
                                showOemTips: _showOemTips,
                                onToggleOemTips: () {
                                  CoinPouchHaptics.selection();
                                  setState(() => _showOemTips = !_showOemTips);
                                },
                                onOpenSettings: _openNotificationSettings,
                              ),
                            ),
                          ],
                          if (_hasReminderScheduleError) ...[
                            const SizedBox(height: CoinPouchSpacing.sm),
                            _ReminderErrorBanner(onResync: _reconcileReminders),
                          ],
                          const SizedBox(height: CoinPouchSpacing.md),
                          StaggeredEntrance(
                            index: showPermissionBanner ? 2 : 1,
                            child: _FilterChipStrip(
                              activeFilter: _activeFilter,
                              counts: {
                                SubscriptionFilterTab.all: allSubs.length,
                                SubscriptionFilterTab.trials: trialCount,
                                SubscriptionFilterTab.dueSoon: dueSoonCount,
                                SubscriptionFilterTab.pendingCancel:
                                    pendingCancelCount,
                                SubscriptionFilterTab.cancelled: cancelledCount,
                              },
                              onSelect: (tab) {
                                CoinPouchHaptics.selection();
                                setState(() => _activeFilter = tab);
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        horizontalPadding,
                        filtered.isEmpty ? CoinPouchSpacing.sm : CoinPouchSpacing.xs,
                        horizontalPadding,
                        CoinPouchSpacing.bottomNavClearance,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: AnimatedSwitcher(
                          duration: CoinPouchMotion.resolveDuration(
                            context,
                            _kFluidMotionDuration,
                          ),
                          switchInCurve: CoinPouchMotion.fluidSpring,
                          switchOutCurve: CoinPouchMotion.exitCurve,
                          layoutBuilder: (currentChild, previousChildren) =>
                              Stack(
                                alignment: Alignment.topCenter,
                                children: <Widget>[
                                  ...previousChildren,
                                  ?currentChild,
                                ],
                              ),
                          transitionBuilder: (child, animation) {
                            if (MediaQuery.disableAnimationsOf(context)) {
                              return child;
                            }
                            return FadeTransition(
                              opacity: animation,
                              child: SlideTransition(
                                position: Tween<Offset>(
                                  begin: const Offset(0, 0.015),
                                  end: Offset.zero,
                                ).animate(animation),
                                child: child,
                              ),
                            );
                          },
                          child: filtered.isEmpty
                              ? EmptyStateCard(
                                  key: ValueKey(
                                    'subs_filter_empty_${_activeFilter.name}',
                                  ),
                                  icon: Icons.filter_list_off_rounded,
                                  title: l10n.subsFilterEmpty(
                                    _filterLabel(_activeFilter, l10n),
                                  ),
                                  description: l10n.subsEmptyBody,
                                  primaryActionLabel: l10n.actionClearFilter,
                                  primaryActionIcon: Icons.clear_all_rounded,
                                  onPrimaryAction: () => setState(
                                    () => _activeFilter =
                                        SubscriptionFilterTab.all,
                                  ),
                                )
                              : Column(
                                  key: ValueKey(
                                    'subs_filter_list_${_activeFilter.name}',
                                  ),
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    for (
                                      var bucketIndex = 0;
                                      bucketIndex < buckets.length;
                                      bucketIndex++
                                    )
                                      Padding(
                                        padding: EdgeInsets.only(
                                          top: bucketIndex == 0
                                              ? 0
                                              : CoinPouchSpacing.md,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            SectionHeader(
                                              title: buckets[bucketIndex].title,
                                              badge: StatusBadge(
                                                label:
                                                    '${buckets[bucketIndex].items.length}',
                                                icon: buckets[bucketIndex].icon,
                                                tone: buckets[bucketIndex].tone,
                                                compact: true,
                                              ),
                                            ),
                                            const SizedBox(
                                              height: CoinPouchSpacing.xs,
                                            ),
                                            for (
                                              var i = 0;
                                              i <
                                                  buckets[bucketIndex]
                                                      .items
                                                      .length;
                                              i++
                                            ) ...[
                                              if (i > 0)
                                                const SizedBox(
                                                  height: CoinPouchSpacing.sm,
                                                ),
                                              _SubscriptionTimelineCard(
                                                key: ValueKey(
                                                  'sub_card_${buckets[bucketIndex].items[i].id}',
                                                ),
                                                subscription:
                                                    buckets[bucketIndex]
                                                        .items[i],
                                                todayUtc: todayUtc,
                                                scheduler: scheduler,
                                                viewMode: _viewMode,
                                                isLoggingToLedger:
                                                    _loggingSubscriptionIds
                                                        .contains(
                                                          buckets[bucketIndex]
                                                              .items[i]
                                                              .id,
                                                        ),
                                                onTap: () => _navigate(
                                                  AppRoutePaths.subscriptionDetailPath(
                                                    buckets[bucketIndex]
                                                        .items[i]
                                                        .id,
                                                  ),
                                                ),
                                                onEdit: () => _navigate(
                                                  AppRoutePaths.subscriptionEditPath(
                                                    buckets[bucketIndex]
                                                        .items[i]
                                                        .id,
                                                  ),
                                                ),
                                                onLogAndAdvance: () =>
                                                    _handleLogAndAdvance(
                                                      buckets[bucketIndex]
                                                          .items[i],
                                                    ),
                                                onMarkPendingCancel: () =>
                                                    _handleStatusChange(
                                                      buckets[bucketIndex]
                                                          .items[i],
                                                      SubscriptionStatus
                                                          .pendingCancel,
                                                    ),
                                                onMarkCancelled: () =>
                                                    _handleStatusChange(
                                                      buckets[bucketIndex]
                                                          .items[i],
                                                      SubscriptionStatus
                                                          .cancelled,
                                                      offerUndo: true,
                                                    ),
                                                onMarkActive: () =>
                                                    _handleStatusChange(
                                                      buckets[bucketIndex]
                                                          .items[i],
                                                      SubscriptionStatus.active,
                                                    ),
                                                onAdvanceCycle: () =>
                                                    _handleAdvanceCycle(
                                                      buckets[bucketIndex]
                                                          .items[i],
                                                    ),
                                                onDelete: () => _handleDelete(
                                                  buckets[bucketIndex].items[i],
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  List<Subscription> _applyFilter(List<Subscription> all, DateTime todayUtc) {
    return all
        .where((sub) {
          return switch (_activeFilter) {
            SubscriptionFilterTab.all => true,
            SubscriptionFilterTab.trials =>
              sub.status != SubscriptionStatus.cancelled && sub.isTrial,
            SubscriptionFilterTab.dueSoon =>
              sub.status != SubscriptionStatus.cancelled &&
                  daysUntilEffectiveBilling(sub, todayUtc) <= 7,
            SubscriptionFilterTab.pendingCancel =>
              sub.status == SubscriptionStatus.pendingCancel,
            SubscriptionFilterTab.cancelled => sub.status == SubscriptionStatus.cancelled,
          };
        })
        .toList(growable: false);
  }

  List<_SubscriptionBucket> _groupIntoBuckets(
    List<Subscription> items,
    DateTime todayUtc,
    AppLocalizations l10n,
  ) {
    final dueToday = <Subscription>[];
    final next7Days = <Subscription>[];
    final thisMonth = <Subscription>[];
    final later = <Subscription>[];
    final cancelled = <Subscription>[];

    for (final sub in items) {
      if (sub.status == SubscriptionStatus.cancelled) {
        cancelled.add(sub);
        continue;
      }
      final daysUntil = daysUntilEffectiveBilling(sub, todayUtc);
      if (daysUntil <= 1) {
        dueToday.add(sub);
      } else if (daysUntil <= 7) {
        next7Days.add(sub);
      } else if (daysUntil <= 30) {
        thisMonth.add(sub);
      } else {
        later.add(sub);
      }
    }

    int compareSubs(Subscription a, Subscription b) {
      final byDate = effectiveBillingDateUtc(a).compareTo(effectiveBillingDateUtc(b));
      if (byDate != 0) return byDate;
      return a.name.compareTo(b.name);
    }

    dueToday.sort(compareSubs);
    next7Days.sort(compareSubs);
    thisMonth.sort(compareSubs);
    later.sort(compareSubs);
    cancelled.sort(compareSubs);

    return [
      if (dueToday.isNotEmpty)
        _SubscriptionBucket(
          title: l10n.subsBucketDueToday,
          icon: CoinPouchIcons.subscriptionAlert,
          tone: StatusBadgeTone.danger,
          items: dueToday,
        ),
      if (next7Days.isNotEmpty)
        _SubscriptionBucket(
          title: l10n.subsBucketNext7Days,
          icon: CoinPouchIcons.subscriptionCalendar,
          tone: StatusBadgeTone.warning,
          items: next7Days,
        ),
      if (thisMonth.isNotEmpty)
        _SubscriptionBucket(
          title: l10n.subsBucketThisMonth,
          icon: CoinPouchIcons.subscriptionCalendar,
          tone: StatusBadgeTone.info,
          items: thisMonth,
        ),
      if (later.isNotEmpty)
        _SubscriptionBucket(
          title: l10n.subsBucketLater,
          icon: CoinPouchIcons.subscription,
          tone: StatusBadgeTone.neutral,
          items: later,
        ),
      if (cancelled.isNotEmpty)
        _SubscriptionBucket(
          title: l10n.subsBucketCancelled,
          icon: CoinPouchIcons.close,
          tone: StatusBadgeTone.neutral,
          items: cancelled,
        ),
    ];
  }
}

class _SubscriptionBucket {
  const _SubscriptionBucket({
    required this.title,
    required this.icon,
    required this.tone,
    required this.items,
  });

  final String title;
  final IconData icon;
  final StatusBadgeTone tone;
  final List<Subscription> items;
}

class _SpendHealthBannerCard extends StatelessWidget {
  const _SpendHealthBannerCard({
    required this.viewMode,
    required this.onViewModeChanged,
    required this.monthlyTotal,
    required this.annualTotal,
    required this.activeCount,
    required this.trialCount,
    required this.potentialMonthlySavings,
    required this.fixedSubscriptionShareBps,
    required this.onTapSavings,
  });

  final SubscriptionBillingViewMode viewMode;
  final ValueChanged<SubscriptionBillingViewMode> onViewModeChanged;
  final Money monthlyTotal;
  final Money annualTotal;
  final int activeCount;
  final int trialCount;
  final Money potentialMonthlySavings;
  final int fixedSubscriptionShareBps;
  final VoidCallback onTapSavings;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final heroTokens = theme.heroTokens;
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';

    final isMonthly = viewMode == SubscriptionBillingViewMode.monthly;
    final primaryLabel = isMonthly ? l10n.subsMonthlySpendLabel : l10n.subsAnnualSpendLabel;
    final primaryMoney = isMonthly ? monthlyTotal : annualTotal;
    final secondaryMoney = isMonthly ? annualTotal : monthlyTotal;
    final secondaryLabel = isMonthly ? l10n.subsViewAnnual : l10n.subsViewMonthly;
    final sharePercentText = formatShareBpsWithoutSymbol(fixedSubscriptionShareBps);
    final isLargeText = MediaQuery.textScalerOf(context).scale(14) >= 21;

    return GradientHeroCard(
      key: const ValueKey('subs_spend_health_banner'),
      variant: GradientHeroVariant.subscription,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: CoinPouchSpacing.sm,
            runSpacing: CoinPouchSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                primaryLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: heroTokens.onHeroSecondary,
                ),
              ),
              SizedBox(
                width: isLargeText ? 200 : 148,
                child: AnimatedPillToggle<SubscriptionBillingViewMode>(
                  key: const ValueKey('subs_billing_mode_toggle'),
                  style: AnimatedPillStyle.glassOnHero,
                  compact: true,
                  height: 36,
                  enableHaptic: true,
                  selected: viewMode,
                  onChanged: onViewModeChanged,
                  options: [
                    AnimatedPillOption<SubscriptionBillingViewMode>(
                      key: const ValueKey('subs_billing_mode_monthly'),
                      value: SubscriptionBillingViewMode.monthly,
                      label: l10n.subsViewMonthly,
                    ),
                    AnimatedPillOption<SubscriptionBillingViewMode>(
                      key: const ValueKey('subs_billing_mode_annual'),
                      value: SubscriptionBillingViewMode.annual,
                      label: l10n.subsViewAnnual,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: CoinPouchSpacing.sm),
          AnimatedMoneyText(
            primaryMoney,
            key: const ValueKey('subs_hero_total'),
            curve: CoinPouchMotion.fluidSpring,
            style: CoinPouchTypography.heroMoney(
              context,
              color: heroTokens.onHeroPrimary,
            ),
            scaleDown: true,
          ),
          const SizedBox(height: CoinPouchSpacing.xxs),
          Row(
            children: [
              Text(
                '≈ ',
                style: theme.textTheme.bodyMedium?.tabular.copyWith(
                  color: heroTokens.onHeroSecondary,
                ),
              ),
              Flexible(
                child: AnimatedMoneyText(
                  secondaryMoney,
                  curve: CoinPouchMotion.fluidSpring,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: heroTokens.onHeroSecondary,
                  ),
                  suffix: ' · $secondaryLabel',
                ),
              ),
            ],
          ),
          const SizedBox(height: CoinPouchSpacing.md),
          HeroMetricPill(
            key: const ValueKey('subs_ledger_share_pill'),
            leadingIcon: CoinPouchIcons.chartPie,
            label: l10n.ledgerFilterSubscription,
            valueText: l10n.subLedgerSpendRatioPill(sharePercentText),
          ),
          const SizedBox(height: CoinPouchSpacing.sm),
          Wrap(
            spacing: CoinPouchSpacing.xs,
            runSpacing: CoinPouchSpacing.xs,
            children: [
              _HeroInlinePill(
                icon: CoinPouchIcons.subscription,
                label: l10n.subsActiveCount(activeCount),
              ),
              if (trialCount > 0)
                _HeroInlinePill(
                  icon: CoinPouchIcons.subscriptionCalendar,
                  label: l10n.subsTrialCount(trialCount),
                ),
              if (potentialMonthlySavings.isPositive)
                _HeroInlinePill(
                  icon: CoinPouchIcons.piggyBank,
                  label: l10n.subsPotentialSavings(
                    potentialMonthlySavings.format(locale: locale),
                  ),
                  accentIconColor: heroTokens.progressSafe,
                  onTap: onTapSavings,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroInlinePill extends StatelessWidget {
  const _HeroInlinePill({
    required this.icon,
    required this.label,
    this.accentIconColor,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final Color? accentIconColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heroTokens = theme.heroTokens;
    const radius = CoinPouchRadius.badgeBorderRadius;

    Widget content = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: CoinPouchSpacing.sm,
        vertical: 6,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Icon(
              icon,
              size: 14,
              color: accentIconColor ?? heroTokens.onHeroSecondary,
            ),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              style: theme.textTheme.labelMedium?.tabular.copyWith(
                color: heroTokens.onHeroPrimary,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );

    if (onTap != null) {
      content = Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          splashColor: heroTokens.onHeroPrimary.withValues(alpha: 0.14),
          child: content,
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: heroTokens.pillBackground,
        borderRadius: radius,
        border: Border.all(color: heroTokens.pillBorder),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: content,
      ),
    );
  }
}

class _FilterChipStrip extends StatelessWidget {
  const _FilterChipStrip({
    required this.activeFilter,
    required this.counts,
    required this.onSelect,
  });

  final SubscriptionFilterTab activeFilter;
  final Map<SubscriptionFilterTab, int> counts;
  final ValueChanged<SubscriptionFilterTab> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final glassTokens = theme.glassTokens;
    final highContrast = MediaQuery.highContrastOf(context);
    final items = [
      (SubscriptionFilterTab.all, l10n.commonAll),
      (SubscriptionFilterTab.trials, l10n.statusSubTrial),
      (SubscriptionFilterTab.dueSoon, l10n.subsFilterDueSoon),
      (SubscriptionFilterTab.pendingCancel, l10n.statusSubPendingCancel),
      (SubscriptionFilterTab.cancelled, l10n.statusSubCancelled),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: CoinPouchSpacing.xs),
            ChoiceChip(
              key: ValueKey('subs_filter_${items[i].$1.name}'),
              selected: activeFilter == items[i].$1,
              onSelected: (_) => onSelect(items[i].$1),
              backgroundColor: highContrast
                  ? colorScheme.surfaceContainerLow
                  : glassTokens.cardGlassFill,
              selectedColor: highContrast
                  ? colorScheme.primaryContainer
                  : colorScheme.primary.withValues(alpha: 0.18),
              side: BorderSide(
                color: activeFilter == items[i].$1
                    ? colorScheme.primary.withValues(alpha: highContrast ? 1.0 : 0.45)
                    : (highContrast
                          ? colorScheme.outlineVariant
                          : glassTokens.cardGlassBorderTop.withValues(alpha: 0.72)),
              ),
              shape: const StadiumBorder(),
              label: Text(
                '${items[i].$2} (${counts[items[i].$1] ?? 0})',
                style: theme.textTheme.labelLarge?.tabular,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SubscriptionTimelineCard extends StatelessWidget {
  const _SubscriptionTimelineCard({
    super.key,
    required this.subscription,
    required this.todayUtc,
    required this.scheduler,
    required this.viewMode,
    required this.isLoggingToLedger,
    required this.onTap,
    required this.onEdit,
    required this.onLogAndAdvance,
    required this.onMarkPendingCancel,
    required this.onMarkCancelled,
    required this.onMarkActive,
    required this.onAdvanceCycle,
    required this.onDelete,
  });

  final Subscription subscription;
  final DateTime todayUtc;
  final RenewalScheduler scheduler;
  final SubscriptionBillingViewMode viewMode;
  final bool isLoggingToLedger;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onLogAndAdvance;
  final VoidCallback onMarkPendingCancel;
  final VoidCallback onMarkCancelled;
  final VoidCallback onMarkActive;
  final VoidCallback onAdvanceCycle;
  final Future<bool> Function() onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isCancelled = subscription.status == SubscriptionStatus.cancelled;
    final daysUntil = daysUntilEffectiveBilling(subscription, todayUtc);
    final effectiveDate = effectiveBillingDateUtc(subscription);
    final isUrgent = !isCancelled && (daysUntil <= 7 || subscription.isTrial);
    final canLogToLedger = !isCancelled && subscription.amount.isPositive;

    final cycleText = billingCycleLabel(
      subscription.billingCycle,
      l10n,
      customDays: subscription.customCycleDays,
    );
    final channelText = billingChannelLabel(subscription.providerChannel, l10n);
    final offsetsSummary = formatRemindOffsets(subscription.remindDays, l10n);

    final isLargeText = MediaQuery.textScalerOf(context).scale(16) >= 24;

    final card = ElevatedSurfaceCard(
      enableRefraction: false,
      onTap: onTap,
      padding: const EdgeInsets.all(CoinPouchSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Opacity(
                opacity: isCancelled ? 0.5 : 1.0,
                child: CategorySquircle.byKey(
                  categoryKey: subscription.category.dbValue,
                  size: CategorySquircleSize.picker,
                ),
              ),
              const SizedBox(width: CoinPouchSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      subscription.name,
                      style: theme.textTheme.titleMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${formatCalendarDate(effectiveDate)} · $channelText',
                      style: theme.textTheme.bodySmall?.tabular,
                      maxLines: isLargeText ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (!isLargeText) ...[
                const SizedBox(width: CoinPouchSpacing.xs),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    MoneyText(
                      subscription.amount,
                      style: CoinPouchTypography.ledgerMoney(context),
                      textAlign: TextAlign.end,
                    ),
                    Text(
                      cycleText,
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ],
              PopupMenuButton<_CardMenuAction>(
                tooltip: l10n.actionMore,
                onSelected: (action) {
                  switch (action) {
                    case _CardMenuAction.logAndAdvance:
                      onLogAndAdvance();
                    case _CardMenuAction.pendingCancel:
                      onMarkPendingCancel();
                    case _CardMenuAction.cancel:
                      onMarkCancelled();
                    case _CardMenuAction.activate:
                      onMarkActive();
                    case _CardMenuAction.advanceCycle:
                      onAdvanceCycle();
                    case _CardMenuAction.edit:
                      onEdit();
                    case _CardMenuAction.delete:
                      // ignore: discarded_futures
                      onDelete();
                  }
                },
                itemBuilder: (context) => [
                  if (canLogToLedger)
                    PopupMenuItem(
                      value: _CardMenuAction.logAndAdvance,
                      child: Text(l10n.subLedgerLogAndAdvance),
                    ),
                  if (!isCancelled)
                    PopupMenuItem(
                      value: _CardMenuAction.advanceCycle,
                      child: Text(l10n.subLedgerAdvanceOnly),
                    ),
                  if (subscription.status == SubscriptionStatus.active)
                    PopupMenuItem(
                      value: _CardMenuAction.pendingCancel,
                      child: Text(l10n.subsMarkPendingCancel),
                    ),
                  if (subscription.status != SubscriptionStatus.cancelled)
                    PopupMenuItem(
                      value: _CardMenuAction.cancel,
                      child: Text(l10n.subsMarkCancelled),
                    ),
                  if (subscription.status != SubscriptionStatus.active)
                    PopupMenuItem(
                      value: _CardMenuAction.activate,
                      child: Text(l10n.statusSubActive),
                    ),
                  PopupMenuItem(
                    value: _CardMenuAction.edit,
                    child: Text(l10n.actionEdit),
                  ),
                  PopupMenuItem(
                    value: _CardMenuAction.delete,
                    child: Text(
                      l10n.actionDelete,
                      style: TextStyle(color: colorScheme.error),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (isLargeText) ...[
            const SizedBox(height: CoinPouchSpacing.xs),
            Wrap(
              spacing: CoinPouchSpacing.xs,
              runSpacing: CoinPouchSpacing.xxs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                MoneyText(
                  subscription.amount,
                  style: CoinPouchTypography.ledgerMoney(context),
                ),
                Text(
                  cycleText,
                  style: theme.textTheme.labelSmall,
                ),
              ],
            ),
          ],
          const SizedBox(height: CoinPouchSpacing.xs),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!isCancelled)
                StatusBadge.subscriptionCountdown(daysUntil, l10n)
              else
                StatusBadge.subscriptionStatus(SubscriptionStatus.cancelled, l10n),
              if (subscription.isTrial && !isCancelled)
                StatusBadge.trial(l10n, urgent: daysUntil <= 1),
              if (subscription.status == SubscriptionStatus.pendingCancel)
                StatusBadge.subscriptionStatus(SubscriptionStatus.pendingCancel, l10n),
              if (!isCancelled && offsetsSummary.isNotEmpty)
                StatusBadge(
                  label: offsetsSummary,
                  icon: CoinPouchIcons.subscriptionAlert,
                  tone: StatusBadgeTone.neutral,
                  compact: true,
                ),
            ],
          ),
          if (subscription.cancelGuideNote.trim().isNotEmpty) ...[
            const SizedBox(height: CoinPouchSpacing.sm),
            CancelGuideCallout(
              note: subscription.cancelGuideNote.trim(),
              maxLines: 2,
            ),
          ],
          if (canLogToLedger || isUrgent || subscription.status == SubscriptionStatus.pendingCancel) ...[
            const SizedBox(height: CoinPouchSpacing.sm),
            Wrap(
              spacing: CoinPouchSpacing.xs,
              runSpacing: CoinPouchSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (canLogToLedger)
                  FilledButton.tonalIcon(
                    key: ValueKey('sub_log_and_advance_${subscription.id}'),
                    onPressed: isLoggingToLedger ? null : onLogAndAdvance,
                    icon: isLoggingToLedger
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(
                            CoinPouchIcons.check,
                            size: CoinPouchIconSize.sm,
                          ),
                    label: Text(l10n.subLedgerLogAndAdvance),
                  ),
                if (isUrgent || subscription.status == SubscriptionStatus.pendingCancel) ...[
                  if (subscription.status == SubscriptionStatus.active)
                    OutlinedButton(
                      onPressed: onMarkPendingCancel,
                      child: Text(l10n.subsMarkPendingCancel),
                    )
                  else
                    OutlinedButton(
                      onPressed: onMarkCancelled,
                      child: Text(l10n.subsMarkCancelled),
                    ),
                  TextButton(
                    onPressed: onAdvanceCycle,
                    child: Text(l10n.subsMarkRenewed),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );

    return Dismissible(
      key: ValueKey('dismiss_${subscription.id}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => onDelete(),
      background: Container(
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsets.symmetric(horizontal: CoinPouchSpacing.lg),
        decoration: BoxDecoration(
          color: colorScheme.errorContainer,
          borderRadius: CoinPouchRadius.cardBorderRadius,
        ),
        child: Icon(
          CoinPouchIcons.delete,
          color: colorScheme.onErrorContainer,
        ),
      ),
      child: card,
    );
  }
}

class _NotificationPermissionBanner extends StatelessWidget {
  const _NotificationPermissionBanner({
    required this.showOemTips,
    required this.onToggleOemTips,
    required this.onOpenSettings,
  });

  final bool showOemTips;
  final VoidCallback onToggleOemTips;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final semantic = theme.semanticColors;

    return ElevatedSurfaceCard(
      enableRefraction: false,
      backgroundColor: semantic.warningContainer.withValues(alpha: 0.50),
      borderColor: semantic.warningBorder.withValues(alpha: 0.55),
      shadows: const <BoxShadow>[],
      padding: const EdgeInsets.all(CoinPouchSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Icon(
                  CoinPouchIcons.subscriptionAlert,
                  color: semantic.onWarningContainer,
                ),
              ),
              const SizedBox(width: CoinPouchSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.permissionBannerTitle,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: semantic.onWarningContainer,
                      ),
                    ),
                    const SizedBox(height: CoinPouchSpacing.xxs),
                    Text(
                      l10n.permissionBannerBody,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: semantic.onWarningContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          AnimatedSize(
            duration: CoinPouchMotion.resolveDuration(
              context,
              _kFluidMotionDuration,
            ),
            curve: CoinPouchMotion.fluidSpring,
            alignment: Alignment.topCenter,
            child: showOemTips
                ? Padding(
                    padding: const EdgeInsets.only(top: CoinPouchSpacing.xs),
                    child: Text(
                      l10n.permissionOemTipsBody,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: semantic.onWarningContainer,
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          const SizedBox(height: CoinPouchSpacing.sm),
          Wrap(
            spacing: CoinPouchSpacing.xs,
            runSpacing: CoinPouchSpacing.xs,
            children: [
              FilledButton(
                onPressed: onOpenSettings,
                child: Text(l10n.permissionBannerAction),
              ),
              TextButton(
                onPressed: onToggleOemTips,
                child: Text(
                  l10n.permissionOemTipsTitle,
                  style: TextStyle(color: semantic.onWarningContainer),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReminderErrorBanner extends StatelessWidget {
  const _ReminderErrorBanner({required this.onResync});

  final VoidCallback onResync;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;

    return ElevatedSurfaceCard(
      enableRefraction: false,
      backgroundColor: colorScheme.errorContainer.withValues(alpha: 0.55),
      borderColor: colorScheme.error.withValues(alpha: 0.55),
      shadows: const <BoxShadow>[],
      padding: const EdgeInsets.all(CoinPouchSpacing.sm),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Icon(
              CoinPouchIcons.warning,
              color: colorScheme.onErrorContainer,
            ),
          ),
          const SizedBox(width: CoinPouchSpacing.xs),
          Expanded(
            child: Text(
              l10n.errorNotificationSchedule,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colorScheme.onErrorContainer,
              ),
            ),
          ),
          const SizedBox(width: CoinPouchSpacing.xs),
          TextButton(
            onPressed: onResync,
            child: Text(l10n.subsResyncReminders),
          ),
        ],
      ),
    );
  }
}

class _SubscriptionsLoadingView extends StatelessWidget {
  const _SubscriptionsLoadingView({required this.horizontalPadding});

  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final placeholder =
        Theme.of(context).colorScheme.surfaceContainerHighest.withValues(
          alpha: 0.50,
        );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: CoinPouchBreakpoints.tabletContentMaxWidth,
        ),
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            CoinPouchSpacing.md,
            horizontalPadding,
            CoinPouchSpacing.bottomNavClearance,
          ),
          children: [
            Container(
              height: 128,
              decoration: BoxDecoration(
                color: placeholder,
                borderRadius: CoinPouchRadius.cardBorderRadius,
              ),
            ),
            const SizedBox(height: CoinPouchSpacing.md),
            for (var i = 0; i < 4; i++) ...[
              if (i > 0) const SizedBox(height: CoinPouchSpacing.sm),
              Container(
                height: 104,
                decoration: BoxDecoration(
                  color: placeholder,
                  borderRadius: CoinPouchRadius.cardBorderRadius,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SubscriptionsErrorView extends StatelessWidget {
  const _SubscriptionsErrorView({
    required this.horizontalPadding,
    required this.onRetry,
  });

  final double horizontalPadding;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: EdgeInsets.all(horizontalPadding),
        child: ElevatedSurfaceCard(
          backgroundColor: colorScheme.errorContainer.withValues(alpha: 0.55),
          borderColor: colorScheme.error.withValues(alpha: 0.55),
          shadows: const <BoxShadow>[],
          padding: const EdgeInsets.all(CoinPouchSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.errorDatabaseLoad,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: colorScheme.onErrorContainer,
                ),
              ),
              const SizedBox(height: CoinPouchSpacing.md),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: CoinPouchIconSize.sm),
                label: Text(l10n.actionRetry),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
