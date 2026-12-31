import 'dart:async';
import 'dart:typed_data';

import 'package:coinpouch/app/l10n/l10n_extensions.dart';
import 'package:coinpouch/app/router/app_router.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/widgets/widgets.dart';
import 'package:coinpouch/features/claims/data/claims_providers.dart';
import 'package:coinpouch/features/claims/domain/claims_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'claims_ui_helpers.dart';
import 'export_pack_sheet.dart';
import 'receipt_capture_screen.dart';

/// Detailed view of a single [ReimbursementProject] (`/claims/:projectId`) with
/// interactive 4-step status state machine, financial & budget summary,
/// missing-receipt warning banner, Export Pack CTA, and expense ledger.
class ClaimDetailScreen extends ConsumerStatefulWidget {
  const ClaimDetailScreen({
    super.key,
    required this.projectId,
    this.openExportOnStart = false,
    this.onAddExpense,
    this.onEditExpense,
  });

  final String projectId;
  final bool openExportOnStart;
  final void Function(String projectId)? onAddExpense;
  final void Function(String expenseId, String projectId)? onEditExpense;

  @override
  ConsumerState<ClaimDetailScreen> createState() => _ClaimDetailScreenState();
}

class _ClaimDetailScreenState extends ConsumerState<ClaimDetailScreen> {
  bool _exportAutoOpened = false;
  bool _transitioning = false;

  void _openAddExpense(
    String projectId, {
    ReceiptCaptureMode mode = ReceiptCaptureMode.manual,
  }) {
    if (widget.onAddExpense != null) {
      widget.onAddExpense!(projectId);
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null && mode == ReceiptCaptureMode.manual) {
      router.push('${AppRoutePaths.receiptCapture}?projectId=$projectId');
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReceiptCaptureScreen(
          projectId: projectId,
          initialMode: mode,
        ),
      ),
    );
  }

  void _openEditExpense(String expenseId, String projectId) {
    if (widget.onEditExpense != null) {
      widget.onEditExpense!(expenseId, projectId);
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push(AppRoutePaths.receiptEditPath(expenseId));
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReceiptCaptureScreen(
          projectId: projectId,
          expenseId: expenseId,
        ),
      ),
    );
  }

  Future<void> _transitionStatus(
    ProjectDetail detail,
    ProjectStatus targetStatus,
  ) async {
    if (_transitioning) return;
    final project = detail.project;
    final previousStatus = project.status;
    final l10n = context.l10n;
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
    setState(() => _transitioning = true);
    try {
      await ref
          .read(claimsRepositoryProvider)
          .transitionProjectStatus(project.id, targetStatus);
      if (!mounted) return;
      if (targetStatus == ProjectStatus.reimbursed) {
        showReimburseCelebration(
          context,
          title: l10n.claimReimbursedCelebration(
            detail.totalConverted.format(locale: locale),
          ),
          subtitle: l10n.claimReimbursedCelebrationSub,
        );
      } else {
        unawaited(CoinPouchHaptics.selection());
        showCoinPouchSnackBar(
          context,
          message: l10n.claimStatusUpdated,
          action: targetStatus.canTransitionTo(previousStatus)
              ? SnackBarAction(
                  label: l10n.actionUndo,
                  onPressed: () {
                    ref
                        .read(claimsRepositoryProvider)
                        .transitionProjectStatus(project.id, previousStatus);
                  },
                )
              : null,
        );
      }
    } catch (_) {
      if (mounted) {
        showCoinPouchSnackBar(context, message: l10n.errorUnexpected);
      }
    } finally {
      if (mounted) {
        setState(() => _transitioning = false);
      }
    }
  }

  Future<void> _deleteProject(ProjectDetail detail) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.claimDeleteConfirmTitle),
        content: Text(l10n.claimDeleteConfirmBody(detail.expenseCount)),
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
          .deleteProject(detail.project.id, forceDeleteExpenses: true);
      if (mounted) {
        Navigator.of(context).maybePop();
      }
    }
  }

  Future<bool> _confirmDeleteExpense(ExpenseItem item) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.actionDelete),
        content: Text(
          item.merchant.isNotEmpty
              ? '${item.merchant} · ${item.amount.format(showCode: true)}'
              : item.amount.format(showCode: true),
        ),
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
      await ref.read(claimsRepositoryProvider).deleteExpense(item.id);
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final detailAsync = ref.watch(projectDetailStreamProvider(widget.projectId));

    return detailAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: Text(l10n.claimDetailTitle)),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: Text(l10n.claimDetailTitle)),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.errorDatabaseLoad),
              const SizedBox(height: CoinPouchSpacing.md),
              FilledButton(
                onPressed: () =>
                    ref.invalidate(projectDetailStreamProvider(widget.projectId)),
                child: Text(l10n.actionRetry),
              ),
            ],
          ),
        ),
      ),
      data: (detail) {
        if (detail == null) {
          return Scaffold(
            appBar: AppBar(title: Text(l10n.claimDetailTitle)),
            body: Center(
              child: Text(
                l10n.claimEmptyTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          );
        }

        if (widget.openExportOnStart && !_exportAutoOpened && detail.expenseCount > 0) {
          _exportAutoOpened = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              showExportPackSheet(context, detail: detail);
            }
          });
        }

        return _buildLoadedScaffold(context, detail);
      },
    );
  }

  Widget _buildLoadedScaffold(BuildContext context, ProjectDetail detail) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;
    final semantic = Theme.of(context).semanticColors;
    final project = detail.project;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          project.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            key: const ValueKey('claim_detail_edit_button'),
            tooltip: l10n.actionEdit,
            onPressed: () => showProjectFormDialog(
              context,
              ref: ref,
              existing: project,
            ),
            icon: const Icon(Icons.edit_outlined),
          ),
          PopupMenuButton<String>(
            tooltip: l10n.actionMore,
            onSelected: (value) async {
              switch (value) {
                case 'export':
                  await showExportPackSheet(context, detail: detail);
                case 'delete':
                  await _deleteProject(detail);
              }
            },
            itemBuilder: (_) => [
              if (detail.expenseCount > 0)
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
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: CoinPouchBreakpoints.tabletContentMaxWidth,
            ),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.all(CoinPouchSpacing.md),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        StaggeredEntrance(
                          index: 0,
                          child: _StatusStepperCard(
                            project: project,
                            transitioning: _transitioning,
                            onTransition: (next) =>
                                _transitionStatus(detail, next),
                          ),
                        ),
                        const SizedBox(height: CoinPouchSpacing.sm),
                        StaggeredEntrance(
                          index: 1,
                          child: _FinancialHeaderCard(
                            detail: detail,
                            onExport: () =>
                                showExportPackSheet(context, detail: detail),
                          ),
                        ),
                        if (detail.missingReceiptCount > 0) ...[
                          const SizedBox(height: CoinPouchSpacing.sm),
                          Container(
                            key: const ValueKey('claim_missing_receipt_banner'),
                            padding: const EdgeInsets.all(CoinPouchSpacing.sm),
                            decoration: BoxDecoration(
                              color: semantic.warningContainer,
                              borderRadius: CoinPouchRadius.cardBorderRadius,
                              border: Border.all(color: semantic.warningBorder),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.warning_amber_rounded,
                                  size: CoinPouchIconSize.sm,
                                  color: semantic.onWarningContainer,
                                ),
                                const SizedBox(width: CoinPouchSpacing.xs),
                                Expanded(
                                  child: Text(
                                    l10n.exportMissingWarning(
                                      detail.missingReceiptCount,
                                    ),
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: semantic.onWarningContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: CoinPouchSpacing.lg),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                l10n.claimReceiptsHeader(detail.expenseCount),
                                style: Theme.of(context).textTheme.titleMedium?.tabular,
                              ),
                            ),
                            FilledButton.tonalIcon(
                              key: const ValueKey('claim_add_expense_button'),
                              onPressed: () => _openAddExpense(project.id),
                              icon: const Icon(Icons.add_rounded),
                              label: Text(l10n.claimAddReceipt),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (detail.expenses.isEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: CoinPouchSpacing.md,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: _EmptyExpensesCard(
                        onScan: () => _openAddExpense(
                          project.id,
                          mode: ReceiptCaptureMode.camera,
                        ),
                        onManual: () => _openAddExpense(
                          project.id,
                          mode: ReceiptCaptureMode.manual,
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      CoinPouchSpacing.md,
                      0,
                      CoinPouchSpacing.md,
                      CoinPouchSpacing.xl,
                    ),
                    sliver: SliverList.separated(
                      itemCount: detail.expenses.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: CoinPouchSpacing.xs),
                      itemBuilder: (context, index) {
                        final entry = detail.expenses[index];
                        return _ExpenseLedgerTile(
                          key: ValueKey('expense_tile_${entry.expense.id}'),
                          entry: entry,
                          projectBaseCurrency: project.baseCurrency,
                          onTap: () => _openEditExpense(entry.expense.id, project.id),
                          onUploadMissing: () =>
                              _openEditExpense(entry.expense.id, project.id),
                          onDelete: () => _confirmDeleteExpense(entry.expense),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusStepperCard extends StatelessWidget {
  const _StatusStepperCard({
    required this.project,
    required this.transitioning,
    required this.onTransition,
  });

  final ReimbursementProject project;
  final bool transitioning;
  final ValueChanged<ProjectStatus> onTransition;

  static const List<ProjectStatus> _orderedStages = <ProjectStatus>[
    ProjectStatus.draft,
    ProjectStatus.pending,
    ProjectStatus.submitted,
    ProjectStatus.reimbursed,
  ];

  String _transitionActionLabel(
    BuildContext context,
    ProjectStatus target,
  ) {
    final l10n = context.l10n;
    return switch (target) {
      ProjectStatus.draft => l10n.statusClaimDraft,
      ProjectStatus.pending => l10n.claimMarkPending,
      ProjectStatus.submitted => l10n.claimMarkSubmitted,
      ProjectStatus.reimbursed => l10n.claimMarkReimbursed,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;
    final semantic = Theme.of(context).semanticColors;
    final currentIndex = _orderedStages.indexOf(project.status);
    final allowedTargets = project.status.allowedNextStatuses.toList(growable: false)
      ..sort(
        (a, b) => _orderedStages.indexOf(a).compareTo(_orderedStages.indexOf(b)),
      );

    return ElevatedSurfaceCard(
      padding: const EdgeInsets.all(CoinPouchSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (var i = 0; i < _orderedStages.length; i++) ...[
                if (i > 0)
                  Expanded(
                    child: Container(
                      height: 2,
                      color: i <= currentIndex
                          ? semantic.success
                          : colorScheme.outlineVariant,
                    ),
                  ),
                _StepNode(
                  label: projectStatusLabel(l10n, _orderedStages[i]),
                  isCompleted: i < currentIndex,
                  isActive: i == currentIndex,
                ),
              ],
            ],
          ),
          const SizedBox(height: CoinPouchSpacing.md),
          Wrap(
            spacing: CoinPouchSpacing.xs,
            runSpacing: CoinPouchSpacing.xs,
            children: [
              for (final target in allowedTargets)
                if (_orderedStages.indexOf(target) > currentIndex)
                  FilledButton.tonalIcon(
                    key: ValueKey('transition_to_${target.dbValue}'),
                    onPressed: transitioning ? null : () => onTransition(target),
                    icon: Icon(projectStatusIcon(target), size: CoinPouchIconSize.sm),
                    label: Text(_transitionActionLabel(context, target)),
                  )
                else
                  OutlinedButton.icon(
                    key: ValueKey('transition_to_${target.dbValue}'),
                    onPressed: transitioning ? null : () => onTransition(target),
                    icon: Icon(projectStatusIcon(target), size: CoinPouchIconSize.sm),
                    label: Text(_transitionActionLabel(context, target)),
                  ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepNode extends StatelessWidget {
  const _StepNode({
    required this.label,
    required this.isCompleted,
    required this.isActive,
  });

  final String label;
  final bool isCompleted;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final semantic = Theme.of(context).semanticColors;

    final Widget dot;
    if (isCompleted) {
      dot = Icon(
        Icons.check_circle_rounded,
        size: 20,
        color: semantic.success,
      );
    } else if (isActive) {
      dot = Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colorScheme.primary,
        ),
        child: Center(
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colorScheme.onPrimary,
            ),
          ),
        ),
      );
    } else {
      dot = Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: colorScheme.outline, width: 2),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        dot,
        const SizedBox(height: CoinPouchSpacing.xxs),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: isActive
                ? colorScheme.primary
                : isCompleted
                ? colorScheme.onSurface
                : colorScheme.onSurfaceVariant,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

class _FinancialHeaderCard extends StatelessWidget {
  const _FinancialHeaderCard({
    required this.detail,
    required this.onExport,
  });

  final ProjectDetail detail;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;
    final isDark = theme.brightness == Brightness.dark;
    final project = detail.project;
    final total = detail.totalConverted;
    final totalsByOriginal = detail.totalsByOriginalCurrency;

    final budget = project.budget;
    final int? budgetPercent =
        budget != null && budget.amountMinor > 0
            ? ((BigInt.from(total.amountMinor) * BigInt.from(100)) ~/
                    BigInt.from(budget.amountMinor))
                .toInt()
            : null;
    final double budgetRatio =
        budgetPercent == null ? 0.0 : (budgetPercent / 100.0).clamp(0.0, 1.0);
    final Color budgetColor = budgetPercent == null
        ? colorScheme.primary
        : budgetPercent > 100
        ? semantic.danger
        : budgetPercent >= 90
        ? semantic.warning
        : colorScheme.primary;

    final tintBackground = project.status == ProjectStatus.reimbursed
        ? semantic.successContainer.withValues(alpha: isDark ? 0.45 : 0.7)
        : colorScheme.primaryContainer.withValues(alpha: isDark ? 0.30 : 0.45);

    return ElevatedSurfaceCard(
      key: const ValueKey('claim_detail_financial_hero_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(CoinPouchSpacing.md),
            decoration: BoxDecoration(
              color: tintBackground,
              border: Border(
                bottom: BorderSide(color: colorScheme.outlineVariant),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const CategorySquircle.byKey(
                      categoryKey: 'reimbursement_in',
                      size: CategorySquircleSize.standard,
                    ),
                    const SizedBox(width: CoinPouchSpacing.sm),
                    Expanded(
                      child: AnimatedMoneyText(
                        total,
                        showCode: true,
                        scaleDown: true,
                        style: CoinPouchTypography.heroMoney(context),
                      ),
                    ),
                  ],
                ),
                if (totalsByOriginal.length > 1) ...[
                  const SizedBox(height: CoinPouchSpacing.xxs),
                  Text(
                    l10n.commonIncludesCurrencies(
                      formatCurrencyBreakdown(totalsByOriginal),
                    ),
                    style: theme.textTheme.bodySmall?.tabular,
                  ),
                ],
                const SizedBox(height: CoinPouchSpacing.sm),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ClaimsStatusBadge(
                      tone: projectStatusTone(project.status),
                      icon: projectStatusIcon(project.status),
                      label: projectStatusLabel(l10n, project.status),
                    ),
                    ClaimsStatusBadge(
                      tone: ClaimsBadgeTone.neutral,
                      icon: Icons.receipt_long_rounded,
                      label: l10n.commonItemCount(detail.expenseCount),
                    ),
                    if (project.deadlineAtUtc != null &&
                        project.status != ProjectStatus.reimbursed)
                      _buildDeadlineBadge(context, project.deadlineAtUtc!),
                  ],
                ),
                if (budget != null && budgetPercent != null) ...[
                  const SizedBox(height: CoinPouchSpacing.md),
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
                      builder: (context, animatedValue, _) =>
                          LinearProgressIndicator(
                        value: animatedValue.clamp(0.0, 1.0),
                        minHeight: 7,
                        color: budgetColor,
                        backgroundColor: colorScheme.surfaceContainerHighest,
                      ),
                    ),
                  ),
                  const SizedBox(height: CoinPouchSpacing.xxs),
                  Text(
                    l10n.claimBudgetUsage(total.format(), budget.format(), budgetPercent),
                    style: theme.textTheme.bodySmall?.tabular,
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(CoinPouchSpacing.md),
            child: SizedBox(
              height: 52,
              child: FilledButton.icon(
                key: const ValueKey('claim_export_pack_cta'),
                onPressed: detail.expenseCount == 0 ? null : onExport,
                icon: const Icon(Icons.ios_share_rounded),
                label: Text(l10n.claimExportCta),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeadlineBadge(BuildContext context, DateTime deadlineUtc) {
    final l10n = context.l10n;
    final daysLeft = calendarDaysUntil(deadlineUtc);
    if (daysLeft < 0) {
      return ClaimsStatusBadge(
        tone: ClaimsBadgeTone.danger,
        icon: Icons.warning_amber_rounded,
        label: l10n.badgeOverdue,
      );
    }
    if (daysLeft <= 5) {
      return ClaimsStatusBadge(
        tone: ClaimsBadgeTone.warning,
        icon: Icons.schedule_rounded,
        label: l10n.badgeDeadlineDays(daysLeft),
      );
    }
    return ClaimsStatusBadge(
      tone: ClaimsBadgeTone.neutral,
      icon: Icons.event_outlined,
      label: l10n.claimDeadlineLabel(formatIsoDate(deadlineUtc)),
    );
  }
}

class _EmptyExpensesCard extends StatelessWidget {
  const _EmptyExpensesCard({
    required this.onScan,
    required this.onManual,
  });

  final VoidCallback onScan;
  final VoidCallback onManual;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;

    return ElevatedSurfaceCard(
      padding: const EdgeInsets.all(CoinPouchSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer,
              borderRadius: const BorderRadius.all(
                Radius.circular(CoinPouchRadius.lg),
              ),
            ),
            child: Icon(
              Icons.document_scanner_rounded,
              size: CoinPouchIconSize.lg,
              color: colorScheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: CoinPouchSpacing.md),
          Text(
            l10n.claimNoReceiptsTitle,
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: CoinPouchSpacing.md),
          Wrap(
            spacing: CoinPouchSpacing.xs,
            runSpacing: CoinPouchSpacing.xs,
            alignment: WrapAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: onScan,
                icon: const Icon(Icons.document_scanner_rounded),
                label: Text(l10n.claimNoReceiptsScanCta),
              ),
              OutlinedButton.icon(
                onPressed: onManual,
                icon: const Icon(Icons.edit_note_rounded),
                label: Text(l10n.claimNoReceiptsManualCta),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ExpenseLedgerTile extends ConsumerWidget {
  const _ExpenseLedgerTile({
    super.key,
    required this.entry,
    required this.projectBaseCurrency,
    required this.onTap,
    required this.onUploadMissing,
    required this.onDelete,
  });

  final ExpenseWithAttachments entry;
  final String projectBaseCurrency;
  final VoidCallback onTap;
  final VoidCallback onUploadMissing;
  final Future<bool> Function() onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final categoryToken = theme.categoryColors.forExpenseCategoryDbValue(
      entry.expense.category.dbValue,
    );
    final expense = entry.expense;
    final isForeign = expense.amount.currencyCode != projectBaseCurrency;
    final firstAttachment = entry.attachments.isNotEmpty ? entry.attachments.first : null;

    return Dismissible(
      key: ValueKey('dismiss_expense_${expense.id}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => onDelete(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: CoinPouchSpacing.lg),
        decoration: BoxDecoration(
          color: colorScheme.errorContainer,
          borderRadius: CoinPouchRadius.cardBorderRadius,
        ),
        child: Icon(
          Icons.delete_outline_rounded,
          color: colorScheme.onErrorContainer,
        ),
      ),
      child: ElevatedSurfaceCard(
        onTap: onTap,
        padding: const EdgeInsets.all(CoinPouchSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _AttachmentLeadingTile(
              attachment: firstAttachment,
              categoryToken: categoryToken,
            ),
            const SizedBox(width: CoinPouchSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (firstAttachment != null) ...[
                        CategorySquircle(
                          token: categoryToken,
                          size: CategorySquircleSize.compact,
                        ),
                        const SizedBox(width: CoinPouchSpacing.xs),
                      ],
                      Expanded(
                        child: Text(
                          expense.merchant.isNotEmpty
                              ? expense.merchant
                              : expenseCategoryLabel(l10n, expense.category),
                          style: theme.textTheme.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: CoinPouchSpacing.xxs),
                  Text(
                    '${formatMonthDay(expense.incurredAtUtc)} · '
                    '${expenseCategoryLabel(l10n, expense.category)}'
                    '${firstAttachment != null ? ' · ${firstAttachment.fileType == AttachmentFileType.pdf ? l10n.claimAttachmentPdf : l10n.claimAttachmentPhoto}' : ''}',
                    style: theme.textTheme.bodySmall?.tabular,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: CoinPouchSpacing.xs),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (entry.isMissingReceipt)
                        ClaimsStatusBadge(
                          tone: ClaimsBadgeTone.danger,
                          icon: Icons.receipt_long_outlined,
                          label: l10n.badgeMissingReceipt,
                        ),
                      if (expense.ocrVerified)
                        ClaimsStatusBadge(
                          tone: ClaimsBadgeTone.success,
                          icon: Icons.verified_rounded,
                          label: l10n.badgeOcrVerified,
                        )
                      else if (expense.ocrRawText != null &&
                          expense.ocrRawText!.trim().isNotEmpty)
                        ClaimsStatusBadge(
                          tone: ClaimsBadgeTone.warning,
                          icon: Icons.auto_fix_high_rounded,
                          label: l10n.badgeOcrReview,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: CoinPouchSpacing.xs),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  expense.amount.format(showCode: isForeign),
                  style: CoinPouchTypography.ledgerMoney(context),
                  textAlign: TextAlign.end,
                ),
                if (isForeign)
                  Text(
                    expense.convertedAmount.format(showCode: true),
                    style: theme.textTheme.bodySmall?.tabular,
                    textAlign: TextAlign.end,
                  ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (entry.isMissingReceipt)
                      TextButton(
                        onPressed: onUploadMissing,
                        child: Text(l10n.claimUploadMissing),
                      ),
                    PopupMenuButton<String>(
                      tooltip: l10n.actionMore,
                      onSelected: (value) async {
                        if (value == 'edit') {
                          onTap();
                        } else if (value == 'delete') {
                          await onDelete();
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem<String>(
                          value: 'edit',
                          child: Text(l10n.actionEdit),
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
          ],
        ),
      ),
    );
  }
}

class _AttachmentLeadingTile extends ConsumerWidget {
  const _AttachmentLeadingTile({
    required this.attachment,
    required this.categoryToken,
  });

  final AttachmentFile? attachment;
  final CategoryStyleToken categoryToken;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final att = attachment;

    if (att == null) {
      return CategorySquircle(
        token: categoryToken,
        size: CategorySquircleSize.picker,
      );
    }

    if (att.fileType == AttachmentFileType.pdf) {
      return Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: colorScheme.primaryContainer,
          borderRadius: const BorderRadius.all(Radius.circular(CoinPouchRadius.sm)),
        ),
        child: Icon(
          Icons.picture_as_pdf_rounded,
          color: colorScheme.onPrimaryContainer,
        ),
      );
    }

    final vault = tryWatchOptionalProvider(ref, attachmentVaultProvider);
    if (vault == null) {
      return _fallbackPhotoTile(colorScheme);
    }

    return FutureBuilder<Uint8List>(
      future: vault.readDecryptedBytes(att.localRelPath),
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (snapshot.hasError || bytes == null || bytes.isEmpty) {
          return _fallbackPhotoTile(colorScheme);
        }
        return ClipRRect(
          borderRadius: const BorderRadius.all(Radius.circular(CoinPouchRadius.sm)),
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: Image(
              image: ResizeImage(MemoryImage(bytes), width: 144),
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                color: colorScheme.errorContainer,
                child: Icon(
                  Icons.broken_image_outlined,
                  color: colorScheme.onErrorContainer,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _fallbackPhotoTile(ColorScheme colorScheme) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: colorScheme.secondaryContainer,
        borderRadius: const BorderRadius.all(Radius.circular(CoinPouchRadius.sm)),
      ),
      child: Icon(
        Icons.image_outlined,
        color: colorScheme.onSecondaryContainer,
      ),
    );
  }
}
