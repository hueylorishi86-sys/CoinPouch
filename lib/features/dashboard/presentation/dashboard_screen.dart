import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/app_localizations.dart';
import '../../../app/l10n/l10n_extensions.dart';
import '../../../app/platform/app_permissions_channel.dart';
import '../../../app/router/app_router.dart';
import '../../../app/theme/coinpouch_theme.dart';
import '../../../core/domain/domain.dart';
import '../../../core/money/exchange_rate_repository.dart';
import '../../../core/money/money.dart';
import '../../../core/notifications/local_notification_scheduler.dart';
import '../../../core/widgets/widgets.dart';
import '../../claims/data/claims_providers.dart';
import '../../ledger/data/ledger_providers.dart';
import '../../ledger/data/monthly_goals_provider.dart';
import '../../ledger/data/v3_insights_providers.dart';
import '../../ledger/domain/ledger_analytics_service.dart';
import '../../ledger/domain/ledger_subscription_bridge.dart';
import '../../ledger/presentation/ledger_screen.dart'
    show ledgerRequestedViewProvider;
import '../../piggy_bank/piggy_bank.dart';
import '../../settings/presentation/settings_providers.dart'
    show appLockControllerProvider;
import '../../settlements/settlements.dart';
import '../../subscriptions/data/subscription_providers.dart';
import 'dashboard_providers.dart';
import 'quick_capture_sheet.dart';
import 'thermal_receipt_sheet.dart';

/// Generous bottom scroll clearance (`>= 96dp`) so Dashboard cards and quick
/// actions stay clear of the floating transparent glass Navigation Dock.
const double _dashboardBottomClearance = 116;

/// Unified CoinPouch V2 Overview screen (`/dashboard`,
/// `docs/UI_V2_UPGRADE_SPEC.md` §2.2).
///
/// Always unifies **Personal Bookkeeping + Reimbursement Claims + Subscriptions**
/// on one scannable canvas regardless of Tab 2's active [WorkMode].
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({
    super.key,
    this.onNavigate,
    this.onOpenQuickEntry,
    this.onOpenBudgetSheet,
    this.onSwitchWorkMode,
  });

  /// Optional navigation override; defaults to GoRouter when omitted.
  final void Function(String location, {bool push})? onNavigate;

  /// Optional callback to open the Quick-Entry Bookkeeping Calculator Sheet.
  /// Falls back to switching into Ledger mode / `/ledger` when omitted.
  final VoidCallback? onOpenQuickEntry;

  /// Optional callback to open the Monthly Budget Sheet.
  /// Falls back to navigating to `/ledger` when omitted.
  final VoidCallback? onOpenBudgetSheet;

  /// Optional callback to switch Tab 2 workspace mode (`WorkMode.ledger` or
  /// `WorkMode.claims`) cleanly from Dashboard shortcuts.
  final ValueChanged<WorkMode>? onSwitchWorkMode;

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen>
    with AutomaticKeepAliveClientMixin<DashboardScreen> {
  final ScrollController _scrollController = ScrollController();
  DashboardV2Summary? _lastSummary;
  CoinPouchShieldSummary? _lastShieldSummary;
  MonthlyGoalsSummary? _lastGoalsSummary;
  bool _isBatchSyncing = false;
  final Set<String> _syncingSubscriptionIds = <String>{};
  int _monthSlideDirection = 1;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _navigate(BuildContext context, String location, {bool push = false}) {
    if (widget.onNavigate != null) {
      widget.onNavigate!(location, push: push);
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router == null) {
      return;
    }
    if (push) {
      // ignore: discarded_futures
      router.push(location);
    } else {
      router.go(location);
    }
  }

  void _openQuickEntry(BuildContext context) {
    if (widget.onOpenQuickEntry != null) {
      widget.onOpenQuickEntry!();
      return;
    }
    if (widget.onSwitchWorkMode != null) {
      widget.onSwitchWorkMode!(WorkMode.ledger);
      return;
    }
    _navigate(context, '/ledger');
  }

  void _openBudgetSheet(BuildContext context) {
    if (widget.onOpenBudgetSheet != null) {
      widget.onOpenBudgetSheet!();
      return;
    }
    _navigate(context, '/ledger');
  }

  void _openClaimsMode(BuildContext context, {String? filter}) {
    if (widget.onSwitchWorkMode != null) {
      widget.onSwitchWorkMode!(WorkMode.claims);
      return;
    }
    final route = filter == null
        ? AppRoutePaths.claims
        : '${AppRoutePaths.claims}?filter=$filter';
    _navigate(context, route);
  }

  void _openLedgerMode(BuildContext context, {String? view}) {
    if (view != null) {
      try {
        ref.read(ledgerRequestedViewProvider.notifier).request(view);
      } catch (_) {
        // Standalone test without ProviderScope; route query parameter still applies.
      }
    }
    if (view == null && widget.onSwitchWorkMode != null) {
      widget.onSwitchWorkMode!(WorkMode.ledger);
      return;
    }
    final route = view == null ? '/ledger' : '/ledger?view=$view';
    _navigate(context, route);
  }

  Future<void> _openNotificationSettings(BuildContext context) async {
    Future<void> perform() async {
      var requestedViaController = false;
      try {
        final snapshot = await ref
            .read(appPermissionsControllerProvider.notifier)
            .request(AppPermissionType.notifications);
        requestedViaController = true;
        if (!snapshot.exactAlarmGranted) {
          await ref
              .read(appPermissionsControllerProvider.notifier)
              .request(AppPermissionType.exactAlarm);
        }
      } catch (_) {
        requestedViaController = false;
      }

      try {
        final scheduler = ref.read(notificationSchedulerProvider);
        if (!requestedViaController) {
          await scheduler.requestPermissions();
        }
        if (scheduler is LocalNotificationScheduler) {
          await scheduler.openAppNotificationSettings();
        }
      } on UnimplementedError {
        if (context.mounted && !requestedViaController) {
          _navigate(context, AppRoutePaths.settings);
        }
      } catch (_) {
        if (context.mounted && !requestedViaController) {
          _navigate(context, AppRoutePaths.settings);
        }
      }

      try {
        ref.invalidate(dashboardExactAlarmPermissionProvider);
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

  Future<void> _reconcileRemindersSafely(DateTime nowUtc) async {
    try {
      final scheduler = ref.read(notificationSchedulerProvider);
      final local = nowUtc.toLocal();
      await scheduler.reconcileAllReminders(
        nowLocal: LocalWallTime(
          year: local.year,
          month: local.month,
          day: local.day,
          hour: local.hour,
          minute: local.minute,
        ),
        todayUtc: toUtcCalendarDate(nowUtc),
      );
    } catch (_) {
      // Best-effort offline reminder sync; never block ledger sync feedback.
    }
  }

  Future<void> _syncAllDueSubscriptions(
    BuildContext context,
    DashboardV2Summary summary,
  ) async {
    if (_isBatchSyncing || summary.pendingDueSubscriptions.isEmpty) {
      return;
    }
    final l10n = context.l10n;
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';

    setState(() => _isBatchSyncing = true);
    try {
      final nowUtc = ref.read(dashboardClockProvider)().toUtc();
      final bridge = ref.read(ledgerSubscriptionBridgeProvider);
      final result = await bridge.syncAllDueSubscriptions(
        todayUtc: summary.todayUtc,
        baseCurrency: summary.displayCurrency,
        nowUtc: nowUtc,
      );
      await _reconcileRemindersSafely(nowUtc);

      if (!context.mounted) {
        return;
      }
      final message = result.newlyLoggedCount > 0
          ? l10n.subLedgerLoggedToast(
              result.totalConvertedLogged.format(locale: locale),
            )
          : l10n.subLedgerAlreadyLogged;
      showCoinPouchSnackBar(
        context,
        message: message,
        action: SnackBarAction(
          label: l10n.subLedgerViewInLedger,
          onPressed: () => _openLedgerMode(context),
        ),
      );
    } catch (_) {
      if (!context.mounted) {
        return;
      }
      showCoinPouchSnackBar(context, message: l10n.errorUnexpected);
    } finally {
      if (mounted) {
        setState(() => _isBatchSyncing = false);
      }
    }
  }

  Future<void> _syncSingleSubscription(
    BuildContext context,
    DashboardV2Summary summary,
    String subscriptionId,
  ) async {
    if (_syncingSubscriptionIds.contains(subscriptionId)) {
      return;
    }
    final l10n = context.l10n;
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';

    setState(() => _syncingSubscriptionIds.add(subscriptionId));
    try {
      final nowUtc = ref.read(dashboardClockProvider)().toUtc();
      final bridge = ref.read(ledgerSubscriptionBridgeProvider);
      final result = await bridge.advanceAndLogSubscriptionBilling(
        subscriptionId: subscriptionId,
        baseCurrency: summary.displayCurrency,
        nowUtc: nowUtc,
      );
      await _reconcileRemindersSafely(nowUtc);

      if (!context.mounted) {
        return;
      }
      final message = result.wasAlreadyLogged
          ? l10n.subLedgerAlreadyLogged
          : l10n.subLedgerLoggedToast(
              result.ledgerTransaction.convertedAmount.format(locale: locale),
            );
      showCoinPouchSnackBar(
        context,
        message: message,
        action: SnackBarAction(
          label: l10n.subLedgerViewInLedger,
          onPressed: () => _openLedgerMode(context),
        ),
      );
    } catch (_) {
      if (!context.mounted) {
        return;
      }
      showCoinPouchSnackBar(context, message: l10n.errorUnexpected);
    } finally {
      if (mounted) {
        setState(() => _syncingSubscriptionIds.remove(subscriptionId));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = context.l10n;
    final summaryAsync = ref.watch(dashboardV2SummaryProvider);
    if (summaryAsync.value != null) {
      _lastSummary = summaryAsync.value;
    }
    final exactAlarmAsync = ref.watch(dashboardExactAlarmPermissionProvider);
    AppPermissionSnapshot? permSnapshot;
    try {
      permSnapshot = ref.watch(appPermissionsControllerProvider);
    } catch (_) {
      permSnapshot = null;
    }
    final liveShieldSummary = ref.watch(currentMonthShieldSummaryProvider).value;
    if (liveShieldSummary != null) {
      _lastShieldSummary = liveShieldSummary;
    }
    final shieldSummary = liveShieldSummary ?? _lastShieldSummary;
    MonthlyGoalsSummary? liveGoalsSummary;
    try {
      liveGoalsSummary = ref.watch(currentMonthGoalsSummaryProvider).value;
    } catch (_) {
      liveGoalsSummary = null;
    }
    if (liveGoalsSummary != null) {
      _lastGoalsSummary = liveGoalsSummary;
    }
    final goalsSummary = liveGoalsSummary ?? _lastGoalsSummary;
    final piggyOverview =
        ref.watch(piggyBankOverviewProvider).value ?? PiggyBankOverview.empty;
    final baseCurrency = CurrencyRegistry.of(
      ref.watch(dashboardBaseCurrencyProvider),
    ).code;
    final exchangeRates =
        ref.watch(dashboardExchangeRatesProvider(baseCurrency)).value ??
        const <String, ExchangeRate>{};

    return Scaffold(
      appBar: BrandAppBar(
        shieldLitCount:
            goalsSummary?.completedCount ?? shieldSummary?.unlockedBadgeCount,
        shieldTotalCount:
            goalsSummary?.totalCount ?? shieldSummary?.badges.length,
        shieldPillKey: const ValueKey('dashboard_shield_pill'),
        extraActions: [
          IconButton(
            key: const ValueKey('dashboard_header_quick_add'),
            tooltip: l10n.claimsQuickCaptureAction,
            icon: const Icon(Icons.add_circle_outline_rounded),
            onPressed: () {
              CoinPouchHaptics.lightTap();
              // ignore: discarded_futures
              showQuickCaptureSheet(
                context,
                onOpenQuickEntry: () => _openQuickEntry(context),
                onNavigate: widget.onNavigate == null
                    ? null
                    : (loc) {
                        final isShellRoute =
                            loc == AppRoutePaths.claims ||
                            loc.startsWith('${AppRoutePaths.claims}?') ||
                            loc == AppRoutePaths.workspace ||
                            loc.startsWith('${AppRoutePaths.workspace}?') ||
                            loc == AppRoutePaths.ledger ||
                            loc.startsWith('${AppRoutePaths.ledger}?');
                        _navigate(context, loc, push: !isShellRoute);
                      },
              );
            },
          ),
        ],
        onShieldPressed: () {
          CoinPouchHaptics.lightTap();
          _navigate(context, AppRoutePaths.shield, push: true);
        },
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPadding = constraints.maxWidth >= CoinPouchBreakpoints.compactMax
                ? CoinPouchSpacing.xl
                : CoinPouchSpacing.md;

            if (summaryAsync.hasError && _lastSummary == null) {
              return _DashboardErrorBody(
                horizontalPadding: horizontalPadding,
                onRetry: () {
                  final month = ref.read(dashboardSelectedMonthProvider);
                  ref.invalidate(ledgerMonthTransactionsProvider(month));
                  ref.invalidate(ledgerMonthSummaryProvider(month));
                  ref.invalidate(pendingDueSubscriptionsProvider);
                  ref.invalidate(projectsStreamProvider);
                  ref.invalidate(subscriptionsStreamProvider);
                  ref.invalidate(settlementsStreamProvider);
                  ref.invalidate(dashboardV2SummaryProvider);
                },
              );
            }

            final summary = summaryAsync.value ?? _lastSummary;
            if (summary == null) {
              return _DashboardLoadingBody(
                horizontalPadding: horizontalPadding,
              );
            }

            final exactAlarmDenied =
                exactAlarmAsync.value == false ||
                (permSnapshot != null &&
                    permSnapshot.isLoaded &&
                    !permSnapshot.exactAlarmGranted &&
                    exactAlarmAsync.value != true);
            final showPermissionBanner =
                summary.hasActiveSubscriptions && exactAlarmDenied;

            return _DashboardV2ContentBody(
              scrollController: _scrollController,
              summary: summary,
              shieldSummary: shieldSummary,
              goalsSummary: goalsSummary,
              piggyOverview: piggyOverview,
              exchangeRates: exchangeRates,
              monthSlideDirection: _monthSlideDirection,
              showPermissionBanner: showPermissionBanner,
              horizontalPadding: horizontalPadding,
              isBatchSyncing: _isBatchSyncing,
              syncingSubscriptionIds: _syncingSubscriptionIds,
              onPreviousMonth: () {
                CoinPouchHaptics.selection();
                setState(() => _monthSlideDirection = -1);
                ref.read(dashboardSelectedMonthProvider.notifier).previousMonth();
              },
              onNextMonth: () {
                CoinPouchHaptics.selection();
                setState(() => _monthSlideDirection = 1);
                ref.read(dashboardSelectedMonthProvider.notifier).nextMonth();
              },
              onOpenQuickEntry: () => _openQuickEntry(context),
              onOpenBudgetSheet: () => _openBudgetSheet(context),
              onOpenClaimsMode: () => _openClaimsMode(context, filter: 'unreimbursed'),
              onOpenSettlements: () {
                CoinPouchHaptics.lightTap();
                _openClaimsMode(context);
              },
              onOpenLedgerMode: () => _openLedgerMode(context),
              onOpenLedgerCharts: () => _openLedgerMode(context, view: 'charts'),
              onOpenFlowCalendar: () {
                CoinPouchHaptics.lightTap();
                _openLedgerMode(context, view: 'calendar');
              },
              onOpenPiggyBank: () {
                CoinPouchHaptics.lightTap();
                _navigate(context, AppRoutePaths.piggyBank, push: true);
              },
              onOpenShield: () {
                CoinPouchHaptics.lightTap();
                _navigate(context, AppRoutePaths.shield, push: true);
              },
              onOpenReceiptSheet: (snapshot) {
                CoinPouchHaptics.lightTap();
                // ignore: discarded_futures
                showThermalReceiptSheet(context, snapshot: snapshot);
              },
              onSyncAllDue: () => _syncAllDueSubscriptions(context, summary),
              onSyncSingleSub: (subId) =>
                  _syncSingleSubscription(context, summary, subId),
              onNavigate: (loc, {bool push = false}) =>
                  _navigate(context, loc, push: push),
              onFixPermissions: () => _openNotificationSettings(context),
            );
          },
        ),
      ),
    );
  }
}

class _DashboardV2ContentBody extends StatelessWidget {
  const _DashboardV2ContentBody({
    required this.scrollController,
    required this.summary,
    required this.shieldSummary,
    required this.goalsSummary,
    required this.piggyOverview,
    required this.exchangeRates,
    required this.monthSlideDirection,
    required this.showPermissionBanner,
    required this.horizontalPadding,
    required this.isBatchSyncing,
    required this.syncingSubscriptionIds,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onOpenQuickEntry,
    required this.onOpenBudgetSheet,
    required this.onOpenClaimsMode,
    required this.onOpenSettlements,
    required this.onOpenLedgerMode,
    required this.onOpenLedgerCharts,
    required this.onOpenFlowCalendar,
    required this.onOpenPiggyBank,
    required this.onOpenShield,
    required this.onOpenReceiptSheet,
    required this.onSyncAllDue,
    required this.onSyncSingleSub,
    required this.onNavigate,
    required this.onFixPermissions,
  });

  final ScrollController scrollController;
  final DashboardV2Summary summary;
  final CoinPouchShieldSummary? shieldSummary;
  final MonthlyGoalsSummary? goalsSummary;
  final PiggyBankOverview piggyOverview;
  final Map<String, ExchangeRate> exchangeRates;
  final int monthSlideDirection;
  final bool showPermissionBanner;
  final double horizontalPadding;
  final bool isBatchSyncing;
  final Set<String> syncingSubscriptionIds;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final VoidCallback onOpenQuickEntry;
  final VoidCallback onOpenBudgetSheet;
  final VoidCallback onOpenClaimsMode;
  final VoidCallback onOpenSettlements;
  final VoidCallback onOpenLedgerMode;
  final VoidCallback onOpenLedgerCharts;
  final VoidCallback onOpenFlowCalendar;
  final VoidCallback onOpenPiggyBank;
  final VoidCallback onOpenShield;
  final ValueChanged<ThermalReceiptSnapshot> onOpenReceiptSheet;
  final VoidCallback onSyncAllDue;
  final ValueChanged<String> onSyncSingleSub;
  final void Function(String location, {bool push}) onNavigate;
  final VoidCallback onFixPermissions;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';

    String? multiCurrencyFootnote;
    final currencyEntries = summary.pendingClaimsByCurrency.entries.toList(growable: false);
    if (currencyEntries.length > 1 ||
        (currencyEntries.length == 1 && currencyEntries.first.key != summary.displayCurrency)) {
      final breakdown = currencyEntries
          .map((e) => e.value.format(locale: locale, showCode: true))
          .join(' · ');
      multiCurrencyFootnote = l10n.commonIncludesCurrencies(breakdown);
    }

    final pendingDueSubIds = summary.pendingDueSubscriptions
        .map((e) => e.subscription.id)
        .toSet();

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: CoinPouchBreakpoints.tabletContentMaxWidth,
        ),
        child: CustomScrollView(
          key: const PageStorageKey<String>('dashboard_scroll_view'),
          controller: scrollController,
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                CoinPouchSpacing.md,
                horizontalPadding,
                _dashboardBottomClearance,
              ),
              sliver: SliverList.list(
                children: [
                  StaggeredEntrance(
                    key: const ValueKey('dash_entrance_hero'),
                    index: 0,
                    child: _CashflowHeroSection(
                      summary: summary,
                      monthSlideDirection: monthSlideDirection,
                      onPreviousMonth: onPreviousMonth,
                      onNextMonth: onNextMonth,
                      onOpenBudgetSheet: onOpenBudgetSheet,
                      onOpenClaimsMode: onOpenClaimsMode,
                      onOpenFlowCalendar: onOpenFlowCalendar,
                    ),
                  ),
                  if (summary.pendingDueSubscriptions.isNotEmpty) ...[
                    const SizedBox(height: CoinPouchSpacing.sm),
                    _DueSubscriptionsSyncBanner(
                      charges: summary.pendingDueSubscriptions,
                      totalConverted: summary.pendingDueSubscriptionsTotal,
                      isSyncing: isBatchSyncing,
                      onSyncAll: onSyncAllDue,
                    ),
                  ],
                  const SizedBox(height: CoinPouchSpacing.sm),
                  StaggeredEntrance(
                    key: const ValueKey('dash_entrance_bento'),
                    index: 1,
                    child: _BentoOverviewMatrix(
                      summary: summary,
                      piggyOverview: piggyOverview,
                      shieldSummary: shieldSummary,
                      exchangeRates: exchangeRates,
                      multiCurrencyFootnote: multiCurrencyFootnote,
                      onTapSettlements: onOpenSettlements,
                      onTapSubscriptions: () =>
                          onNavigate('${AppRoutePaths.subscriptions}?filter=due30d'),
                      onTapPiggyBank: onOpenPiggyBank,
                      onTapShield: onOpenShield,
                      onTapReceipt: shieldSummary == null
                          ? null
                          : () => onOpenReceiptSheet(shieldSummary!.monthlyReceipt),
                    ),
                  ),
                  if (goalsSummary != null) ...[
                    const SizedBox(height: CoinPouchSpacing.sm),
                    StaggeredEntrance(
                      key: const ValueKey('dash_entrance_goals'),
                      index: 2,
                      child: _DashboardMonthlyGoalsCard(
                        key: const ValueKey('dashboard_monthly_goals_card'),
                        summary: goalsSummary!,
                        onTap: onOpenShield,
                      ),
                    ),
                  ],
                  if (showPermissionBanner) ...[
                    const SizedBox(height: CoinPouchSpacing.md),
                    _PermissionHealthBanner(onAction: onFixPermissions),
                  ],
                  if (!summary.hasAnyData) ...[
                    const SizedBox(height: CoinPouchSpacing.lg),
                    StaggeredEntrance(
                      key: const ValueKey('dash_entrance_empty'),
                      index: 2,
                      child: _FirstRunEmptyStateCard(
                        onLogFirstEntry: onOpenQuickEntry,
                        onScanReceipt: () => onNavigate(
                          buildReceiptCaptureRoute(mode: QuickCaptureMode.camera),
                          push: true,
                        ),
                        onAddSubscription: () => onNavigate(
                          AppRoutePaths.subscriptionNew,
                          push: true,
                        ),
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: CoinPouchSpacing.sm),
                    StaggeredEntrance(
                      key: const ValueKey('dash_entrance_analytics'),
                      index: 2,
                      child: _VisualAnalyticsStrip(
                        summary: summary,
                        onTapCharts: onOpenLedgerCharts,
                      ),
                    ),
                    const SizedBox(height: CoinPouchSpacing.lg),
                    SectionHeader(
                      title: l10n.dashboardUrgentHeader,
                      semanticsLabel: l10n.a11yUrgentCount(summary.urgentItems.length),
                      badge: summary.urgentItems.isNotEmpty
                          ? StatusBadge(
                              label: '${summary.urgentItems.length}',
                              icon: summary.urgentItems.any((e) => e.isDanger)
                                  ? Icons.notifications_active_rounded
                                  : Icons.schedule_rounded,
                              tone: summary.urgentItems.any((e) => e.isDanger)
                                  ? StatusBadgeTone.danger
                                  : StatusBadgeTone.warning,
                              compact: true,
                            )
                          : null,
                    ),
                    const SizedBox(height: CoinPouchSpacing.sm),
                    if (summary.urgentItems.isEmpty)
                      const _AllClearCard()
                    else
                      for (var i = 0; i < summary.urgentItems.length; i++) ...[
                        if (i > 0) const SizedBox(height: CoinPouchSpacing.sm),
                        _UrgentActionCard(
                          key: ValueKey(summary.urgentItems[i].key),
                          item: summary.urgentItems[i],
                          canQuickSyncSub:
                              summary.urgentItems[i].isSubscription &&
                              pendingDueSubIds.contains(summary.urgentItems[i].entityId),
                          isSyncingSub: syncingSubscriptionIds.contains(
                            summary.urgentItems[i].entityId,
                          ),
                          onQuickSyncSub: () =>
                              onSyncSingleSub(summary.urgentItems[i].entityId),
                          onNavigate: onNavigate,
                        ),
                      ],
                    const SizedBox(height: CoinPouchSpacing.lg),
                    _RecentActivityHeader(
                      onOpenLedgerMode: onOpenLedgerMode,
                    ),
                    const SizedBox(height: CoinPouchSpacing.xs),
                    _RecentActivityCard(
                      items: summary.recentActivity,
                      todayUtc: summary.todayUtc,
                      onTapLedger: onOpenLedgerMode,
                      onTapClaim: (projectId) => onNavigate(
                        AppRoutePaths.claimDetailPath(projectId),
                        push: true,
                      ),
                    ),
                  ],
                  const SizedBox(height: CoinPouchSpacing.xl),
                  SectionHeader(title: l10n.dashboardQuickActions),
                  const SizedBox(height: CoinPouchSpacing.sm),
                  _QuickActionsStrip(
                    onQuickEntry: onOpenQuickEntry,
                    onScanReceipt: () => onNavigate(
                      buildReceiptCaptureRoute(mode: QuickCaptureMode.camera),
                      push: true,
                    ),
                    onImportPdf: () => onNavigate(
                      buildReceiptCaptureRoute(mode: QuickCaptureMode.pdf),
                      push: true,
                    ),
                    onAddSubscription: () => onNavigate(
                      AppRoutePaths.subscriptionNew,
                      push: true,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 2×2 Balanced Transparent Liquid Glass Bento Matrix uniting:
/// - Row 1 Left: Reimburse & IOU (total receivable remaining + 3 compact rows)
/// - Row 1 Right: Upcoming 30-day Subscriptions
/// - Row 2 Left: Piggy Bank (multi-currency integer converted total)
/// - Row 2 Right: CoinPouch Shield (total rescued + badge progress + receipt CTA)
class _BentoOverviewMatrix extends StatelessWidget {
  const _BentoOverviewMatrix({
    required this.summary,
    required this.piggyOverview,
    required this.shieldSummary,
    required this.exchangeRates,
    required this.multiCurrencyFootnote,
    required this.onTapSettlements,
    required this.onTapSubscriptions,
    required this.onTapPiggyBank,
    required this.onTapShield,
    required this.onTapReceipt,
  });

  final DashboardV2Summary summary;
  final PiggyBankOverview piggyOverview;
  final CoinPouchShieldSummary? shieldSummary;
  final Map<String, ExchangeRate> exchangeRates;
  final String? multiCurrencyFootnote;
  final VoidCallback onTapSettlements;
  final VoidCallback onTapSubscriptions;
  final VoidCallback onTapPiggyBank;
  final VoidCallback onTapShield;
  final VoidCallback? onTapReceipt;

  @override
  Widget build(BuildContext context) {
    final settlementsCard = _SettlementsBentoCard(
      summary: summary,
      multiCurrencyFootnote: multiCurrencyFootnote,
      onTap: onTapSettlements,
    );
    final subscriptionsCard = _SubscriptionsBentoCard(
      summary: summary,
      onTap: onTapSubscriptions,
    );
    final piggyCard = _PiggyBankBentoCard(
      overview: piggyOverview,
      displayCurrency: summary.displayCurrency,
      exchangeRates: exchangeRates,
      onTap: onTapPiggyBank,
    );
    final shieldCard = _ShieldBentoCard(
      summary: shieldSummary,
      displayCurrency: summary.displayCurrency,
      onTapShield: onTapShield,
      onTapReceipt: onTapReceipt,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _BalancedBentoRow(
          left: settlementsCard,
          right: subscriptionsCard,
        ),
        const SizedBox(height: CoinPouchSpacing.sm),
        _BalancedBentoRow(
          left: piggyCard,
          right: shieldCard,
        ),
      ],
    );
  }
}

class _BalancedBentoRow extends StatelessWidget {
  const _BalancedBentoRow({
    required this.left,
    required this.right,
  });

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(16) / 16.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (textScale >= 1.5 || constraints.maxWidth < 340) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              left,
              const SizedBox(height: CoinPouchSpacing.sm),
              right,
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: left),
              const SizedBox(width: CoinPouchSpacing.sm),
              Expanded(child: right),
            ],
          ),
        );
      },
    );
  }
}

/// Row 1 Left Bento Card: Unified 「往来账」 merging former duplicate
/// pending-claims KPI and bottom settlements summary into one glass tile.
class _SettlementsBentoCard extends StatelessWidget {
  const _SettlementsBentoCard({
    required this.summary,
    required this.multiCurrencyFootnote,
    required this.onTap,
  });

  final DashboardV2Summary summary;
  final String? multiCurrencyFootnote;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;

    final totalOpenCount =
        summary.openReimburseCount +
        summary.openLendCount +
        summary.openBorrowCount;

    final deadlineBadge =
        summary.nearestClaimDeadlineDays != null &&
                summary.nearestClaimDeadlineDays! <= 14
            ? StatusBadge.claimDeadline(
                summary.nearestClaimDeadlineDays!,
                l10n,
                compact: true,
              )
            : null;

    return KeyedSubtree(
      key: const ValueKey('dashboard_kpi_pending_claims'),
      child: ElevatedSurfaceCard(
        key: const ValueKey('dashboard_settlements_card'),
        useLiquidGlass: true,
        onTap: onTap,
        padding: const EdgeInsets.all(CoinPouchSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const CategorySquircle.byKey(
                      categoryKey: 'reimbursement_in',
                      iconOverride: Icons.swap_horiz_rounded,
                      size: CategorySquircleSize.compact,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          l10n.settlementSectionTitle,
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          softWrap: false,
                        ),
                      ),
                    ),
                    if (totalOpenCount > 0) ...[
                      const SizedBox(width: 4),
                      Text(
                        l10n.settlementCardCount(totalOpenCount),
                        style: theme.textTheme.labelSmall?.tabular.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: CoinPouchSpacing.xs),
                Text(
                  l10n.settlementHeroReceivableTotal,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                AnimatedMoneyText(
                  summary.totalReceivableRemaining,
                  key: const ValueKey('dashboard_settlements_receivable_total'),
                  style: CoinPouchTypography.kpiMoney(context),
                  scaleDown: true,
                ),
                if (multiCurrencyFootnote != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    multiCurrencyFootnote!,
                    style: theme.textTheme.labelSmall?.tabular.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: 10,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                if (deadlineBadge != null) ...[
                  const SizedBox(height: 4),
                  deadlineBadge,
                ],
              ],
            ),
            const SizedBox(height: CoinPouchSpacing.xs),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SettlementMiniChipRow(
                  key: const ValueKey('dashboard_settlement_reimburse'),
                  label: l10n.settlementPendingReimburse,
                  count: summary.openReimburseCount,
                  money: summary.pendingReimburseTotal,
                  dotColor: colorScheme.primary,
                  backgroundColor: colorScheme.primaryContainer.withValues(
                    alpha: 0.42,
                  ),
                  borderColor: colorScheme.primary.withValues(alpha: 0.20),
                  labelColor: colorScheme.onPrimaryContainer.withValues(
                    alpha: 0.88,
                  ),
                  valueColor: colorScheme.onPrimaryContainer,
                ),
                const SizedBox(height: 4),
                _SettlementMiniChipRow(
                  key: const ValueKey('dashboard_settlement_lend'),
                  label: l10n.settlementPendingLend,
                  count: summary.openLendCount,
                  money: summary.pendingLendTotal,
                  dotColor: semantic.success,
                  backgroundColor: semantic.successContainer.withValues(
                    alpha: 0.42,
                  ),
                  borderColor: semantic.successBorder.withValues(alpha: 0.32),
                  labelColor: semantic.onSuccessContainer.withValues(
                    alpha: 0.88,
                  ),
                  valueColor: semantic.onSuccessContainer,
                ),
                const SizedBox(height: 4),
                _SettlementMiniChipRow(
                  key: const ValueKey('dashboard_settlement_borrow'),
                  label: l10n.settlementPendingBorrow,
                  count: summary.openBorrowCount,
                  money: summary.pendingBorrowTotal,
                  dotColor: semantic.warning,
                  backgroundColor: semantic.warningContainer.withValues(
                    alpha: 0.42,
                  ),
                  borderColor: semantic.warningBorder.withValues(alpha: 0.32),
                  labelColor: semantic.onWarningContainer.withValues(
                    alpha: 0.88,
                  ),
                  valueColor: semantic.onWarningContainer,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SettlementMiniChipRow extends StatelessWidget {
  const _SettlementMiniChipRow({
    super.key,
    required this.label,
    required this.count,
    required this.money,
    required this.dotColor,
    required this.backgroundColor,
    required this.borderColor,
    required this.labelColor,
    required this.valueColor,
  });

  final String label;
  final int count;
  final Money money;
  final Color dotColor;
  final Color backgroundColor;
  final Color borderColor;
  final Color labelColor;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: const BorderRadius.all(Radius.circular(CoinPouchRadius.xs)),
        border: Border.all(color: borderColor, width: 0.8),
      ),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: labelColor,
                fontWeight: FontWeight.w600,
                fontSize: 11,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (count > 0) ...[
            const SizedBox(width: 2),
            Text(
              '($count)',
              style: theme.textTheme.labelSmall?.tabular.copyWith(
                color: labelColor.withValues(alpha: 0.78),
                fontSize: 10,
              ),
            ),
          ],
          const SizedBox(width: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 74),
            child: MoneyText(
              money,
              style: theme.textTheme.labelSmall?.tabular.copyWith(
                color: valueColor,
                fontWeight: FontWeight.w700,
                fontSize: 11,
              ),
              scaleDown: true,
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}

/// Row 1 Right Bento Card: Upcoming 30-day Subscriptions forecast.
class _SubscriptionsBentoCard extends StatelessWidget {
  const _SubscriptionsBentoCard({
    required this.summary,
    required this.onTap,
  });

  final DashboardV2Summary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final Widget? subsBadge;
    if (summary.activeTrialCount > 0) {
      subsBadge = StatusBadge(
        label: l10n.subsTrialCount(summary.activeTrialCount),
        icon: Icons.timer_outlined,
        tone: StatusBadgeTone.info,
        compact: true,
      );
    } else if (summary.fixedSubscriptionShareBps > 0) {
      subsBadge = StatusBadge(
        label: l10n.subLedgerSpendRatioPill(
          _formatBasisPointsNumber(summary.fixedSubscriptionShareBps),
        ),
        icon: Icons.pie_chart_outline_rounded,
        tone: StatusBadgeTone.neutral,
        compact: true,
      );
    } else {
      subsBadge = null;
    }

    return MergeSemantics(
      child: ElevatedSurfaceCard(
        key: const ValueKey('dashboard_kpi_upcoming_subs'),
        useLiquidGlass: true,
        onTap: onTap,
        padding: const EdgeInsets.all(CoinPouchSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const CategorySquircle.byKey(
                      categoryKey: 'subscription',
                      iconOverride: Icons.event_repeat_rounded,
                      size: CategorySquircleSize.compact,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          l10n.dashboardKpiUpcomingSubs,
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          softWrap: false,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: CoinPouchSpacing.sm),
                AnimatedMoneyText(
                  summary.upcomingSubscriptionsForecast.windowTotal,
                  style: CoinPouchTypography.kpiMoney(context),
                  scaleDown: true,
                ),
                const SizedBox(height: CoinPouchSpacing.xxs),
                Text(
                  l10n.dashboardKpiUpcomingSubsSub(
                    summary.upcomingSubscriptionsForecast.occurrenceCount,
                  ),
                  style: theme.textTheme.bodySmall?.tabular.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
            if (subsBadge != null) ...[
              const SizedBox(height: CoinPouchSpacing.sm),
              subsBadge,
            ],
          ],
        ),
      ),
    );
  }
}

/// Row 2 Left Bento Card: Piggy Bank (`存钱罐`) with exact integer multi-currency
/// conversion into [displayCurrency].
class _PiggyBankBentoCard extends StatelessWidget {
  const _PiggyBankBentoCard({
    required this.overview,
    required this.displayCurrency,
    required this.exchangeRates,
    required this.onTap,
  });

  final PiggyBankOverview overview;
  final String displayCurrency;
  final Map<String, ExchangeRate> exchangeRates;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';

    ExchangeRate? rateLookup(String fromCurrency, String toCurrency) {
      final fromCode = CurrencyRegistry.of(fromCurrency).code;
      final toCode = CurrencyRegistry.of(toCurrency).code;
      if (fromCode == toCode) {
        return ExchangeRate.identity(fromCode);
      }
      if (toCode == CurrencyRegistry.of(displayCurrency).code) {
        return exchangeRates[fromCode] ??
            DriftExchangeRateRepository.defaultReferenceRate(fromCode, toCode);
      }
      return DriftExchangeRateRepository.defaultReferenceRate(fromCode, toCode);
    }

    final totalSaved = overview.totalSavedConverted(
      displayCurrency,
      rateLookup: rateLookup,
    );
    final hasForeign = overview.hasForeignCurrencies(displayCurrency);
    final currencyBreakdown = hasForeign
        ? overview.totalSavedByCurrency.entries
              .where((e) => !e.value.isZero)
              .map((e) => e.value.format(locale: locale, showCode: true))
              .join(' · ')
        : null;

    return ElevatedSurfaceCard(
      key: const ValueKey('dashboard_piggy_card'),
      useLiquidGlass: true,
      onTap: onTap,
      padding: const EdgeInsets.all(CoinPouchSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CategorySquircle(
                    token: theme.categoryColors.health.copyWith(
                      icon: Icons.savings_rounded,
                    ),
                    size: CategorySquircleSize.compact,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        l10n.piggyTitle,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        softWrap: false,
                      ),
                    ),
                  ),
                  ExcludeSemantics(
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: CoinPouchIconSize.xs,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: CoinPouchSpacing.sm),
              AnimatedMoneyText(
                totalSaved,
                key: const ValueKey('dashboard_piggy_total_saved'),
                style: CoinPouchTypography.kpiMoney(
                  context,
                  color: semantic.success,
                ),
                scaleDown: true,
              ),
              const SizedBox(height: CoinPouchSpacing.xxs),
              Text(
                l10n.piggyTotalSaved,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (currencyBreakdown != null && currencyBreakdown.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  l10n.commonIncludesCurrencies(currencyBreakdown),
                  key: const ValueKey('dashboard_piggy_fx_hint'),
                  style: theme.textTheme.labelSmall?.tabular.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 10,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
          const SizedBox(height: CoinPouchSpacing.sm),
          StatusBadge(
            label: l10n.piggyJarCount(overview.totalJarCount),
            icon: Icons.savings_outlined,
            tone: overview.totalJarCount > 0
                ? StatusBadgeTone.success
                : StatusBadgeTone.neutral,
            compact: true,
          ),
        ],
      ),
    );
  }
}

/// Row 2 Right Bento Card: CoinPouch Shield (`护财战果盾`) with total rescued,
/// badge progress (`X/6`), and unobstructed 1-tap Monthly Thermal Receipt pill.
class _ShieldBentoCard extends StatelessWidget {
  const _ShieldBentoCard({
    required this.summary,
    required this.displayCurrency,
    required this.onTapShield,
    required this.onTapReceipt,
  });

  final CoinPouchShieldSummary? summary;
  final String displayCurrency;
  final VoidCallback onTapShield;
  final VoidCallback? onTapReceipt;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;

    final totalRescued =
        summary?.totalValueRescued ?? Money.zero(displayCurrency);
    final litCount = summary?.unlockedBadgeCount ?? 0;
    final totalCount = summary?.badges.length ?? 6;

    return ElevatedSurfaceCard(
      key: const ValueKey('dashboard_shield_card'),
      useLiquidGlass: true,
      onTap: onTapShield,
      padding: const EdgeInsets.all(CoinPouchSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: semantic.successContainer,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(CoinPouchRadius.xs),
                      ),
                      border: Border.all(
                        color: semantic.successBorder.withValues(alpha: 0.45),
                      ),
                    ),
                    child: ExcludeSemantics(
                      child: Icon(
                        Icons.verified_user_rounded,
                        size: 16,
                        color: semantic.onSuccessContainer,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        l10n.shieldTitle,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        softWrap: false,
                      ),
                    ),
                  ),
                  ExcludeSemantics(
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: CoinPouchIconSize.xs,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: CoinPouchSpacing.sm),
              AnimatedMoneyText(
                totalRescued,
                style: CoinPouchTypography.kpiMoney(
                  context,
                  color: semantic.success,
                ),
                scaleDown: true,
              ),
              const SizedBox(height: CoinPouchSpacing.xxs),
              StatusBadge(
                label: l10n.shieldBadgeProgress(litCount, totalCount),
                icon: Icons.workspace_premium_rounded,
                tone: litCount > 0
                    ? StatusBadgeTone.success
                    : StatusBadgeTone.neutral,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: CoinPouchSpacing.xs),
          FilledButton.tonalIcon(
            key: const ValueKey('dashboard_receipt_button'),
            onPressed: onTapReceipt,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 38),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              shape: const StadiumBorder(),
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            icon: const Icon(Icons.receipt_long_rounded, size: 15),
            label: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                l10n.shieldMonthlyReceiptCta,
                maxLines: 1,
                softWrap: false,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Top Gradient Cashflow Hero Card uniting personal net spend, income, balance,
/// excluded business advances, and budget/daily safe-spend progress.
class _CashflowHeroSection extends StatelessWidget {
  const _CashflowHeroSection({
    required this.summary,
    required this.monthSlideDirection,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onOpenBudgetSheet,
    required this.onOpenClaimsMode,
    required this.onOpenFlowCalendar,
  });

  final DashboardV2Summary summary;
  final int monthSlideDirection;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final VoidCallback onOpenBudgetSheet;
  final VoidCallback onOpenClaimsMode;
  final VoidCallback onOpenFlowCalendar;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final heroTokens = theme.heroTokens;
    final materialL10n = MaterialLocalizations.of(context);
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
    final ledger = summary.ledgerSummary;

    final monthLabel = materialL10n.formatMonthYear(
      DateTime(summary.selectedMonth.year, summary.selectedMonth.month),
    );
    final monthSwitchDuration = CoinPouchMotion.resolveDuration(
      context,
      const Duration(milliseconds: 220),
    );

    const pillPadding = EdgeInsets.symmetric(horizontal: 8, vertical: 6);
    final metricPills = <Widget>[
      HeroMetricPill(
        key: const ValueKey('dashboard_hero_pill_income'),
        label: l10n.ledgerTotalIncome,
        amount: ledger.totalIncome,
        forcePlusSign: ledger.totalIncome.isPositive,
        padding: pillPadding,
      ),
      HeroMetricPill(
        key: const ValueKey('dashboard_hero_pill_balance'),
        label: l10n.ledgerNetBalance,
        amount: ledger.personalNetBalance,
        forcePlusSign: ledger.personalNetBalance.isPositive,
        padding: pillPadding,
      ),
      if (ledger.reimbursableExpense.isPositive)
        HeroMetricPill(
          key: const ValueKey('dashboard_hero_pill_reimb'),
          label: l10n.ledgerReimbursableExcluded,
          amount: ledger.reimbursableExpense,
          trailingIcon: Icons.chevron_right_rounded,
          padding: pillPadding,
          onTap: onOpenClaimsMode,
        ),
    ];

    return GradientHeroCard(
      key: const ValueKey('dashboard_hero_card'),
      variant: GradientHeroVariant.cashflow,
      padding: const EdgeInsets.all(CoinPouchSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: CoinPouchSpacing.xs,
            runSpacing: CoinPouchSpacing.xs,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    key: const ValueKey('dashboard_month_prev'),
                    tooltip: materialL10n.previousMonthTooltip,
                    onPressed: onPreviousMonth,
                    color: heroTokens.onHeroPrimary,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Flexible(
                    child: ClipRect(
                      child: AnimatedSwitcher(
                        duration: monthSwitchDuration,
                        switchInCurve: CoinPouchMotion.emphasizedDecel,
                        switchOutCurve: CoinPouchMotion.exitCurve,
                        transitionBuilder: (child, animation) {
                          if (MediaQuery.disableAnimationsOf(context)) {
                            return child;
                          }
                          final isIncoming =
                              child.key == ValueKey<String>('dash_month_$monthLabel');
                          final dx = isIncoming
                              ? monthSlideDirection * 0.14
                              : -monthSlideDirection * 0.14;
                          return FadeTransition(
                            opacity: animation,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: Offset(dx, 0),
                                end: Offset.zero,
                              ).animate(animation),
                              child: child,
                            ),
                          );
                        },
                        child: Text(
                          monthLabel,
                          key: ValueKey<String>('dash_month_$monthLabel'),
                          style: theme.textTheme.titleMedium?.tabular.copyWith(
                            color: heroTokens.onHeroPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('dashboard_month_next'),
                    tooltip: materialL10n.nextMonthTooltip,
                    onPressed: summary.canGoNextMonth ? onNextMonth : null,
                    color: heroTokens.onHeroPrimary,
                    disabledColor: heroTokens.onHeroSecondary.withValues(alpha: 0.4),
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
              TactilePressScale(
                pressedScale: 0.95,
                child: Material(
                  color: heroTokens.pillBackground,
                  shape: RoundedRectangleBorder(
                    borderRadius: CoinPouchRadius.pillBorderRadius,
                    side: BorderSide(color: heroTokens.pillBorder),
                  ),
                  child: InkWell(
                    key: const ValueKey('dashboard_flow_calendar_pill'),
                    onTap: onOpenFlowCalendar,
                    borderRadius: CoinPouchRadius.pillBorderRadius,
                    splashColor: heroTokens.onHeroPrimary.withValues(alpha: 0.14),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ExcludeSemantics(
                            child: Icon(
                              Icons.calendar_month_rounded,
                              size: 15,
                              color: heroTokens.onHeroPrimary,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            l10n.flowCalendarJumpAction,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: heroTokens.onHeroPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: CoinPouchSpacing.xs),
          Text(
            l10n.ledgerPersonalSpend,
            style: theme.textTheme.labelMedium?.copyWith(
              color: heroTokens.onHeroSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: CoinPouchSpacing.xxs),
          AnimatedMoneyText(
            ledger.personalNetExpense,
            key: const ValueKey('dashboard_hero_net_spend'),
            style: CoinPouchTypography.heroMoney(
              context,
              color: heroTokens.onHeroPrimary,
            ).copyWith(fontSize: 34, fontWeight: FontWeight.w700),
            scaleDown: true,
          ),
          const SizedBox(height: CoinPouchSpacing.sm),
          LayoutBuilder(
            builder: (context, constraints) {
              final textScale = MediaQuery.textScalerOf(context).scale(16) / 16.0;
              if (textScale >= 1.6 || constraints.maxWidth < 220) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < metricPills.length; i++) ...[
                      if (i > 0) const SizedBox(height: CoinPouchSpacing.xs),
                      metricPills[i],
                    ],
                  ],
                );
              }
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < metricPills.length; i++) ...[
                      if (i > 0) const SizedBox(width: 6),
                      Expanded(child: metricPills[i]),
                    ],
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: CoinPouchSpacing.sm),
          _HeroBudgetFooter(
            budgetHealth: ledger.budgetHealth,
            locale: locale,
            onTap: onOpenBudgetSheet,
          ),
        ],
      ),
    );
  }
}

class _HeroBudgetFooter extends StatelessWidget {
  const _HeroBudgetFooter({
    required this.budgetHealth,
    required this.locale,
    required this.onTap,
  });

  final BudgetHealthSnapshot? budgetHealth;
  final String locale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final heroTokens = theme.heroTokens;
    const radius = BorderRadius.all(Radius.circular(CoinPouchRadius.md));

    if (budgetHealth == null) {
      return DecoratedBox(
        key: const ValueKey('dashboard_hero_budget_prompt'),
        decoration: BoxDecoration(
          color: heroTokens.pillBackground,
          borderRadius: radius,
          border: Border.all(color: heroTokens.pillBorder),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            splashColor: heroTokens.onHeroPrimary.withValues(alpha: 0.14),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: CoinPouchSpacing.minTouchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: CoinPouchSpacing.sm,
                  vertical: CoinPouchSpacing.xs,
                ),
                child: Row(
                  children: [
                    ExcludeSemantics(
                      child: Icon(
                        Icons.savings_outlined,
                        size: CoinPouchIconSize.sm,
                        color: heroTokens.onHeroPrimary,
                      ),
                    ),
                    const SizedBox(width: CoinPouchSpacing.xs),
                    Expanded(
                      child: Text(
                        l10n.budgetSetupPrompt,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: heroTokens.onHeroPrimary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: CoinPouchSpacing.xxs),
                    ExcludeSemantics(
                      child: Icon(
                        Icons.chevron_right_rounded,
                        size: CoinPouchIconSize.sm,
                        color: heroTokens.onHeroSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final bh = budgetHealth!;
    final isOver = bh.status == BudgetHealthStatus.overBudget;
    final summaryText = isOver
        ? l10n.budgetOverSummary(bh.remaining.abs().format(locale: locale))
        : l10n.budgetRemainingSummary(
            bh.remaining.format(locale: locale),
            _formatBasisPointsNumber(bh.consumedBps),
          );

    final dailySafeText = bh.remainingDaysInclusive > 0
        ? l10n.budgetDailySafeSpend(bh.dailySafeSpend.format(locale: locale))
        : null;

    return Material(
      key: const ValueKey('dashboard_hero_budget_section'),
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        splashColor: heroTokens.onHeroPrimary.withValues(alpha: 0.14),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: CoinPouchSpacing.minTouchTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: CoinPouchSpacing.xxs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Wrap(
                  spacing: CoinPouchSpacing.xs,
                  runSpacing: CoinPouchSpacing.xxs,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isOver) ...[
                          ExcludeSemantics(
                            child: Icon(
                              Icons.warning_amber_rounded,
                              size: CoinPouchIconSize.xs,
                              color: heroTokens.progressOverBudget,
                            ),
                          ),
                          const SizedBox(width: 4),
                        ],
                        Flexible(
                          child: Text(
                            summaryText,
                            style: theme.textTheme.labelMedium?.tabular.copyWith(
                              color: isOver
                                  ? heroTokens.progressOverBudget
                                  : heroTokens.onHeroSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (dailySafeText != null)
                      Container(
                        key: const ValueKey('dashboard_hero_daily_safe_badge'),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: heroTokens.pillBackground,
                          borderRadius: const BorderRadius.all(
                            Radius.circular(CoinPouchRadius.xs),
                          ),
                          border: Border.all(color: heroTokens.pillBorder),
                        ),
                        child: Text(
                          dailySafeText,
                          style: theme.textTheme.labelSmall?.tabular.copyWith(
                            color: heroTokens.onHeroPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: CoinPouchSpacing.xs),
                HeroBudgetProgressBar(
                  consumedBps: bh.consumedBps,
                  semanticLabel: summaryText,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Conditional amber-tinted banner letting users batch-log all due/overdue
/// subscriptions into the Ledger and advance their billing dates in 1 tap.
class _DueSubscriptionsSyncBanner extends StatelessWidget {
  const _DueSubscriptionsSyncBanner({
    required this.charges,
    required this.totalConverted,
    required this.isSyncing,
    required this.onSyncAll,
  });

  final List<PendingSubscriptionCharge> charges;
  final Money totalConverted;
  final bool isSyncing;
  final VoidCallback onSyncAll;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final semantic = theme.semanticColors;
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';

    final previewNames = charges
        .take(2)
        .map((c) => c.subscription.name)
        .join(' · ');
    final subtitle = l10n.subLedgerDueBannerSub(
      previewNames,
      totalConverted.format(locale: locale),
    );

    return ElevatedSurfaceCard(
      key: const ValueKey('dashboard_due_subs_sync_banner'),
      backgroundColor: semantic.warningContainer.withValues(alpha: 0.50),
      borderColor: semantic.warningBorder.withValues(alpha: 0.55),
      borderWidth: 1.5,
      padding: const EdgeInsets.all(CoinPouchSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CategorySquircle.byKey(
                categoryKey: 'subscription',
                iconOverride: Icons.sync_rounded,
                size: CategorySquircleSize.standard,
              ),
              const SizedBox(width: CoinPouchSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.subLedgerDueBannerTitle(charges.length),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: semantic.onWarningContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.tabular.copyWith(
                        color: semantic.onWarningContainer,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: CoinPouchSpacing.sm),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton.icon(
              key: const ValueKey('dashboard_due_subs_sync_cta'),
              onPressed: isSyncing ? null : onSyncAll,
              icon: isSyncing
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.add_task_rounded, size: CoinPouchIconSize.sm),
              label: Text(l10n.subLedgerSyncAllCta),
            ),
          ),
        ],
      ),
    );
  }
}



/// Pure-Flutter Visual Analytics Strip combining [SevenDaySparkline] (left) and
/// [MiniCategoryRing] + top category percentages (right).
class _VisualAnalyticsStrip extends StatelessWidget {
  const _VisualAnalyticsStrip({
    required this.summary,
    required this.onTapCharts,
  });

  final DashboardV2Summary summary;
  final VoidCallback onTapCharts;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final categoryColors = theme.categoryColors;
    final narrowWeekdays = MaterialLocalizations.of(context).narrowWeekdays;
    final scaledBody = MediaQuery.textScalerOf(context).scale(16);

    final sparklinePoints = <SparklinePoint>[
      for (final bucket in summary.rolling7DayBuckets)
        SparklinePoint(
          label: narrowWeekdays[bucket.dateUtc.weekday % 7],
          amount: bucket.personalNetExpense,
          isToday: bucket.dateUtc == summary.todayUtc,
        ),
    ];

    final allSlices = summary.ledgerSummary.categoryBreakdown;
    final ringSlices = <DonutSliceData>[];
    for (final slice in summary.topCategorySlices) {
      final token = categoryColors.forDbValue(slice.category.dbValue);
      ringSlices.add(
        DonutSliceData(
          key: slice.category.dbValue,
          label: _ledgerCategoryLabel(slice.category, l10n),
          amount: slice.total,
          shareBps: slice.shareBps,
          color: token.chart,
          icon: token.icon,
          categoryToken: token,
          entryCount: slice.transactionCount,
        ),
      );
    }
    if (allSlices.length > 3) {
      final remaining = allSlices.sublist(3);
      final remainingMoney = Money.sum(
        remaining.map((s) => s.total),
        currencyCode: summary.ledgerSummary.displayCurrency,
      );
      final remainingBps = remaining.fold<int>(0, (acc, s) => acc + s.shareBps);
      if (remainingMoney.isPositive) {
        ringSlices.add(
          DonutSliceData(
            key: 'other_expense',
            label: l10n.ledgerCatOtherExpense,
            amount: remainingMoney,
            shareBps: remainingBps,
            color: categoryColors.otherExpense.chart,
          ),
        );
      }
    }

    final sparklineWidget = SevenDaySparkline(
      key: const ValueKey('dashboard_seven_day_sparkline'),
      points: sparklinePoints,
      height: 88,
      emptyLabel: l10n.chartEmptyState,
      semanticLabel: l10n.chartDailyTrendTitle,
    );

    final miniRingSection = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        MiniCategoryRing(
          key: const ValueKey('dashboard_mini_category_ring'),
          slices: ringSlices,
          size: 60,
          strokeWidth: 8,
          semanticLabel: l10n.chartExpenseBreakdown,
        ),
        const SizedBox(width: CoinPouchSpacing.sm),
        Expanded(
          child: summary.topCategorySlices.isEmpty
              ? Text(
                  l10n.chartEmptyState,
                  style: theme.textTheme.bodySmall,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < summary.topCategorySlices.length; i++) ...[
                      if (i > 0) const SizedBox(height: 4),
                      _MiniCategoryLegendRow(
                        color: categoryColors
                            .forDbValue(summary.topCategorySlices[i].category.dbValue)
                            .chart,
                        label: _ledgerCategoryLabel(
                          summary.topCategorySlices[i].category,
                          l10n,
                        ),
                        percentText: formatBasisPointsPercent(
                          summary.topCategorySlices[i].shareBps,
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );

    return ElevatedSurfaceCard(
      key: const ValueKey('dashboard_analytics_strip'),
      onTap: onTapCharts,
      padding: const EdgeInsets.all(CoinPouchSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: CoinPouchSpacing.xs,
            runSpacing: CoinPouchSpacing.xxs,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                l10n.chartSevenDayTitle,
                style: theme.textTheme.titleSmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      l10n.chartViewAll,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  ExcludeSemantics(
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: CoinPouchIconSize.xs,
                      color: colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: CoinPouchSpacing.sm),
          LayoutBuilder(
            builder: (context, constraints) {
              final stackVertically = scaledBody >= 22 || constraints.maxWidth < 310;
              if (stackVertically) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    sparklineWidget,
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: CoinPouchSpacing.sm),
                      child: Divider(height: 1),
                    ),
                    miniRingSection,
                  ],
                );
              }
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 11, child: sparklineWidget),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: CoinPouchSpacing.sm),
                      child: VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: colorScheme.outlineVariant,
                      ),
                    ),
                    Expanded(flex: 10, child: miniRingSection),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _MiniCategoryLegendRow extends StatelessWidget {
  const _MiniCategoryLegendRow({
    required this.color,
    required this.label,
    required this.percentText,
  });

  final Color color;
  final String label;
  final String percentText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        ExcludeSemantics(
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurface,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          percentText,
          style: theme.textTheme.labelSmall?.tabular.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          maxLines: 1,
        ),
      ],
    );
  }
}

/// First-run Empty State shown when Ledger, Claims, and Subscriptions are all
/// empty, offering 3 tactile CTAs across all three modules.
class _FirstRunEmptyStateCard extends StatelessWidget {
  const _FirstRunEmptyStateCard({
    required this.onLogFirstEntry,
    required this.onScanReceipt,
    required this.onAddSubscription,
  });

  final VoidCallback onLogFirstEntry;
  final VoidCallback onScanReceipt;
  final VoidCallback onAddSubscription;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return ElevatedSurfaceCard(
      key: const ValueKey('dashboard_empty_state'),
      padding: const EdgeInsets.all(CoinPouchSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: const BorderRadius.all(
                  Radius.circular(CoinPouchRadius.lg),
                ),
              ),
              child: ExcludeSemantics(
                child: Icon(
                  Icons.shield_outlined,
                  size: CoinPouchIconSize.lg,
                  color: colorScheme.onPrimaryContainer,
                ),
              ),
            ),
          ),
          const SizedBox(height: CoinPouchSpacing.md),
          Text(
            l10n.dashboardEmptyTitle,
            style: theme.textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: CoinPouchSpacing.xs),
          Text(
            l10n.dashboardEmptyBody,
            style: theme.textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: CoinPouchSpacing.lg),
          FilledButton.icon(
            key: const ValueKey('dashboard_empty_quick_entry_cta'),
            onPressed: onLogFirstEntry,
            icon: const Icon(Icons.calculate_rounded, size: CoinPouchIconSize.sm),
            label: Text(l10n.ledgerEmptyCta),
          ),
          const SizedBox(height: CoinPouchSpacing.xs),
          OutlinedButton.icon(
            key: const ValueKey('dashboard_empty_scan_cta'),
            onPressed: onScanReceipt,
            icon: const Icon(Icons.document_scanner_rounded, size: CoinPouchIconSize.sm),
            label: Text(l10n.dashboardEmptyPrimaryCta),
          ),
          const SizedBox(height: CoinPouchSpacing.xs),
          OutlinedButton.icon(
            key: const ValueKey('dashboard_empty_sub_cta'),
            onPressed: onAddSubscription,
            icon: const Icon(Icons.add_alarm_rounded, size: CoinPouchIconSize.sm),
            label: Text(l10n.dashboardEmptySecondaryCta),
          ),
        ],
      ),
    );
  }
}

class _PermissionHealthBanner extends StatelessWidget {
  const _PermissionHealthBanner({required this.onAction});

  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final semantic = theme.semanticColors;

    return ElevatedSurfaceCard(
      backgroundColor: semantic.warningContainer.withValues(alpha: 0.50),
      borderColor: semantic.warningBorder.withValues(alpha: 0.55),
      padding: const EdgeInsets.all(CoinPouchSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Icon(
                  Icons.notifications_off_outlined,
                  size: CoinPouchIconSize.md,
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
          const SizedBox(height: CoinPouchSpacing.sm),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton(
              onPressed: onAction,
              child: Text(l10n.permissionBannerAction),
            ),
          ),
        ],
      ),
    );
  }
}

class _AllClearCard extends StatelessWidget {
  const _AllClearCard();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final semantic = theme.semanticColors;

    return ElevatedSurfaceCard(
      backgroundColor: semantic.successContainer.withValues(alpha: 0.50),
      borderColor: semantic.successBorder.withValues(alpha: 0.45),
      padding: const EdgeInsets.all(CoinPouchSpacing.md),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Icon(
              Icons.verified_user_rounded,
              size: CoinPouchIconSize.md,
              color: semantic.onSuccessContainer,
            ),
          ),
          const SizedBox(width: CoinPouchSpacing.sm),
          Expanded(
            child: Text(
              l10n.dashboardUrgentAllClear,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: semantic.onSuccessContainer,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UrgentActionCard extends StatelessWidget {
  const _UrgentActionCard({
    super.key,
    required this.item,
    required this.canQuickSyncSub,
    required this.isSyncingSub,
    required this.onQuickSyncSub,
    required this.onNavigate,
  });

  final DashboardUrgentItem item;
  final bool canQuickSyncSub;
  final bool isSyncingSub;
  final VoidCallback onQuickSyncSub;
  final void Function(String location, {bool push}) onNavigate;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final semantic = theme.semanticColors;
    final colorScheme = theme.colorScheme;
    final categoryColors = theme.categoryColors;
    final stripeColor = item.isDanger ? semantic.dangerBorder : semantic.warningBorder;
    final isLargeText = MediaQuery.textScalerOf(context).scale(16) >= 24;

    final String cardRoute;
    final String ctaLabel;
    final IconData ctaIcon;
    final String ctaRoute;

    if (item.isSubscription) {
      cardRoute = AppRoutePaths.subscriptionDetailPath(item.entityId);
      ctaLabel = l10n.dashboardActionReviewSub;
      ctaIcon = Icons.route_rounded;
      ctaRoute = cardRoute;
    } else if (item.kind == DashboardUrgentKind.claimPayoutDelayed) {
      cardRoute = AppRoutePaths.claimDetailPath(item.entityId);
      ctaLabel = l10n.dashboardActionFollowUp;
      ctaIcon = Icons.account_balance_wallet_outlined;
      ctaRoute = cardRoute;
    } else {
      cardRoute = AppRoutePaths.claimDetailPath(item.entityId);
      ctaLabel = l10n.dashboardActionExportPack;
      ctaIcon = Icons.ios_share_rounded;
      ctaRoute = AppRoutePaths.claimDetailPath(item.entityId, openExport: true);
    }

    final leadingToken = item.isSubscription
        ? categoryColors.forSubscriptionCategoryDbValue(
            item.subscriptionCategory?.dbValue ?? 'other',
          )
        : categoryColors.reimbursementIn;

    final badges = <Widget>[
      if (item.isSubscription) ...[
        StatusBadge.subscriptionCountdown(item.daysMetric, l10n),
        if (item.isTrial) StatusBadge.trial(l10n, urgent: item.daysMetric <= 1),
        if (item.isPendingCancel)
          StatusBadge.subscriptionStatus(SubscriptionStatus.pendingCancel, l10n),
      ] else if (item.kind == DashboardUrgentKind.claimPayoutDelayed)
        StatusBadge.payoutDelayed(item.daysMetric, l10n)
      else
        StatusBadge.claimDeadline(item.daysMetric, l10n),
      if (!item.isSubscription && (item.missingReceiptCount ?? 0) > 0)
        StatusBadge(
          label: l10n.claimMissingCount(item.missingReceiptCount!),
          icon: Icons.receipt_long_outlined,
          tone: StatusBadgeTone.danger,
        ),
    ];

    final metaText = item.isSubscription
        ? (item.billingChannel != null
              ? _billingChannelLabel(item.billingChannel!, l10n)
              : null)
        : (item.expenseCount != null ? l10n.commonItemCount(item.expenseCount!) : null);

    return ElevatedSurfaceCard(
      onTap: () => onNavigate(cardRoute, push: true),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 4,
              color: stripeColor,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(CoinPouchSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MergeSemantics(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CategorySquircle(
                            token: leadingToken,
                            size: CategorySquircleSize.standard,
                          ),
                          const SizedBox(width: CoinPouchSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (isLargeText) ...[
                                  Text(
                                    item.title,
                                    style: theme.textTheme.titleMedium,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: CoinPouchSpacing.xxs),
                                  MoneyText(
                                    item.amount,
                                    style: CoinPouchTypography.ledgerMoney(context),
                                    scaleDown: true,
                                  ),
                                ] else
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item.title,
                                          style: theme.textTheme.titleMedium,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: CoinPouchSpacing.sm),
                                      MoneyText(
                                        item.amount,
                                        style: CoinPouchTypography.ledgerMoney(context),
                                        textAlign: TextAlign.end,
                                      ),
                                    ],
                                  ),
                                const SizedBox(height: CoinPouchSpacing.xs),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    ...badges,
                                    if (metaText != null)
                                      Text(
                                        metaText,
                                        style: theme.textTheme.bodySmall?.copyWith(
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: CoinPouchSpacing.sm),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Wrap(
                        spacing: CoinPouchSpacing.xs,
                        runSpacing: CoinPouchSpacing.xs,
                        alignment: WrapAlignment.end,
                        children: [
                          if (canQuickSyncSub)
                            FilledButton.tonalIcon(
                              key: ValueKey('dashboard_urgent_sync_${item.entityId}'),
                              onPressed: isSyncingSub ? null : onQuickSyncSub,
                              icon: isSyncingSub
                                  ? const SizedBox.square(
                                      dimension: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Icon(
                                      Icons.add_task_rounded,
                                      size: CoinPouchIconSize.sm,
                                    ),
                              label: Text(l10n.subLedgerLogAndAdvance),
                            ),
                          OutlinedButton.icon(
                            onPressed: () => onNavigate(ctaRoute, push: true),
                            icon: Icon(ctaIcon, size: CoinPouchIconSize.sm),
                            label: Text(ctaLabel),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentActivityHeader extends StatelessWidget {
  const _RecentActivityHeader({required this.onOpenLedgerMode});

  final VoidCallback onOpenLedgerMode;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isLargeText = MediaQuery.textScalerOf(context).scale(16) >= 24;
    final viewLedgerButton = TextButton.icon(
      key: const ValueKey('dashboard_view_ledger_btn'),
      onPressed: onOpenLedgerMode,
      icon: const Icon(
        Icons.chevron_right_rounded,
        size: CoinPouchIconSize.sm,
      ),
      iconAlignment: IconAlignment.end,
      label: Text(
        l10n.dashboardViewLedger,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );

    if (isLargeText) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: l10n.dashboardRecentActivity),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: viewLedgerButton,
          ),
        ],
      );
    }

    return SectionHeader(
      title: l10n.dashboardRecentActivity,
      trailing: viewLedgerButton,
    );
  }
}

/// Grouped ElevatedSurfaceCard rendering recent unified Ledger transactions and
/// active Reimbursement claims with vibrant [CategorySquircle] icons & badges.
class _RecentActivityCard extends StatelessWidget {
  const _RecentActivityCard({
    required this.items,
    required this.todayUtc,
    required this.onTapLedger,
    required this.onTapClaim,
  });

  final List<DashboardRecentActivityItem> items;
  final DateTime todayUtc;
  final VoidCallback onTapLedger;
  final ValueChanged<String> onTapClaim;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);

    if (items.isEmpty) {
      return ElevatedSurfaceCard(
        key: const ValueKey('dashboard_recent_activity_empty'),
        padding: const EdgeInsets.all(CoinPouchSpacing.md),
        child: Row(
          children: [
            ExcludeSemantics(
              child: Icon(
                Icons.receipt_long_outlined,
                size: CoinPouchIconSize.md,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: CoinPouchSpacing.sm),
            Expanded(
              child: Text(
                l10n.dashboardRecentEmpty,
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      );
    }

    return ElevatedSurfaceCard(
      key: const ValueKey('dashboard_recent_activity_card'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 1,
                indent: 68,
                endIndent: CoinPouchSpacing.md,
              ),
            _RecentActivityRow(
              key: ValueKey(items[i].key),
              item: items[i],
              todayUtc: todayUtc,
              onTap: items[i].kind == DashboardRecentActivityKind.ledgerTransaction
                  ? onTapLedger
                  : () => onTapClaim(items[i].entityId),
            ),
          ],
        ],
      ),
    );
  }
}

class _RecentActivityRow extends StatelessWidget {
  const _RecentActivityRow({
    super.key,
    required this.item,
    required this.todayUtc,
    required this.onTap,
  });

  final DashboardRecentActivityItem item;
  final DateTime todayUtc;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;
    final isLargeText = MediaQuery.textScalerOf(context).scale(16) >= 24;

    final isLedger = item.kind == DashboardRecentActivityKind.ledgerTransaction;
    final title = item.title.isNotEmpty
        ? item.title
        : (item.ledgerCategory != null
              ? _ledgerCategoryLabel(item.ledgerCategory!, l10n)
              : l10n.ledgerTitle);

    final leading = isLedger && item.ledgerCategory != null
        ? CategorySquircle.byKey(
            categoryKey: item.ledgerCategory!.dbValue,
            size: CategorySquircleSize.standard,
          )
        : const CategorySquircle.byKey(
            categoryKey: 'reimbursement_in',
            iconOverride: Icons.folder_copy_rounded,
            size: CategorySquircleSize.standard,
          );

    final dateText = _formatRelativeDate(item.dateUtc, todayUtc, context, l10n);

    final metadataWidgets = <Widget>[
      if (isLedger) ...[
        if (item.paymentAccount != null)
          Text(
            _paymentAccountLabel(item.paymentAccount!, l10n),
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        Text(
          dateText,
          style: theme.textTheme.bodySmall?.tabular.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        if (item.isFromSubscription)
          StatusBadge(
            label: l10n.subLedgerLinkedBadge,
            icon: Icons.autorenew_rounded,
            tone: StatusBadgeTone.info,
            compact: true,
          ),
        if (item.isLinkedToClaim)
          StatusBadge(
            label: l10n.ledgerBadgeReimbursableLinked,
            icon: Icons.receipt_long_rounded,
            tone: StatusBadgeTone.success,
            compact: true,
          )
        else if (item.isReimbursable)
          StatusBadge(
            label: l10n.ledgerBadgeReimbursablePending,
            icon: Icons.receipt_long_outlined,
            tone: StatusBadgeTone.warning,
            compact: true,
          ),
      ] else ...[
        if (item.claimStatus != null)
          StatusBadge.projectStatus(item.claimStatus!, l10n, compact: true),
        if (item.claimExpenseCount != null)
          Text(
            l10n.commonItemCount(item.claimExpenseCount!),
            style: theme.textTheme.bodySmall?.tabular.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    ];

    final isIncome = isLedger && item.transactionType == LedgerTransactionType.income;
    final isExpense = isLedger && item.transactionType == LedgerTransactionType.expense;
    final amountWidget = MoneyText(
      item.amount,
      prefix: isExpense ? '-' : '',
      forcePlusSign: isIncome,
      style: CoinPouchTypography.ledgerMoney(
        context,
        color: isIncome ? semantic.success : colorScheme.onSurface,
      ),
      textAlign: isLargeText ? TextAlign.start : TextAlign.end,
      scaleDown: true,
    );

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 68),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: CoinPouchSpacing.md,
              vertical: CoinPouchSpacing.sm,
            ),
            child: MergeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  leading,
                  const SizedBox(width: CoinPouchSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: metadataWidgets,
                        ),
                        if (isLargeText) ...[
                          const SizedBox(height: 4),
                          amountWidget,
                        ],
                      ],
                    ),
                  ),
                  if (!isLargeText) ...[
                    const SizedBox(width: CoinPouchSpacing.sm),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 120),
                      child: amountWidget,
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

class _QuickActionsStrip extends StatelessWidget {
  const _QuickActionsStrip({
    required this.onQuickEntry,
    required this.onScanReceipt,
    required this.onImportPdf,
    required this.onAddSubscription,
  });

  final VoidCallback onQuickEntry;
  final VoidCallback onScanReceipt;
  final VoidCallback onImportPdf;
  final VoidCallback onAddSubscription;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scaledBody = MediaQuery.textScalerOf(context).scale(16);

    final buttons = [
      _QuickActionButton(
        key: const ValueKey('dashboard_quick_entry'),
        categoryKey: 'salary',
        iconOverride: Icons.calculate_rounded,
        label: l10n.ledgerQuickAddTitle,
        onTap: onQuickEntry,
      ),
      _QuickActionButton(
        key: const ValueKey('dashboard_quick_scan'),
        categoryKey: 'reimbursement_in',
        iconOverride: Icons.document_scanner_rounded,
        label: l10n.dashboardQuickScan,
        onTap: onScanReceipt,
      ),
      _QuickActionButton(
        key: const ValueKey('dashboard_quick_import_pdf'),
        categoryKey: 'education',
        iconOverride: Icons.picture_as_pdf_rounded,
        label: l10n.dashboardQuickImportPdf,
        onTap: onImportPdf,
      ),
      _QuickActionButton(
        key: const ValueKey('dashboard_quick_add_sub'),
        categoryKey: 'subscription',
        iconOverride: Icons.add_alarm_rounded,
        label: l10n.dashboardQuickAddSub,
        onTap: onAddSubscription,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (scaledBody >= 24 || constraints.maxWidth < 290) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < buttons.length; i++) ...[
                if (i > 0) const SizedBox(height: CoinPouchSpacing.xs),
                buttons[i],
              ],
            ],
          );
        }

        if (constraints.maxWidth >= 520) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < buttons.length; i++) ...[
                  if (i > 0) const SizedBox(width: CoinPouchSpacing.xs),
                  Expanded(child: buttons[i]),
                ],
              ],
            ),
          );
        }

        // Crisp 2x2 Bento Quick Actions layout on compact phones.
        return Column(
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: buttons[0]),
                  const SizedBox(width: CoinPouchSpacing.xs),
                  Expanded(child: buttons[1]),
                ],
              ),
            ),
            const SizedBox(height: CoinPouchSpacing.xs),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: buttons[2]),
                  const SizedBox(width: CoinPouchSpacing.xs),
                  Expanded(child: buttons[3]),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  const _QuickActionButton({
    super.key,
    required this.categoryKey,
    required this.iconOverride,
    required this.label,
    required this.onTap,
  });

  final String categoryKey;
  final IconData iconOverride;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ElevatedSurfaceCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(
        horizontal: CoinPouchSpacing.sm,
        vertical: CoinPouchSpacing.sm,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CategorySquircle.byKey(
            categoryKey: categoryKey,
            iconOverride: iconOverride,
            size: CategorySquircleSize.compact,
          ),
          const SizedBox(width: CoinPouchSpacing.xs),
          Flexible(
            child: Text(
              label,
              style: theme.textTheme.labelLarge,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardLoadingBody extends StatelessWidget {
  const _DashboardLoadingBody({required this.horizontalPadding});

  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final placeholderColor = colorScheme.surfaceContainerHighest;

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
            _dashboardBottomClearance,
          ),
          children: [
            Container(
              height: 210,
              decoration: BoxDecoration(
                color: placeholderColor,
                borderRadius: CoinPouchRadius.heroBorderRadius,
              ),
            ),
            const SizedBox(height: CoinPouchSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: Container(
                    height: 116,
                    decoration: BoxDecoration(
                      color: placeholderColor,
                      borderRadius: CoinPouchRadius.elevatedCardBorderRadius,
                    ),
                  ),
                ),
                const SizedBox(width: CoinPouchSpacing.sm),
                Expanded(
                  child: Container(
                    height: 116,
                    decoration: BoxDecoration(
                      color: placeholderColor,
                      borderRadius: CoinPouchRadius.elevatedCardBorderRadius,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: CoinPouchSpacing.md),
            for (var i = 0; i < 2; i++) ...[
              if (i > 0) const SizedBox(height: CoinPouchSpacing.sm),
              Container(
                height: 108,
                decoration: BoxDecoration(
                  color: placeholderColor,
                  borderRadius: CoinPouchRadius.elevatedCardBorderRadius,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DashboardErrorBody extends StatelessWidget {
  const _DashboardErrorBody({
    required this.horizontalPadding,
    required this.onRetry,
  });

  final double horizontalPadding;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: CoinPouchBreakpoints.tabletContentMaxWidth,
        ),
        child: Padding(
          padding: EdgeInsets.all(horizontalPadding),
          child: ElevatedSurfaceCard(
            backgroundColor: colorScheme.errorContainer.withValues(alpha: 0.55),
            borderColor: colorScheme.error.withValues(alpha: 0.55),
            padding: const EdgeInsets.all(CoinPouchSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    ExcludeSemantics(
                      child: Icon(
                        Icons.error_outline_rounded,
                        color: colorScheme.onErrorContainer,
                      ),
                    ),
                    const SizedBox(width: CoinPouchSpacing.sm),
                    Expanded(
                      child: Text(
                        l10n.errorDatabaseLoad,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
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
      ),
    );
  }
}

/// Pure-integer basis-points percentage string without trailing `%`
/// (e.g., `6500 -> '65'`, `1310 -> '13.1'`, ZERO floating-point math).
String _formatBasisPointsNumber(int bps) {
  final safe = bps < 0 ? 0 : bps;
  final tenths = (safe + 5) ~/ 10;
  final whole = tenths ~/ 10;
  final frac = tenths % 10;
  return frac == 0 ? '$whole' : '$whole.$frac';
}

String _formatRelativeDate(
  DateTime dateUtc,
  DateTime todayUtc,
  BuildContext context,
  AppLocalizations l10n,
) {
  final normalized = toUtcCalendarDate(dateUtc);
  final diff = todayUtc.difference(normalized).inDays;
  if (diff == 0) {
    return l10n.commonToday;
  }
  if (diff == 1) {
    return l10n.commonYesterday;
  }
  return MaterialLocalizations.of(context).formatShortMonthDay(
    DateTime(normalized.year, normalized.month, normalized.day),
  );
}

String _billingChannelLabel(BillingChannel channel, AppLocalizations l10n) {
  return switch (channel) {
    BillingChannel.alipay => l10n.billingChannelAlipay,
    BillingChannel.wechatPay => l10n.billingChannelWechatPay,
    BillingChannel.googlePlay => l10n.billingChannelGooglePlay,
    BillingChannel.appleIap => l10n.billingChannelAppleIap,
    BillingChannel.creditCard => l10n.billingChannelCreditCard,
    BillingChannel.bankDebit => l10n.billingChannelBankDebit,
    BillingChannel.paypal => l10n.billingChannelPaypal,
    BillingChannel.webStripe => l10n.billingChannelWebStripe,
    BillingChannel.other => l10n.billingChannelOther,
  };
}

String _ledgerCategoryLabel(LedgerCategory category, AppLocalizations l10n) {
  return switch (category) {
    LedgerCategory.food => l10n.ledgerCatFood,
    LedgerCategory.transport => l10n.ledgerCatTransport,
    LedgerCategory.shopping => l10n.ledgerCatShopping,
    LedgerCategory.housing => l10n.ledgerCatHousing,
    LedgerCategory.utilities => l10n.ledgerCatUtilities,
    LedgerCategory.entertainment => l10n.ledgerCatEntertainment,
    LedgerCategory.health => l10n.ledgerCatHealth,
    LedgerCategory.education => l10n.ledgerCatEducation,
    LedgerCategory.travel => l10n.ledgerCatTravel,
    LedgerCategory.subscription => l10n.ledgerCatSubscription,
    LedgerCategory.social => l10n.ledgerCatSocial,
    LedgerCategory.transfer => l10n.ledgerCatTransfer,
    LedgerCategory.daily => l10n.ledgerCatDaily,
    LedgerCategory.service => l10n.ledgerCatService,
    LedgerCategory.consumption => l10n.ledgerCatConsumption,
    LedgerCategory.telecom => l10n.ledgerCatTelecom,
    LedgerCategory.redPacket => l10n.ledgerCatRedPacket,
    LedgerCategory.investExpense => l10n.ledgerCatInvestExpense,
    LedgerCategory.repayment => l10n.ledgerCatRepayment,
    LedgerCategory.beauty => l10n.ledgerCatBeauty,
    LedgerCategory.parenting => l10n.ledgerCatParenting,
    LedgerCategory.pets => l10n.ledgerCatPets,
    LedgerCategory.otherExpense => l10n.ledgerCatOtherExpense,
    LedgerCategory.salary => l10n.ledgerCatSalary,
    LedgerCategory.bonus => l10n.ledgerCatBonus,
    LedgerCategory.reimbursementIn => l10n.ledgerCatReimbursementIn,
    LedgerCategory.investment => l10n.ledgerCatInvestment,
    LedgerCategory.sideIncome => l10n.ledgerCatSideIncome,
    LedgerCategory.otherIncome => l10n.ledgerCatOtherIncome,
  };
}

String _paymentAccountLabel(PaymentAccount account, AppLocalizations l10n) {
  return switch (account) {
    PaymentAccount.wechat => l10n.ledgerAccountWechat,
    PaymentAccount.alipay => l10n.ledgerAccountAlipay,
    PaymentAccount.bankCard => l10n.ledgerAccountBankCard,
    PaymentAccount.creditCard => l10n.ledgerAccountCreditCard,
    PaymentAccount.cash => l10n.ledgerAccountCash,
    PaymentAccount.other => l10n.ledgerAccountOther,
  };
}

class _DashboardMonthlyGoalsCard extends StatelessWidget {
  const _DashboardMonthlyGoalsCard({
    super.key,
    required this.summary,
    required this.onTap,
  });

  final MonthlyGoalsSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final successColor = isDark
        ? const Color(0xFF34D399)
        : const Color(0xFF059669);
    final overallRatio = (summary.overallProgressBps / 10000).clamp(0.0, 1.0);
    final visibleGoals = summary.goals.take(3).toList(growable: false);

    return ElevatedSurfaceCard(
      useLiquidGlass: false,
      enableRefraction: false,
      onTap: onTap,
      padding: const EdgeInsets.all(CoinPouchSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.flag_rounded,
                size: 18,
                color: colorScheme.primary,
              ),
              const SizedBox(width: CoinPouchSpacing.xs),
              Expanded(
                child: Text(
                  l10n.monthlyGoalsCardTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              StatusBadge(
                label: '${summary.completedCount}/${summary.totalCount}',
                icon: Icons.flag_rounded,
                tone:
                    summary.totalCount > 0 &&
                        summary.completedCount >= summary.totalCount
                    ? StatusBadgeTone.success
                    : StatusBadgeTone.info,
                compact: true,
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: colorScheme.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: CoinPouchSpacing.xs),
          ClipRRect(
            borderRadius: CoinPouchRadius.pillBorderRadius,
            child: Container(
              height: 6,
              color: colorScheme.surfaceContainerHigh,
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(
                widthFactor: overallRatio,
                child: Container(
                  decoration: BoxDecoration(
                    color:
                        summary.totalCount > 0 &&
                            summary.completedCount >= summary.totalCount
                        ? successColor
                        : colorScheme.primary,
                    borderRadius: CoinPouchRadius.pillBorderRadius,
                  ),
                ),
              ),
            ),
          ),
          if (visibleGoals.isNotEmpty) ...<Widget>[
            const SizedBox(height: CoinPouchSpacing.sm),
            for (var i = 0; i < visibleGoals.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(height: CoinPouchSpacing.xs),
              _DashboardMonthlyGoalItemRow(
                goal: visibleGoals[i],
                successColor: successColor,
              ),
            ],
          ],
          const SizedBox(height: CoinPouchSpacing.xs),
          Text(
            l10n.monthlyGoalsResetHint,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardMonthlyGoalItemRow extends StatelessWidget {
  const _DashboardMonthlyGoalItemRow({
    required this.goal,
    required this.successColor,
  });

  final MonthlyGoalProgress goal;
  final Color successColor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final title = switch (goal.definition.kind) {
      MonthlyGoalKind.ledgerDaysLogged =>
        l10n.monthlyGoalLedgerDaysTitle(goal.targetValue),
      MonthlyGoalKind.budgetSafeStreak =>
        l10n.monthlyGoalBudgetStreakTitle(goal.targetValue),
      MonthlyGoalKind.monthlyBackupCompleted =>
        l10n.monthlyGoalBackupTitle(goal.targetValue),
      MonthlyGoalKind.savingsDepositCount =>
        l10n.monthlyGoalPiggyDepositsTitle(goal.targetValue),
    };
    final trailingText = goal.isCompleted
        ? l10n.monthlyGoalsCompletedBadge
        : switch (goal.definition.kind) {
            MonthlyGoalKind.ledgerDaysLogged ||
            MonthlyGoalKind.budgetSafeStreak =>
              l10n.monthlyGoalsRemainingDays(goal.remainingValue),
            MonthlyGoalKind.monthlyBackupCompleted ||
            MonthlyGoalKind.savingsDepositCount =>
              l10n.monthlyGoalsRemainingTimes(goal.remainingValue),
          };
    final ratio = (goal.progressBps / 10000).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: CoinPouchSpacing.xs),
            Text(
              trailingText,
              style: theme.textTheme.labelSmall?.tabular.copyWith(
                color: goal.isCompleted
                    ? successColor
                    : colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: CoinPouchRadius.pillBorderRadius,
          child: Container(
            height: 4,
            color: colorScheme.surfaceContainerHigh,
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: ratio,
              child: Container(
                decoration: BoxDecoration(
                  color: goal.isCompleted
                      ? successColor
                      : colorScheme.primary.withValues(alpha: 0.78),
                  borderRadius: CoinPouchRadius.pillBorderRadius,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
