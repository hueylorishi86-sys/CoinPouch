import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/l10n_extensions.dart';
import '../../../app/platform/app_permissions_channel.dart';
import '../../../app/platform/speech_input_channel.dart';
import '../../../app/providers/visual_preferences_provider.dart';
import '../../../app/router/app_router.dart';
import '../../../app/theme/coinpouch_icons.dart';
import '../../../app/theme/coinpouch_theme.dart';
import '../../../core/domain/domain.dart';
import '../../../core/money/exchange_rate_repository.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/widgets.dart';
import '../../claims/data/claims_providers.dart';
import '../../piggy_bank/piggy_bank.dart';
import '../../settings/domain/backup_reminder_state.dart';
import '../../settings/presentation/backup_reminder_provider.dart';
import '../../settings/presentation/settings_providers.dart';
import '../data/ledger_providers.dart';
import '../data/v3_insights_providers.dart';
import '../domain/ledger_analytics_service.dart';
import '../domain/ledger_repository.dart';
import '../domain/ledger_subscription_bridge.dart';
import '../domain/quick_note_parser.dart';
import 'ledger_ui_helpers.dart';
import 'monthly_budget_sheet.dart';
import 'quick_entry_sheet.dart';
import 'radar_calendar_view.dart';
import 'voice_guide_sheet.dart';

/// Imperative view-mode request trigger allowing external shortcuts (such as
/// Dashboard's 「流水日历」 jump pill) to switch [LedgerScreen] into a specific
/// sub-view even when the route query parameter did not change.
class LedgerRequestedViewNotifier extends Notifier<({String view, int nonce})?> {
  int _counter = 0;

  @override
  ({String view, int nonce})? build() => null;

  void request(String view) {
    _counter++;
    state = (view: view, nonce: _counter);
  }
}

final ledgerRequestedViewProvider =
    NotifierProvider<LedgerRequestedViewNotifier, ({String view, int nonce})?>(
      LedgerRequestedViewNotifier.new,
    );

const Duration _kFluidMotionDuration = Duration(milliseconds: 280);

enum _LedgerViewMode { timeline, calendar, charts }

enum _LedgerQuickFilter { all, expense, income, subscription, reimbursable }

enum _DonutFlowType { expense, income }

/// Daily Bookkeeping screen (`/ledger` or embedded in Tab 2 Workspace Hub),
/// uniting a Cashflow Gradient Hero Card (Personal Net Spend, Budget + Daily
/// Safe-Spend, Fixed Subscription Share), conditional Due-Subscription 1-tap
/// sync banner, Day-Grouped Timeline with [LedgerRowActionSheet], and Pure-
/// Flutter Charts (`CategoryDonutChart` + `DailySpendingBarChart`).
class LedgerScreen extends ConsumerStatefulWidget {
  const LedgerScreen({
    super.key,
    this.embeddedInHub = false,
    this.initialView,
    this.onNavigate,
  });

  /// When `true`, omits the standalone [Scaffold]/[AppBar]/[FloatingActionButton]
  /// so Tab 2 `WorkspaceHubScreen` can host [LedgerScreen] cleanly without
  /// duplicate chrome.
  final bool embeddedInHub;

  /// Optional initial view mode (`'charts'`, `'calendar'`, or `'timeline'`).
  final String? initialView;

  /// Optional navigation callback overriding default GoRouter navigation.
  final void Function(String location, {bool push, Object? extra})? onNavigate;

  @override
  ConsumerState<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends ConsumerState<LedgerScreen>
    with AutomaticKeepAliveClientMixin<LedgerScreen> {
  static const int _collapsedTimelineItemLimit = 5;

  final ScrollController _scrollController = ScrollController();
  late _LedgerViewMode _viewMode;
  _LedgerQuickFilter _quickFilter = _LedgerQuickFilter.all;
  PaymentAccount? _accountFilter;
  _DonutFlowType _donutFlow = _DonutFlowType.expense;
  String? _selectedDonutKey;
  bool _timelineExpanded = false;
  bool _searching = false;
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _freeRecordController = TextEditingController();
  final FocusNode _freeRecordFocusNode = FocusNode();
  static const QuickNoteParser _quickNoteParser = QuickNoteParser();
  bool _submittingFreeRecord = false;
  bool _listeningVoice = false;
  String _freeRecordDraftText = '';
  String _searchQuery = '';
  bool _syncingDueSubs = false;
  int _monthSlideDirection = 1;
  MonthlyLedgerSummary? _lastSummary;
  List<LedgerTransaction>? _lastAllMonthTxs;
  RadarCalendarMonth? _lastCalendarMonth;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final requested = ref.read(ledgerRequestedViewProvider);
    _viewMode = _parseInitialView(requested?.view ?? widget.initialView);
    _freeRecordController.addListener(_onFreeRecordTextChanged);
  }

  @override
  void didUpdateWidget(covariant LedgerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialView != oldWidget.initialView &&
        widget.initialView != null) {
      _viewMode = _parseInitialView(widget.initialView);
    }
  }

  @override
  void dispose() {
    _freeRecordController.removeListener(_onFreeRecordTextChanged);
    _scrollController.dispose();
    _searchController.dispose();
    _freeRecordController.dispose();
    _freeRecordFocusNode.dispose();
    super.dispose();
  }

  void _onFreeRecordTextChanged() {
    final nextText = _freeRecordController.text;
    if (nextText != _freeRecordDraftText && mounted) {
      setState(() => _freeRecordDraftText = nextText);
    }
  }

  Future<void> _triggerVoiceInput({
    required String displayCurrency,
    required DateTime todayUtc,
  }) async {
    if (_listeningVoice || _submittingFreeRecord) {
      return;
    }
    final l10n = context.l10n;
    final locale = Localizations.maybeLocaleOf(context);
    final localeStr = locale?.toString() ?? 'zh_CN';
    final speechLocale = (locale?.languageCode ?? 'zh') == 'en'
        ? 'en-US'
        : 'zh-CN';
    final speechChannel = ref.read(speechInputChannelProvider);

    setState(() => _listeningVoice = true);
    unawaited(CoinPouchHaptics.lightTap());

    try {
      final result = await ref
          .read(appLockControllerProvider.notifier)
          .runWithLockSuppressed(
            () => showVoiceListeningDialog(
              context,
              channel: speechChannel,
              displayCurrency: displayCurrency,
              parser: _quickNoteParser,
              locale: speechLocale,
            ),
          );
      if (!mounted) {
        return;
      }

      switch (result.outcome) {
        case VoiceDialogOutcome.cancelled:
          return;
        case VoiceDialogOutcome.permissionDenied:
        case VoiceDialogOutcome.unavailable:
          unawaited(CoinPouchHaptics.error());
          setState(() => _listeningVoice = false);
          final availability = await speechChannel.checkAvailability();
          if (!mounted) {
            return;
          }
          await showVoiceGuideSheet(
            context,
            availability: availability,
            onRefreshAvailability: speechChannel.checkAvailability,
            onOpenSettings: () {
              unawaited(speechChannel.openVoiceSettings());
            },
            onUseKeyboardVoice: () {
              _freeRecordFocusNode.requestFocus();
            },
          );
          return;
        case VoiceDialogOutcome.completed:
          final recognized = result.text?.trim() ?? '';
          if (recognized.isEmpty) {
            return;
          }
          _freeRecordController
            ..text = recognized
            ..selection = TextSelection.collapsed(offset: recognized.length);
          setState(() => _freeRecordDraftText = recognized);

          final parsed = _quickNoteParser.parse(
            recognized,
            defaultCurrency: displayCurrency,
          );
          if (parsed != null && parsed.amount.isPositive) {
            setState(() => _submittingFreeRecord = true);
            try {
              final PaymentAccount selectedAccount = ref.read(
                lastUsedPaymentAccountProvider,
              );
              final PaymentAccount account = parsed.account ?? selectedAccount;
              if (parsed.account != null) {
                ref
                    .read(lastUsedPaymentAccountProvider.notifier)
                    .setAccount(account);
              }
              final saved = await ref
                  .read(ledgerRepositoryProvider)
                  .addTransaction(
                    LedgerTransactionDraft(
                      type: parsed.type,
                      category: parsed.category,
                      subCategory: parsed.subCategory,
                      amount: parsed.amount,
                      account: account,
                      occurredAtUtc: todayUtc,
                      merchant: parsed.merchant,
                      notes: parsed.notes,
                      baseCurrency: displayCurrency,
                    ),
                  );
              if (!mounted) {
                return;
              }
              _freeRecordController.clear();
              setState(() => _freeRecordDraftText = '');
              _freeRecordFocusNode.unfocus();
              unawaited(CoinPouchHaptics.confirm());
              showBookingSuccessFeedback(context);
              final merchantLabel = parsed.merchant.isNotEmpty
                  ? parsed.merchant
                  : ledgerCategoryLabel(l10n, parsed.category);
              showCoinPouchSnackBar(
                context,
                message: l10n.voiceAutoSavedToast(
                  merchantLabel,
                  saved.amount.format(locale: localeStr),
                ),
              );
            } catch (_) {
              if (mounted) {
                unawaited(CoinPouchHaptics.error());
                showCoinPouchSnackBar(context, message: l10n.errorUnexpected);
              }
            } finally {
              if (mounted) {
                setState(() => _submittingFreeRecord = false);
              }
            }
          } else {
            _freeRecordFocusNode.requestFocus();
            unawaited(CoinPouchHaptics.selection());
            showCoinPouchSnackBar(
              context,
              message: l10n.voiceFilledNeedsAmountToast,
            );
          }
      }
    } catch (_) {
      if (mounted) {
        unawaited(CoinPouchHaptics.error());
        showCoinPouchSnackBar(
          context,
          message: l10n.freeRecordVoiceUnavailable,
        );
      }
    } finally {
      if (mounted && _listeningVoice) {
        setState(() => _listeningVoice = false);
      }
      try {
        if (mounted) {
          unawaited(
            ref.read(appPermissionsControllerProvider.notifier).refresh(),
          );
        }
      } catch (_) {
        // Safe guard when unmounted or in isolated tests.
      }
    }
  }

  static _LedgerViewMode _parseInitialView(String? raw) {
    return switch (raw?.toLowerCase()) {
      'charts' => _LedgerViewMode.charts,
      'calendar' => _LedgerViewMode.calendar,
      _ => _LedgerViewMode.timeline,
    };
  }

  void _navigate(String location, {bool push = true, Object? extra}) {
    if (widget.onNavigate != null) {
      widget.onNavigate!(location, push: push, extra: extra);
      return;
    }
    final router = GoRouter.maybeOf(context);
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

  Future<void> _openQuickEntry({
    LedgerTransaction? editing,
    DateTime? initialOccurredAtUtc,
    LedgerCategory? initialCategory,
    String? initialMerchant,
  }) async {
    final saved = await showQuickEntryCalculatorSheet(
      context,
      editing: editing,
      initialOccurredAtUtc: initialOccurredAtUtc,
      initialCategory: initialCategory,
      initialMerchant: initialMerchant,
      onPromoteToSubscription: (prefill) => _navigate(
        AppRoutePaths.subscriptionNew,
        push: true,
        extra: prefill,
      ),
      onNavigate: _navigate,
    );
    if (saved != null && mounted && editing == null) {
      final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
      showCoinPouchSnackBar(
        context,
        message: context.l10n.ledgerSavedToast(
          saved.amount.format(locale: locale),
        ),
      );
    }
  }

  Future<void> _submitFreeRecord({
    required String displayCurrency,
    required DateTime todayUtc,
  }) async {
    if (_submittingFreeRecord) {
      return;
    }
    final l10n = context.l10n;
    final raw = _freeRecordController.text.trim();
    final parsed = _quickNoteParser.parse(
      raw,
      defaultCurrency: displayCurrency,
    );
    if (parsed == null) {
      unawaited(CoinPouchHaptics.error());
      showCoinPouchSnackBar(
        context,
        message: l10n.freeRecordInvalidInput,
      );
      return;
    }

    setState(() => _submittingFreeRecord = true);
    try {
      final PaymentAccount selectedAccount = ref.read(
        lastUsedPaymentAccountProvider,
      );
      final PaymentAccount account = parsed.account ?? selectedAccount;
      if (parsed.account != null) {
        ref.read(lastUsedPaymentAccountProvider.notifier).setAccount(account);
      }
      final saved = await ref.read(ledgerRepositoryProvider).addTransaction(
            LedgerTransactionDraft(
              type: parsed.type,
              category: parsed.category,
              subCategory: parsed.subCategory,
              amount: parsed.amount,
              account: account,
              occurredAtUtc: todayUtc,
              merchant: parsed.merchant,
              notes: parsed.notes,
              baseCurrency: displayCurrency,
            ),
          );
      if (!mounted) {
        return;
      }
      _freeRecordController.clear();
      _freeRecordDraftText = '';
      _freeRecordFocusNode.unfocus();
      unawaited(CoinPouchHaptics.confirm());
      showBookingSuccessFeedback(context);
      final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
      final merchantLabel = parsed.merchant.isNotEmpty
          ? parsed.merchant
          : ledgerCategoryLabel(l10n, parsed.category);
      showCoinPouchSnackBar(
        context,
        message: l10n.freeRecordQuickRecorded(
          merchantLabel,
          saved.amount.format(locale: locale),
        ),
      );
    } catch (_) {
      if (mounted) {
        unawaited(CoinPouchHaptics.error());
        showCoinPouchSnackBar(context, message: l10n.errorUnexpected);
      }
    } finally {
      if (mounted) {
        setState(() => _submittingFreeRecord = false);
      }
    }
  }

  Future<void> _openMonthlyBudgetSheet({
    required ({int year, int month}) selectedMonth,
    required MonthlyLedgerSummary summary,
  }) async {
    final yearMonth = MonthlyBudget.formatYearMonth(
      selectedMonth.year,
      selectedMonth.month,
    );
    final todayUtc = toUtcCalendarDate(ref.read(ledgerClockProvider)().toUtc());
    final saved = await showMonthlyBudgetSheet(
      context,
      yearMonth: yearMonth,
      currencyCode: summary.displayCurrency,
      currentBudget: summary.budgetHealth?.budget,
      initialExcludeReimbursable:
          summary.budgetHealth?.excludeReimbursable ?? true,
      referenceTodayUtc: todayUtc,
      currentMonthEffectiveSpent: summary.budgetHealth?.effectiveSpent,
    );
    if (saved != null && mounted) {
      final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
      showCoinPouchSnackBar(
        context,
        message: context.l10n.budgetSavedToast(
          saved.budget.format(locale: locale),
        ),
      );
    }
  }

  Future<void> _syncAllDueSubscriptions(String baseCurrency) async {
    if (_syncingDueSubs) {
      return;
    }
    setState(() => _syncingDueSubs = true);
    try {
      final todayUtc = toUtcCalendarDate(ref.read(ledgerClockProvider)().toUtc());
      final result = await ref
          .read(ledgerSubscriptionBridgeProvider)
          .syncAllDueSubscriptions(
            todayUtc: todayUtc,
            baseCurrency: baseCurrency,
          );
      if (mounted) {
        final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
        showCoinPouchSnackBar(
          context,
          message: context.l10n.subLedgerLoggedToast(
            result.totalConvertedLogged.format(locale: locale),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        showCoinPouchSnackBar(context, message: context.l10n.errorUnexpected);
      }
    } finally {
      if (mounted) {
        setState(() => _syncingDueSubs = false);
      }
    }
  }

  Future<void> _openRowActionSheet(LedgerTransaction tx) async {
    final l10n = context.l10n;
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(
        maxWidth: CoinPouchBreakpoints.tabletSheetMaxWidth,
      ),
      builder: (sheetContext) => LedgerRowActionSheet(
        transaction: tx,
        onPromoteToClaim: () {
          Navigator.of(sheetContext).pop();
          // ignore: discarded_futures
          _pickProjectAndPromoteToClaim(tx);
        },
        onViewLinkedClaim: () {
          Navigator.of(sheetContext).pop();
          if (tx.linkedExpenseId != null) {
            _navigate(AppRoutePaths.receiptEditPath(tx.linkedExpenseId!));
          } else {
            _navigate(AppRoutePaths.claims, push: false);
          }
        },
        onMakeSubscription: () {
          Navigator.of(sheetContext).pop();
          final prefill = ref
              .read(ledgerSubscriptionBridgeProvider)
              .buildSubscriptionPrefill(tx);
          _navigate(
            AppRoutePaths.subscriptionNew,
            push: true,
            extra: prefill,
          );
        },
        onViewLinkedSubscription: () {
          Navigator.of(sheetContext).pop();
          if (tx.linkedSubscriptionId != null) {
            _navigate(
              AppRoutePaths.subscriptionDetailPath(tx.linkedSubscriptionId!),
            );
          }
        },
        onEdit: () {
          Navigator.of(sheetContext).pop();
          // ignore: discarded_futures
          _openQuickEntry(editing: tx);
        },
        onDelete: () async {
          Navigator.of(sheetContext).pop();
          await _deleteTransactionWithUndo(tx, l10n.ledgerDeletedToast(
            tx.amount.format(locale: locale),
          ));
        },
      ),
    );
  }

  Future<void> _pickProjectAndPromoteToClaim(LedgerTransaction tx) async {
    if (!mounted) {
      return;
    }

    final selectedProject = await showModalBottomSheet<ReimbursementProject>(
      context: context,
      useSafeArea: true,
      constraints: const BoxConstraints(
        maxWidth: CoinPouchBreakpoints.tabletSheetMaxWidth,
      ),
      builder: (pickerContext) {
        return Consumer(
          builder: (consumerContext, consumerRef, _) {
            final l10n = consumerContext.l10n;
            final theme = Theme.of(consumerContext);
            final projectsAsync = consumerRef.watch(projectsStreamProvider);
            final projects =
                projectsAsync.value ?? const <ReimbursementProject>[];

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  CoinPouchSpacing.lg,
                  0,
                  CoinPouchSpacing.lg,
                  CoinPouchSpacing.lg,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            l10n.ledgerActionPromoteClaim,
                            style: theme.textTheme.headlineSmall,
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.actionClose,
                          onPressed: () => Navigator.of(pickerContext).pop(),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: CoinPouchSpacing.xs),
                    if (projectsAsync.isLoading && projects.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(
                          vertical: CoinPouchSpacing.lg,
                        ),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (projects.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: CoinPouchSpacing.md,
                        ),
                        child: Text(
                          l10n.claimEmptyTitle,
                          style: theme.textTheme.bodyMedium,
                        ),
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 320),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: projects.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (itemContext, index) {
                            final project = projects[index];
                            return ListTile(
                              key: ValueKey('promote_project_${project.id}'),
                              contentPadding: EdgeInsets.zero,
                              leading: const CategorySquircle.byKey(
                                categoryKey: 'reimbursement_in',
                                size: CategorySquircleSize.compact,
                              ),
                              title: Text(project.title),
                              subtitle: Text(
                                project.baseCurrency,
                                style: theme.textTheme.labelSmall?.tabular,
                              ),
                              trailing: StatusBadge.projectStatus(
                                project.status,
                                l10n,
                                compact: true,
                              ),
                              onTap: () =>
                                  Navigator.of(pickerContext).pop(project),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (selectedProject == null || !mounted) {
      return;
    }

    try {
      await ref.read(ledgerSubscriptionBridgeProvider).promoteTransactionToClaim(
            transactionId: tx.id,
            projectId: selectedProject.id,
          );
      if (mounted) {
        showCoinPouchSnackBar(
          context,
          message:
              '${context.l10n.ledgerBadgeReimbursableLinked} · ${selectedProject.title}',
        );
      }
    } catch (_) {
      if (mounted) {
        showCoinPouchSnackBar(context, message: context.l10n.errorUnexpected);
      }
    }
  }

  Future<void> _deleteTransactionWithUndo(
    LedgerTransaction tx,
    String deletedMessage,
  ) async {
    final repo = ref.read(ledgerRepositoryProvider);
    await repo.deleteTransaction(tx.id);
    if (!mounted) {
      return;
    }
    final l10n = context.l10n;
    showCoinPouchSnackBar(
      context,
      message: deletedMessage,
      action: SnackBarAction(
        label: l10n.actionUndo,
        onPressed: () {
          // ignore: discarded_futures
          repo.addTransaction(
            LedgerTransactionDraft(
              type: tx.type,
              category: tx.category,
              subCategory: tx.subCategory,
              amount: tx.amount,
              account: tx.account,
              occurredAtUtc: tx.occurredAtUtc,
              merchant: tx.merchant,
              notes: tx.notes,
              isReimbursable: tx.isReimbursable,
              baseCurrency: tx.convertedAmount.currencyCode,
              exchangeRate: tx.exchangeRate,
              linkedExpenseId: tx.linkedExpenseId,
              linkedSubscriptionId: tx.linkedSubscriptionId,
              subscriptionCycleDateUtc: tx.subscriptionCycleDateUtc,
            ),
            id: tx.id,
          );
        },
      ),
    );
  }

  LedgerFilter _buildActiveFilter() {
    return LedgerFilter(
      type: switch (_quickFilter) {
        _LedgerQuickFilter.expense => LedgerTransactionType.expense,
        _LedgerQuickFilter.income => LedgerTransactionType.income,
        _ => null,
      },
      account: _accountFilter,
      isReimbursableOnly: _quickFilter == _LedgerQuickFilter.reimbursable,
      subscriptionOnly: _quickFilter == _LedgerQuickFilter.subscription,
      searchQuery: _searchQuery.trim().isEmpty ? null : _searchQuery.trim(),
    );
  }

  bool get _hasActiveFilters =>
      _quickFilter != _LedgerQuickFilter.all ||
      _accountFilter != null ||
      _searchQuery.trim().isNotEmpty;

  void _clearFilters() {
    setState(() {
      _quickFilter = _LedgerQuickFilter.all;
      _accountFilter = null;
      _searchQuery = '';
      _searchController.clear();
      _timelineExpanded = false;
    });
  }

  Future<void> _pickAccountFilter() async {
    final l10n = context.l10n;
    final selected = await showModalBottomSheet<({bool clear, PaymentAccount? account})>(
      context: context,
      useSafeArea: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ListTile(
                leading: const Icon(Icons.all_inclusive_rounded),
                title: Text(l10n.ledgerFilterAllAccounts),
                trailing: _accountFilter == null
                    ? Icon(
                        Icons.check_rounded,
                        color: Theme.of(sheetContext).colorScheme.primary,
                      )
                    : null,
                onTap: () => Navigator.of(sheetContext).pop(
                  (clear: true, account: null),
                ),
              ),
              const Divider(height: 1),
              for (final account in PaymentAccount.values)
                ListTile(
                  leading: PaymentAccountBrandIcon(
                    account: account,
                    size: 20,
                    showBadge: false,
                  ),
                  title: Text(paymentAccountLabel(l10n, account)),
                  trailing: _accountFilter == account
                      ? Icon(
                          CoinPouchIcons.check,
                          color: Theme.of(sheetContext).colorScheme.primary,
                        )
                      : null,
                  onTap: () => Navigator.of(sheetContext).pop(
                    (clear: false, account: account),
                  ),
                ),
            ],
          ),
        );
      },
    );
    if (selected != null && mounted) {
      setState(() {
        _accountFilter = selected.clear ? null : selected.account;
        _timelineExpanded = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = context.l10n;
    ref.listen<({String view, int nonce})?>(
      ledgerRequestedViewProvider,
      (prev, next) {
        if (next != null && next.nonce != prev?.nonce && mounted) {
          setState(() => _viewMode = _parseInitialView(next.view));
        }
      },
    );
    final selectedMonth = ref.watch(ledgerSelectedMonthProvider);
    final displayCurrency = CurrencyRegistry.of(
      ref.watch(ledgerBaseCurrencyProvider),
    ).code;
    final todayUtc = toUtcCalendarDate(ref.watch(ledgerClockProvider)().toUtc());

    final txsAsync = ref.watch(ledgerMonthTransactionsProvider(selectedMonth));
    final summaryAsync = ref.watch(ledgerMonthSummaryProvider(selectedMonth));
    final calendarAsync = _viewMode == _LedgerViewMode.calendar
        ? ref.watch(selectedMonthRadarCalendarProvider)
        : const AsyncValue<RadarCalendarMonth>.loading();
    if (summaryAsync.value != null) {
      _lastSummary = summaryAsync.value;
    }
    if (txsAsync.value != null) {
      _lastAllMonthTxs = txsAsync.value;
    }
    if (calendarAsync.value != null) {
      _lastCalendarMonth = calendarAsync.value;
    }
    final pendingSubsAsync = ref.watch(pendingDueSubscriptionsProvider);
    final ratesAsync = ref.watch(ledgerExchangeRatesProvider(displayCurrency));
    final selectedAccount = ref.watch(lastUsedPaymentAccountProvider);
    final piggyOverview =
        ref.watch(piggyBankOverviewProvider).value ?? PiggyBankOverview.empty;
    final backupReminder = ref.watch(backupReminderControllerProvider);

    final body = _buildBody(
      context: context,
      selectedMonth: selectedMonth,
      displayCurrency: displayCurrency,
      todayUtc: todayUtc,
      txsAsync: txsAsync,
      summaryAsync: summaryAsync,
      calendarAsync: calendarAsync,
      pendingSubs: pendingSubsAsync.value ?? const <PendingSubscriptionCharge>[],
      rates: ratesAsync.value ?? const <String, ExchangeRate>{},
      selectedAccount: selectedAccount,
      piggyOverview: piggyOverview,
      backupReminder: backupReminder,
    );

    if (widget.embeddedInHub) {
      return body;
    }

    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                key: const ValueKey('ledger_search_field'),
                controller: _searchController,
                autofocus: true,
                onChanged: (val) => setState(() => _searchQuery = val),
                decoration: InputDecoration(
                  hintText: l10n.actionSearch,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                ),
              )
            : Text(l10n.ledgerTitle),
        actions: <Widget>[
          IconButton(
            key: const ValueKey('ledger_appbar_import_button'),
            tooltip: l10n.billImportEntryAction,
            onPressed: () => _navigate(AppRoutePaths.billImport, push: true),
            icon: const Icon(CoinPouchIcons.settingsRestore),
          ),
          IconButton(
            key: const ValueKey('ledger_search_toggle'),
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
            icon: Icon(_searching ? CoinPouchIcons.close : CoinPouchIcons.search),
          ),
        ],
      ),
      body: body,
      floatingActionButton: FloatingActionButton(
        key: const ValueKey('ledger_add_fab'),
        tooltip: l10n.a11yQuickEntryLedger,
        onPressed: _openQuickEntry,
        child: const Icon(CoinPouchIcons.add),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required ({int year, int month}) selectedMonth,
    required String displayCurrency,
    required DateTime todayUtc,
    required AsyncValue<List<LedgerTransaction>> txsAsync,
    required AsyncValue<MonthlyLedgerSummary> summaryAsync,
    required AsyncValue<RadarCalendarMonth> calendarAsync,
    required List<PendingSubscriptionCharge> pendingSubs,
    required Map<String, ExchangeRate> rates,
    required PaymentAccount selectedAccount,
    required PiggyBankOverview piggyOverview,
    required BackupReminderState backupReminder,
  }) {
    final l10n = context.l10n;

    if (summaryAsync.hasError && _lastSummary == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(CoinPouchSpacing.lg),
          child: EmptyStateCard(
            icon: Icons.error_outline_rounded,
            title: l10n.errorDatabaseLoad,
            description: l10n.errorUnexpected,
            primaryActionLabel: l10n.actionRetry,
            primaryActionIcon: Icons.refresh_rounded,
            onPrimaryAction: () {
              ref.invalidate(ledgerMonthTransactionsProvider(selectedMonth));
              ref.invalidate(
                ledgerMonthBudgetsProvider(
                  MonthlyBudget.formatYearMonth(
                    selectedMonth.year,
                    selectedMonth.month,
                  ),
                ),
              );
            },
          ),
        ),
      );
    }

    final summary = summaryAsync.value ?? _lastSummary;
    final allMonthTxs = txsAsync.value ?? _lastAllMonthTxs;
    if (summary == null || allMonthTxs == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final activeFilter = _buildActiveFilter();
    final filteredTxs = allMonthTxs
        .where(activeFilter.matches)
        .toList(growable: false);
    final dayGroups = _groupTransactionsByDay(
      filteredTxs,
      displayCurrency: displayCurrency,
      rates: rates,
    );

    final modeSwitchDuration = CoinPouchMotion.resolveDuration(
      context,
      _kFluidMotionDuration,
    );

    Widget buildModeContent() {
      if (_viewMode == _LedgerViewMode.charts) {
        return _LedgerChartsSection(
          key: const ValueKey('ledger_mode_content_charts'),
          summary: summary,
          transactions: allMonthTxs,
          todayUtc: todayUtc,
          donutFlow: _donutFlow,
          selectedDonutKey: _selectedDonutKey,
          rates: rates,
          onDonutFlowChanged: (flow) => setState(() {
            _donutFlow = flow;
            _selectedDonutKey = null;
          }),
          onDonutSliceSelected: (key) => setState(() {
            _selectedDonutKey = key;
          }),
          onTapTransaction: _openRowActionSheet,
        );
      }

      if (_viewMode == _LedgerViewMode.calendar) {
        final calendarMonth = calendarAsync.value ?? _lastCalendarMonth;
        final Widget calendarChild;
        if (calendarMonth != null) {
          calendarChild = RadarCalendarView(
            month: calendarMonth,
            onBackfillDate: (dateUtc) =>
                _openQuickEntry(initialOccurredAtUtc: dateUtc),
            onTapTransaction: _openRowActionSheet,
            onOpenProject: (projectId) => _navigate(
              AppRoutePaths.claimDetailPath(projectId),
              push: true,
            ),
            onOpenSubscription: (subId) => _navigate(
              AppRoutePaths.subscriptionDetailPath(subId),
              push: true,
            ),
          );
        } else if (calendarAsync.hasError) {
          calendarChild = EmptyStateCard(
            icon: Icons.calendar_month_outlined,
            title: l10n.errorDatabaseLoad,
            description: l10n.errorUnexpected,
            primaryActionLabel: l10n.actionRetry,
            primaryActionIcon: Icons.refresh_rounded,
            onPrimaryAction: () =>
                ref.invalidate(selectedMonthRadarCalendarProvider),
          );
        } else {
          calendarChild = const Padding(
            padding: EdgeInsets.symmetric(vertical: CoinPouchSpacing.xxl),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return KeyedSubtree(
          key: const ValueKey('ledger_mode_content_calendar'),
          child: calendarChild,
        );
      }

      final hasSearchQuery = _searchQuery.trim().isNotEmpty;
      final canCollapseTimeline =
          !hasSearchQuery && filteredTxs.length > _collapsedTimelineItemLimit;
      final visibleDayGroups = canCollapseTimeline && !_timelineExpanded
          ? _sliceDayGroupsForLimit(dayGroups, _collapsedTimelineItemLimit)
          : dayGroups;
      final hiddenCount = filteredTxs.length - _collapsedTimelineItemLimit;
      final theme = Theme.of(context);
      final colorScheme = theme.colorScheme;

      return Column(
        key: const ValueKey('ledger_mode_content_timeline'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Filter Chip Strip
          Padding(
            padding: const EdgeInsets.only(bottom: CoinPouchSpacing.sm),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  _filterChip(
                    key: const ValueKey('ledger_filter_all'),
                    label: l10n.commonAll,
                    selected: _quickFilter == _LedgerQuickFilter.all,
                    onTap: () => setState(() {
                      _quickFilter = _LedgerQuickFilter.all;
                      _timelineExpanded = false;
                    }),
                  ),
                  const SizedBox(width: CoinPouchSpacing.xs),
                  _filterChip(
                    key: const ValueKey('ledger_filter_expense'),
                    label: l10n.ledgerTypeExpense,
                    selected: _quickFilter == _LedgerQuickFilter.expense,
                    onTap: () => setState(() {
                      _quickFilter = _LedgerQuickFilter.expense;
                      _timelineExpanded = false;
                    }),
                  ),
                  const SizedBox(width: CoinPouchSpacing.xs),
                  _filterChip(
                    key: const ValueKey('ledger_filter_income'),
                    label: l10n.ledgerTypeIncome,
                    selected: _quickFilter == _LedgerQuickFilter.income,
                    onTap: () => setState(() {
                      _quickFilter = _LedgerQuickFilter.income;
                      _timelineExpanded = false;
                    }),
                  ),
                  const SizedBox(width: CoinPouchSpacing.xs),
                  _filterChip(
                    key: const ValueKey('ledger_filter_subscription'),
                    label: l10n.ledgerFilterSubscription,
                    selected: _quickFilter == _LedgerQuickFilter.subscription,
                    onTap: () => setState(() {
                      _quickFilter = _LedgerQuickFilter.subscription;
                      _timelineExpanded = false;
                    }),
                  ),
                  const SizedBox(width: CoinPouchSpacing.xs),
                  _filterChip(
                    key: const ValueKey('ledger_filter_reimbursable'),
                    label: l10n.ledgerFilterReimbursable,
                    selected: _quickFilter == _LedgerQuickFilter.reimbursable,
                    onTap: () => setState(() {
                      _quickFilter = _LedgerQuickFilter.reimbursable;
                      _timelineExpanded = false;
                    }),
                  ),
                  const SizedBox(width: CoinPouchSpacing.xs),
                  ActionChip(
                    key: const ValueKey('ledger_filter_account'),
                    avatar: _accountFilter == null
                        ? const Icon(
                            Icons.account_balance_wallet_outlined,
                            size: 16,
                          )
                        : PaymentAccountBrandIcon(
                            account: _accountFilter!,
                            size: 16,
                            showBadge: false,
                          ),
                    label: Text(
                      _accountFilter == null
                          ? l10n.ledgerFilterAllAccounts
                          : paymentAccountLabel(l10n, _accountFilter!),
                    ),
                    onPressed: _pickAccountFilter,
                  ),
                ],
              ),
            ),
          ),
          if (dayGroups.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: CoinPouchSpacing.xs),
              child: _hasActiveFilters
                  ? EmptyStateCard(
                      icon: Icons.filter_list_off_rounded,
                      title: l10n.ledgerEmptyTitle,
                      description: l10n.actionClearFilter,
                      primaryActionLabel: l10n.actionClearFilter,
                      primaryActionIcon: Icons.clear_all_rounded,
                      onPrimaryAction: _clearFilters,
                    )
                  : EmptyStateCard(
                      icon: Icons.account_balance_wallet_rounded,
                      title: l10n.ledgerEmptyTitle,
                      description: l10n.ledgerEmptyBody,
                      primaryActionLabel: l10n.ledgerEmptyCta,
                      primaryActionIcon: Icons.add_rounded,
                      onPrimaryAction: _openQuickEntry,
                    ),
            )
          else ...<Widget>[
            AnimatedSize(
              duration: CoinPouchMotion.resolveDuration(
                context,
                _kFluidMotionDuration,
              ),
              curve: CoinPouchMotion.emphasizedDecel,
              alignment: Alignment.topCenter,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (var index = 0; index < visibleDayGroups.length; index++)
                    Padding(
                      key: ValueKey(
                        'ledger_day_${visibleDayGroups[index].dateUtc.millisecondsSinceEpoch}',
                      ),
                      padding: EdgeInsets.only(
                        bottom: index < visibleDayGroups.length - 1
                            ? CoinPouchSpacing.md
                            : 0,
                      ),
                      child: _DayTransactionGroupCard(
                        group: visibleDayGroups[index],
                        todayUtc: todayUtc,
                        displayCurrency: displayCurrency,
                        onTapRow: _openRowActionSheet,
                        onTapSubscriptionBadge: (subId) => _navigate(
                          AppRoutePaths.subscriptionDetailPath(subId),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (canCollapseTimeline) ...<Widget>[
              const SizedBox(height: CoinPouchSpacing.sm),
              ElevatedSurfaceCard(
                key: const ValueKey('ledger_timeline_expand_toggle'),
                useLiquidGlass: false,
                enableRefraction: false,
                onTap: () {
                  CoinPouchHaptics.selection();
                  setState(() => _timelineExpanded = !_timelineExpanded);
                },
                padding: const EdgeInsets.symmetric(
                  horizontal: CoinPouchSpacing.md,
                  vertical: CoinPouchSpacing.sm,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        _timelineExpanded
                            ? l10n.ledgerCollapseTransactions
                            : l10n.ledgerExpandMoreTransactions(hiddenCount),
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(width: 4),
                    ExcludeSemantics(
                      child: AnimatedRotation(
                        turns: _timelineExpanded ? 0.5 : 0.0,
                        duration: CoinPouchMotion.resolveDuration(
                          context,
                          _kFluidMotionDuration,
                        ),
                        curve: CoinPouchMotion.fluidSpring,
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 20,
                          color: colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ],
      );
    }

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: CoinPouchBreakpoints.tabletContentMaxWidth,
        ),
        child: KeyedSubtree(
          key: const ValueKey('ledger_scroll_view'),
          child: CustomScrollView(
            key: const PageStorageKey<String>('ledger_scroll_view'),
            controller: _scrollController,
          slivers: <Widget>[
            // 1. Primary Focus — Indigo / Sapphire Liquid Glass 「随心记」 Hero Card
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                CoinPouchSpacing.md,
                CoinPouchSpacing.md,
                CoinPouchSpacing.md,
                CoinPouchSpacing.sm,
              ),
              sliver: SliverToBoxAdapter(
                child: _FreeRecordQuickDock(
                  controller: _freeRecordController,
                  focusNode: _freeRecordFocusNode,
                  submitting: _submittingFreeRecord,
                  listeningVoice: _listeningVoice,
                  selectedAccount: selectedAccount,
                  parsedPreview: _freeRecordDraftText.trim().isEmpty
                      ? null
                      : _quickNoteParser.parse(
                          _freeRecordDraftText,
                          defaultCurrency: displayCurrency,
                        ),
                  onSelectAccount: (acc) {
                    CoinPouchHaptics.selection();
                    ref
                        .read(lastUsedPaymentAccountProvider.notifier)
                        .setAccount(acc);
                  },
                  onTriggerVoice: () => _triggerVoiceInput(
                    displayCurrency: displayCurrency,
                    todayUtc: todayUtc,
                  ),
                  onSubmit: () => _submitFreeRecord(
                    displayCurrency: displayCurrency,
                    todayUtc: todayUtc,
                  ),
                ),
              ),
            ),

            // 2. Secondary Focus — Compact Translucent 「存钱罐」 Mini Glass Strip
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                CoinPouchSpacing.md,
                0,
                CoinPouchSpacing.md,
                CoinPouchSpacing.sm,
              ),
              sliver: SliverToBoxAdapter(
                child: _LedgerPiggyBankStrip(
                  overview: piggyOverview,
                  displayCurrency: displayCurrency,
                  rates: rates,
                  onTap: () {
                    CoinPouchHaptics.lightTap();
                    _navigate(AppRoutePaths.piggyBank, push: true);
                  },
                ),
              ),
            ),

            // Conditional Backup Reminder Banner (slim dismissible glass strip)
            if (backupReminder.shouldShow)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  CoinPouchSpacing.md,
                  0,
                  CoinPouchSpacing.md,
                  CoinPouchSpacing.sm,
                ),
                sliver: SliverToBoxAdapter(
                  child: _HomeBackupReminderBanner(
                    reminder: backupReminder,
                    onBackupNow: () {
                      CoinPouchHaptics.selection();
                      _navigate(
                        AppRoutePaths.settingsPath(action: 'backup'),
                        push: false,
                      );
                    },
                    onDismiss: () async {
                      unawaited(CoinPouchHaptics.selection());
                      await ref
                          .read(backupReminderControllerProvider.notifier)
                          .dismiss();
                      if (context.mounted) {
                        showCoinPouchSnackBar(
                          context,
                          message: l10n.backupReminderDismissedToast,
                        );
                      }
                    },
                  ),
                ),
              ),

            // Conditional Due-Subscription Quick-Sync Banner (above Monthly Overview)
            if (pendingSubs.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  CoinPouchSpacing.md,
                  0,
                  CoinPouchSpacing.md,
                  CoinPouchSpacing.sm,
                ),
                sliver: SliverToBoxAdapter(
                  child: _DueSubscriptionsSyncBanner(
                    pending: pendingSubs,
                    displayCurrency: displayCurrency,
                    rates: rates,
                    syncing: _syncingDueSubs,
                    onSyncAll: () => _syncAllDueSubscriptions(displayCurrency),
                  ),
                ),
              ),

            // 3. Monthly Overview Hero Card (directly attached to active tab content)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                CoinPouchSpacing.md,
                0,
                CoinPouchSpacing.md,
                CoinPouchSpacing.sm,
              ),
              sliver: SliverToBoxAdapter(
                child: _LedgerHeroSummaryCard(
                  selectedMonth: selectedMonth,
                  monthSlideDirection: _monthSlideDirection,
                  summary: summary,
                  viewMode: _viewMode,
                  onPreviousMonth: () {
                    CoinPouchHaptics.selection();
                    setState(() {
                      _monthSlideDirection = -1;
                      _timelineExpanded = false;
                    });
                    ref
                        .read(ledgerSelectedMonthProvider.notifier)
                        .previousMonth();
                  },
                  onNextMonth: () {
                    CoinPouchHaptics.selection();
                    setState(() {
                      _monthSlideDirection = 1;
                      _timelineExpanded = false;
                    });
                    ref.read(ledgerSelectedMonthProvider.notifier).nextMonth();
                  },
                  onViewModeChanged: (mode) => setState(() => _viewMode = mode),
                  onTapBudget: () => _openMonthlyBudgetSheet(
                    selectedMonth: selectedMonth,
                    summary: summary,
                  ),
                  onImportBills: () =>
                      _navigate(AppRoutePaths.billImport, push: true),
                  onTapReimbursablePill: () {
                    setState(() {
                      _viewMode = _LedgerViewMode.timeline;
                      _quickFilter =
                          _quickFilter == _LedgerQuickFilter.reimbursable
                              ? _LedgerQuickFilter.all
                              : _LedgerQuickFilter.reimbursable;
                      _timelineExpanded = false;
                    });
                  },
                ),
              ),
            ),

            // 4. Directly Connected Mode Content Switcher: Timeline | Calendar | Charts
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                CoinPouchSpacing.md,
                CoinPouchSpacing.xxs,
                CoinPouchSpacing.md,
                CoinPouchSpacing.bottomNavClearance + 24,
              ),
              sliver: SliverToBoxAdapter(
                child: AnimatedSwitcher(
                  duration: modeSwitchDuration,
                  switchInCurve: CoinPouchMotion.fluidSpring,
                  switchOutCurve: CoinPouchMotion.exitCurve,
                  layoutBuilder: (currentChild, previousChildren) => Stack(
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
                          begin: const Offset(0, 0.02),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: buildModeContent(),
                ),
              ),
            ),
          ],
          ),
        ),
      ),
    );
  }

  Widget _filterChip({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ChoiceChip(
      key: key,
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
    );
  }
}

// -----------------------------------------------------------------------------
// Compact Monthly Overview Card (Card 3 — Translucent 50% Liquid Glass)
// -----------------------------------------------------------------------------

class _LedgerHeroSummaryCard extends StatelessWidget {
  const _LedgerHeroSummaryCard({
    required this.selectedMonth,
    required this.monthSlideDirection,
    required this.summary,
    required this.viewMode,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onViewModeChanged,
    required this.onTapBudget,
    required this.onImportBills,
    required this.onTapReimbursablePill,
  });

  final ({int year, int month}) selectedMonth;
  final int monthSlideDirection;
  final MonthlyLedgerSummary summary;
  final _LedgerViewMode viewMode;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final ValueChanged<_LedgerViewMode> onViewModeChanged;
  final VoidCallback onTapBudget;
  final VoidCallback onImportBills;
  final VoidCallback onTapReimbursablePill;

  Widget _buildCompactMetricColumn({
    required BuildContext context,
    required String label,
    required Money amount,
    Key? amountKey,
    Color? amountColor,
    bool forcePlusSign = false,
    bool animateOnMount = false,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(
          alpha: isDark ? 0.44 : 0.56,
        ),
        borderRadius: const BorderRadius.all(Radius.circular(CoinPouchRadius.sm)),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(
            alpha: isDark ? 0.36 : 0.50,
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          AnimatedMoneyText(
            amount,
            key: amountKey,
            forcePlusSign: forcePlusSign,
            animateOnMount: animateOnMount,
            curve: CoinPouchMotion.fluidSpring,
            style: textTheme.titleMedium?.tabular.copyWith(
              color: amountColor ?? colorScheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
            scaleDown: true,
          ),
        ],
      ),
    );
  }

  Widget _buildSurfaceBudgetProgressBar(
    BuildContext context, {
    required int consumedBps,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;
    final clampedBps = consumedBps.clamp(0, 10000);
    final fillFraction = clampedBps / 10000.0;

    final Color fillColor;
    if (consumedBps > 10000) {
      fillColor = semantic.danger;
    } else if (consumedBps >= 8000) {
      fillColor = semantic.warning;
    } else {
      fillColor = semantic.success;
    }

    return ClipRRect(
      key: const ValueKey('ledger_budget_progress_bar'),
      borderRadius: const BorderRadius.all(Radius.circular(4)),
      child: SizedBox(
        height: 5,
        width: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest,
          ),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: fillFraction,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: fillColor,
                  borderRadius: const BorderRadius.all(Radius.circular(4)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;
    final catColors = theme.categoryColors;
    final textTheme = theme.textTheme;
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14.0;
    final isLargeText = textScale >= 1.4;

    final budgetHealth = summary.budgetHealth;
    final fixedShareBps = summary.fixedSubscriptionShareBps.clamp(0, 10000);
    final fixedPercentStr = formatBasisPointsNumber(fixedShareBps);
    final monthLabel = formatLedgerYearMonth(
      context,
      selectedMonth.year,
      selectedMonth.month,
    );
    final monthSwitchDuration = CoinPouchMotion.resolveDuration(
      context,
      _kFluidMotionDuration,
    );

    final metricTiles = <Widget>[
      _buildCompactMetricColumn(
        context: context,
        label: l10n.ledgerPersonalSpend,
        amount: summary.personalNetExpense,
        amountKey: const ValueKey('ledger_hero_personal_spend'),
        amountColor: colorScheme.onSurface,
        animateOnMount: true,
      ),
      _buildCompactMetricColumn(
        context: context,
        label: l10n.ledgerTotalIncome,
        amount: summary.totalIncome,
        amountColor: summary.totalIncome.isPositive
            ? semantic.success
            : colorScheme.onSurface,
        forcePlusSign: summary.totalIncome.isPositive,
      ),
      _buildCompactMetricColumn(
        context: context,
        label: l10n.ledgerNetBalance,
        amount: summary.personalNetBalance,
        amountColor: summary.personalNetBalance.isPositive
            ? semantic.success
            : colorScheme.onSurface,
        forcePlusSign: summary.personalNetBalance.isPositive,
      ),
    ];

    final subtleSurfaceBg = colorScheme.surfaceContainerHighest.withValues(
      alpha: isDark ? 0.40 : 0.52,
    );
    final subtleSurfaceBorder = colorScheme.outlineVariant.withValues(
      alpha: isDark ? 0.36 : 0.48,
    );

    return ElevatedSurfaceCard(
      key: const ValueKey('ledger_hero_summary_card'),
      useLiquidGlass: true,
      enableRefraction: true,
      borderRadius: CoinPouchRadius.lg,
      padding: const EdgeInsets.symmetric(
        horizontal: CoinPouchSpacing.sm,
        vertical: CoinPouchSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Row 1: Compact directional month switcher + Import Bills pill
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: CoinPouchSpacing.xs,
            runSpacing: 2,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  IconButton(
                    key: const ValueKey('ledger_prev_month'),
                    tooltip: l10n.onboardingBack,
                    onPressed: onPreviousMonth,
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 30,
                      minHeight: 30,
                    ),
                    padding: EdgeInsets.zero,
                    style: IconButton.styleFrom(
                      foregroundColor: colorScheme.onSurface,
                    ),
                    icon: const Icon(CoinPouchIcons.chevronLeft, size: 20),
                  ),
                  Flexible(
                    child: ClipRect(
                      child: AnimatedSwitcher(
                        duration: monthSwitchDuration,
                        switchInCurve: CoinPouchMotion.fluidSpring,
                        switchOutCurve: CoinPouchMotion.exitCurve,
                        transitionBuilder: (child, animation) {
                          if (MediaQuery.disableAnimationsOf(context)) {
                            return child;
                          }
                          final isIncoming =
                              child.key == ValueKey<String>('ledger_m_$monthLabel');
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
                        child: FittedBox(
                          key: ValueKey<String>('ledger_m_$monthLabel'),
                          fit: BoxFit.scaleDown,
                          child: Text(
                            monthLabel,
                            key: const ValueKey('ledger_month_label'),
                            style: textTheme.titleSmall?.tabular.copyWith(
                              color: colorScheme.onSurface,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('ledger_next_month'),
                    tooltip: l10n.onboardingNext,
                    onPressed: onNextMonth,
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 34,
                      minHeight: 34,
                    ),
                    padding: EdgeInsets.zero,
                    style: IconButton.styleFrom(
                      foregroundColor: colorScheme.onSurface,
                    ),
                    icon: const Icon(CoinPouchIcons.chevronRight, size: 20),
                  ),
                ],
              ),
              TactilePressScale(
                pressedScale: 0.95,
                child: Material(
                  color: colorScheme.primaryContainer.withValues(
                    alpha: isDark ? 0.55 : 0.72,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: const BorderRadius.all(
                      Radius.circular(CoinPouchRadius.pill),
                    ),
                    side: BorderSide(
                      color: colorScheme.primary.withValues(alpha: 0.28),
                    ),
                  ),
                  child: InkWell(
                    key: const ValueKey('ledger_import_bills_button'),
                    onTap: onImportBills,
                    borderRadius: const BorderRadius.all(
                      Radius.circular(CoinPouchRadius.pill),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          ExcludeSemantics(
                            child: Icon(
                              Icons.upload_file_rounded,
                              size: 14,
                              color: colorScheme.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            l10n.billImportEntryAction,
                            style: textTheme.labelSmall?.copyWith(
                              color: colorScheme.onPrimaryContainer,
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

          const SizedBox(height: 6),

          // Row 2: Compact 3-column metrics row (Personal Spend | Income | Net Balance)
          if (isLargeText)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: metricTiles,
            )
          else
            Row(
              children: <Widget>[
                for (var i = 0; i < metricTiles.length; i++) ...<Widget>[
                  Expanded(child: metricTiles[i]),
                  if (i < metricTiles.length - 1) const SizedBox(width: 6),
                ],
              ],
            ),

          if (summary.reimbursableExpense.isPositive) ...<Widget>[
            const SizedBox(height: 6),
            Material(
              color: semantic.infoContainer.withValues(
                alpha: isDark ? 0.42 : 0.68,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: const BorderRadius.all(
                  Radius.circular(CoinPouchRadius.sm),
                ),
                side: BorderSide(
                  color: semantic.infoBorder.withValues(alpha: 0.30),
                ),
              ),
              child: InkWell(
                key: const ValueKey('ledger_reimbursable_pill'),
                onTap: onTapReimbursablePill,
                borderRadius: const BorderRadius.all(
                  Radius.circular(CoinPouchRadius.sm),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          l10n.ledgerReimbursableExcluded,
                          style: textTheme.labelSmall?.copyWith(
                            color: semantic.onInfoContainer,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      MoneyText(
                        summary.reimbursableExpense,
                        style: textTheme.labelMedium?.tabular.copyWith(
                          color: semantic.onInfoContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 2),
                      ExcludeSemantics(
                        child: Icon(
                          Icons.chevron_right_rounded,
                          size: 14,
                          color: semantic.onInfoContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],

          const SizedBox(height: 6),

          // Row 3: Slim single-line budget + fixed-subscription bar
          Material(
            color: subtleSurfaceBg,
            shape: RoundedRectangleBorder(
              borderRadius: const BorderRadius.all(
                Radius.circular(CoinPouchRadius.sm),
              ),
              side: BorderSide(color: subtleSurfaceBorder),
            ),
            child: InkWell(
              key: const ValueKey('ledger_budget_section'),
              onTap: onTapBudget,
              borderRadius: const BorderRadius.all(
                Radius.circular(CoinPouchRadius.sm),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: budgetHealth == null
                    ? Row(
                        children: <Widget>[
                          ExcludeSemantics(
                            child: Icon(
                              Icons.savings_outlined,
                              size: 16,
                              color: colorScheme.primary,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              l10n.budgetSetupPrompt,
                              style: textTheme.labelSmall?.copyWith(
                                color: colorScheme.onSurface,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ExcludeSemantics(
                            child: Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: CoinPouchSpacing.xs,
                            runSpacing: 2,
                            children: <Widget>[
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  if (budgetHealth.status ==
                                      BudgetHealthStatus.overBudget) ...<Widget>[
                                    ExcludeSemantics(
                                      child: Icon(
                                        Icons.warning_amber_rounded,
                                        size: 14,
                                        color: semantic.danger,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                  ],
                                  Flexible(
                                    child: Text(
                                      budgetHealth.status ==
                                              BudgetHealthStatus.overBudget
                                          ? l10n.budgetOverSummary(
                                              budgetHealth.remaining
                                                  .abs()
                                                  .format(locale: locale),
                                            )
                                          : l10n.budgetRemainingSummary(
                                              budgetHealth.remaining.format(
                                                locale: locale,
                                              ),
                                              formatBasisPointsNumber(
                                                budgetHealth.consumedBps,
                                                omitZeroDecimal: true,
                                              ),
                                            ),
                                      style: textTheme.labelSmall?.tabular
                                          .copyWith(
                                            color: budgetHealth.status ==
                                                    BudgetHealthStatus.overBudget
                                                ? semantic.danger
                                                : colorScheme.onSurface,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                l10n.budgetDailySafeSpend(
                                  budgetHealth.dailySafeSpend.format(
                                    locale: locale,
                                  ),
                                ),
                                key: const ValueKey(
                                  'ledger_daily_safe_spend_text',
                                ),
                                style: textTheme.labelSmall?.tabular.copyWith(
                                  color: semantic.success,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          _buildSurfaceBudgetProgressBar(
                            context,
                            consumedBps: budgetHealth.consumedBps,
                          ),
                          if (budgetHealth
                              .excludedReimbursableAmount
                              .isPositive) ...<Widget>[
                            const SizedBox(height: 4),
                            Text(
                              l10n.ledgerReimbursableExcludedDetail(
                                budgetHealth.excludedReimbursableAmount.format(
                                  locale: locale,
                                ),
                              ),
                              style: textTheme.labelSmall?.tabular.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
              ),
            ),
          ),

          const SizedBox(height: 6),

          // Slim Fixed Subscription Share bar
          Column(
            key: const ValueKey('ledger_fixed_sub_share_bar'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: CoinPouchSpacing.xs,
                runSpacing: 2,
                children: <Widget>[
                  Text(
                    l10n.chartFixedSubShare(
                      fixedPercentStr,
                      summary.fixedSubscriptionExpense.format(locale: locale),
                    ),
                    style: textTheme.labelSmall?.tabular.copyWith(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    l10n.subLedgerSpendRatioPill(fixedPercentStr),
                    style: textTheme.labelSmall?.tabular.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: const BorderRadius.all(Radius.circular(4)),
                child: SizedBox(
                  height: 5,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest,
                    ),
                    child: summary.grossExpense.isPositive
                        ? Row(
                            children: <Widget>[
                              if (fixedShareBps > 0)
                                Expanded(
                                  flex: fixedShareBps,
                                  child: Container(
                                    color: catColors.subscription.chart,
                                  ),
                                ),
                              if (10000 - fixedShareBps > 0)
                                Expanded(
                                  flex: 10000 - fixedShareBps,
                                  child: Container(
                                    color: catColors.transport.chart,
                                  ),
                                ),
                            ],
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Row 4: 3-way segmented pill directly attached above mode content
          _HeroViewToggle(
            viewMode: viewMode,
            onChanged: onViewModeChanged,
          ),
        ],
      ),
    );
  }
}

class _HeroViewToggle extends StatelessWidget {
  const _HeroViewToggle({
    required this.viewMode,
    required this.onChanged,
  });

  final _LedgerViewMode viewMode;
  final ValueChanged<_LedgerViewMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AnimatedPillToggle<_LedgerViewMode>(
      style: AnimatedPillStyle.surface,
      compact: true,
      height: 38,
      selected: viewMode,
      onChanged: onChanged,
      options: <AnimatedPillOption<_LedgerViewMode>>[
        AnimatedPillOption<_LedgerViewMode>(
          key: const ValueKey('ledger_mode_timeline'),
          value: _LedgerViewMode.timeline,
          label: l10n.ledgerViewTimeline,
          icon: Icons.view_list_rounded,
        ),
        AnimatedPillOption<_LedgerViewMode>(
          key: const ValueKey('ledger_mode_calendar'),
          value: _LedgerViewMode.calendar,
          label: l10n.flowCalendarTab,
          icon: Icons.calendar_month_rounded,
        ),
        AnimatedPillOption<_LedgerViewMode>(
          key: const ValueKey('ledger_mode_charts'),
          value: _LedgerViewMode.charts,
          label: l10n.ledgerViewCharts,
          icon: Icons.donut_large_rounded,
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Due-Subscription Quick-Sync Banner
// -----------------------------------------------------------------------------

class _DueSubscriptionsSyncBanner extends StatelessWidget {
  const _DueSubscriptionsSyncBanner({
    required this.pending,
    required this.displayCurrency,
    required this.rates,
    required this.syncing,
    required this.onSyncAll,
  });

  final List<PendingSubscriptionCharge> pending;
  final String displayCurrency;
  final Map<String, ExchangeRate> rates;
  final bool syncing;
  final VoidCallback onSyncAll;

  Money _computeTotalDue() {
    final converted = <Money>[];
    for (final charge in pending) {
      final money = charge.subscription.amount;
      if (money.currencyCode == displayCurrency) {
        converted.add(money);
      } else {
        final rate =
            rates[money.currencyCode] ??
            DriftExchangeRateRepository.defaultReferenceRate(
              money.currencyCode,
              displayCurrency,
            );
        if (rate != null) {
          converted.add(money.convertTo(displayCurrency, rate));
        }
      }
    }
    return Money.sum(converted, currencyCode: displayCurrency);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final semantic = theme.semanticColors;
    final textTheme = theme.textTheme;
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14.0;

    final totalDue = _computeTotalDue();
    final previewNames = pending
        .take(2)
        .map((c) => c.subscription.name)
        .join(' · ');

    final actionButton = FilledButton(
      key: const ValueKey('ledger_sync_all_subs_button'),
      onPressed: syncing ? null : onSyncAll,
      child: syncing
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(l10n.subLedgerSyncAllCta),
    );

    return ElevatedSurfaceCard(
      key: const ValueKey('ledger_due_subs_banner'),
      backgroundColor: semantic.warningContainer.withValues(alpha: 0.48),
      borderColor: semantic.warningBorder,
      borderWidth: 1.5,
      padding: const EdgeInsets.all(CoinPouchSpacing.sm),
      child: textScale >= 1.4
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const CategorySquircle.byKey(
                      categoryKey: 'subscription',
                      iconOverride: Icons.sync_rounded,
                      size: CategorySquircleSize.standard,
                    ),
                    const SizedBox(width: CoinPouchSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            l10n.subLedgerDueBannerTitle(pending.length),
                            style: textTheme.titleSmall?.copyWith(
                              color: semantic.onWarningContainer,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            l10n.subLedgerDueBannerSub(
                              previewNames,
                              totalDue.format(locale: locale),
                            ),
                            style: textTheme.bodySmall?.tabular.copyWith(
                              color: semantic.onWarningContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: CoinPouchSpacing.sm),
                actionButton,
              ],
            )
          : Row(
              children: <Widget>[
                const CategorySquircle.byKey(
                  categoryKey: 'subscription',
                  iconOverride: Icons.sync_rounded,
                  size: CategorySquircleSize.standard,
                ),
                const SizedBox(width: CoinPouchSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        l10n.subLedgerDueBannerTitle(pending.length),
                        style: textTheme.titleSmall?.copyWith(
                          color: semantic.onWarningContainer,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.subLedgerDueBannerSub(
                          previewNames,
                          totalDue.format(locale: locale),
                        ),
                        style: textTheme.bodySmall?.tabular.copyWith(
                          color: semantic.onWarningContainer,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: CoinPouchSpacing.xs),
                actionButton,
              ],
            ),
    );
  }
}

// -----------------------------------------------------------------------------
// Charts Mode View
// -----------------------------------------------------------------------------

class _LedgerChartsSection extends ConsumerWidget {
  const _LedgerChartsSection({
    super.key,
    required this.summary,
    required this.transactions,
    required this.todayUtc,
    required this.donutFlow,
    required this.selectedDonutKey,
    required this.rates,
    required this.onDonutFlowChanged,
    required this.onDonutSliceSelected,
    required this.onTapTransaction,
  });

  final MonthlyLedgerSummary summary;
  final List<LedgerTransaction> transactions;
  final DateTime todayUtc;
  final _DonutFlowType donutFlow;
  final String? selectedDonutKey;
  final Map<String, ExchangeRate> rates;
  final ValueChanged<_DonutFlowType> onDonutFlowChanged;
  final ValueChanged<String?> onDonutSliceSelected;
  final ValueChanged<LedgerTransaction> onTapTransaction;

  List<DonutSliceData> _buildExpenseSlices(BuildContext context) {
    final l10n = context.l10n;
    final catColors = Theme.of(context).categoryColors;
    return summary.categoryBreakdown
        .map((slice) {
          final token = catColors.forDbValue(slice.category.dbValue);
          return DonutSliceData(
            key: slice.category.dbValue,
            label: ledgerCategoryLabel(l10n, slice.category),
            amount: slice.total,
            shareBps: slice.shareBps,
            color: token.chart,
            categoryToken: token,
            entryCount: slice.transactionCount,
          );
        })
        .toList(growable: false);
  }

  List<DonutSliceData> _buildIncomeSlices(
    BuildContext context,
    LedgerAnalyticsService analytics,
  ) {
    final l10n = context.l10n;
    final catColors = Theme.of(context).categoryColors;
    final currency = summary.displayCurrency;
    final grouped = <LedgerCategory, List<Money>>{};
    for (final tx in transactions) {
      if (tx.type != LedgerTransactionType.income) {
        continue;
      }
      final money = _resolveDisplayMoney(tx, currency, rates);
      grouped.putIfAbsent(tx.category, () => <Money>[]).add(money);
    }
    if (grouped.isEmpty) {
      return const <DonutSliceData>[];
    }

    final rows = <({LedgerCategory cat, Money total, int count})>[
      for (final entry in grouped.entries)
        (
          cat: entry.key,
          total: Money.sum(entry.value, currencyCode: currency),
          count: entry.value.length,
        ),
    ]..sort((a, b) => b.total.amountMinor.compareTo(a.total.amountMinor));

    final shares = analytics.allocateBasisPoints(
      rows.map((e) => e.total.amountMinor).toList(growable: false),
    );

    return <DonutSliceData>[
      for (var i = 0; i < rows.length; i++)
        () {
          final token = catColors.forDbValue(rows[i].cat.dbValue);
          return DonutSliceData(
            key: rows[i].cat.dbValue,
            label: ledgerCategoryLabel(l10n, rows[i].cat),
            amount: rows[i].total,
            shareBps: shares[i],
            color: token.chart,
            categoryToken: token,
            entryCount: rows[i].count,
          );
        }(),
    ];
  }

  List<DailyBarData> _buildDailyBars(BuildContext context) {
    final countsByDay = <int, int>{};
    for (final tx in transactions) {
      if (tx.type == LedgerTransactionType.expense && !tx.isReimbursable) {
        final day = toUtcCalendarDate(tx.occurredAtUtc).day;
        countsByDay[day] = (countsByDay[day] ?? 0) + 1;
      }
    }

    return summary.dailyTrend
        .map(
          (bucket) => DailyBarData(
            dayNumber: bucket.dayOfMonth,
            dateLabel: formatLedgerShortDate(context, bucket.dateUtc),
            amount: bucket.personalNetExpense,
            entryCount: countsByDay[bucket.dayOfMonth] ?? 0,
            isToday: bucket.dateUtc == todayUtc,
          ),
        )
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final catColors = theme.categoryColors;
    final textTheme = theme.textTheme;
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
    final analytics = ref.watch(ledgerAnalyticsServiceProvider);

    final isExpense = donutFlow == _DonutFlowType.expense;
    final donutSlices = isExpense
        ? _buildExpenseSlices(context)
        : _buildIncomeSlices(context, analytics);
    final donutTotal =
        isExpense ? summary.personalNetExpense : summary.totalIncome;
    final dailyBars = _buildDailyBars(context);

    final fixedBps = summary.fixedSubscriptionShareBps.clamp(0, 10000);
    final flexibleBps = summary.grossExpense.isPositive ? (10000 - fixedBps) : 0;

    return Column(
      key: const ValueKey('ledger_charts_view'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Card 1: Category Donut Chart
        ElevatedSurfaceCard(
          padding: const EdgeInsets.all(CoinPouchSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: CoinPouchSpacing.xs,
                runSpacing: CoinPouchSpacing.xs,
                children: <Widget>[
                  Text(
                    l10n.chartAnalyticsTitle,
                    style: textTheme.titleMedium,
                  ),
                  Wrap(
                    spacing: CoinPouchSpacing.xs,
                    children: <Widget>[
                      ChoiceChip(
                        key: const ValueKey('charts_flow_expense'),
                        label: Text(l10n.chartExpenseBreakdown),
                        selected: isExpense,
                        onSelected: (_) =>
                            onDonutFlowChanged(_DonutFlowType.expense),
                      ),
                      ChoiceChip(
                        key: const ValueKey('charts_flow_income'),
                        label: Text(l10n.chartIncomeBreakdown),
                        selected: !isExpense,
                        onSelected: (_) =>
                            onDonutFlowChanged(_DonutFlowType.income),
                      ),
                    ],
                  ),
                ],
              ),
              if (donutSlices.isNotEmpty) ...<Widget>[
                const SizedBox(height: CoinPouchSpacing.xs),
                Row(
                  children: <Widget>[
                    ExcludeSemantics(
                      child: Icon(
                        Icons.touch_app_outlined,
                        size: 14,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        l10n.chartTapToExpandHint,
                        key: const ValueKey('charts_tap_expand_hint'),
                        style: textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: CoinPouchSpacing.sm),
              CategoryDonutChart(
                slices: donutSlices,
                totalAmount: donutTotal,
                centerLabel: isExpense
                    ? l10n.ledgerPersonalSpend
                    : l10n.ledgerTotalIncome,
                emptyMessage: l10n.chartEmptyState,
                selectedKey: selectedDonutKey,
                entryCountFormatter: l10n.chartCategoryCount,
                sliceSemanticsFormatter: (slice, _) => l10n.a11yDonutSlice(
                  slice.label,
                  slice.amount.format(locale: locale),
                  formatBasisPointsNumber(slice.shareBps),
                ),
                onSliceSelected: onDonutSliceSelected,
                expandedDetailBuilder: (detailContext, slice) {
                  final matching = transactions
                      .where((tx) {
                        if (tx.category.dbValue != slice.id) {
                          return false;
                        }
                        if (isExpense) {
                          return tx.type == LedgerTransactionType.expense &&
                              !tx.isReimbursable;
                        }
                        return tx.type == LedgerTransactionType.income;
                      })
                      .toList(growable: false)
                    ..sort((a, b) {
                      final byDate = b.occurredAtUtc.compareTo(a.occurredAtUtc);
                      if (byDate != 0) {
                        return byDate;
                      }
                      return b.createdAtUtc.compareTo(a.createdAtUtc);
                    });

                  return _CategoryChartDrillDownList(
                    transactions: matching,
                    isExpense: isExpense,
                    onTapTransaction: onTapTransaction,
                  );
                },
              ),
            ],
          ),
        ),

        const SizedBox(height: CoinPouchSpacing.md),

        // Card 2: Daily Spending Bar Chart
        ElevatedSurfaceCard(
          padding: const EdgeInsets.all(CoinPouchSpacing.md),
          child: DailySpendingBarChart(
            bars: dailyBars,
            dailyAverage: summary.dailyAverage,
            title: l10n.chartDailyTrendTitle,
            averageLabel: l10n.chartDailyAverage(
              summary.dailyAverage.format(locale: locale),
            ),
            emptyMessage: l10n.chartEmptyState,
            tooltipFormatter: (bar) => l10n.chartDayTooltip(
              bar.dateLabel,
              bar.amount.format(locale: locale),
              bar.entryCount,
            ),
            barSemanticsFormatter: (bar) => l10n.a11yDailyBar(
              bar.dateLabel,
              bar.amount.format(locale: locale),
            ),
          ),
        ),

        const SizedBox(height: CoinPouchSpacing.md),

        // Card 3: Fixed Subscription vs Discretionary Breakdown
        ElevatedSurfaceCard(
          key: const ValueKey('charts_fixed_vs_flexible_card'),
          padding: const EdgeInsets.all(CoinPouchSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                l10n.chartFixedVsFlexibleTitle,
                style: textTheme.titleSmall,
              ),
              const SizedBox(height: CoinPouchSpacing.sm),
              ClipRRect(
                borderRadius: const BorderRadius.all(Radius.circular(8)),
                child: SizedBox(
                  height: 10,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest,
                    ),
                    child: summary.grossExpense.isPositive
                        ? Row(
                            children: <Widget>[
                              if (fixedBps > 0)
                                Expanded(
                                  flex: fixedBps,
                                  child: Container(
                                    color: catColors.subscription.chart,
                                  ),
                                ),
                              if (flexibleBps > 0)
                                Expanded(
                                  flex: flexibleBps,
                                  child: Container(color: colorScheme.primary),
                                ),
                            ],
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
              ),
              const SizedBox(height: CoinPouchSpacing.sm),
              _BreakdownLegendTile(
                color: catColors.subscription.chart,
                icon: Icons.autorenew_rounded,
                label: l10n.chartFixedSubShare(
                  formatBasisPointsNumber(fixedBps),
                  summary.fixedSubscriptionExpense.format(locale: locale),
                ),
              ),
              const SizedBox(height: CoinPouchSpacing.xs),
              _BreakdownLegendTile(
                color: colorScheme.primary,
                icon: Icons.shopping_bag_rounded,
                label: l10n.chartFlexibleSpendShare(
                  formatBasisPointsNumber(flexibleBps),
                  summary.discretionaryExpense.format(locale: locale),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BreakdownLegendTile extends StatelessWidget {
  const _BreakdownLegendTile({
    required this.color,
    required this.icon,
    required this.label,
  });

  final Color color;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: <Widget>[
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.16),
            borderRadius: const BorderRadius.all(Radius.circular(6)),
          ),
          child: ExcludeSemantics(
            child: Icon(icon, size: 14, color: color),
          ),
        ),
        const SizedBox(width: CoinPouchSpacing.xs),
        Expanded(
          child: Text(
            label,
            style: textTheme.bodyMedium?.tabular.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Day-Grouped Timeline Card & Row
// -----------------------------------------------------------------------------

final class _DayTransactionGroup {
  const _DayTransactionGroup({
    required this.dateUtc,
    required this.transactions,
    required this.expenseTotal,
    required this.incomeTotal,
  });

  final DateTime dateUtc;
  final List<LedgerTransaction> transactions;
  final Money expenseTotal;
  final Money incomeTotal;
}

Money _resolveDisplayMoney(
  LedgerTransaction tx,
  String displayCurrency,
  Map<String, ExchangeRate> rates,
) {
  if (tx.amount.currencyCode == displayCurrency) {
    return tx.amount;
  }
  if (tx.convertedAmount.currencyCode == displayCurrency) {
    return tx.convertedAmount;
  }
  final rate =
      rates[tx.amount.currencyCode] ??
      DriftExchangeRateRepository.defaultReferenceRate(
        tx.amount.currencyCode,
        displayCurrency,
      );
  if (rate != null) {
    return tx.amount.convertTo(displayCurrency, rate);
  }
  return tx.convertedAmount;
}

List<_DayTransactionGroup> _groupTransactionsByDay(
  List<LedgerTransaction> transactions, {
  required String displayCurrency,
  required Map<String, ExchangeRate> rates,
}) {
  if (transactions.isEmpty) {
    return const <_DayTransactionGroup>[];
  }
  final grouped = <DateTime, List<LedgerTransaction>>{};
  for (final tx in transactions) {
    final day = toUtcCalendarDate(tx.occurredAtUtc);
    grouped.putIfAbsent(day, () => <LedgerTransaction>[]).add(tx);
  }

  final sortedDays = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
  return <_DayTransactionGroup>[
    for (final day in sortedDays)
      () {
        final items = grouped[day]!;
        final expenses = <Money>[];
        final incomes = <Money>[];
        for (final tx in items) {
          final resolved = _resolveDisplayMoney(tx, displayCurrency, rates);
          if (tx.type == LedgerTransactionType.expense) {
            expenses.add(resolved);
          } else {
            incomes.add(resolved);
          }
        }
        return _DayTransactionGroup(
          dateUtc: day,
          transactions: List<LedgerTransaction>.unmodifiable(items),
          expenseTotal: Money.sum(expenses, currencyCode: displayCurrency),
          incomeTotal: Money.sum(incomes, currencyCode: displayCurrency),
        );
      }(),
  ];
}

List<_DayTransactionGroup> _sliceDayGroupsForLimit(
  List<_DayTransactionGroup> groups,
  int limit,
) {
  if (limit <= 0 || groups.isEmpty) {
    return const <_DayTransactionGroup>[];
  }
  final sliced = <_DayTransactionGroup>[];
  var remaining = limit;
  for (final group in groups) {
    if (remaining <= 0) {
      break;
    }
    if (group.transactions.length <= remaining) {
      sliced.add(group);
      remaining -= group.transactions.length;
    } else {
      sliced.add(
        _DayTransactionGroup(
          dateUtc: group.dateUtc,
          transactions: List<LedgerTransaction>.unmodifiable(
            group.transactions.take(remaining),
          ),
          expenseTotal: group.expenseTotal,
          incomeTotal: group.incomeTotal,
        ),
      );
      remaining = 0;
    }
  }
  return sliced;
}

class _DayTransactionGroupCard extends StatelessWidget {
  const _DayTransactionGroupCard({
    required this.group,
    required this.todayUtc,
    required this.displayCurrency,
    required this.onTapRow,
    required this.onTapSubscriptionBadge,
  });

  final _DayTransactionGroup group;
  final DateTime todayUtc;
  final String displayCurrency;
  final ValueChanged<LedgerTransaction> onTapRow;
  final ValueChanged<String> onTapSubscriptionBadge;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';

    final yesterdayUtc = DateTime.utc(
      todayUtc.year,
      todayUtc.month,
      todayUtc.day - 1,
    );
    final String? relativeTag = group.dateUtc == todayUtc
        ? l10n.commonToday
        : (group.dateUtc == yesterdayUtc ? l10n.commonYesterday : null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(
            CoinPouchSpacing.xxs,
            CoinPouchSpacing.xxs,
            CoinPouchSpacing.xxs,
            CoinPouchSpacing.xs,
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: CoinPouchSpacing.xs,
            runSpacing: 4,
            children: <Widget>[
              Wrap(
                spacing: CoinPouchSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(
                    formatLedgerDayHeader(context, group.dateUtc),
                    style: textTheme.labelLarge?.tabular.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (relativeTag != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer,
                        borderRadius: CoinPouchRadius.badgeBorderRadius,
                      ),
                      child: Text(
                        relativeTag,
                        style: textTheme.labelSmall?.copyWith(
                          color: colorScheme.onPrimaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              Wrap(
                spacing: CoinPouchSpacing.xs,
                children: <Widget>[
                  if (group.expenseTotal.isPositive)
                    Text(
                      l10n.ledgerDayExpenseSummary(
                        group.expenseTotal.format(locale: locale),
                      ),
                      style: textTheme.labelMedium?.tabular.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  if (group.incomeTotal.isPositive)
                    Text(
                      l10n.ledgerDayIncomeSummary(
                        group.incomeTotal.format(locale: locale),
                      ),
                      style: textTheme.labelMedium?.tabular.copyWith(
                        color: theme.semanticColors.success,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        ElevatedSurfaceCard(
          useLiquidGlass: false,
          enableRefraction: false,
          child: Column(
            children: <Widget>[
              for (var i = 0; i < group.transactions.length; i++) ...<Widget>[
                _LedgerTransactionTile(
                  transaction: group.transactions[i],
                  displayCurrency: displayCurrency,
                  onTap: () => onTapRow(group.transactions[i]),
                  onTapSubscriptionBadge:
                      group.transactions[i].linkedSubscriptionId == null
                          ? null
                          : () => onTapSubscriptionBadge(
                              group.transactions[i].linkedSubscriptionId!,
                            ),
                ),
                if (i < group.transactions.length - 1)
                  const Divider(indent: 68, endIndent: 16, height: 1),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _LedgerTransactionTile extends StatelessWidget {
  const _LedgerTransactionTile({
    required this.transaction,
    required this.displayCurrency,
    required this.onTap,
    this.onTapSubscriptionBadge,
  });

  final LedgerTransaction transaction;
  final String displayCurrency;
  final VoidCallback onTap;
  final VoidCallback? onTapSubscriptionBadge;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;
    final catColors = theme.categoryColors;
    final textTheme = theme.textTheme;

    final catLabel = ledgerCategoryLabel(l10n, transaction.category);
    final primaryTitle = transaction.merchant.trim().isNotEmpty
        ? transaction.merchant.trim()
        : (transaction.notes.trim().isNotEmpty
            ? transaction.notes.trim()
            : catLabel);
    final showSecondaryNote =
        transaction.notes.trim().isNotEmpty &&
        transaction.notes.trim() != primaryTitle;
    final isIncome = transaction.type == LedgerTransactionType.income;

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: ValueKey('ledger_tx_${transaction.id}'),
        onTap: onTap,
        onLongPress: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 68),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: CoinPouchSpacing.md,
              vertical: CoinPouchSpacing.sm,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                CategorySquircle.byKey(
                  categoryKey: transaction.category.dbValue,
                  size: CategorySquircleSize.standard,
                ),
                const SizedBox(width: CoinPouchSpacing.sm),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        primaryTitle,
                        style: textTheme.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (showSecondaryNote) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          transaction.notes.trim(),
                          style: textTheme.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          if (transaction.subCategory.trim().isNotEmpty)
                            _SubCategoryMicroChip(
                              label: ledgerSubCategoryDisplay(
                                context,
                                transaction.subCategory,
                              ),
                              categoryToken: catColors.forDbValue(
                                transaction.category.dbValue,
                              ),
                            ),
                          _AccountMicroChip(account: transaction.account),
                          if (transaction.isFromSubscription)
                            GestureDetector(
                              key: ValueKey('ledger_sub_badge_${transaction.id}'),
                              onTap: onTapSubscriptionBadge,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: catColors.subscription.background,
                                  borderRadius:
                                      CoinPouchRadius.badgeBorderRadius,
                                  border: Border.all(
                                    color: catColors.subscription.foreground
                                        .withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    ExcludeSemantics(
                                      child: Icon(
                                        Icons.autorenew_rounded,
                                        size: 13,
                                        color: catColors.subscription.foreground,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      l10n.subLedgerLinkedBadge,
                                      style: textTheme.labelSmall?.copyWith(
                                        color: catColors.subscription.foreground,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (transaction.isLinkedToClaim)
                            StatusBadge(
                              label: l10n.ledgerBadgeReimbursableLinked,
                              icon: Icons.receipt_long_rounded,
                              tone: StatusBadgeTone.info,
                              compact: true,
                            )
                          else if (transaction.isReimbursable)
                            StatusBadge(
                              label: l10n.ledgerBadgeReimbursablePending,
                              icon: Icons.receipt_long_outlined,
                              tone: StatusBadgeTone.warning,
                              compact: true,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: CoinPouchSpacing.sm),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 120),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      MoneyText(
                        transaction.amount,
                        prefix: isIncome ? '+' : '-',
                        style: textTheme.titleMedium?.tabular.copyWith(
                          color: isIncome
                              ? semantic.success
                              : colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.end,
                        scaleDown: true,
                      ),
                      if (transaction.amount.currencyCode !=
                          displayCurrency) ...<Widget>[
                        const SizedBox(height: 2),
                        MoneyText(
                          transaction.convertedAmount,
                          style: textTheme.labelSmall?.tabular.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                          textAlign: TextAlign.end,
                          scaleDown: true,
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
    );
  }
}

class _SubCategoryMicroChip extends StatelessWidget {
  const _SubCategoryMicroChip({
    required this.label,
    required this.categoryToken,
  });

  final String label;
  final CategoryStyleToken categoryToken;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: categoryToken.background,
        borderRadius: CoinPouchRadius.badgeBorderRadius,
        border: Border.all(
          color: categoryToken.foreground.withValues(alpha: 0.24),
        ),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: categoryToken.foreground,
          fontWeight: FontWeight.w600,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

class _AccountMicroChip extends StatelessWidget {
  const _AccountMicroChip({required this.account});

  final PaymentAccount account;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: CoinPouchRadius.badgeBorderRadius,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ExcludeSemantics(
            child: PaymentAccountBrandIcon(
              account: account,
              size: 13,
              iconColor: colorScheme.onSurfaceVariant,
              showBadge: false,
            ),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              paymentAccountLabel(l10n, account),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Row Action Sheet (Promote to Claim, Make Subscription, Edit, Delete)
// -----------------------------------------------------------------------------

/// Contextual action sheet for a single [LedgerTransaction], providing
/// accessible swipe-free 1-tap actions: Promote to Claim, Promote to
/// Subscription, Edit, and Delete.
class LedgerRowActionSheet extends StatelessWidget {
  const LedgerRowActionSheet({
    super.key,
    required this.transaction,
    required this.onPromoteToClaim,
    required this.onViewLinkedClaim,
    required this.onMakeSubscription,
    required this.onViewLinkedSubscription,
    required this.onEdit,
    required this.onDelete,
  });

  final LedgerTransaction transaction;
  final VoidCallback onPromoteToClaim;
  final VoidCallback onViewLinkedClaim;
  final VoidCallback onMakeSubscription;
  final VoidCallback onViewLinkedSubscription;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final isExpense = transaction.type == LedgerTransactionType.expense;
    final title = transaction.merchant.trim().isNotEmpty
        ? transaction.merchant.trim()
        : (transaction.notes.trim().isNotEmpty
            ? transaction.notes.trim()
            : ledgerCategoryLabel(l10n, transaction.category));

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          CoinPouchSpacing.lg,
          0,
          CoinPouchSpacing.lg,
          CoinPouchSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                CategorySquircle.byKey(
                  categoryKey: transaction.category.dbValue,
                  size: CategorySquircleSize.standard,
                ),
                const SizedBox(width: CoinPouchSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        style: textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${formatLedgerDayHeader(context, transaction.occurredAtUtc)} · ${paymentAccountLabel(l10n, transaction.account)}',
                        style: textTheme.bodySmall?.tabular,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: CoinPouchSpacing.xs),
                MoneyText(
                  transaction.amount,
                  prefix: isExpense ? '-' : '+',
                  style: textTheme.titleMedium?.tabular.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: CoinPouchSpacing.md),
            const Divider(height: 1),
            if (isExpense) ...<Widget>[
              if (transaction.isLinkedToClaim)
                ListTile(
                  key: const ValueKey('ledger_action_view_claim'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.receipt_long_rounded),
                  title: Text(l10n.ledgerActionViewClaim),
                  onTap: onViewLinkedClaim,
                )
              else
                ListTile(
                  key: const ValueKey('ledger_action_promote_claim'),
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.receipt_long_rounded,
                    color: colorScheme.primary,
                  ),
                  title: Text(l10n.ledgerActionPromoteClaim),
                  onTap: onPromoteToClaim,
                ),
              if (transaction.isFromSubscription)
                ListTile(
                  key: const ValueKey('ledger_action_view_sub'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.autorenew_rounded),
                  title: Text(l10n.ledgerActionViewSub),
                  onTap: onViewLinkedSubscription,
                )
              else
                ListTile(
                  key: const ValueKey('ledger_action_make_sub'),
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.event_repeat_rounded,
                    color: theme.categoryColors.subscription.foreground,
                  ),
                  title: Text(l10n.ledgerActionMakeSub),
                  onTap: onMakeSubscription,
                ),
            ],
            ListTile(
              key: const ValueKey('ledger_action_edit'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.edit_rounded),
              title: Text(l10n.actionEdit),
              onTap: onEdit,
            ),
            ListTile(
              key: const ValueKey('ledger_action_delete'),
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.delete_outline_rounded,
                color: colorScheme.error,
              ),
              title: Text(
                l10n.actionDelete,
                style: textTheme.bodyLarge?.copyWith(color: colorScheme.error),
              ),
              onTap: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Card 1: 「随心记」 Primary Unified Cashflow Liquid Glass Hero Card
// Card 2: 「存钱罐」 Secondary Translucent 50% Liquid Glass Strip
// -----------------------------------------------------------------------------

class _FreeRecordQuickDock extends StatelessWidget {
  const _FreeRecordQuickDock({
    required this.controller,
    required this.focusNode,
    required this.submitting,
    required this.listeningVoice,
    required this.selectedAccount,
    required this.parsedPreview,
    required this.onSelectAccount,
    required this.onTriggerVoice,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool submitting;
  final bool listeningVoice;
  final PaymentAccount selectedAccount;
  final QuickNoteParseResult? parsedPreview;
  final ValueChanged<PaymentAccount> onSelectAccount;
  final VoidCallback onTriggerVoice;
  final VoidCallback onSubmit;

  static const Color _selectedCobaltFg = Color(0xFF1B3B96);

  static const List<PaymentAccount> _accountRow1 = <PaymentAccount>[
    PaymentAccount.wechat,
    PaymentAccount.alipay,
    PaymentAccount.bankCard,
  ];

  static const List<PaymentAccount> _accountRow2 = <PaymentAccount>[
    PaymentAccount.creditCard,
    PaymentAccount.cash,
    PaymentAccount.other,
  ];

  String _buildAutoPreviewSummary(
    BuildContext context,
    QuickNoteParseResult parsed,
  ) {
    final l10n = context.l10n;
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
    final catLabel = ledgerCategoryLabel(l10n, parsed.category);
    final subLabel = parsed.subCategory.trim().isNotEmpty
        ? ledgerSubCategoryDisplay(context, parsed.subCategory)
        : '';
    final noteLabel = subLabel.isEmpty && parsed.notes.trim().isNotEmpty
        ? l10n.freeRecordNoteFallback(parsed.notes.trim())
        : '';
    final formattedAmount = parsed.type == LedgerTransactionType.income
        ? '+${parsed.amount.format(locale: locale)}'
        : parsed.amount.format(locale: locale);

    final parts = <String>[
      catLabel,
      if (subLabel.isNotEmpty) subLabel,
      if (noteLabel.isNotEmpty) noteLabel,
      formattedAmount,
    ];
    return l10n.freeRecordAutoClassifyPreview(parts.join(' · '));
  }

  Widget _buildAccountPill(
    BuildContext context,
    PaymentAccount acc,
  ) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final isSelected = acc == selectedAccount;

    return Semantics(
      button: true,
      selected: isSelected,
      child: TactilePressScale(
        pressedScale: 0.96,
        child: Material(
          color: isSelected
              ? Colors.white
              : Colors.white.withValues(alpha: 0.22),
          shape: RoundedRectangleBorder(
            borderRadius: const BorderRadius.all(
              Radius.circular(CoinPouchRadius.pill),
            ),
            side: BorderSide(
              color: isSelected
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.45),
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          child: InkWell(
            key: ValueKey('free_record_account_${acc.dbValue}'),
            onTap: () => onSelectAccount(acc),
            borderRadius: const BorderRadius.all(
              Radius.circular(CoinPouchRadius.pill),
            ),
            splashColor: Colors.white.withValues(alpha: 0.18),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    ExcludeSemantics(
                      child: PaymentAccountBrandIcon(
                        account: acc,
                        size: 17,
                        iconColor: isSelected ? _selectedCobaltFg : Colors.white,
                        showBadge: false,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        paymentAccountLabel(l10n, acc),
                        style: textTheme.labelMedium?.copyWith(
                          color: isSelected ? _selectedCobaltFg : Colors.white,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w600,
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
      ),
    );
  }

  Widget _buildAccountRow(
    BuildContext context,
    List<PaymentAccount> accounts,
  ) {
    return Row(
      children: <Widget>[
        for (var i = 0; i < accounts.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: _buildAccountPill(context, accounts[i])),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final heroTokens = theme.heroTokens;
    final textTheme = theme.textTheme;
    final isDark = theme.brightness == Brightness.dark;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14.0;
    final stackInput = textScale >= 1.5;

    final voiceButton = Tooltip(
      message: l10n.freeRecordVoiceAction,
      child: TactilePressScale(
        pressedScale: 0.94,
        child: Material(
          color: listeningVoice
              ? Colors.white
              : Colors.white.withValues(alpha: 0.22),
          shape: RoundedRectangleBorder(
            borderRadius: const BorderRadius.all(
              Radius.circular(CoinPouchRadius.pill),
            ),
            side: BorderSide(
              color: listeningVoice
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.45),
            ),
          ),
          child: InkWell(
            key: const ValueKey('free_record_voice_button'),
            onTap: submitting ? null : onTriggerVoice,
            borderRadius: const BorderRadius.all(
              Radius.circular(CoinPouchRadius.pill),
            ),
            splashColor: heroTokens.onHeroPrimary.withValues(alpha: 0.16),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  ExcludeSemantics(
                    child: Icon(
                      listeningVoice
                          ? Icons.graphic_eq_rounded
                          : CoinPouchIcons.settingsVoice,
                      size: 16,
                      color: listeningVoice
                          ? _selectedCobaltFg
                          : heroTokens.onHeroPrimary,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    listeningVoice
                        ? l10n.freeRecordVoiceListening
                        : l10n.freeRecordVoiceAction,
                    style: textTheme.labelMedium?.copyWith(
                      color: listeningVoice
                          ? _selectedCobaltFg
                          : heroTokens.onHeroPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    final headerTitleRow = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.22),
            borderRadius: const BorderRadius.all(Radius.circular(12)),
            border: Border.all(color: Colors.white.withValues(alpha: 0.42)),
          ),
          child: ExcludeSemantics(
            child: Icon(
              Icons.bolt_rounded,
              size: 22,
              color: heroTokens.onHeroPrimary,
            ),
          ),
        ),
        const SizedBox(width: CoinPouchSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                l10n.freeRecordTitle,
                style: textTheme.titleLarge?.copyWith(
                  color: heroTokens.onHeroPrimary,
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 1),
              Text(
                l10n.freeRecordSubtitle,
                style: textTheme.labelSmall?.copyWith(
                  color: heroTokens.onHeroSecondary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );

    final textField = TextField(
      key: const ValueKey('free_record_text_field'),
      controller: controller,
      focusNode: focusNode,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => onSubmit(),
      cursorColor: heroTokens.onHeroPrimary,
      style: textTheme.bodyLarge?.tabular.copyWith(
        color: heroTokens.onHeroPrimary,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        hintText: l10n.freeRecordInputHint,
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: heroTokens.onHeroSecondary.withValues(alpha: 0.80),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        filled: true,
        fillColor: Colors.black.withValues(alpha: isDark ? 0.34 : 0.24),
        border: OutlineInputBorder(
          borderRadius: CoinPouchRadius.cardBorderRadius,
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.45)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: CoinPouchRadius.cardBorderRadius,
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.45)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: CoinPouchRadius.cardBorderRadius,
          borderSide: BorderSide(
            color: heroTokens.onHeroPrimary.withValues(alpha: 0.92),
            width: 1.5,
          ),
        ),
      ),
    );

    final submitButton = FilledButton(
      key: const ValueKey('free_record_submit_button'),
      onPressed: submitting ? null : onSubmit,
      style: FilledButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: _selectedCobaltFg,
        disabledBackgroundColor: Colors.white.withValues(alpha: 0.65),
        disabledForegroundColor: _selectedCobaltFg,
        minimumSize: const Size(82, 52),
        padding: const EdgeInsets.symmetric(
          horizontal: CoinPouchSpacing.md,
          vertical: 12,
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: CoinPouchRadius.cardBorderRadius,
        ),
        textStyle: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
      child: submitting
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: _selectedCobaltFg,
              ),
            )
          : Text(
              l10n.freeRecordSubmit,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
    );

    final glassEnabled = CoinPouchGlassScope.glassEnabledOf(context);
    final heroCard = GradientHeroCard(
      key: const ValueKey('ledger_free_record_dock'),
      variant: GradientHeroVariant.cashflow,
      translucentGlassTint: glassEnabled,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // 1. Header: bolt badge + title/subtitle + Voice Input pill
          if (stackInput) ...<Widget>[
            headerTitleRow,
            const SizedBox(height: CoinPouchSpacing.sm),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: voiceButton,
            ),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Expanded(child: headerTitleRow),
                const SizedBox(width: CoinPouchSpacing.xs),
                voiceButton,
              ],
            ),

          const SizedBox(height: CoinPouchSpacing.md),

          // 2. 6 Payment Accounts 2x3 Grid ABOVE the input box (all 6 visible)
          Column(
            key: const ValueKey('free_record_account_picker'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _buildAccountRow(context, _accountRow1),
              const SizedBox(height: 8),
              _buildAccountRow(context, _accountRow2),
            ],
          ),

          const SizedBox(height: CoinPouchSpacing.md),

          // 3. Prominent Input Row (minHeight: 52dp) + 1-tap submit
          if (stackInput) ...<Widget>[
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: textField,
            ),
            const SizedBox(height: CoinPouchSpacing.xs),
            submitButton,
          ] else
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Expanded(child: textField),
                  const SizedBox(width: CoinPouchSpacing.xs),
                  submitButton,
                ],
              ),
            ),

          // 4. Live Auto-Classification Preview Chip when text parses
          if (parsedPreview != null) ...<Widget>[
            const SizedBox(height: CoinPouchSpacing.sm),
            Container(
              key: const ValueKey('free_record_auto_preview'),
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 7,
              ),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: const BorderRadius.all(
                  Radius.circular(CoinPouchRadius.pill),
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.38),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  ExcludeSemantics(
                    child: Icon(
                      CoinPouchIcons.settingsGlassEffect,
                      size: 14,
                      color: heroTokens.progressSafe,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _buildAutoPreviewSummary(context, parsedPreview!),
                      style: textTheme.labelMedium?.tabular.copyWith(
                        color: heroTokens.onHeroPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );

    if (!glassEnabled) {
      return heroCard;
    }
    return GlassSurface(
      variant: GlassSurfaceVariant.card,
      borderRadius: const BorderRadius.all(Radius.circular(CoinPouchRadius.hero)),
      child: heroCard,
    );
  }
}

class _LedgerPiggyBankStrip extends StatelessWidget {
  const _LedgerPiggyBankStrip({
    required this.overview,
    required this.displayCurrency,
    required this.rates,
    required this.onTap,
  });

  final PiggyBankOverview overview;
  final String displayCurrency;
  final Map<String, ExchangeRate> rates;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;
    final textTheme = theme.textTheme;
    final isDark = theme.brightness == Brightness.dark;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14.0;
    final hasForeign = overview.hasForeignCurrencies(displayCurrency);
    final totalSaved = overview.totalSavedConverted(
      displayCurrency,
      rateLookup: (from, to) {
        final cached = rates[from];
        if (cached != null && cached.toCurrency == to) {
          return cached;
        }
        return DriftExchangeRateRepository.defaultReferenceRate(from, to);
      },
    );

    const iconBadge = CategorySquircle.byKey(
      categoryKey: 'salary',
      iconOverride: CoinPouchIcons.piggyBank,
      size: CategorySquircleSize.compact,
    );

    final jarBadge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: semantic.successContainer.withValues(
          alpha: isDark ? 0.55 : 0.78,
        ),
        borderRadius: CoinPouchRadius.badgeBorderRadius,
        border: Border.all(
          color: semantic.successBorder.withValues(alpha: 0.28),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ExcludeSemantics(
            child: Icon(
              CoinPouchIcons.piggyBank,
              size: 12,
              color: semantic.onSuccessContainer,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            l10n.piggyJarCount(overview.totalJarCount),
            style: textTheme.labelSmall?.copyWith(
              color: semantic.onSuccessContainer,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
          ),
        ],
      ),
    );

    final amountWidget = AnimatedMoneyText(
      totalSaved,
      key: const ValueKey('ledger_piggy_strip_amount'),
      prefix: hasForeign ? '≈ ' : '',
      curve: CoinPouchMotion.fluidSpring,
      style: textTheme.titleMedium?.tabular.copyWith(
        color: semantic.success,
        fontWeight: FontWeight.w700,
      ),
      scaleDown: true,
    );

    return ElevatedSurfaceCard(
      key: const ValueKey('ledger_piggy_bank_strip'),
      useLiquidGlass: true,
      enableRefraction: true,
      onTap: onTap,
      borderRadius: CoinPouchRadius.lg,
      padding: const EdgeInsets.symmetric(
        horizontal: CoinPouchSpacing.md,
        vertical: CoinPouchSpacing.sm,
      ),
      child: textScale >= 1.5
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    iconBadge,
                    const SizedBox(width: CoinPouchSpacing.xs),
                    Expanded(
                      child: Text(
                        l10n.piggyTitle,
                        style: textTheme.titleSmall?.copyWith(
                          color: colorScheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    ExcludeSemantics(
                      child: Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: CoinPouchSpacing.xxs),
                Wrap(
                  spacing: CoinPouchSpacing.xs,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    amountWidget,
                    jarBadge,
                  ],
                ),
              ],
            )
          : Row(
              children: <Widget>[
                iconBadge,
                const SizedBox(width: CoinPouchSpacing.xs),
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        l10n.piggyTitle,
                        style: textTheme.titleSmall?.copyWith(
                          color: colorScheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      jarBadge,
                    ],
                  ),
                ),
                const SizedBox(width: CoinPouchSpacing.xs),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 120),
                  child: amountWidget,
                ),
                const SizedBox(width: 4),
                ExcludeSemantics(
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
    );
  }
}

// -----------------------------------------------------------------------------
// Expandable Category Chart Drill-Down List
// -----------------------------------------------------------------------------

class _CategoryChartDrillDownList extends StatelessWidget {
  const _CategoryChartDrillDownList({
    required this.transactions,
    required this.isExpense,
    required this.onTapTransaction,
  });

  final List<LedgerTransaction> transactions;
  final bool isExpense;
  final ValueChanged<LedgerTransaction> onTapTransaction;

  static String _formatMonthDashDay(DateTime dateUtc) {
    final d = toUtcCalendarDate(dateUtc);
    final mm = d.month.toString().padLeft(2, '0');
    final dd = d.day.toString().padLeft(2, '0');
    return '$mm-$dd';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;
    final textTheme = theme.textTheme;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14.0;

    if (transactions.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: CoinPouchSpacing.xs),
        child: Text(
          l10n.chartNoCategoryItems,
          style: textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    return AnimatedSize(
      duration: CoinPouchMotion.resolveDuration(
        context,
        _kFluidMotionDuration,
      ),
      curve: CoinPouchMotion.fluidSpring,
      alignment: Alignment.topCenter,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (var i = 0; i < transactions.length; i++) ...<Widget>[
          if (i > 0)
            Divider(
              height: 1,
              color: colorScheme.outlineVariant.withValues(alpha: 0.5),
            ),
          Builder(
            builder: (itemContext) {
              final tx = transactions[i];
              final title = tx.merchant.trim().isNotEmpty
                  ? tx.merchant.trim()
                  : (tx.notes.trim().isNotEmpty
                        ? tx.notes.trim()
                        : ledgerCategoryLabel(l10n, tx.category));
              final dateLabel = _formatMonthDashDay(tx.occurredAtUtc);
              final moneyWidget = MoneyText(
                tx.amount,
                prefix: isExpense ? '-' : '+',
                style: textTheme.labelLarge?.tabular.copyWith(
                  color: isExpense ? colorScheme.onSurface : semantic.success,
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.end,
                scaleDown: true,
              );

              return Material(
                type: MaterialType.transparency,
                child: InkWell(
                  key: ValueKey('chart_drill_tx_${tx.id}'),
                  borderRadius: const BorderRadius.all(
                    Radius.circular(CoinPouchRadius.sm),
                  ),
                  onTap: () {
                    CoinPouchHaptics.lightTap();
                    onTapTransaction(tx);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: CoinPouchSpacing.xs,
                      vertical: CoinPouchSpacing.xs,
                    ),
                    child: textScale >= 1.5
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Text(
                                title,
                                style: textTheme.bodyMedium?.copyWith(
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
                                children: <Widget>[
                                  Text(
                                    dateLabel,
                                    style: textTheme.labelSmall?.tabular.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  _AccountMicroChip(account: tx.account),
                                  moneyWidget,
                                ],
                              ),
                            ],
                          )
                        : Row(
                            children: <Widget>[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: colorScheme.surfaceContainerHighest
                                      .withValues(alpha: 0.7),
                                  borderRadius: const BorderRadius.all(
                                    Radius.circular(6),
                                  ),
                                ),
                                child: Text(
                                  dateLabel,
                                  style: textTheme.labelSmall?.tabular.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: CoinPouchSpacing.xs),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Text(
                                      title,
                                      style: textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    _AccountMicroChip(account: tx.account),
                                  ],
                                ),
                              ),
                              const SizedBox(width: CoinPouchSpacing.xs),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 108),
                                child: moneyWidget,
                              ),
                            ],
                          ),
                  ),
                ),
              );
            },
          ),
          ],
        ],
      ),
    );
  }
}

class _HomeBackupReminderBanner extends StatelessWidget {
  const _HomeBackupReminderBanner({
    required this.reminder,
    required this.onBackupNow,
    required this.onDismiss,
  });

  final BackupReminderState reminder;
  final VoidCallback onBackupNow;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final semantic = theme.semanticColors;
    final title = reminder.lastBackupAtUtc == null
        ? l10n.backupReminderBannerNeverTitle
        : l10n.backupReminderBannerOverdueTitle(
            reminder.daysSinceLastBackup ?? 0,
          );

    return ElevatedSurfaceCard(
      key: const ValueKey('home_backup_reminder_banner'),
      enableRefraction: false,
      padding: const EdgeInsets.fromLTRB(
        CoinPouchSpacing.sm,
        CoinPouchSpacing.xs,
        CoinPouchSpacing.xxs,
        CoinPouchSpacing.xs,
      ),
      child: Row(
        children: <Widget>[
          Icon(
            Icons.shield_outlined,
            size: CoinPouchIconSize.sm,
            color: semantic.warning,
          ),
          const SizedBox(width: CoinPouchSpacing.xs),
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: CoinPouchSpacing.xxs),
          TextButton(
            key: const ValueKey('home_backup_reminder_cta'),
            onPressed: onBackupNow,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(
                horizontal: CoinPouchSpacing.xs,
              ),
              minimumSize: const Size(0, 32),
            ),
            child: Text(l10n.backupReminderActionNow),
          ),
          IconButton(
            key: const ValueKey('home_backup_reminder_dismiss'),
            tooltip: l10n.actionClose,
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            padding: EdgeInsets.zero,
            onPressed: onDismiss,
            icon: const Icon(Icons.close_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}
