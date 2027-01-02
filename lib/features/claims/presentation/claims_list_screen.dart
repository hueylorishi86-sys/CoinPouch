import 'dart:async';

import 'package:coinpouch/app/l10n/l10n_extensions.dart';
import 'package:coinpouch/app/router/app_router.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/exchange_rate_repository.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/core/widgets/widgets.dart';
import 'package:coinpouch/features/claims/data/claims_providers.dart';
import 'package:coinpouch/features/claims/domain/claims_repository.dart';
import 'package:coinpouch/features/ledger/data/ledger_providers.dart';
import 'package:coinpouch/features/settings/presentation/settings_providers.dart';
import 'package:coinpouch/features/settings/presentation/work_mode_provider.dart';
import 'package:coinpouch/features/settlements/domain/settlement_reminder_text.dart';
import 'package:coinpouch/features/settlements/presentation/quick_settlement_sheet.dart';
import 'package:coinpouch/features/settlements/presentation/settlement_payment_sheet.dart';
import 'package:coinpouch/features/settlements/settlements.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'claim_detail_screen.dart';
import 'claims_ui_helpers.dart';
import 'export_pack_sheet.dart';

/// Unified 「往来账」 screen (`/claims`), combining lightweight 1-step
/// [SettlementRecord] entries (reimburse / lend / borrow) with multi-invoice
/// [ReimbursementProject] claim packs, filter chips, net balance hero card,
/// due-date urgency sorting, search, and quick settlement actions.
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

enum _ClaimsFilter { all, receivable, reimburse, lend, borrow, settled }

int _localCalendarDaysUntil(DateTime dueAtUtc) {
  final nowLocal = DateTime.now();
  final todayLocal = DateTime.utc(nowLocal.year, nowLocal.month, nowLocal.day);
  final dueDate = DateTime.utc(dueAtUtc.year, dueAtUtc.month, dueAtUtc.day);
  return dueDate.difference(todayLocal).inDays;
}

sealed class _UnifiedListEntry {
  const _UnifiedListEntry();

  bool get isSettled;
  DateTime? get dueAtUtc;
  DateTime get sortDateUtc;
  DateTime get tieBreakUtc;

  /// Urgency tier for open items:
  /// - `0`: overdue (`dueAtUtc < today`)
  /// - `1`: due today or within 7 days (`0 <= days <= 7`)
  /// - `2`: later due date or no due date
  int get openUrgencyTier {
    if (isSettled || dueAtUtc == null) {
      return 2;
    }
    final days = _localCalendarDaysUntil(dueAtUtc!);
    if (days < 0) {
      return 0;
    }
    if (days <= 7) {
      return 1;
    }
    return 2;
  }
}

final class _SettlementEntry extends _UnifiedListEntry {
  const _SettlementEntry(this.record);

  final SettlementRecord record;

  @override
  bool get isSettled => record.isSettled;

  @override
  DateTime? get dueAtUtc => record.dueAtUtc;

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
  DateTime? get dueAtUtc => project.deadlineAtUtc;

  @override
  DateTime get sortDateUtc => project.updatedAtUtc;

  @override
  DateTime get tieBreakUtc => project.createdAtUtc;
}

class _ClaimsListScreenState extends ConsumerState<ClaimsListScreen>
    with AutomaticKeepAliveClientMixin<ClaimsListScreen> {
  late _ClaimsFilter _selectedFilter;
  bool _searching = false;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  String _searchQuery = '';
  bool _handledInitialAction = false;
  String? _lastHandledRouteActionUri;
  List<ReimbursementProject>? _cachedProjects;
  List<SettlementRecord>? _cachedSettlements;
  final Map<String, ProjectDetail> _cachedDetailsById =
      <String, ProjectDetail>{};

  @override
  bool get wantKeepAlive => true;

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

  bool get _isVisibleInWorkspace =>
      !widget.embeddedInHub || ref.read(workModeProvider) == WorkMode.claims;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isVisibleInWorkspace) {
      return;
    }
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
    if (routeAction == 'new' &&
        uriKey != null &&
        uriKey != _lastHandledRouteActionUri) {
      _lastHandledRouteActionUri = uriKey;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_isVisibleInWorkspace) {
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
    _scrollController.dispose();
    super.dispose();
  }

  void _maybeTriggerInitialAction() {
    if (_handledInitialAction ||
        widget.initialAction?.toLowerCase() != 'new') {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_isVisibleInWorkspace || _handledInitialAction) {
        return;
      }
      _handledInitialAction = true;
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
      showCoinPouchSnackBar(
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
        _ClaimsFilter.receivable =>
          record.isOpen &&
              (record.kind == SettlementKind.reimburse ||
                  record.kind == SettlementKind.lend),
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
        _ClaimsFilter.receivable => project.status != ProjectStatus.reimbursed,
        _ClaimsFilter.reimburse => project.status != ProjectStatus.reimbursed,
        _ClaimsFilter.lend => false,
        _ClaimsFilter.borrow => false,
        _ClaimsFilter.settled => project.status == ProjectStatus.reimbursed,
      };

  @override
  Widget build(BuildContext context) {
    super.build(context);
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
            maxWidth: CoinPouchBreakpoints.tabletContentMaxWidth,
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
      padding: const EdgeInsets.all(CoinPouchSpacing.xl),
      child: ElevatedSurfaceCard(
        backgroundColor: colorScheme.errorContainer.withValues(alpha: 0.72),
        borderColor: colorScheme.error,
        padding: const EdgeInsets.all(CoinPouchSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: CoinPouchIconSize.lg,
              color: colorScheme.onErrorContainer,
            ),
            const SizedBox(height: CoinPouchSpacing.sm),
            Text(
              l10n.errorDatabaseLoad,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: colorScheme.onErrorContainer,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: CoinPouchSpacing.md),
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
    unawaited(CoinPouchHaptics.selection());
    setState(() => _selectedFilter = filter);
  }

  void _toggleHeroFilter(_ClaimsFilter filter) {
    unawaited(CoinPouchHaptics.selection());
    setState(() {
      _selectedFilter = _selectedFilter == filter ? _ClaimsFilter.all : filter;
    });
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
      if (!a.isSettled) {
        final byUrgency = a.openUrgencyTier.compareTo(b.openUrgencyTier);
        if (byUrgency != 0) {
          return byUrgency;
        }
        if (a.openUrgencyTier < 2 &&
            a.dueAtUtc != null &&
            b.dueAtUtc != null) {
          final byDue = a.dueAtUtc!.compareTo(b.dueAtUtc!);
          if (byDue != 0) {
            return byDue;
          }
        }
      }
      final byDate = b.sortDateUtc.compareTo(a.sortDateUtc);
      if (byDate != 0) {
        return byDate;
      }
      return b.tieBreakUtc.compareTo(a.tieBreakUtc);
    });

    final hasAnyRecords = allSettlements.isNotEmpty || allProjects.isNotEmpty;

    return CustomScrollView(
      key: const PageStorageKey<String>('claims_scroll_view'),
      controller: _scrollController,
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              CoinPouchSpacing.md,
              CoinPouchSpacing.sm,
              CoinPouchSpacing.md,
              CoinPouchSpacing.xs,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SettlementSummaryStrip(
                  settlements: allSettlements,
                  projects: allProjects,
                  detailsById: detailsById,
                  activeFilter: _selectedFilter,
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
                  onToggleHeroFilter: _toggleHeroFilter,
                ),
                const SizedBox(height: CoinPouchSpacing.sm),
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
                padding: const EdgeInsets.all(CoinPouchSpacing.xl),
                child: EmptyStateCard(
                  icon: Icons.filter_list_off_rounded,
                  title: l10n.settlementEmptyTitle,
                  description: l10n.settlementEmptyBody,
                  primaryActionLabel: l10n.actionClearFilter,
                  primaryActionIcon: Icons.clear_all_rounded,
                  onPrimaryAction: () {
                    CoinPouchHaptics.selection();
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
              CoinPouchSpacing.md,
              CoinPouchSpacing.xs,
              CoinPouchSpacing.md,
              CoinPouchSpacing.bottomNavClearance,
            ),
            sliver: SliverList.separated(
              itemCount: entries.length,
              separatorBuilder: (context, index) =>
                  const SizedBox(height: CoinPouchSpacing.sm),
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
            if (i > 0) const SizedBox(width: CoinPouchSpacing.xs),
            ChoiceChip(
              key: ValueKey('claims_filter_${options[i].$1.name}'),
              label: Text(options[i].$2),
              selected: _selectedFilter == options[i].$1,
              onSelected: (_) {
                CoinPouchHaptics.selection();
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
        padding: const EdgeInsets.all(CoinPouchSpacing.xl),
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
    required this.activeFilter,
    required this.embeddedInHub,
    required this.searching,
    required this.searchController,
    required this.onToggleSearch,
    required this.onSearchChanged,
    required this.onNewProject,
    required this.onQuickAdd,
    required this.onSelectFilter,
    required this.onToggleHeroFilter,
  });

  final List<SettlementRecord> settlements;
  final List<ReimbursementProject> projects;
  final Map<String, ProjectDetail> detailsById;
  final _ClaimsFilter activeFilter;
  final bool embeddedInHub;
  final bool searching;
  final TextEditingController searchController;
  final VoidCallback onToggleSearch;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onNewProject;
  final ValueChanged<SettlementKind> onQuickAdd;
  final ValueChanged<_ClaimsFilter> onSelectFilter;
  final ValueChanged<_ClaimsFilter> onToggleHeroFilter;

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
    var urgentDueCount = 0;
    for (final project in projects) {
      if (project.status == ProjectStatus.reimbursed) {
        continue;
      }
      activeProjectIds.add(project.id);
      if (project.deadlineAtUtc != null &&
          _localCalendarDaysUntil(project.deadlineAtUtc!) <= 7) {
        urgentDueCount++;
      }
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
      if (record.dueAtUtc != null &&
          _localCalendarDaysUntil(record.dueAtUtc!) <= 7) {
        urgentDueCount++;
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
    final owedToMe = Money(
      amountMinor: pendingReimburse.amountMinor + pendingLend.amountMinor,
      currencyCode: defaultCurrency,
    );
    final netReceivable = Money(
      amountMinor: owedToMe.amountMinor - pendingBorrow.amountMinor,
      currencyCode: defaultCurrency,
    );

    final isLargeText = MediaQuery.textScalerOf(context).scale(16) >= 24;

    final excludedChip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: CoinPouchRadius.pillBorderRadius,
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
                  borderRadius: CoinPouchRadius.pillBorderRadius,
                  borderSide: BorderSide(
                    color: Colors.white.withValues(alpha: 0.28),
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: CoinPouchRadius.pillBorderRadius,
                  borderSide: BorderSide(
                    color: Colors.white.withValues(alpha: 0.28),
                  ),
                ),
                focusedBorder: const OutlineInputBorder(
                  borderRadius: CoinPouchRadius.pillBorderRadius,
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
          const SizedBox(width: CoinPouchSpacing.xs),
          IconButton(
            key: const ValueKey('claims_search_toggle'),
            tooltip: l10n.actionClose,
            constraints: const BoxConstraints(
              minWidth: CoinPouchSpacing.minTouchTarget,
              minHeight: CoinPouchSpacing.minTouchTarget,
            ),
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
              spacing: CoinPouchSpacing.xs,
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
                if (urgentDueCount > 0)
                  Container(
                    key: const ValueKey('claims_hero_due_urgent_chip'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.26),
                      borderRadius: CoinPouchRadius.pillBorderRadius,
                      border: Border.all(
                        color: const Color(0xFFFCD34D).withValues(alpha: 0.7),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const ExcludeSemantics(
                          child: Icon(
                            Icons.schedule_rounded,
                            size: 12,
                            color: Color(0xFFFEF3C7),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          l10n.settlementDueUrgentChip(urgentDueCount),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: const Color(0xFFFEF3C7),
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (embeddedInHub)
            IconButton(
              key: const ValueKey('claims_search_toggle'),
              tooltip: l10n.actionSearch,
              constraints: const BoxConstraints(
                minWidth: CoinPouchSpacing.minTouchTarget,
                minHeight: CoinPouchSpacing.minTouchTarget,
              ),
              onPressed: onToggleSearch,
              icon: Icon(Icons.search_rounded, color: heroTokens.onHeroPrimary),
            ),
          const SizedBox(width: 4),
          Flexible(flex: 0, child: invoicePacksButton),
        ],
      );
    }

    final owedToMeCard = _HeroPositionCompareTile(
      key: const ValueKey('balances_owed_to_me_card'),
      label: l10n.balancesOwedToMe,
      subtitle: l10n.balancesOwedToMeSub,
      amount: owedToMe,
      icon: Icons.south_west_rounded,
      accentColor: const Color(0xFF34D399),
      selected: activeFilter == _ClaimsFilter.receivable,
      onTap: () => onToggleHeroFilter(_ClaimsFilter.receivable),
    );
    final iOweCard = _HeroPositionCompareTile(
      key: const ValueKey('balances_i_owe_card'),
      label: l10n.balancesIOwe,
      subtitle: l10n.balancesIOweSub,
      amount: pendingBorrow,
      icon: Icons.north_east_rounded,
      accentColor: const Color(0xFFFBBF24),
      selected: activeFilter == _ClaimsFilter.borrow,
      onTap: () => onToggleHeroFilter(_ClaimsFilter.borrow),
    );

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
      padding: const EdgeInsets.all(CoinPouchSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          headerRow,
          const SizedBox(height: CoinPouchSpacing.sm),
          Container(
            key: const ValueKey('balances_net_position_row'),
            padding: const EdgeInsets.symmetric(
              horizontal: CoinPouchSpacing.sm,
              vertical: CoinPouchSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: CoinPouchRadius.cardBorderRadius,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.24),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.balancesNetPosition,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: heroTokens.onHeroSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                AnimatedMoneyText(
                  netReceivable,
                  style: CoinPouchTypography.heroMoney(
                    context,
                    color: heroTokens.onHeroPrimary,
                  ).copyWith(fontSize: 28),
                  forcePlusSign: netReceivable.isPositive,
                  scaleDown: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: CoinPouchSpacing.xs),
          LayoutBuilder(
            builder: (context, constraints) {
              if (isLargeText || constraints.maxWidth < 260) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    owedToMeCard,
                    const SizedBox(height: CoinPouchSpacing.xs),
                    iOweCard,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: owedToMeCard),
                  const SizedBox(width: CoinPouchSpacing.xs),
                  Expanded(child: iOweCard),
                ],
              );
            },
          ),
          const SizedBox(height: CoinPouchSpacing.xs),
          LayoutBuilder(
            builder: (context, constraints) {
              if (isLargeText || constraints.maxWidth < 300) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    reimbursePill,
                    const SizedBox(height: CoinPouchSpacing.xs),
                    lendPill,
                    const SizedBox(height: CoinPouchSpacing.xs),
                    borrowPill,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: reimbursePill),
                  const SizedBox(width: CoinPouchSpacing.xs),
                  Expanded(child: lendPill),
                  const SizedBox(width: CoinPouchSpacing.xs),
                  Expanded(child: borrowPill),
                ],
              );
            },
          ),
          const SizedBox(height: CoinPouchSpacing.sm),
          LayoutBuilder(
            builder: (context, constraints) {
              if (isLargeText || constraints.maxWidth < 310) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    quickReimburseBtn,
                    const SizedBox(height: CoinPouchSpacing.xs),
                    quickLendBtn,
                    const SizedBox(height: CoinPouchSpacing.xs),
                    quickBorrowBtn,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: quickReimburseBtn),
                  const SizedBox(width: CoinPouchSpacing.xs),
                  Expanded(child: quickLendBtn),
                  const SizedBox(width: CoinPouchSpacing.xs),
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
            unawaited(CoinPouchHaptics.selection());
            onPressed();
          },
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: compact ? 44 : CoinPouchSpacing.minTouchTarget,
            ),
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

class _HeroPositionCompareTile extends StatelessWidget {
  const _HeroPositionCompareTile({
    super.key,
    required this.label,
    required this.subtitle,
    required this.amount,
    required this.icon,
    required this.accentColor,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final Money amount;
  final IconData icon;
  final Color accentColor;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heroTokens = theme.heroTokens;
    return Semantics(
      button: true,
      selected: selected,
      child: TactilePressScale(
        pressedScale: 0.97,
        child: Material(
          color: accentColor.withValues(alpha: selected ? 0.28 : 0.16),
          shape: RoundedRectangleBorder(
            borderRadius: CoinPouchRadius.cardBorderRadius,
            side: BorderSide(
              color: selected
                  ? Colors.white.withValues(alpha: 0.90)
                  : accentColor.withValues(alpha: 0.48),
              width: selected ? 1.8 : 1.2,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              unawaited(CoinPouchHaptics.selection());
              onTap();
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: CoinPouchSpacing.minTouchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: CoinPouchSpacing.sm,
                  vertical: CoinPouchSpacing.xs,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: accentColor.withValues(alpha: 0.28),
                            shape: BoxShape.circle,
                          ),
                          child: ExcludeSemantics(
                            child: Icon(icon, size: 14, color: accentColor),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            label,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: heroTokens.onHeroPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          subtitle,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: heroTokens.onHeroSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    AnimatedMoneyText(
                      amount,
                      style: CoinPouchTypography.heroMoney(
                        context,
                        color: heroTokens.onHeroPrimary,
                      ).copyWith(fontSize: 20),
                      scaleDown: true,
                    ),
                  ],
                ),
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
      unawaited(CoinPouchHaptics.confirm());
      showCoinPouchSnackBarWithMessenger(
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
      unawaited(CoinPouchHaptics.selection());
      showCoinPouchSnackBarWithMessenger(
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
      unawaited(CoinPouchHaptics.error());
    }
  }

  Future<void> _openReminderSheet(BuildContext context) {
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
      builder: (_) => _SettlementReminderSheet(record: record),
    );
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

    Widget? dueStatusBadge;
    if (record.isOpen && record.dueAtUtc != null) {
      final daysDelta = _localCalendarDaysUntil(record.dueAtUtc!);
      if (daysDelta < 0) {
        dueStatusBadge = StatusBadge(
          key: ValueKey('settlement_due_badge_${record.id}'),
          label: l10n.settlementDueOverdue(-daysDelta),
          icon: Icons.warning_amber_rounded,
          tone: StatusBadgeTone.danger,
          compact: true,
        );
      } else if (daysDelta == 0) {
        dueStatusBadge = StatusBadge(
          key: ValueKey('settlement_due_badge_${record.id}'),
          label: l10n.settlementDueToday,
          icon: Icons.schedule_rounded,
          tone: StatusBadgeTone.warning,
          compact: true,
        );
      } else if (daysDelta <= 7) {
        dueStatusBadge = StatusBadge(
          key: ValueKey('settlement_due_badge_${record.id}'),
          label: l10n.settlementDueInDays(daysDelta),
          icon: Icons.schedule_rounded,
          tone: StatusBadgeTone.warning,
          compact: true,
        );
      } else {
        dueStatusBadge = StatusBadge(
          key: ValueKey('settlement_due_badge_${record.id}'),
          label: l10n.settlementDueInDays(daysDelta),
          icon: Icons.event_rounded,
          tone: StatusBadgeTone.info,
          compact: true,
        );
      }
    }

    return ElevatedSurfaceCard(
      onTap: onEdit,
      useLiquidGlass: false,
      enableRefraction: false,
      padding: const EdgeInsets.all(CoinPouchSpacing.md),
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
                  borderRadius: CoinPouchRadius.squircleBorderRadius,
                ),
                child: ExcludeSemantics(
                  child: Icon(effectiveIcon, size: 20, color: effectiveFg),
                ),
              ),
              const SizedBox(width: CoinPouchSpacing.sm),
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
                        ?dueStatusBadge,
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: CoinPouchSpacing.xs),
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
                      style: CoinPouchTypography.ledgerMoney(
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
            const SizedBox(height: CoinPouchSpacing.xs),
            ClipRRect(
              borderRadius: CoinPouchRadius.pillBorderRadius,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: progressRatio),
                duration: CoinPouchMotion.resolveDuration(
                  context,
                  CoinPouchMotion.counterRoll,
                ),
                curve: CoinPouchMotion.fluidSpring,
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
          const SizedBox(height: CoinPouchSpacing.xs),
          Wrap(
            spacing: CoinPouchSpacing.sm,
            runSpacing: CoinPouchSpacing.xxs,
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
            const SizedBox(height: CoinPouchSpacing.xxs),
            Text(
              record.notes,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: CoinPouchSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: CoinPouchSpacing.xs,
                  runSpacing: CoinPouchSpacing.xs,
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
                                CoinPouchSpacing.minTouchTarget,
                                44,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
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
                                CoinPouchSpacing.minTouchTarget,
                                44,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                            ),
                            icon: const Icon(
                              Icons.check_circle_outline_rounded,
                              size: 16,
                            ),
                            label: Text(
                              l10n.settlementSettleArchiveAction,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (record.kind == SettlementKind.lend ||
                              record.kind == SettlementKind.reimburse)
                            OutlinedButton.icon(
                              key: ValueKey(
                                'settlement_reminder_btn_${record.id}',
                              ),
                              onPressed: () => _openReminderSheet(context),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(
                                  CoinPouchSpacing.minTouchTarget,
                                  44,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                              ),
                              icon: const Icon(
                                Icons.chat_bubble_outline_rounded,
                                size: 16,
                              ),
                              label: Text(
                                l10n.settlementGenerateReminderAction,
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
                                CoinPouchSpacing.minTouchTarget,
                                44,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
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
                                CoinPouchSpacing.minTouchTarget,
                                44,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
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

class _SettlementReminderSheet extends StatefulWidget {
  const _SettlementReminderSheet({required this.record});

  final SettlementRecord record;

  @override
  State<_SettlementReminderSheet> createState() =>
      _SettlementReminderSheetState();
}

class _SettlementReminderSheetState extends State<_SettlementReminderSheet> {
  late SettlementReminderTone _tone;

  @override
  void initState() {
    super.initState();
    _tone = widget.record.kind == SettlementKind.reimburse
        ? SettlementReminderTone.reimbursementFollowUp
        : SettlementReminderTone.gentle;
  }

  Future<void> _copyText(String text) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.maybeOf(context);
    await Clipboard.setData(ClipboardData(text: text));
    unawaited(CoinPouchHaptics.confirm());
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop();
    showCoinPouchSnackBarWithMessenger(
      messenger,
      message: l10n.settlementReminderCopiedToast,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isChinese =
        (Localizations.maybeLocaleOf(context)?.languageCode ?? 'zh') == 'zh';
    final nowLocal = DateTime.now();
    final todayUtc = DateTime.utc(nowLocal.year, nowLocal.month, nowLocal.day);
    final previewText = generateSettlementReminderText(
      record: widget.record,
      tone: _tone,
      isChinese: isChinese,
      todayUtc: todayUtc,
    );

    final toneOptions = <(SettlementReminderTone, String, String)>[
      (
        SettlementReminderTone.gentle,
        l10n.settlementReminderToneGentle,
        'settlement_reminder_tone_gentle',
      ),
      (
        SettlementReminderTone.direct,
        l10n.settlementReminderToneDirect,
        'settlement_reminder_tone_direct',
      ),
      (
        SettlementReminderTone.reimbursementFollowUp,
        l10n.settlementReminderToneReimburse,
        'settlement_reminder_tone_reimburse',
      ),
    ];

    return GlassSurface(
      key: const ValueKey('settlement_reminder_glass_sheet'),
      variant: GlassSurfaceVariant.sheet,
      borderRadius: CoinPouchRadius.sheetTopBorderRadius,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            CoinPouchSpacing.md,
            CoinPouchSpacing.xs,
            CoinPouchSpacing.md,
            CoinPouchSpacing.md + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: CoinPouchBreakpoints.tabletSheetMaxWidth,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: CoinPouchSpacing.xs),
                      decoration: BoxDecoration(
                        color: colorScheme.onSurfaceVariant.withValues(
                          alpha: 0.35,
                        ),
                        borderRadius: CoinPouchRadius.pillBorderRadius,
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.settlementReminderSheetTitle,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.actionClose,
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  Text(
                    l10n.settlementReminderSheetSub,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: CoinPouchSpacing.sm),
                  Wrap(
                    spacing: CoinPouchSpacing.xs,
                    runSpacing: CoinPouchSpacing.xs,
                    children: [
                      for (final (tone, label, keyName) in toneOptions)
                        ChoiceChip(
                          key: ValueKey(keyName),
                          label: Text(label),
                          selected: _tone == tone,
                          onSelected: (_) {
                            unawaited(CoinPouchHaptics.selection());
                            setState(() => _tone = tone);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: CoinPouchSpacing.sm),
                  Container(
                    padding: const EdgeInsets.all(CoinPouchSpacing.md),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerLow,
                      borderRadius: CoinPouchRadius.cardBorderRadius,
                      border: Border.all(color: colorScheme.outlineVariant),
                    ),
                    child: SelectableText(
                      previewText,
                      key: const ValueKey('settlement_reminder_preview_text'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        height: 1.5,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(height: CoinPouchSpacing.md),
                  FilledButton.icon(
                    key: const ValueKey('settlement_reminder_copy_button'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(
                        CoinPouchSpacing.minTouchTarget,
                      ),
                    ),
                    onPressed: () => _copyText(previewText),
                    icon: const Icon(Icons.copy_rounded),
                    label: Text(l10n.settlementReminderCopyAction),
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
      useLiquidGlass: false,
      enableRefraction: false,
      padding: const EdgeInsets.all(CoinPouchSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              leadingSquircle,
              const SizedBox(width: CoinPouchSpacing.sm),
              Expanded(
                child: Text(
                  project.title,
                  style: Theme.of(context).textTheme.titleMedium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: CoinPouchSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    total.format(showCode: true),
                    style: CoinPouchTypography.ledgerMoney(context),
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
          const SizedBox(height: CoinPouchSpacing.xs),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: badges,
          ),
          if (budget != null && budgetPercent != null) ...[
            const SizedBox(height: CoinPouchSpacing.sm),
            ClipRRect(
              borderRadius: const BorderRadius.all(
                Radius.circular(CoinPouchRadius.sm),
              ),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0.0, end: budgetRatio),
                duration: CoinPouchMotion.resolveDuration(
                  context,
                  const Duration(milliseconds: 300),
                ),
                curve: CoinPouchMotion.emphasizedDecel,
                builder: (context, animatedValue, _) => LinearProgressIndicator(
                  value: animatedValue.clamp(0.0, 1.0),
                  minHeight: 7,
                  color: budgetColor,
                  backgroundColor: colorScheme.surfaceContainerHighest,
                ),
              ),
            ),
            const SizedBox(height: CoinPouchSpacing.xxs),
            Text(
              l10n.claimBudgetUsage(
                total.format(),
                budget.format(),
                budgetPercent,
              ),
              style: Theme.of(context).textTheme.bodySmall?.tabular,
            ),
          ],
          const SizedBox(height: CoinPouchSpacing.xs),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: CoinPouchSpacing.sm,
                  runSpacing: CoinPouchSpacing.xxs,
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
