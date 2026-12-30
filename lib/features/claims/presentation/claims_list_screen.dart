import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leakguard/app/l10n/l10n_extensions.dart';
import 'package:leakguard/app/router/app_router.dart';
import 'package:leakguard/app/theme/leakguard_theme.dart';
import 'package:leakguard/core/domain/domain.dart';
import 'package:leakguard/core/money/exchange_rate_repository.dart';
import 'package:leakguard/core/money/money.dart';
import 'package:leakguard/core/widgets/widgets.dart';
import 'package:leakguard/features/claims/data/claims_providers.dart';
import 'package:leakguard/features/claims/domain/claims_repository.dart';
import 'package:leakguard/features/ledger/data/ledger_providers.dart';
import 'package:leakguard/features/settings/presentation/settings_providers.dart';
import 'package:leakguard/features/settlements/presentation/quick_settlement_sheet.dart';
import 'package:leakguard/features/settlements/presentation/settlement_payment_sheet.dart';
import 'package:leakguard/features/settlements/settlements.dart';
import 'package:material_ui/material_ui.dart';

import 'claim_detail_screen.dart';
import 'claims_ui_helpers.dart';
import 'export_pack_sheet.dart';

/// Unified 「报销借还」 screen (`/claims`), combining lightweight 1-step
/// [SettlementRecord] entries (reimburse / lend / borrow) with multi-invoice
/// [ReimbursementProject] claim packs, 5 filter chips, integer `Money`
/// summary strip, search, and quick settlement actions.
class ClaimsListScreen extends ConsumerStatefulWidget {
  const ClaimsListScreen({
    super.key,
    this.initialFilter,
    this.initialAction,
    this.showCreateFab = false,
    this.embeddedInHub = false,
    this.onOpenProject,
  });

  /// Optional route filter query (`all`, `reimburse`, `lend`, `borrow`,
  /// `settled`, plus legacy aliases `unreimbursed`, `draft`, `pending`,
  /// `submitted`, `reimbursed`).
  final String? initialFilter;

  /// Optional route action query (`new` opens [showQuickSettlementSheet] once).
  final String? initialAction;

  /// When hosted standalone outside `AppShellScaffold`, callers may enable
  /// an inline quick-record [FloatingActionButton].
  final bool showCreateFab;

  /// When `true`, omits the standalone [Scaffold]/[AppBar] so
  /// `WorkspaceHubScreen` can embed this screen without double AppBars.
  final bool embeddedInHub;

  /// Optional navigation callback overriding default GoRouter/Navigator push.
  final void Function(String projectId, {bool openExport})? onOpenProject;

  @override
  ConsumerState<ClaimsListScreen> createState() => _ClaimsListScreenState();
}

enum _ClaimsFilter { all, reimburse, lend, borrow, settled }

sealed class _UnifiedListEntry {
  const _UnifiedListEntry();

  bool get isSettled;
  DateTime get sortDateUtc;
  DateTime get tieBreakUtc;
}

final class _SettlementEntry extends _UnifiedListEntry {
  const _SettlementEntry(this.record);

  final SettlementRecord record;

  @override
  bool get isSettled => record.isSettled;

  @override
  DateTime get sortDateUtc => record.occurredAtUtc;

  @override
  DateTime get tieBreakUtc => record.createdAtUtc;
}

final class _ProjectEntry extends _UnifiedListEntry {
  const _ProjectEntry(this.project, this.detail);

  final ReimbursementProject project;
  final ProjectDetail? detail;

  @override
  bool get isSettled => project.status == ProjectStatus.reimbursed;

  @override
  DateTime get sortDateUtc => project.updatedAtUtc;

  @override
  DateTime get tieBreakUtc => project.createdAtUtc;
}

class _ClaimsListScreenState extends ConsumerState<ClaimsListScreen> {
  late _ClaimsFilter _selectedFilter;
  bool _searching = false;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _handledInitialAction = false;
  String? _lastHandledRouteActionUri;
  List<ReimbursementProject>? _cachedProjects;
  List<SettlementRecord>? _cachedSettlements;
  final Map<String, ProjectDetail> _cachedDetailsById =
      <String, ProjectDetail>{};

  @override
  void initState() {
    super.initState();
    _selectedFilter = _parseInitialFilter(widget.initialFilter);
    _maybeTriggerInitialAction();
  }

  @override
  void didUpdateWidget(covariant ClaimsListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialFilter != widget.initialFilter &&
        widget.initialFilter != null) {
      _selectedFilter = _parseInitialFilter(widget.initialFilter);
    }
    if (oldWidget.initialAction != widget.initialAction &&
        widget.initialAction != null) {
      _handledInitialAction = false;
      _maybeTriggerInitialAction();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.initialAction != null) {
      return;
    }
    GoRouterState? routerState;
    try {
      routerState = GoRouterState.of(context);
    } catch (_) {
      routerState = null;
    }
    final uri = routerState?.uri;
    final routeAction = uri?.queryParameters['action']?.toLowerCase();
    final uriKey = uri?.toString();
    if (routeAction == 'new' && uriKey != null && uriKey != _lastHandledRouteActionUri) {
      _lastHandledRouteActionUri = uriKey;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        unawaited(_openNewSettlement());
      });
    } else if (routeAction != 'new') {
      _lastHandledRouteActionUri = null;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _maybeTriggerInitialAction() {
    if (_handledInitialAction ||
        widget.initialAction?.toLowerCase() != 'new') {
      return;
    }
    _handledInitialAction = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      // ignore: discarded_futures
      _openNewSettlement();
    });
  }

  _ClaimsFilter _parseInitialFilter(String? raw) =>
      switch (raw?.toLowerCase()) {
        'reimburse' ||
        'unreimbursed' ||
        'draft' ||
        'pending' ||
        'submitted' => _ClaimsFilter.reimburse,
        'lend' => _ClaimsFilter.lend,
        'borrow' => _ClaimsFilter.borrow,
        'settled' || 'reimbursed' => _ClaimsFilter.settled,
        _ => _ClaimsFilter.all,
      };

  SettlementKind get _defaultKindForCurrentFilter => switch (_selectedFilter) {
    _ClaimsFilter.lend => SettlementKind.lend,
    _ClaimsFilter.borrow => SettlementKind.borrow,
    _ => SettlementKind.reimburse,
  };

  void _openProject(String projectId, {bool openExport = false}) {
    if (widget.onOpenProject != null) {
      widget.onOpenProject!(projectId, openExport: openExport);
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      // ignore: discarded_futures
      router.push(
        AppRoutePaths.claimDetailPath(projectId, openExport: openExport),
      );
      return;
    }
    // ignore: discarded_futures
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ClaimDetailScreen(
          projectId: projectId,
          openExportOnStart: openExport,
        ),
      ),
    );
  }

  Future<void> _openNewSettlement({
    SettlementRecord? editing,
    SettlementKind? initialKind,
  }) async {
    final saved = await showQuickSettlementSheet(
      context,
      editing: editing,
      initialKind: editing?.kind ?? initialKind ?? _defaultKindForCurrentFilter,
    );
    if (saved != null && mounted) {
      final l10n = context.l10n;
      final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
      showLeakGuardSnackBar(
        context,
        message: l10n.settlementSavedToast(
          saved.title,
          saved.amount.format(locale: locale),
        ),
      );
    }
  }

  Future<void> _createNewProject() async {
    final defaultCurrency = ref.read(defaultBaseCurrencyProvider);
    final created = await showProjectFormDialog(
      context,
      ref: ref,
      defaultCurrency: defaultCurrency,
    );
    if (created != null && mounted) {
      _openProject(created.id);
    }
  }

  bool _matchesSettlementFilter(SettlementRecord record) =>
      switch (_selectedFilter) {
        _ClaimsFilter.all => true,
        _ClaimsFilter.reimburse =>
          record.isOpen && record.kind == SettlementKind.reimburse,
        _ClaimsFilter.lend =>
          record.isOpen && record.kind == SettlementKind.lend,
        _ClaimsFilter.borrow =>
          record.isOpen && record.kind == SettlementKind.borrow,
        _ClaimsFilter.settled => record.isSettled,
      };

  bool _matchesProjectFilter(ReimbursementProject project) =>
      switch (_selectedFilter) {
        _ClaimsFilter.all => true,
        _ClaimsFilter.reimburse => project.status != ProjectStatus.reimbursed,
        _ClaimsFilter.lend => false,
        _ClaimsFilter.borrow => false,
        _ClaimsFilter.settled => project.status == ProjectStatus.reimbursed,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final projectsAsync = ref.watch(projectsStreamProvider);
    final settlementsAsync = ref.watch(settlementsStreamProvider);

    if (projectsAsync.value != null) {
      _cachedProjects = projectsAsync.value;
    }
    if (settlementsAsync.value != null) {
      _cachedSettlements = settlementsAsync.value;
    }

    final hasProjectsError = projectsAsync.hasError;
    final hasSettlementsError =
        settlementsAsync.hasError &&
        settlementsAsync.error is! UnimplementedError &&
        !settlementsAsync.error.toString().contains('UnimplementedError');

    final resolvedProjects = projectsAsync.value ?? _cachedProjects;
    final resolvedSettlements =
        settlementsAsync.value ??
        _cachedSettlements ??
        const <SettlementRecord>[];

    final Widget innerBody;
    if (hasProjectsError || hasSettlementsError) {
      innerBody = _buildErrorState(context);
    } else if (resolvedProjects == null) {
      innerBody = const Center(child: CircularProgressIndicator());
    } else {
      innerBody = _buildContent(
        context,
        allSettlements: resolvedSettlements,
        allProjects: resolvedProjects,
      );
    }

    final bodyContent = SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: LeakGuardBreakpoints.tabletContentMaxWidth,
          ),
          child: innerBody,
        ),
      ),
    );

    if (widget.embeddedInHub) {
      return bodyContent;
    }

    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                key: const ValueKey('claims_search_field'),
                controller: _searchController,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: l10n.claimsSearchHint,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                ),
                onChanged: (value) {
                  setState(() => _searchQuery = value.trim().toLowerCase());
                },
              )
            : Text(l10n.claimsTitle),
        actions: [
          IconButton(
            key: const ValueKey('claims_search_toggle'),
            tooltip: _searching ? l10n.actionClose : l10n.actionSearch,
            onPressed: () {
              setState(() {
                _searching = !_searching;
                if (!_searching) {
                  _searchController.clear();
                  _searchQuery = '';
                }
              });
            },
            icon: Icon(_searching ? Icons.close_rounded : Icons.search_rounded),
          ),
        ],
      ),
      floatingActionButton: widget.showCreateFab
          ? FloatingActionButton.extended(
              key: const ValueKey('claims_create_fab'),
              onPressed: _openNewSettlement,
              icon: const Icon(Icons.add_rounded),
              label: Text(l10n.settlementNewAction),
            )
          : null,
      body: bodyContent,
    );
  }

  Widget _buildErrorState(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(LeakGuardSpacing.xl),
      child: ElevatedSurfaceCard(
        backgroundColor: colorScheme.errorContainer.withValues(alpha: 0.72),
        borderColor: colorScheme.error,
        padding: const EdgeInsets.all(LeakGuardSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: LeakGuardIconSize.lg,
              color: colorScheme.onErrorContainer,
            ),
            const SizedBox(height: LeakGuardSpacing.sm),
            Text(
              l10n.errorDatabaseLoad,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: colorScheme.onErrorContainer,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: LeakGuardSpacing.md),
            FilledButton(
              onPressed: () {
                ref.invalidate(projectsStreamProvider);
                ref.invalidate(settlementsStreamProvider);
              },
              child: Text(l10n.actionRetry),
            ),
          ],
        ),
      ),
    );
  }

  void _toggleSearch() {
    setState(() {
      _searching = !_searching;
      if (!_searching) {
        _searchController.clear();
        _searchQuery = '';
      }
    });
  }

  void _selectFilter(_ClaimsFilter filter) {
    if (_selectedFilter == filter) {
      return;
    }
    unawaited(LeakGuardHaptics.selection());
    setState(() => _selectedFilter = filter);
  }

  Widget _buildContent(
    BuildContext context, {
    required List<SettlementRecord> allSettlements,
    required List<ReimbursementProject> allProjects,
  }) {
    final l10n = context.l10n;

    // Watch per-project details reactively for exact integer sums & search matching.
    final detailsById = <String, ProjectDetail>{};
    for (final project in allProjects) {
      final detail = ref.watch(projectDetailStreamProvider(project.id)).value;
      if (detail != null) {
        _cachedDetailsById[project.id] = detail;
        detailsById[project.id] = detail;
      } else if (_cachedDetailsById.containsKey(project.id)) {
        detailsById[project.id] = _cachedDetailsById[project.id]!;
      }
    }

    final filteredSettlements = allSettlements.where((record) {
      if (!_matchesSettlementFilter(record)) {
        return false;
      }
      if (_searchQuery.isEmpty) {
        return true;
      }
      return record.title.toLowerCase().contains(_searchQuery) ||
          record.counterparty.toLowerCase().contains(_searchQuery) ||
          record.notes.toLowerCase().contains(_searchQuery);
    });

    final filteredProjects = allProjects.where((project) {
      if (!_matchesProjectFilter(project)) {
        return false;
      }
      if (_searchQuery.isEmpty) {
        return true;
      }
      if (project.title.toLowerCase().contains(_searchQuery) ||
          project.notes.toLowerCase().contains(_searchQuery)) {
        return true;
      }
      final detail = detailsById[project.id];
      if (detail == null) {
        return false;
      }
      return detail.expenses.any(
        (entry) =>
            entry.expense.merchant.toLowerCase().contains(_searchQuery) ||
            (entry.expense.invoiceNumber?.toLowerCase().contains(_searchQuery) ??
                false),
      );
    });

    final entries = <_UnifiedListEntry>[
      for (final record in filteredSettlements) _SettlementEntry(record),
      for (final project in filteredProjects)
        _ProjectEntry(project, detailsById[project.id]),
    ]..sort((a, b) {
      if (a.isSettled != b.isSettled) {
        return a.isSettled ? 1 : -1;
      }
      final byDate = b.sortDateUtc.compareTo(a.sortDateUtc);
      if (byDate != 0) {
        return byDate;
      }
      return b.tieBreakUtc.compareTo(a.tieBreakUtc);
    });

    final hasAnyRecords = allSettlements.isNotEmpty || allProjects.isNotEmpty;

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              LeakGuardSpacing.md,
              LeakGuardSpacing.sm,
              LeakGuardSpacing.md,
              LeakGuardSpacing.xs,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SettlementSummaryStrip(
                  settlements: allSettlements,
                  projects: allProjects,
                  detailsById: detailsById,
                  embeddedInHub: widget.embeddedInHub,
                  searching: _searching,
                  searchController: _searchController,
                  onToggleSearch: _toggleSearch,
                  onSearchChanged: (value) {
                    setState(() => _searchQuery = value.trim().toLowerCase());
                  },
                  onNewProject: _createNewProject,
                  onQuickAdd: (kind) => _openNewSettlement(initialKind: kind),
                  onSelectFilter: _selectFilter,
                ),
                const SizedBox(height: LeakGuardSpacing.sm),
                _buildFilterChips(context),
              ],
            ),
          ),
        ),
        if (!hasAnyRecords)
          SliverFillRemaining(
            hasScrollBody: false,
            child: _buildEmptyState(context),
          )
        else if (entries.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(LeakGuardSpacing.xl),
                child: EmptyStateCard(
                  icon: Icons.filter_list_off_rounded,
                  title: l10n.settlementEmptyTitle,
                  description: l10n.settlementEmptyBody,
                  primaryActionLabel: l10n.actionClearFilter,
                  primaryActionIcon: Icons.clear_all_rounded,
                  onPrimaryAction: () {
                    LeakGuardHaptics.selection();
                    setState(() {
                      _selectedFilter = _ClaimsFilter.all;
                      _searchController.clear();
                      _searchQuery = '';
                      _searching = false;
                    });
                  },
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              LeakGuardSpacing.md,
              LeakGuardSpacing.xs,
              LeakGuardSpacing.md,
              LeakGuardSpacing.bottomNavClearance,
            ),
            sliver: SliverList.separated(
              itemCount: entries.length,
              separatorBuilder: (context, index) =>
                  const SizedBox(height: LeakGuardSpacing.sm),
              itemBuilder: (context, index) {
                final entry = entries[index];
                return switch (entry) {
                  _SettlementEntry(:final record) => _SettlementRecordCard(
                    key: ValueKey('settlement_card_${record.id}'),
                    record: record,
                    onEdit: () => _openNewSettlement(editing: record),
                  ),
                  _ProjectEntry(:final project, :final detail) =>
                    _ClaimProjectCard(
                      key: ValueKey('project_card_${project.id}'),
                      project: project,
                      detail: detail,
                      onTap: () => _openProject(project.id),
                      onExport: detail == null
                          ? null
                          : () => showExportPackSheet(context, detail: detail),
                    ),
                };
              },
            ),
          ),
      ],
    );
  }

  Widget _buildFilterChips(BuildContext context) {
    final l10n = context.l10n;
    final options = <(_ClaimsFilter, String)>[
      (_ClaimsFilter.all, l10n.settlementFilterAll),
      (_ClaimsFilter.reimburse, l10n.settlementFilterReimburse),
      (_ClaimsFilter.lend, l10n.settlementFilterLend),
      (_ClaimsFilter.borrow, l10n.settlementFilterBorrow),
      (_ClaimsFilter.settled, l10n.settlementFilterSettled),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(width: LeakGuardSpacing.xs),
            ChoiceChip(
              key: ValueKey('claims_filter_${options[i].$1.name}'),
              label: Text(options[i].$2),
              selected: _selectedFilter == options[i].$1,
              onSelected: (_) {
                LeakGuardHaptics.selection();
                setState(() => _selectedFilter = options[i].$1);
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final l10n = context.l10n;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(LeakGuardSpacing.xl),
        child: EmptyStateCard(
          key: const ValueKey('claims_empty_create_cta'),
          icon: Icons.account_balance_wallet_outlined,
          title: l10n.settlementEmptyTitle,
          description: l10n.settlementEmptyBody,
          primaryActionLabel: l10n.settlementNewAction,
          primaryActionIcon: Icons.add_rounded,
          onPrimaryAction: _openNewSettlement,
          secondaryActionLabel: l10n.settlementInvoicePacksAction,
          secondaryActionIcon: Icons.folder_copy_outlined,
          onSecondaryAction: _createNewProject,
        ),
      ),
    );
  }
}

class _SettlementSummaryStrip extends ConsumerWidget {
  const _SettlementSummaryStrip({
    required this.settlements,
    required this.projects,
    required this.detailsById,
    required this.embeddedInHub,
    required this.searching,
    required this.searchController,
    required this.onToggleSearch,
    required this.onSearchChanged,
    required this.onNewProject,
    required this.onQuickAdd,
    required this.onSelectFilter,
  });

  final List<SettlementRecord> settlements;
  final List<ReimbursementProject> projects;
  final Map<String, ProjectDetail> detailsById;
  final bool embeddedInHub;
  final bool searching;
  final TextEditingController searchController;
  final VoidCallback onToggleSearch;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onNewProject;
  final ValueChanged<SettlementKind> onQuickAdd;
  final ValueChanged<_ClaimsFilter> onSelectFilter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final heroTokens = theme.heroTokens;
    final defaultCurrency = CurrencyRegistry.of(
      ref.watch(defaultBaseCurrencyProvider),
    ).code;
    final rates =
        ref.watch(ledgerExchangeRatesProvider(defaultCurrency)).value ??
        const <String, ExchangeRate>{};

    Money convertOrSkip(Money amount) {
      if (amount.currencyCode == defaultCurrency) {
        return amount;
      }
      final rate =
          rates[amount.currencyCode] ??
          DriftExchangeRateRepository.defaultReferenceRate(
            amount.currencyCode,
            defaultCurrency,
          );
      return rate == null
          ? Money.zero(defaultCurrency)
          : amount.convertTo(defaultCurrency, rate);
    }

    final activeProjectIds = <String>{};
    final reimburseAmounts = <Money>[];
    for (final project in projects) {
      if (project.status == ProjectStatus.reimbursed) {
        continue;
      }
      activeProjectIds.add(project.id);
      final total =
          detailsById[project.id]?.totalConverted ??
          Money.zero(project.baseCurrency);
      reimburseAmounts.add(convertOrSkip(total));
    }

    final lendAmounts = <Money>[];
    final borrowAmounts = <Money>[];
    for (final record in settlements) {
      if (!record.isOpen) {
        continue;
      }
      final converted = convertOrSkip(record.remainingAmount);
      switch (record.kind) {
        case SettlementKind.reimburse:
          if (record.linkedProjectId == null ||
              !activeProjectIds.contains(record.linkedProjectId)) {
            reimburseAmounts.add(converted);
          }
        case SettlementKind.lend:
          lendAmounts.add(converted);
        case SettlementKind.borrow:
          borrowAmounts.add(converted);
      }
    }

    final pendingReimburse = Money.sum(
      reimburseAmounts,
      currencyCode: defaultCurrency,
    );
    final pendingLend = Money.sum(
      lendAmounts,
      currencyCode: defaultCurrency,
    );
    final pendingBorrow = Money.sum(
      borrowAmounts,
      currencyCode: defaultCurrency,
    );
    final netReceivable = Money(
      amountMinor:
          pendingReimburse.amountMinor +
          pendingLend.amountMinor -
          pendingBorrow.amountMinor,
      currencyCode: defaultCurrency,
    );

    final isLargeText = MediaQuery.textScalerOf(context).scale(16) >= 24;

    final excludedChip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: LeakGuardRadius.pillBorderRadius,
        border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
      ),
      child: Text(
        l10n.settlementExcludedHint,
        style: theme.textTheme.labelSmall?.copyWith(
          color: heroTokens.onHeroSecondary,
          fontWeight: FontWeight.w500,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );

    final invoicePacksButton = _HeroActionPillButton(
      key: const ValueKey('claims_new_project_button'),
      icon: Icons.folder_copy_outlined,
      label: l10n.settlementInvoicePacksAction,
      onPressed: onNewProject,
      emphasized: false,
      compact: true,
    );

    final Widget headerRow;
    if (embeddedInHub && searching) {
      headerRow = Row(
        children: [
          Expanded(
            child: TextField(
              key: const ValueKey('claims_search_field'),
              controller: searchController,
              autofocus: true,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: heroTokens.onHeroPrimary,
              ),
              cursorColor: heroTokens.onHeroPrimary,
              decoration: InputDecoration(
                hintText: l10n.claimsSearchHint,
                hintStyle: theme.textTheme.bodyMedium?.copyWith(
                  color: heroTokens.onHeroSecondary.withValues(alpha: 0.8),
                ),
                isDense: true,
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.16),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  size: 18,
                  color: heroTokens.onHeroPrimary,
                ),
                border: OutlineInputBorder(
                  borderRadius: LeakGuardRadius.pillBorderRadius,
                  borderSide: BorderSide(
                    color: Colors.white.withValues(alpha: 0.28),
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: LeakGuardRadius.pillBorderRadius,
                  borderSide: BorderSide(
                    color: Colors.white.withValues(alpha: 0.28),
                  ),
                ),
                focusedBorder: const OutlineInputBorder(
                  borderRadius: LeakGuardRadius.pillBorderRadius,
                  borderSide: BorderSide(color: Colors.white),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
              onChanged: onSearchChanged,
            ),
          ),
          const SizedBox(width: LeakGuardSpacing.xs),
          IconButton(
            key: const ValueKey('claims_search_toggle'),
            tooltip: l10n.actionClose,
            visualDensity: VisualDensity.compact,
            onPressed: onToggleSearch,
            icon: Icon(Icons.close_rounded, color: heroTokens.onHeroPrimary),
          ),
        ],
      );
    } else {
      headerRow = Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: LeakGuardSpacing.xs,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ExcludeSemantics(
                  child: Icon(
                    Icons.account_balance_wallet_rounded,
                    size: 18,
                    color: heroTokens.onHeroPrimary,
                  ),
                ),
                if (embeddedInHub)
                  Text(
                    l10n.claimsTitle,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: heroTokens.onHeroPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                excludedChip,
              ],
            ),
          ),
          if (embeddedInHub)
            IconButton(
              key: const ValueKey('claims_search_toggle'),
              tooltip: l10n.actionSearch,
              visualDensity: VisualDensity.compact,
              onPressed: onToggleSearch,
              icon: Icon(Icons.search_rounded, color: heroTokens.onHeroPrimary),
            ),
          const SizedBox(width: 4),
          Flexible(flex: 0, child: invoicePacksButton),
        ],
      );
    }

    final reimbursePill = HeroMetricPill(
      key: const ValueKey('settlement_summary_reimburse'),
      label: l10n.settlementPendingReimburse,
      amount: pendingReimburse,
      leadingIcon: Icons.receipt_long_rounded,
      onTap: () => onSelectFilter(_ClaimsFilter.reimburse),
    );
    final lendPill = HeroMetricPill(
      key: const ValueKey('settlement_summary_lend'),
      label: l10n.settlementPendingLend,
      amount: pendingLend,
      leadingIcon: Icons.call_made_rounded,
      onTap: () => onSelectFilter(_ClaimsFilter.lend),
    );
    final borrowPill = HeroMetricPill(
      key: const ValueKey('settlement_summary_borrow'),
      label: l10n.settlementPendingBorrow,
      amount: pendingBorrow,
      leadingIcon: Icons.call_received_rounded,
      onTap: () => onSelectFilter(_ClaimsFilter.borrow),
    );

    final quickReimburseBtn = _HeroActionPillButton(
      key: const ValueKey('settlement_add_button'),
      icon: Icons.receipt_long_rounded,
      label: l10n.settlementQuickReimburse,
      onPressed: () => onQuickAdd(SettlementKind.reimburse),
      emphasized: true,
    );
    final quickLendBtn = _HeroActionPillButton(
      key: const ValueKey('claims_hero_quick_lend'),
      icon: Icons.call_made_rounded,
      label: l10n.settlementQuickLend,
      onPressed: () => onQuickAdd(SettlementKind.lend),
      emphasized: false,
    );
    final quickBorrowBtn = _HeroActionPillButton(
      key: const ValueKey('claims_hero_quick_borrow'),
      icon: Icons.call_received_rounded,
      label: l10n.settlementQuickBorrow,
      onPressed: () => onQuickAdd(SettlementKind.borrow),
      emphasized: false,
    );

    return GradientHeroCard(
      key: const ValueKey('claims_summary_hero_card'),
      variant: GradientHeroVariant.cashflow,
      opacity: 0.50,
      padding: const EdgeInsets.all(LeakGuardSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          headerRow,
          const SizedBox(height: LeakGuardSpacing.sm),
          Text(
            l10n.settlementHeroNetReceivable,
            style: theme.textTheme.labelMedium?.copyWith(
              color: heroTokens.onHeroSecondary,
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          AnimatedMoneyText(
            netReceivable,
            style: LeakGuardTypography.heroMoney(
              context,
              color: heroTokens.onHeroPrimary,
            ),
            forcePlusSign: netReceivable.isPositive,
            scaleDown: true,
          ),
          const SizedBox(height: LeakGuardSpacing.sm),
          LayoutBuilder(
            builder: (context, constraints) {
              if (isLargeText || constraints.maxWidth < 300) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    reimbursePill,
                    const SizedBox(height: LeakGuardSpacing.xs),
                    lendPill,
                    const SizedBox(height: LeakGuardSpacing.xs),
                    borrowPill,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: reimbursePill),
                  const SizedBox(width: LeakGuardSpacing.xs),
                  Expanded(child: lendPill),
                  const SizedBox(width: LeakGuardSpacing.xs),
                  Expanded(child: borrowPill),
                ],
              );
            },
          ),
          const SizedBox(height: LeakGuardSpacing.sm),
          LayoutBuilder(
            builder: (context, constraints) {
              if (isLargeText || constraints.maxWidth < 310) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    quickReimburseBtn,
                    const SizedBox(height: LeakGuardSpacing.xs),
                    quickLendBtn,
                    const SizedBox(height: LeakGuardSpacing.xs),
                    quickBorrowBtn,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: quickReimburseBtn),
                  const SizedBox(width: LeakGuardSpacing.xs),
                  Expanded(child: quickLendBtn),
                  const SizedBox(width: LeakGuardSpacing.xs),
                  Expanded(child: quickBorrowBtn),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _HeroActionPillButton extends StatelessWidget {
  const _HeroActionPillButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    required this.emphasized,
    this.compact = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool emphasized;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = emphasized
        ? const Color(0xF5FFFFFF)
        : Colors.white.withValues(alpha: 0.20);
    final fgColor = emphasized
        ? (isDark ? const Color(0xFF0F172A) : const Color(0xFF1E3A8A))
        : Colors.white;
    final borderColor = emphasized
        ? const Color(0xCCFFFFFF)
        : Colors.white.withValues(alpha: 0.34);

    return TactilePressScale(
      pressedScale: 0.96,
      child: Material(
        color: bgColor,
        shape: StadiumBorder(side: BorderSide(color: borderColor)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            unawaited(LeakGuardHaptics.selection());
            onPressed();
          },
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: compact ? 34 : 42),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 10 : 8,
                vertical: compact ? 6 : 8,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      icon,
                      size: compact ? 14 : 16,
                      color: fgColor,
                    ),
                  ),
                  SizedBox(width: compact ? 4 : 5),
                  Flexible(
                    child: Text(
                      label,
                      style:
                          (compact
                                  ? theme.textTheme.labelSmall
                                  : theme.textTheme.labelMedium)
                              ?.copyWith(
                                color: fgColor,
                                fontWeight: FontWeight.w700,
                              ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
}

class _SettlementRecordCard extends ConsumerWidget {
  const _SettlementRecordCard({
    super.key,
    required this.record,
    required this.onEdit,
  });

  final SettlementRecord record;
  final VoidCallback onEdit;

  Future<void> _toggleSettled(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final repo = ref.read(settlementRepositoryProvider);
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (record.isOpen) {
      await repo.markSettled(record.id);
      unawaited(LeakGuardHaptics.confirm());
      showLeakGuardSnackBarWithMessenger(
        messenger,
        message: l10n.settlementSettledToast,
        action: SnackBarAction(
          label: l10n.actionUndo,
          onPressed: () {
            unawaited(repo.reopen(record.id));
          },
        ),
      );
    } else {
      await repo.reopen(record.id);
      unawaited(LeakGuardHaptics.selection());
      showLeakGuardSnackBarWithMessenger(
        messenger,
        message: l10n.settlementMarkReopen,
        action: SnackBarAction(
          label: l10n.actionUndo,
          onPressed: () {
            unawaited(repo.markSettled(record.id));
          },
        ),
      );
    }
  }

  Future<void> _confirmAndDelete(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.actionDelete),
        content: Text(record.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.actionDelete),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(settlementRepositoryProvider).delete(record.id);
      unawaited(LeakGuardHaptics.error());
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;
    final defaultCurrency = ref.watch(defaultBaseCurrencyProvider);

    final (
      String kindLabel,
      StatusBadgeTone kindTone,
      IconData kindIcon,
      Color squircleBg,
      Color squircleFg,
    ) = switch (record.kind) {
      SettlementKind.reimburse => (
        l10n.settlementKindReimburse,
        StatusBadgeTone.info,
        Icons.receipt_long_rounded,
        colorScheme.primaryContainer,
        colorScheme.onPrimaryContainer,
      ),
      SettlementKind.lend => (
        l10n.settlementKindLend,
        StatusBadgeTone.success,
        Icons.call_made_rounded,
        semantic.successContainer,
        semantic.onSuccessContainer,
      ),
      SettlementKind.borrow => (
        l10n.settlementKindBorrow,
        StatusBadgeTone.warning,
        Icons.call_received_rounded,
        semantic.warningContainer,
        semantic.onWarningContainer,
      ),
    };

    final effectiveBg = record.isSettled
        ? semantic.neutralContainer
        : squircleBg;
    final effectiveFg = record.isSettled
        ? semantic.onNeutralContainer
        : squircleFg;
    final effectiveIcon = record.isSettled
        ? Icons.check_circle_rounded
        : kindIcon;

    final amountColor = record.isSettled
        ? colorScheme.onSurfaceVariant
        : switch (record.kind) {
            SettlementKind.reimburse => colorScheme.primary,
            SettlementKind.lend => semantic.success,
            SettlementKind.borrow => semantic.warning,
          };

    final showCode = record.amount.currencyCode != defaultCurrency;
    final progressRatio = (record.settledProgressBps / 10000.0).clamp(0.0, 1.0);
    final partialActionLabel = switch (record.kind) {
      SettlementKind.borrow => l10n.settlementRecordRepayment,
      SettlementKind.lend => l10n.settlementRecordCollection,
      SettlementKind.reimburse => l10n.settlementPartialAction,
    };

    return ElevatedSurfaceCard(
      onTap: onEdit,
      enableRefraction: false,
      padding: const EdgeInsets.all(LeakGuardSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: effectiveBg,
                  borderRadius: LeakGuardRadius.squircleBorderRadius,
                ),
                child: ExcludeSemantics(
                  child: Icon(effectiveIcon, size: 20, color: effectiveFg),
                ),
              ),
              const SizedBox(width: LeakGuardSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      record.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        decoration: record.isSettled
                            ? TextDecoration.lineThrough
                            : null,
                        color: record.isSettled
                            ? colorScheme.onSurfaceVariant
                            : colorScheme.onSurface,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        StatusBadge(
                          label: kindLabel,
                          icon: kindIcon,
                          tone: kindTone,
                          compact: true,
                        ),
                        if (record.isPartiallySettled)
                          StatusBadge(
                            label: l10n.settlementPartiallySettledBadge,
                            icon: Icons.timelapse_rounded,
                            tone: StatusBadgeTone.warning,
                            compact: true,
                          )
                        else if (record.isSettled)
                          StatusBadge(
                            label: l10n.settlementFilterSettled,
                            icon: Icons.check_circle_rounded,
                            tone: StatusBadgeTone.success,
                            compact: true,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: LeakGuardSpacing.xs),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 140),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    MoneyText(
                      record.isOpen ? record.remainingAmount : record.amount,
                      showCode: showCode,
                      scaleDown: true,
                      textAlign: TextAlign.end,
                      style: LeakGuardTypography.ledgerMoney(
                        context,
                        color: amountColor,
                      ),
                    ),
                    if (record.isPartiallySettled) ...[
                      const SizedBox(height: 2),
                      MoneyText(
                        record.amount,
                        showCode: showCode,
                        scaleDown: true,
                        textAlign: TextAlign.end,
                        style: theme.textTheme.labelSmall?.tabular.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (record.isOpen) ...[
            const SizedBox(height: LeakGuardSpacing.xs),
            ClipRRect(
              borderRadius: LeakGuardRadius.pillBorderRadius,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: progressRatio),
                duration: LeakGuardMotion.resolveDuration(
                  context,
                  LeakGuardMotion.counterRoll,
                ),
                curve: LeakGuardMotion.fluidSpring,
                builder: (context, animatedValue, _) =>
                    LinearProgressIndicator(
                      value: animatedValue.clamp(0.0, 1.0),
                      minHeight: 5,
                      color: amountColor,
                      backgroundColor: colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.7),
                    ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.settlementSettledProgressLabel(
                record.settledAmount.format(showCode: showCode),
                record.amount.format(showCode: showCode),
                record.remainingAmount.format(showCode: showCode),
              ),
              style: theme.textTheme.bodySmall?.tabular.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: LeakGuardSpacing.xs),
          Wrap(
            spacing: LeakGuardSpacing.sm,
            runSpacing: LeakGuardSpacing.xxs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (record.counterparty.trim().isNotEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.person_outline_rounded,
                      size: 14,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        record.counterparty,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.calendar_today_rounded,
                    size: 13,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      formatIsoDate(record.occurredAtUtc),
                      style: theme.textTheme.bodySmall?.tabular.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (record.notes.trim().isNotEmpty) ...[
            const SizedBox(height: LeakGuardSpacing.xxs),
            Text(
              record.notes,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: LeakGuardSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: LeakGuardSpacing.xs,
                  runSpacing: LeakGuardSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: record.isOpen
                      ? [
                          FilledButton.tonalIcon(
                            key: ValueKey('settlement_partial_pay_${record.id}'),
                            onPressed: () => showSettlementPaymentSheet(
                              context,
                              record: record,
                            ),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(
                                LeakGuardSpacing.minTouchTarget,
                                38,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                            ),
                            icon: const Icon(
                              Icons.payments_outlined,
                              size: 16,
                            ),
                            label: Text(
                              partialActionLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          OutlinedButton.icon(
                            key: ValueKey('settlement_settle_${record.id}'),
                            onPressed: () => _toggleSettled(context, ref),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(
                                LeakGuardSpacing.minTouchTarget,
                                38,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                            ),
                            icon: const Icon(
                              Icons.check_circle_outline_rounded,
                              size: 16,
                            ),
                            label: Text(
                              l10n.settlementSettleActionShort,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ]
                      : [
                          OutlinedButton.icon(
                            key: ValueKey('settlement_reopen_${record.id}'),
                            onPressed: () => _toggleSettled(context, ref),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(
                                LeakGuardSpacing.minTouchTarget,
                                38,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                            ),
                            icon: const Icon(Icons.undo_rounded, size: 16),
                            label: Text(
                              l10n.settlementMarkReopen,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          TextButton.icon(
                            key: ValueKey('settlement_history_${record.id}'),
                            onPressed: () => showSettlementPaymentSheet(
                              context,
                              record: record,
                            ),
                            style: TextButton.styleFrom(
                              minimumSize: const Size(
                                LeakGuardSpacing.minTouchTarget,
                                38,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                            ),
                            icon: const Icon(Icons.history_rounded, size: 16),
                            label: Text(
                              l10n.settlementPaymentsHistoryTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: l10n.actionMore,
                onSelected: (action) async {
                  switch (action) {
                    case 'edit':
                      onEdit();
                    case 'payments':
                      await showSettlementPaymentSheet(
                        context,
                        record: record,
                      );
                    case 'delete':
                      await _confirmAndDelete(context, ref);
                  }
                },
                itemBuilder: (menuContext) => [
                  PopupMenuItem<String>(
                    value: 'edit',
                    child: Text(l10n.actionEdit),
                  ),
                  PopupMenuItem<String>(
                    value: 'payments',
                    child: Text(l10n.settlementPaymentsHistoryTitle),
                  ),
                  PopupMenuItem<String>(
                    value: 'delete',
                    child: Text(
                      l10n.actionDelete,
                      style: TextStyle(color: colorScheme.error),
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

class _ClaimProjectCard extends ConsumerWidget {
  const _ClaimProjectCard({
    super.key,
    required this.project,
    required this.detail,
    required this.onTap,
    this.onExport,
  });

  final ReimbursementProject project;
  final ProjectDetail? detail;
  final VoidCallback onTap;
  final VoidCallback? onExport;

  Future<void> _confirmAndDelete(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final count = detail?.expenseCount ?? 0;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.claimDeleteConfirmTitle),
        content: Text(l10n.claimDeleteConfirmBody(count)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.actionDelete),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref
          .read(claimsRepositoryProvider)
          .deleteProject(project.id, forceDeleteExpenses: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;
    final semantic = Theme.of(context).semanticColors;

    final total = detail?.totalConverted ?? Money.zero(project.baseCurrency);
    final expenseCount = detail?.expenseCount ?? 0;
    final missingCount = detail?.missingReceiptCount ?? 0;
    final totalsByOriginal =
        detail?.totalsByOriginalCurrency ?? const <String, Money>{};

    final badges = <Widget>[
      ClaimsStatusBadge(
        tone: projectStatusTone(project.status),
        icon: projectStatusIcon(project.status),
        label: projectStatusLabel(l10n, project.status),
      ),
    ];

    if (project.deadlineAtUtc != null &&
        project.status != ProjectStatus.reimbursed) {
      final daysLeft = calendarDaysUntil(project.deadlineAtUtc!);
      if (daysLeft < 0) {
        badges.add(
          ClaimsStatusBadge(
            tone: ClaimsBadgeTone.danger,
            icon: Icons.warning_amber_rounded,
            label: l10n.badgeOverdue,
          ),
        );
      } else if (daysLeft <= 5) {
        badges.add(
          ClaimsStatusBadge(
            tone: ClaimsBadgeTone.warning,
            icon: Icons.schedule_rounded,
            label: l10n.badgeDeadlineDays(daysLeft),
          ),
        );
      }
    }

    if (project.status == ProjectStatus.submitted &&
        project.submittedAtUtc != null) {
      final elapsed = DateTime.now()
          .toUtc()
          .difference(project.submittedAtUtc!)
          .inDays;
      if (elapsed >= project.unpaidFollowUpDays) {
        badges.add(
          ClaimsStatusBadge(
            tone: ClaimsBadgeTone.danger,
            icon: Icons.account_balance_wallet_outlined,
            label: l10n.badgePayoutDelayed(elapsed),
          ),
        );
      }
    }

    if (missingCount > 0) {
      badges.add(
        ClaimsStatusBadge(
          tone: ClaimsBadgeTone.danger,
          icon: Icons.receipt_long_outlined,
          label: l10n.claimMissingCount(missingCount),
        ),
      );
    }

    final budget = project.budget;
    final int? budgetPercent = budget != null && budget.amountMinor > 0
        ? ((BigInt.from(total.amountMinor) * BigInt.from(100)) ~/
                BigInt.from(budget.amountMinor))
            .toInt()
        : null;
    final double budgetRatio = budgetPercent == null
        ? 0.0
        : (budgetPercent / 100.0).clamp(0.0, 1.0);
    final Color budgetColor = budgetPercent == null
        ? colorScheme.primary
        : budgetPercent > 100
        ? semantic.danger
        : budgetPercent >= 90
        ? semantic.warning
        : colorScheme.primary;

    final categoryColors = Theme.of(context).categoryColors;
    final firstExpense = detail != null && detail!.expenses.isNotEmpty
        ? detail!.expenses.first.expense
        : null;
    final leadingSquircle = firstExpense != null
        ? CategorySquircle(
            token: categoryColors.forExpenseCategoryDbValue(
              firstExpense.category.dbValue,
            ),
            size: CategorySquircleSize.standard,
          )
        : const CategorySquircle.byKey(
            categoryKey: 'reimbursement_in',
            size: CategorySquircleSize.standard,
          );

    return ElevatedSurfaceCard(
      onTap: onTap,
      enableRefraction: false,
      padding: const EdgeInsets.all(LeakGuardSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              leadingSquircle,
              const SizedBox(width: LeakGuardSpacing.sm),
              Expanded(
                child: Text(
                  project.title,
                  style: Theme.of(context).textTheme.titleMedium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: LeakGuardSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    total.format(showCode: true),
                    style: LeakGuardTypography.ledgerMoney(context),
                    textAlign: TextAlign.end,
                  ),
                  if (totalsByOriginal.length > 1)
                    Text(
                      l10n.commonIncludesCurrencies(
                        formatCurrencyBreakdown(totalsByOriginal),
                      ),
                      style: Theme.of(context).textTheme.bodySmall?.tabular,
                      textAlign: TextAlign.end,
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: LeakGuardSpacing.xs),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: badges,
          ),
          if (budget != null && budgetPercent != null) ...[
            const SizedBox(height: LeakGuardSpacing.sm),
            ClipRRect(
              borderRadius: const BorderRadius.all(
                Radius.circular(LeakGuardRadius.sm),
              ),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0.0, end: budgetRatio),
                duration: LeakGuardMotion.resolveDuration(
                  context,
                  const Duration(milliseconds: 300),
                ),
                curve: LeakGuardMotion.emphasizedDecel,
                builder: (context, animatedValue, _) => LinearProgressIndicator(
                  value: animatedValue.clamp(0.0, 1.0),
                  minHeight: 7,
                  color: budgetColor,
                  backgroundColor: colorScheme.surfaceContainerHighest,
                ),
              ),
            ),
            const SizedBox(height: LeakGuardSpacing.xxs),
            Text(
              l10n.claimBudgetUsage(
                total.format(),
                budget.format(),
                budgetPercent,
              ),
              style: Theme.of(context).textTheme.bodySmall?.tabular,
            ),
          ],
          const SizedBox(height: LeakGuardSpacing.xs),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: LeakGuardSpacing.sm,
                  runSpacing: LeakGuardSpacing.xxs,
                  children: [
                    Text(
                      l10n.commonItemCount(expenseCount),
                      style: Theme.of(context).textTheme.bodySmall?.tabular,
                    ),
                    if (project.deadlineAtUtc != null)
                      Text(
                        l10n.claimDeadlineLabel(
                          formatIsoDate(project.deadlineAtUtc!),
                        ),
                        style: Theme.of(context).textTheme.bodySmall?.tabular,
                      ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: l10n.actionMore,
                onSelected: (action) async {
                  switch (action) {
                    case 'edit':
                      await showProjectFormDialog(
                        context,
                        ref: ref,
                        existing: project,
                      );
                    case 'export':
                      onExport?.call();
                    case 'delete':
                      await _confirmAndDelete(context, ref);
                  }
                },
                itemBuilder: (menuContext) => [
                  PopupMenuItem<String>(
                    value: 'edit',
                    child: Text(l10n.actionEdit),
                  ),
                  if (onExport != null && expenseCount > 0)
                    PopupMenuItem<String>(
                      value: 'export',
                      child: Text(l10n.dashboardActionExportPack),
                    ),
                  PopupMenuItem<String>(
                    value: 'delete',
                    child: Text(
                      l10n.actionDelete,
                      style: TextStyle(color: colorScheme.error),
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
