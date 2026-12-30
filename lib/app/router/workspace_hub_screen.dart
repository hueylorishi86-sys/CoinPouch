import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/domain/enums.dart';
import '../../core/widgets/widgets.dart';
import '../../features/claims/presentation/claims_list_screen.dart';
import '../../features/ledger/data/v3_insights_providers.dart';
import '../../features/ledger/presentation/ledger_screen.dart';
import '../../features/settings/presentation/work_mode_provider.dart';
import '../l10n/l10n_extensions.dart';
import '../theme/leakguard_theme.dart';
import 'app_router.dart';

/// Tab 0 (Default Home) dual-mode Workspace Hub hosting BOTH [LedgerScreen]
/// (`WorkMode.ledger`) and [ClaimsListScreen] (`WorkMode.claims`) inside a
/// direct [IndexedStack] so scroll positions and active filters survive mode
/// toggles with zero Impeller offscreen `saveLayer` flicker.
class WorkspaceHubScreen extends ConsumerWidget {
  const WorkspaceHubScreen({
    super.key,
    this.initialLedgerView,
    this.initialClaimsFilter,
    this.initialClaimsAction,
    this.onOpenClaimProject,
    this.onNavigate,
  });

  /// Optional Ledger sub-view deep-link (`'charts'`, `'calendar'`, or `'timeline'`).
  final String? initialLedgerView;

  /// Optional Claims filter deep-link (`'reimburse'`, `'lend'`, `'borrow'`, `'settled'`, etc.).
  final String? initialClaimsFilter;

  /// Optional Claims action deep-link (`'new'` opens quick settlement sheet).
  final String? initialClaimsAction;

  /// Optional callback forwarded to [ClaimsListScreen.onOpenProject].
  final void Function(String projectId, {bool openExport})? onOpenClaimProject;

  /// Optional callback forwarded to [LedgerScreen.onNavigate].
  final void Function(String location, {bool push, Object? extra})? onNavigate;

  void _openShield(BuildContext context) {
    LeakGuardHaptics.lightTap();
    if (onNavigate != null) {
      onNavigate!(AppRoutePaths.shield, push: true);
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      // ignore: discarded_futures
      router.push(AppRoutePaths.shield);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final workMode = ref.watch(workModeProvider);
    LeakGuardShieldSummary? shieldSummary;
    try {
      shieldSummary = ref.watch(currentMonthShieldSummaryProvider).value;
    } catch (_) {
      shieldSummary = null;
    }

    final compactLabels =
        MediaQuery.textScalerOf(context).scale(14) >= 21 ||
        MediaQuery.sizeOf(context).width < 340;
    final ledgerLabel = compactLabels ? l10n.modeLedgerShort : l10n.modeLedger;
    final claimsLabel = compactLabels ? l10n.modeClaimsShort : l10n.modeClaims;

    return Scaffold(
      appBar: BrandAppBar(
        shieldLitCount: shieldSummary?.unlockedBadgeCount,
        shieldTotalCount: shieldSummary?.badges.length,
        onShieldPressed: () => _openShield(context),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: SizedBox(
            height: 52,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                LeakGuardSpacing.md,
                4,
                LeakGuardSpacing.md,
                LeakGuardSpacing.xs,
              ),
              child: Center(
                child: Semantics(
                  label: l10n.a11yModeSwitcher,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: SizedBox(
                      width: double.infinity,
                      child: AnimatedPillToggle<WorkMode>(
                        key: const ValueKey('workspace_mode_switcher'),
                        height: 40,
                        options: <AnimatedPillOption<WorkMode>>[
                          AnimatedPillOption<WorkMode>(
                            value: WorkMode.ledger,
                            label: ledgerLabel,
                            icon: Icons.account_balance_wallet_rounded,
                          ),
                          AnimatedPillOption<WorkMode>(
                            value: WorkMode.claims,
                            label: claimsLabel,
                            icon: Icons.receipt_long_rounded,
                          ),
                        ],
                        selected: workMode,
                        onChanged: (mode) {
                          // ignore: discarded_futures
                          ref.read(workModeProvider.notifier).setMode(mode);
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      body: IndexedStack(
        index: workMode == WorkMode.ledger ? 0 : 1,
        children: <Widget>[
          LedgerScreen(
            embeddedInHub: true,
            initialView: initialLedgerView,
            onNavigate: onNavigate,
          ),
          ClaimsListScreen(
            embeddedInHub: true,
            initialFilter: initialClaimsFilter,
            initialAction: initialClaimsAction,
            onOpenProject: onOpenClaimProject,
          ),
        ],
      ),
    );
  }
}
