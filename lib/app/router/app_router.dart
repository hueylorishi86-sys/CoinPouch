import 'package:coinpouch/features/piggy_bank/piggy_bank.dart';
// ignore: depend_on_referenced_packages
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageTransition;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/domain/entities.dart' show MonthlyBudget, toUtcCalendarDate;
import '../../core/domain/enums.dart';
import '../../core/money/money.dart';
import '../../core/widgets/widgets.dart';
import '../../features/bill_import/bill_import.dart';
import '../../features/claims/presentation/claim_detail_screen.dart';
import '../../features/claims/presentation/receipt_capture_screen.dart';
import '../../features/dashboard/dashboard.dart';
import '../../features/dashboard/presentation/coinpouch_shield_screen.dart';
import '../../features/ledger/domain/ledger_subscription_bridge.dart';
import '../../features/ledger/presentation/presentation.dart';
import '../../features/onboarding/onboarding.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/settings/presentation/work_mode_provider.dart';
import '../../features/subscriptions/presentation/presentation.dart';
import '../platform/share_intent_channel.dart';
import '../theme/coinpouch_theme.dart';
import 'app_shell_scaffold.dart';
import 'workspace_hub_screen.dart';

/// Canonical GoRouter path constants matching `docs/UI_SPECS.md` §5.3 and
/// `docs/UI_V2_UPGRADE_SPEC.md` §2.1.
abstract final class AppRoutePaths {
  static const String onboarding = '/onboarding';
  static const String dashboard = '/dashboard';
  static const String workspace = '/workspace';
  static const String ledger = '/ledger';
  static const String billImport = '/bill-import';
  static const String claims = '/claims';
  static const String claimDetail = '/claims/:projectId';
  static const String receiptCapture = '/receipt/capture';
  static const String captureAlias = '/capture';
  static const String receiptEdit = '/receipt/:expenseId/edit';
  static const String subscriptions = '/subscriptions';
  static const String subscriptionNew = '/subscriptions/new';
  static const String subscriptionDetail = '/subscriptions/:subscriptionId';
  static const String subscriptionEdit = '/subscriptions/:subscriptionId/edit';
  static const String piggyBank = '/piggy-bank';
  static const String shield = '/shield';
  static const String settings = '/settings';

  static String shieldPath({bool focusReceipt = false}) =>
      focusReceipt ? '$shield?focus=receipt' : shield;

  static String onboardingPath({bool replay = false}) =>
      replay ? '$onboarding?replay=true' : onboarding;

  static String workspacePath({
    String? ledgerView,
    String? claimsFilter,
    String? claimsAction,
  }) {
    final params = <String, String>{
      if (ledgerView != null && ledgerView.isNotEmpty) 'view': ledgerView,
      if (claimsFilter != null && claimsFilter.isNotEmpty)
        'filter': claimsFilter,
      if (claimsAction != null && claimsAction.isNotEmpty)
        'action': claimsAction,
    };
    if (params.isEmpty) {
      return workspace;
    }
    return Uri(path: workspace, queryParameters: params).toString();
  }

  static String ledgerPath({String? view}) => view == null || view.isEmpty
      ? ledger
      : Uri(path: ledger, queryParameters: <String, String>{'view': view})
            .toString();

  static String claimsPath({String? filter, String? action}) {
    final params = <String, String>{
      if (filter != null && filter.isNotEmpty) 'filter': filter,
      if (action != null && action.isNotEmpty) 'action': action,
    };
    if (params.isEmpty) {
      return claims;
    }
    return Uri(path: claims, queryParameters: params).toString();
  }

  static String claimDetailPath(String projectId, {bool openExport = false}) =>
      openExport ? '/claims/$projectId?openExport=true' : '/claims/$projectId';

  static String receiptEditPath(String expenseId) => '/receipt/$expenseId/edit';

  static String subscriptionDetailPath(String subscriptionId) =>
      '/subscriptions/$subscriptionId';

  static String subscriptionEditPath(String subscriptionId) =>
      '/subscriptions/$subscriptionId/edit';

  static String subscriptionNewPath({String? templateId}) => templateId == null
      ? subscriptionNew
      : '$subscriptionNew?templateId=${Uri.encodeQueryComponent(templateId)}';

  static String settingsPath({String? action}) => action == null || action.isEmpty
      ? settings
      : Uri(path: settings, queryParameters: <String, String>{'action': action})
            .toString();
}

/// Named route identifiers for programmatic `context.goNamed` / `context.pushNamed`.
abstract final class AppRouteNames {
  static const String onboarding = 'onboarding';
  static const String dashboard = 'dashboard';
  static const String workspace = 'workspace';
  static const String ledger = 'ledger';
  static const String billImport = 'billImport';
  static const String claims = 'claims';
  static const String claimDetail = 'claimDetail';
  static const String receiptCapture = 'receiptCapture';
  static const String receiptEdit = 'receiptEdit';
  static const String subscriptions = 'subscriptions';
  static const String subscriptionNew = 'subscriptionNew';
  static const String subscriptionDetail = 'subscriptionDetail';
  static const String subscriptionEdit = 'subscriptionEdit';
  static const String piggyBank = 'piggyBank';
  static const String shield = 'shield';
  static const String settings = 'settings';
}

/// Shared cohesive route transition: iOS-style [CupertinoPageTransition]
/// (`300ms` enter / `260ms` exit) for horizontal push/pop routes, and subtle
/// vertical slide + fade (`220ms` enter / `180ms` exit) for vertical capture
/// sheets, honoring platform reduced-motion settings cleanly.
CustomTransitionPage<T> buildCoinPouchPage<T>({
  required GoRouterState state,
  required Widget child,
  BuildContext? context,
  Axis slideAxis = Axis.horizontal,
}) {
  final enter = slideAxis == Axis.horizontal
      ? const Duration(milliseconds: 300)
      : const Duration(milliseconds: 220);
  final exit = slideAxis == Axis.horizontal
      ? const Duration(milliseconds: 260)
      : const Duration(milliseconds: 180);
  final transitionDuration = context != null
      ? CoinPouchMotion.resolveDuration(context, enter)
      : enter;
  final reverseTransitionDuration = context != null
      ? CoinPouchMotion.resolveDuration(context, exit)
      : exit;

  return CustomTransitionPage<T>(
    key: state.pageKey,
    transitionDuration: transitionDuration,
    reverseTransitionDuration: reverseTransitionDuration,
    child: DynamicGlassBackdrop(
      accentSeed: state.matchedLocation.hashCode.abs() % 7,
      child: child,
    ),
    transitionsBuilder:
        (transitionContext, animation, secondaryAnimation, pageChild) {
          if (MediaQuery.disableAnimationsOf(transitionContext)) {
            return pageChild;
          }
          if (slideAxis == Axis.horizontal) {
            return CupertinoPageTransition(
              primaryRouteAnimation: animation,
              secondaryRouteAnimation: secondaryAnimation,
              linearTransition: false,
              child: pageChild,
            );
          }
          final curved = CurvedAnimation(
            parent: animation,
            curve: CoinPouchMotion.emphasizedDecel,
            reverseCurve: CoinPouchMotion.exitCurve,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.04),
                end: Offset.zero,
              ).animate(curved),
              child: pageChild,
            ),
          );
        },
  );
}

ReceiptCaptureMode? _parseCaptureMode(String? raw) =>
    switch (raw?.toLowerCase()) {
      'camera' => ReceiptCaptureMode.camera,
      'gallery' => ReceiptCaptureMode.gallery,
      'pdf' => ReceiptCaptureMode.pdf,
      'manual' => ReceiptCaptureMode.manual,
      _ => null,
    };

AttachmentFileType? _parseAttachmentFileType(String? raw) =>
    switch (raw?.toLowerCase()) {
      'pdf' => AttachmentFileType.pdf,
      'image' => AttachmentFileType.image,
      _ => null,
    };

void _navigateWithRouter(
  GoRouter? router,
  String location, {
  bool push = true,
  Object? extra,
}) {
  if (router == null) {
    return;
  }
  if (push) {
    // ignore: discarded_futures
    router.push(location, extra: extra);
  } else {
    router.go(location, extra: extra);
  }
}

void _openQuickEntrySheet(BuildContext context) {
  final router = GoRouter.maybeOf(context);
  // ignore: discarded_futures
  showQuickEntryCalculatorSheet(
    context,
    onPromoteToSubscription: (prefill) => _navigateWithRouter(
      router,
      AppRoutePaths.subscriptionNew,
      push: true,
      extra: prefill,
    ),
    onNavigate: (location, {bool push = true, Object? extra}) =>
        _navigateWithRouter(router, location, push: push, extra: extra),
  );
}

void _openMonthlyBudgetSheetFromDashboard(BuildContext context) {
  final container = ProviderScope.containerOf(context, listen: false);
  final selectedMonth = container.read(dashboardSelectedMonthProvider);
  final summary = container.read(dashboardV2SummaryProvider).value;
  final baseCurrency =
      summary?.displayCurrency ??
      CurrencyRegistry.of(container.read(dashboardBaseCurrencyProvider)).code;
  final yearMonth = MonthlyBudget.formatYearMonth(
    selectedMonth.year,
    selectedMonth.month,
  );
  final budgetHealth = summary?.ledgerSummary.budgetHealth;
  final todayUtc =
      summary?.todayUtc ??
      toUtcCalendarDate(container.read(dashboardClockProvider)().toUtc());
  final effectiveSpent =
      budgetHealth?.effectiveSpent ??
      summary?.ledgerSummary.personalNetExpense;

  // ignore: discarded_futures
  showMonthlyBudgetSheet(
    context,
    yearMonth: yearMonth,
    currencyCode: budgetHealth?.budgetLimit.currencyCode ?? baseCurrency,
    currentBudget: budgetHealth?.budgetLimit,
    initialExcludeReimbursable: budgetHealth?.excludeReimbursable ?? true,
    referenceTodayUtc: todayUtc,
    currentMonthEffectiveSpent: effectiveSpent,
  );
}

void _syncWorkModeFromRoute(BuildContext context, WorkMode targetMode) {
  try {
    final container = ProviderScope.containerOf(context, listen: false);
    if (container.read(workModeProvider) == targetMode) {
      return;
    }
    final notifier = container.read(workModeProvider.notifier);
    final expectedRevision = notifier.revision;
    final router = GoRouter.maybeOf(context);
    Future<void>.microtask(() {
      try {
        if (notifier.revision != expectedRevision) {
          return;
        }
        if (router != null) {
          final currentPath = router.state.uri.path;
          if (targetMode == WorkMode.claims &&
              currentPath == AppRoutePaths.ledger) {
            return;
          }
          if (targetMode == WorkMode.ledger &&
              currentPath == AppRoutePaths.claims) {
            return;
          }
        }
        // ignore: discarded_futures
        notifier.syncFromRoute(
          targetMode,
          expectedRevision: expectedRevision,
        );
      } catch (_) {
        // Container disposed before microtask ran; safe to ignore.
      }
    });
  } catch (_) {
    // Standalone router test without a ProviderScope; safe to ignore.
  }
}

/// V2.0 contextual shell `+` FAB handler (bookkeeping-first 4-tab order):
/// - Branch 0 (Workspace Hub / 记账主页): 1-tap [showQuickEntryCalculatorSheet]
///   when `WorkMode.ledger`, or [showQuickCaptureSheet] when `WorkMode.claims`.
/// - Branch 1 (Subscriptions / 订阅): pushes `/subscriptions/new`.
/// - Branch 2 (Dashboard / 总览): opens [showQuickCaptureSheet] wired with quick entry.
void handleV2ShellQuickAdd(BuildContext context, int branchIndex) {
  final router = GoRouter.maybeOf(context);
  if (branchIndex == 1) {
    _navigateWithRouter(router, AppRoutePaths.subscriptionNew, push: true);
    return;
  }

  if (branchIndex == 0) {
    WorkMode activeMode = WorkMode.ledger;
    try {
      activeMode = ProviderScope.containerOf(
        context,
        listen: false,
      ).read(workModeProvider);
    } catch (_) {
      activeMode = WorkMode.ledger;
    }
    if (activeMode == WorkMode.ledger) {
      _openQuickEntrySheet(context);
      return;
    }
  }

  // ignore: discarded_futures
  showQuickCaptureSheet(
    context,
    onOpenQuickEntry: () => _openQuickEntrySheet(context),
    onNavigate: (location) {
      final isShellRoute =
          location == AppRoutePaths.claims ||
          location.startsWith('${AppRoutePaths.claims}?') ||
          location == AppRoutePaths.workspace ||
          location.startsWith('${AppRoutePaths.workspace}?') ||
          location == AppRoutePaths.ledger ||
          location.startsWith('${AppRoutePaths.ledger}?');
      _navigateWithRouter(router, location, push: !isShellRoute);
    },
  );
}

/// Injectable route widget builders wired by default to the full V2 feature
/// screens (overridable in isolated tests via [appRouteBuildersProvider]).
@immutable
final class AppRouteBuilders {
  const AppRouteBuilders({
    this.onboardingBuilder = _defaultOnboardingBuilder,
    this.dashboardBuilder = _defaultDashboardBuilder,
    this.workspaceBuilder = _defaultWorkspaceBuilder,
    this.claimsBuilder,
    this.claimDetailBuilder = _defaultClaimDetailBuilder,
    this.receiptCaptureBuilder = _defaultReceiptCaptureBuilder,
    this.receiptEditBuilder = _defaultReceiptEditBuilder,
    this.billImportBuilder = _defaultBillImportBuilder,
    this.subscriptionsBuilder = _defaultSubscriptionsBuilder,
    this.subscriptionNewBuilder = _defaultSubscriptionNewBuilder,
    this.subscriptionDetailBuilder = _defaultSubscriptionDetailBuilder,
    this.subscriptionEditBuilder = _defaultSubscriptionEditBuilder,
    this.piggyBankBuilder = _defaultPiggyBankBuilder,
    this.shieldBuilder = _defaultShieldBuilder,
    this.settingsBuilder = _defaultSettingsBuilder,
    this.onQuickAddPressed = handleV2ShellQuickAdd,
    this.onCenterAddPressed = _openQuickEntrySheet,
  });

  final Widget Function(
    BuildContext context,
    GoRouterState state,
    bool isReplay,
  )
  onboardingBuilder;
  final Widget Function(BuildContext context, GoRouterState state)
  dashboardBuilder;
  final Widget Function(BuildContext context, GoRouterState state)
  workspaceBuilder;

  /// Optional legacy override for Tab 2; when null, [workspaceBuilder] is used.
  final Widget Function(BuildContext context, GoRouterState state)?
  claimsBuilder;
  final Widget Function(
    BuildContext context,
    GoRouterState state,
    String projectId,
    bool openExport,
  )
  claimDetailBuilder;
  final Widget Function(
    BuildContext context,
    GoRouterState state,
    SharedAttachmentPayload? payload,
  )
  receiptCaptureBuilder;
  final Widget Function(
    BuildContext context,
    GoRouterState state,
    String expenseId,
  )
  receiptEditBuilder;
  final Widget Function(
    BuildContext context,
    GoRouterState state,
    SharedBillFilePayload? initialSharedFile,
  )
  billImportBuilder;
  final Widget Function(BuildContext context, GoRouterState state)
  subscriptionsBuilder;
  final Widget Function(
    BuildContext context,
    GoRouterState state,
    String? templateId,
  )
  subscriptionNewBuilder;
  final Widget Function(
    BuildContext context,
    GoRouterState state,
    String subscriptionId,
  )
  subscriptionDetailBuilder;
  final Widget Function(
    BuildContext context,
    GoRouterState state,
    String subscriptionId,
  )
  subscriptionEditBuilder;
  final Widget Function(BuildContext context, GoRouterState state)
  piggyBankBuilder;
  final Widget Function(BuildContext context, GoRouterState state)
  shieldBuilder;
  final Widget Function(BuildContext context, GoRouterState state)
  settingsBuilder;
  final void Function(BuildContext context, int branchIndex) onQuickAddPressed;
  final void Function(BuildContext context) onCenterAddPressed;

  static Widget _defaultOnboardingBuilder(
    BuildContext context,
    GoRouterState state,
    bool isReplay,
  ) => OnboardingScreen(isReplay: isReplay);

  static Widget _defaultDashboardBuilder(
    BuildContext context,
    GoRouterState state,
  ) => DashboardScreen(
    onOpenQuickEntry: () => _openQuickEntrySheet(context),
    onOpenBudgetSheet: () => _openMonthlyBudgetSheetFromDashboard(context),
    onSwitchWorkMode: (mode) {
      final container = ProviderScope.containerOf(context, listen: false);
      // ignore: discarded_futures
      container.read(workModeProvider.notifier).setMode(mode);
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        router.go(
          mode == WorkMode.claims
              ? AppRoutePaths.workspacePath(claimsFilter: 'unreimbursed')
              : AppRoutePaths.workspace,
        );
      }
    },
  );

  static Widget _defaultWorkspaceBuilder(
    BuildContext context,
    GoRouterState state,
  ) {
    final router = GoRouter.maybeOf(context);
    return WorkspaceHubScreen(
      initialLedgerView: state.uri.queryParameters['view'],
      initialClaimsFilter: state.uri.queryParameters['filter'],
      initialClaimsAction: state.uri.queryParameters['action'],
      onOpenClaimProject: (projectId, {openExport = false}) {
        _navigateWithRouter(
          router,
          AppRoutePaths.claimDetailPath(projectId, openExport: openExport),
          push: true,
        );
      },
      onNavigate: (location, {bool push = true, Object? extra}) =>
          _navigateWithRouter(router, location, push: push, extra: extra),
    );
  }

  static Widget _defaultClaimDetailBuilder(
    BuildContext context,
    GoRouterState state,
    String projectId,
    bool openExport,
  ) => ClaimDetailScreen(
    projectId: projectId,
    openExportOnStart: openExport,
    onEditExpense: (expenseId, _) {
      // ignore: discarded_futures
      context.push(AppRoutePaths.receiptEditPath(expenseId));
    },
  );

  static Widget _defaultReceiptCaptureBuilder(
    BuildContext context,
    GoRouterState state,
    SharedAttachmentPayload? payload,
  ) {
    final query = state.uri.queryParameters;
    return ReceiptCaptureScreen(
      projectId: payload?.preselectedProjectId ?? query['projectId'],
      expenseId: payload?.targetExpenseId ?? query['expenseId'],
      initialMode: _parseCaptureMode(query['mode']),
      initialFilePath: query['filePath'],
      initialFileType: _parseAttachmentFileType(query['fileType']),
      sharedPayload: payload,
    );
  }

  static Widget _defaultReceiptEditBuilder(
    BuildContext context,
    GoRouterState state,
    String expenseId,
  ) => ReceiptCaptureScreen(expenseId: expenseId);

  static Widget _defaultBillImportBuilder(
    BuildContext context,
    GoRouterState state,
    SharedBillFilePayload? initialSharedFile,
  ) {
    final router = GoRouter.maybeOf(context);
    return BillImportScreen(
      initialSharedFile: initialSharedFile,
      onNavigate: (location, {bool push = true}) =>
          _navigateWithRouter(router, location, push: push),
    );
  }

  static Widget _defaultSubscriptionsBuilder(
    BuildContext context,
    GoRouterState state,
  ) => SubscriptionsScreen(
    initialFilter: state.uri.queryParameters['filter'],
  );

  static Widget _defaultSubscriptionNewBuilder(
    BuildContext context,
    GoRouterState state,
    String? templateId,
  ) {
    final prefill = state.extra is SubscriptionPrefillFromLedger
        ? state.extra! as SubscriptionPrefillFromLedger
        : null;
    return SubscriptionFormScreen(
      templateId: templateId,
      prefill: prefill,
    );
  }

  static Widget _defaultSubscriptionDetailBuilder(
    BuildContext context,
    GoRouterState state,
    String subscriptionId,
  ) => SubscriptionDetailScreen(subscriptionId: subscriptionId);

  static Widget _defaultSubscriptionEditBuilder(
    BuildContext context,
    GoRouterState state,
    String subscriptionId,
  ) => SubscriptionFormScreen(subscriptionId: subscriptionId);

  static Widget _defaultPiggyBankBuilder(
    BuildContext context,
    GoRouterState state,
  ) => const PiggyBankScreen();

  static Widget _defaultShieldBuilder(
    BuildContext context,
    GoRouterState state,
  ) {
    final year = int.tryParse(state.uri.queryParameters['year'] ?? '');
    final month = int.tryParse(state.uri.queryParameters['month'] ?? '');
    return CoinPouchShieldScreen(
      initialYear: year,
      initialMonth: month,
    );
  }

  static Widget _defaultSettingsBuilder(
    BuildContext context,
    GoRouterState state,
  ) => SettingsScreen(
    initialAction: state.uri.queryParameters['action'],
  );
}

final appRouteBuildersProvider = Provider<AppRouteBuilders>(
  (ref) => const AppRouteBuilders(),
);

/// Builds the application's [GoRouter] with 4-tab bookkeeping-first
/// [StatefulShellRoute.indexedStack] (Workspace Hub [Ledger <-> Claims],
/// Subscriptions, Overview, Settings) plus root-level deep-link routes for
/// Piggy Bank, Shield, Claim Detail, Receipt Capture/Edit, Bill Import, and
/// Subscription Detail/Editor.
GoRouter createAppRouter({
  AppRouteBuilders builders = const AppRouteBuilders(),
  String initialLocation = AppRoutePaths.workspace,
  Listenable? refreshListenable,
  GoRouterRedirect? redirect,
}) {
  final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');
  final workspaceBranchKey = GlobalKey<NavigatorState>(
    debugLabel: 'workspaceBranch',
  );
  final subscriptionsBranchKey = GlobalKey<NavigatorState>(
    debugLabel: 'subscriptionsBranch',
  );
  final dashboardBranchKey = GlobalKey<NavigatorState>(
    debugLabel: 'dashboardBranch',
  );
  final settingsBranchKey = GlobalKey<NavigatorState>(
    debugLabel: 'settingsBranch',
  );

  Widget buildCaptureRoute(BuildContext context, GoRouterState state) {
    final payload = state.extra is SharedAttachmentPayload
        ? state.extra! as SharedAttachmentPayload
        : null;
    return builders.receiptCaptureBuilder(context, state, payload);
  }

  final workspaceTabBuilder = builders.claimsBuilder ?? builders.workspaceBuilder;

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: initialLocation,
    refreshListenable: refreshListenable,
    redirect: redirect,
    routes: [
      GoRoute(
        path: '/',
        redirect: (context, state) => AppRoutePaths.workspace,
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutePaths.onboarding,
        name: AppRouteNames.onboarding,
        pageBuilder: (context, state) {
          final isReplay = state.uri.queryParameters['replay'] == 'true';
          final duration = CoinPouchMotion.resolveDuration(
            context,
            CoinPouchMotion.enterStandard,
          );
          final reverseDuration = CoinPouchMotion.resolveDuration(
            context,
            CoinPouchMotion.exitStandard,
          );
          return CustomTransitionPage<void>(
            key: state.pageKey,
            transitionDuration: duration,
            reverseTransitionDuration: reverseDuration,
            child: builders.onboardingBuilder(context, state, isReplay),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return FadeTransition(
                    opacity: CurvedAnimation(
                      parent: animation,
                      curve: CoinPouchMotion.enterCurve,
                      reverseCurve: CoinPouchMotion.exitCurve,
                    ),
                    child: child,
                  );
                },
          );
        },
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShellScaffold(
            navigationShell: navigationShell,
            onQuickAddPressed: builders.onQuickAddPressed,
            onCenterAddPressed: builders.onCenterAddPressed,
          );
        },
        branches: [
          StatefulShellBranch(
            navigatorKey: workspaceBranchKey,
            routes: [
              GoRoute(
                path: AppRoutePaths.workspace,
                name: AppRouteNames.workspace,
                builder: workspaceTabBuilder,
              ),
              GoRoute(
                path: AppRoutePaths.ledger,
                name: AppRouteNames.ledger,
                redirect: (context, state) {
                  _syncWorkModeFromRoute(context, WorkMode.ledger);
                  return AppRoutePaths.workspacePath(
                    ledgerView: state.uri.queryParameters['view'],
                  );
                },
              ),
              GoRoute(
                path: AppRoutePaths.claims,
                name: AppRouteNames.claims,
                redirect: (context, state) {
                  _syncWorkModeFromRoute(context, WorkMode.claims);
                  return AppRoutePaths.workspacePath(
                    claimsFilter: state.uri.queryParameters['filter'],
                    claimsAction: state.uri.queryParameters['action'],
                  );
                },
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: subscriptionsBranchKey,
            routes: [
              GoRoute(
                path: AppRoutePaths.subscriptions,
                name: AppRouteNames.subscriptions,
                builder: builders.subscriptionsBuilder,
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: dashboardBranchKey,
            routes: [
              GoRoute(
                path: AppRoutePaths.dashboard,
                name: AppRouteNames.dashboard,
                builder: builders.dashboardBuilder,
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: settingsBranchKey,
            routes: [
              GoRoute(
                path: AppRoutePaths.settings,
                name: AppRouteNames.settings,
                builder: builders.settingsBuilder,
              ),
            ],
          ),
        ],
      ),
      // Full-screen detail & capture deep links (rendered above bottom NavigationBar)
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutePaths.piggyBank,
        name: AppRouteNames.piggyBank,
        pageBuilder: (context, state) => buildCoinPouchPage<void>(
          context: context,
          state: state,
          child: builders.piggyBankBuilder(context, state),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutePaths.shield,
        name: AppRouteNames.shield,
        pageBuilder: (context, state) => buildCoinPouchPage<void>(
          context: context,
          state: state,
          child: builders.shieldBuilder(context, state),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutePaths.claimDetail,
        name: AppRouteNames.claimDetail,
        pageBuilder: (context, state) {
          final projectId = state.pathParameters['projectId']!;
          final openExport = state.uri.queryParameters['openExport'] == 'true';
          return buildCoinPouchPage<void>(
            context: context,
            state: state,
            child: builders.claimDetailBuilder(
              context,
              state,
              projectId,
              openExport,
            ),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutePaths.receiptCapture,
        name: AppRouteNames.receiptCapture,
        pageBuilder: (context, state) => buildCoinPouchPage<void>(
          context: context,
          state: state,
          slideAxis: Axis.vertical,
          child: buildCaptureRoute(context, state),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutePaths.captureAlias,
        pageBuilder: (context, state) => buildCoinPouchPage<void>(
          context: context,
          state: state,
          slideAxis: Axis.vertical,
          child: buildCaptureRoute(context, state),
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutePaths.receiptEdit,
        name: AppRouteNames.receiptEdit,
        pageBuilder: (context, state) {
          final expenseId = state.pathParameters['expenseId']!;
          return buildCoinPouchPage<void>(
            context: context,
            state: state,
            child: builders.receiptEditBuilder(context, state, expenseId),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutePaths.billImport,
        name: AppRouteNames.billImport,
        pageBuilder: (context, state) {
          final payload = state.extra is SharedBillFilePayload
              ? state.extra! as SharedBillFilePayload
              : null;
          return buildCoinPouchPage<void>(
            context: context,
            state: state,
            child: builders.billImportBuilder(context, state, payload),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutePaths.subscriptionNew,
        name: AppRouteNames.subscriptionNew,
        pageBuilder: (context, state) {
          final templateId = state.uri.queryParameters['templateId'];
          return buildCoinPouchPage<void>(
            context: context,
            state: state,
            child: builders.subscriptionNewBuilder(context, state, templateId),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutePaths.subscriptionEdit,
        name: AppRouteNames.subscriptionEdit,
        pageBuilder: (context, state) {
          final subscriptionId = state.pathParameters['subscriptionId']!;
          return buildCoinPouchPage<void>(
            context: context,
            state: state,
            child: builders.subscriptionEditBuilder(
              context,
              state,
              subscriptionId,
            ),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutePaths.subscriptionDetail,
        name: AppRouteNames.subscriptionDetail,
        pageBuilder: (context, state) {
          final subscriptionId = state.pathParameters['subscriptionId']!;
          return buildCoinPouchPage<void>(
            context: context,
            state: state,
            child: builders.subscriptionDetailBuilder(
              context,
              state,
              subscriptionId,
            ),
          );
        },
      ),
    ],
  );
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final builders = ref.watch(appRouteBuildersProvider);
  final router = createAppRouter(
    builders: builders,
  );
  ref.onDispose(router.dispose);
  return router;
});
