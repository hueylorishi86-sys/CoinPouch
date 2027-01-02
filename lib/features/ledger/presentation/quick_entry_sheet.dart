import 'dart:async' show unawaited;
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/l10n_extensions.dart';
import '../../../app/router/app_router.dart';
import '../../../app/theme/coinpouch_icons.dart';
import '../../../app/theme/coinpouch_theme.dart';
import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/widgets.dart';
import '../../claims/data/claims_providers.dart';
import '../data/ledger_providers.dart';
import '../domain/arithmetic_input_evaluator.dart';
import '../domain/category_catalog.dart';
import '../domain/ledger_repository.dart';
import '../domain/ledger_subscription_bridge.dart';
import 'ledger_ui_helpers.dart';

/// Opens the v3 3-second bookkeeping bottom sheet with a 5-column 21-category
/// grid, expandable sub-category bubble tray (with custom `+ 添加`), dedicated
/// note bar, and pure-integer 4×4 arithmetic calculator keypad.
Future<LedgerTransaction?> showQuickEntryCalculatorSheet(
  BuildContext context, {
  LedgerTransaction? editing,
  DateTime? initialOccurredAtUtc,
  LedgerCategory? initialCategory,
  String? initialMerchant,
  ValueChanged<SubscriptionPrefillFromLedger>? onPromoteToSubscription,
  void Function(String location, {bool push, Object? extra})? onNavigate,
}) {
  final enterDuration = CoinPouchMotion.resolveDuration(
    context,
    CoinPouchMotion.sheetEnter,
  );
  final exitDuration = CoinPouchMotion.resolveDuration(
    context,
    CoinPouchMotion.sheetExit,
  );
  return showModalBottomSheet<LedgerTransaction?>(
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
    constraints: const BoxConstraints(
      maxWidth: CoinPouchBreakpoints.tabletSheetMaxWidth,
    ),
    builder: (sheetContext) => QuickEntryCalculatorSheet(
      editing: editing,
      initialOccurredAtUtc: initialOccurredAtUtc,
      initialCategory: initialCategory,
      initialMerchant: initialMerchant,
      onPromoteToSubscription: onPromoteToSubscription,
      onNavigate: onNavigate,
    ),
  );
}

/// Pro Quick-Entry Calculator Sheet powered strictly by
/// [ArithmeticInputEvaluator] (zero floating-point money math).
class QuickEntryCalculatorSheet extends ConsumerStatefulWidget {
  const QuickEntryCalculatorSheet({
    super.key,
    this.editing,
    this.initialOccurredAtUtc,
    this.initialCategory,
    this.initialMerchant,
    this.onPromoteToSubscription,
    this.onNavigate,
  });

  final LedgerTransaction? editing;
  final DateTime? initialOccurredAtUtc;
  final LedgerCategory? initialCategory;
  final String? initialMerchant;
  final ValueChanged<SubscriptionPrefillFromLedger>? onPromoteToSubscription;
  final void Function(String location, {bool push, Object? extra})? onNavigate;

  @override
  ConsumerState<QuickEntryCalculatorSheet> createState() =>
      _QuickEntryCalculatorSheetState();
}

class _QuickEntryCalculatorSheetState
    extends ConsumerState<QuickEntryCalculatorSheet>
    with SingleTickerProviderStateMixin {
  late LedgerTransactionType _type;
  late LedgerCategory _category;
  late String _subCategory;
  LedgerCategory? _expandedSubCategoryOwner;
  late String _currencyCode;
  late PaymentAccount _account;
  late DateTime _occurredAtUtc;
  late String _expression;
  late bool _isReimbursable;
  bool _makeSubscription = false;
  String? _selectedClaimProjectId;
  bool _submitting = false;
  String? _validationError;
  String? _savedFlashText;

  late final TextEditingController _noteController;
  late final FocusNode _noteFocusNode;
  late final AnimationController _shakeController;
  bool _noteHasFocus = false;

  bool get _isEditing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    final editing = widget.editing;
    final evaluator = ref.read(arithmeticInputEvaluatorProvider);
    final clockToday = toUtcCalendarDate(ref.read(ledgerClockProvider)().toUtc());

    if (editing != null) {
      _type = editing.type;
      _category = editing.category;
      _subCategory = editing.subCategory;
      _currencyCode = editing.amount.currencyCode;
      _account = editing.account;
      _occurredAtUtc = toUtcCalendarDate(editing.occurredAtUtc);
      _expression = evaluator.formatMinorForInput(
        editing.amount.amountMinor,
        currencyCode: _currencyCode,
        trimTrailingZeros: false,
      );
      _isReimbursable = editing.isReimbursable;
      final initialText = editing.notes.trim().isNotEmpty
          ? editing.notes.trim()
          : editing.merchant.trim();
      _noteController = TextEditingController(text: initialText);
    } else {
      final presetCategory = widget.initialCategory;
      _type = presetCategory != null && presetCategory.isIncome
          ? LedgerTransactionType.income
          : LedgerTransactionType.expense;
      _category = presetCategory ?? LedgerCategory.food;
      _subCategory = '';
      _currencyCode = CurrencyRegistry.of(
        ref.read(ledgerBaseCurrencyProvider),
      ).code;
      _account = ref.read(lastUsedPaymentAccountProvider);
      _occurredAtUtc = widget.initialOccurredAtUtc != null
          ? toUtcCalendarDate(widget.initialOccurredAtUtc!)
          : clockToday;
      _expression = '';
      _isReimbursable = false;
      final presetMerchant = widget.initialMerchant?.trim() ?? '';
      _noteController = TextEditingController(text: presetMerchant);
    }

    _noteFocusNode = FocusNode()..addListener(_handleNoteFocusChanged);
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _shakeController.dispose();
    _noteFocusNode
      ..removeListener(_handleNoteFocusChanged)
      ..dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _triggerErrorShake() {
    CoinPouchHaptics.error();
    if (!mounted) {
      return;
    }
    final resolved = CoinPouchMotion.resolveDuration(
      context,
      const Duration(milliseconds: 280),
    );
    if (resolved == Duration.zero) {
      return;
    }
    _shakeController
      ..duration = resolved
      ..forward(from: 0.0);
  }

  void _handleNoteFocusChanged() {
    if (!mounted) {
      return;
    }
    final focused = _noteFocusNode.hasFocus;
    if (focused != _noteHasFocus) {
      setState(() {
        _noteHasFocus = focused;
      });
    }
  }

  void _switchType(LedgerTransactionType nextType) {
    if (_type == nextType) {
      return;
    }
    setState(() {
      _type = nextType;
      if (nextType == LedgerTransactionType.expense && !_category.isExpense) {
        _category = LedgerCategory.food;
      } else if (nextType == LedgerTransactionType.income && !_category.isIncome) {
        _category = LedgerCategory.salary;
      }
      _subCategory = '';
      _expandedSubCategoryOwner = null;
      if (nextType == LedgerTransactionType.income) {
        _isReimbursable = false;
        _makeSubscription = false;
        _selectedClaimProjectId = null;
      }
      _validationError = null;
    });
  }

  void _onCategoryTapped(LedgerCategory cat) {
    CoinPouchHaptics.selection();
    final hasSubs = CategoryCatalog.defaultSubCategoriesFor(cat).isNotEmpty;
    setState(() {
      if (cat != _category) {
        _category = cat;
        _subCategory = '';
        _expandedSubCategoryOwner = hasSubs ? cat : null;
      } else if (hasSubs) {
        _expandedSubCategoryOwner =
            _expandedSubCategoryOwner == cat ? null : cat;
      }
    });
  }

  Future<void> _showAddSubCategoryDialog(
    LedgerCategory category,
    Set<String> existingNames,
  ) async {
    final createdName = await showDialog<String>(
      context: context,
      builder: (_) => const _AddSubCategoryDialog(),
    );

    if (createdName == null || createdName.isEmpty || !mounted) {
      return;
    }

    if (!existingNames.contains(createdName)) {
      try {
        await addCustomSubCategory(
          ref.read(ledgerRepositoryProvider),
          category: category,
          name: createdName,
        );
      } catch (_) {
        // Ignore duplicate race or transient storage error and still select.
      }
    }

    if (mounted) {
      unawaited(CoinPouchHaptics.confirm());
      setState(() {
        _category = category;
        _subCategory = createdName;
      });
    }
  }

  void _onDigitPressed(String digit) {
    CoinPouchHaptics.lightTap();
    final evaluator = ref.read(arithmeticInputEvaluatorProvider);
    setState(() {
      _expression = evaluator.appendDigit(
        _expression,
        digit,
        currencyCode: _currencyCode,
      );
      _validationError = null;
      _savedFlashText = null;
    });
  }

  void _onDecimalPressed() {
    CoinPouchHaptics.lightTap();
    final evaluator = ref.read(arithmeticInputEvaluatorProvider);
    setState(() {
      _expression = evaluator.appendDecimalPoint(
        _expression,
        currencyCode: _currencyCode,
      );
      _validationError = null;
      _savedFlashText = null;
    });
  }

  void _onOperatorPressed(String op) {
    CoinPouchHaptics.selection();
    final evaluator = ref.read(arithmeticInputEvaluatorProvider);
    setState(() {
      _expression = evaluator.appendOperator(_expression, op);
      _validationError = null;
      _savedFlashText = null;
    });
  }

  void _onBackspacePressed() {
    CoinPouchHaptics.selection();
    final evaluator = ref.read(arithmeticInputEvaluatorProvider);
    setState(() {
      _expression = evaluator.backspace(_expression);
      _validationError = null;
    });
  }

  void _onClearPressed() {
    CoinPouchHaptics.selection();
    final evaluator = ref.read(arithmeticInputEvaluatorProvider);
    setState(() {
      _expression = evaluator.clear();
      _validationError = null;
    });
  }

  void _onEvaluateOrSavePressed() {
    final evaluator = ref.read(arithmeticInputEvaluatorProvider);
    final eval = evaluator.evaluate(_expression, currencyCode: _currencyCode);
    if (eval.hasPendingOperator) {
      if (eval.isValidPositive) {
        CoinPouchHaptics.confirm();
        setState(() {
          _expression = evaluator.collapseEquals(
            _expression,
            currencyCode: _currencyCode,
            trimTrailingZeros: false,
          );
          _validationError = null;
        });
      } else {
        _triggerErrorShake();
        setState(() {
          _validationError = _errorMessageForEval(eval.error);
        });
      }
      return;
    }
    // ignore: discarded_futures
    _submit(keepOpen: false);
  }

  String _errorMessageForEval(ArithmeticInputError? error) {
    final l10n = context.l10n;
    return switch (error) {
      ArithmeticInputError.overflow => l10n.ledgerCalcErrorOverflow,
      _ => l10n.ledgerCalcErrorPositive,
    };
  }

  Future<void> _pickCurrency() async {
    final currencies = CurrencyRegistry.all.values.toList(growable: false);
    final picked = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (sheetContext) {
        return SafeArea(
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: currencies.length,
            itemBuilder: (itemContext, index) {
              final info = currencies[index];
              final isSelected = info.code == _currencyCode;
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: Theme.of(itemContext).colorScheme.primaryContainer,
                  foregroundColor: Theme.of(itemContext).colorScheme.onPrimaryContainer,
                  child: Text(
                    info.symbol,
                    style: Theme.of(itemContext).textTheme.labelMedium?.tabular,
                  ),
                ),
                title: Text(formatLedgerCurrencyOption(itemContext, info)),
                trailing: isSelected
                    ? Icon(
                        Icons.check_rounded,
                        color: Theme.of(itemContext).colorScheme.primary,
                      )
                    : null,
                onTap: () => Navigator.of(sheetContext).pop(info.code),
              );
            },
          ),
        );
      },
    );

    if (picked != null && picked != _currencyCode && mounted) {
      final evaluator = ref.read(arithmeticInputEvaluatorProvider);
      final targetInfo = CurrencyRegistry.of(picked);
      setState(() {
        _currencyCode = picked;
        if (targetInfo.minorUnits == 0 && _expression.contains('.')) {
          _expression = evaluator.clear();
        }
        _validationError = null;
      });
    }
  }

  Future<void> _pickAccount() async {
    final l10n = context.l10n;
    final picked = await showModalBottomSheet<PaymentAccount>(
      context: context,
      useSafeArea: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        final colorScheme = theme.colorScheme;
        return SafeArea(
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: PaymentAccount.values.length,
            itemBuilder: (itemContext, index) {
              final acc = PaymentAccount.values[index];
              final isSelected = acc == _account;
              return ListTile(
                key: ValueKey('quick_account_${acc.dbValue}'),
                leading: PaymentAccountBrandIcon(
                  account: acc,
                  size: 22,
                  iconColor: isSelected
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                  showBadge: false,
                ),
                title: Text(paymentAccountLabel(l10n, acc)),
                trailing: isSelected
                    ? Icon(
                        CoinPouchIcons.check,
                        color: colorScheme.primary,
                      )
                    : null,
                onTap: () => Navigator.of(sheetContext).pop(acc),
              );
            },
          ),
        );
      },
    );

    if (picked != null && mounted) {
      unawaited(CoinPouchHaptics.selection());
      setState(() => _account = picked);
      ref.read(lastUsedPaymentAccountProvider.notifier).setAccount(picked);
    }
  }

  Future<void> _pickCustomDate() async {
    final today = toUtcCalendarDate(ref.read(ledgerClockProvider)().toUtc());
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(
        _occurredAtUtc.year,
        _occurredAtUtc.month,
        _occurredAtUtc.day,
      ),
      firstDate: DateTime(today.year - 5, 1, 1),
      lastDate: DateTime(today.year + 2, 12, 31),
    );
    if (picked != null && mounted) {
      unawaited(CoinPouchHaptics.selection());
      setState(() {
        _occurredAtUtc = DateTime.utc(picked.year, picked.month, picked.day);
      });
    }
  }

  void _triggerSubscriptionPromotion(SubscriptionPrefillFromLedger prefill) {
    if (widget.onPromoteToSubscription != null) {
      widget.onPromoteToSubscription!(prefill);
      return;
    }
    if (widget.onNavigate != null) {
      widget.onNavigate!(
        AppRoutePaths.subscriptionNew,
        push: true,
        extra: prefill,
      );
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      // ignore: discarded_futures
      router.push(AppRoutePaths.subscriptionNew, extra: prefill);
    }
  }

  Future<void> _submit({required bool keepOpen}) async {
    if (_submitting) {
      return;
    }
    final evaluator = ref.read(arithmeticInputEvaluatorProvider);
    final eval = evaluator.evaluate(_expression, currencyCode: _currencyCode);
    final money = eval.asPositiveMoney;
    if (money == null) {
      _triggerErrorShake();
      setState(() {
        _validationError = _errorMessageForEval(eval.error);
      });
      return;
    }

    setState(() {
      _submitting = true;
      _validationError = null;
    });

    try {
      final repo = ref.read(ledgerRepositoryProvider);
      final bridge = ref.read(ledgerSubscriptionBridgeProvider);
      final trimmedNote = _noteController.text.trim();
      final isExpense = _type == LedgerTransactionType.expense;

      LedgerTransaction saved;
      final editing = widget.editing;
      if (editing != null) {
        final keepExistingMerchant =
            editing.merchant.trim().isNotEmpty &&
            editing.notes.trim().isNotEmpty &&
            editing.merchant.trim() != editing.notes.trim();
        saved = await repo.updateTransaction(
          editing.copyWith(
            type: _type,
            category: _category,
            subCategory: _subCategory,
            amount: money,
            account: _account,
            occurredAtUtc: _occurredAtUtc,
            merchant: keepExistingMerchant ? editing.merchant : trimmedNote,
            notes: trimmedNote,
            isReimbursable: isExpense && _isReimbursable,
          ),
        );
      } else {
        saved = await repo.addTransaction(
          LedgerTransactionDraft(
            type: _type,
            category: _category,
            subCategory: _subCategory,
            amount: money,
            account: _account,
            occurredAtUtc: _occurredAtUtc,
            merchant: trimmedNote,
            notes: trimmedNote,
            isReimbursable: isExpense && _isReimbursable,
          ),
        );
      }

      ref.read(lastUsedPaymentAccountProvider.notifier).setAccount(_account);

      if (isExpense &&
          _isReimbursable &&
          _selectedClaimProjectId != null &&
          !saved.isLinkedToClaim) {
        final promoted = await bridge.promoteTransactionToClaim(
          transactionId: saved.id,
          projectId: _selectedClaimProjectId!,
        );
        saved = promoted.updatedLedgerTransaction;
      }

      SubscriptionPrefillFromLedger? subPrefill;
      if (isExpense && _makeSubscription && !saved.isFromSubscription) {
        subPrefill = bridge.buildSubscriptionPrefill(saved);
      }

      if (!mounted) {
        return;
      }

      unawaited(CoinPouchHaptics.confirm());
      showBookingSuccessFeedback(context);

      if (keepOpen && !_isEditing) {
        final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
        setState(() {
          _submitting = false;
          _expression = '';
          _subCategory = '';
          _noteController.clear();
          _savedFlashText = context.l10n.ledgerSavedToast(
            saved.amount.format(locale: locale),
          );
        });
        return;
      }

      Navigator.of(context).pop(saved);
      if (subPrefill != null) {
        _triggerSubscriptionPromotion(subPrefill);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _validationError = context.l10n.errorUnexpected;
        });
      }
    }
  }

  Future<void> _deleteEditing() async {
    final editing = widget.editing;
    if (editing == null || _submitting) {
      return;
    }
    setState(() {
      _submitting = true;
      _validationError = null;
    });
    try {
      await ref.read(ledgerRepositoryProvider).deleteTransaction(editing.id);
      if (mounted) {
        Navigator.of(context).pop(null);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _validationError = context.l10n.errorUnexpected;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;
    final textTheme = theme.textTheme;
    final localeObj = Localizations.maybeLocaleOf(context);
    final locale = localeObj?.toString() ?? 'zh_CN';
    final isEnglish = localeObj?.languageCode == 'en';
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14.0;
    final screenSize = MediaQuery.sizeOf(context);
    final screenHeight = screenSize.height;
    final screenWidth = screenSize.width;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    final evaluator = ref.watch(arithmeticInputEvaluatorProvider);
    final eval = evaluator.evaluate(_expression, currencyCode: _currencyCode);
    final currencyInfo = CurrencyRegistry.of(_currencyCode);
    final todayUtc = toUtcCalendarDate(ref.watch(ledgerClockProvider)().toUtc());

    final List<LedgerCategory> categories;
    if (_type == LedgerTransactionType.expense) {
      const base = LedgerCategory.calculatorExpenseCategories;
      categories = _isEditing && !base.contains(_category)
          ? <LedgerCategory>[...base, _category]
          : base;
    } else {
      categories = LedgerCategory.incomeCategories;
    }

    final expandedOwner =
        _expandedSubCategoryOwner != null &&
            categories.contains(_expandedSubCategoryOwner)
        ? _expandedSubCategoryOwner
        : null;
    final customSubsForExpanded = expandedOwner != null
        ? (ref.watch(customSubCategoriesStreamProvider(expandedOwner)).value ??
              const <CustomSubCategory>[])
        : const <CustomSubCategory>[];

    final projectsAsync = _isReimbursable && _type == LedgerTransactionType.expense
        ? ref.watch(projectsStreamProvider)
        : const AsyncValue<List<ReimbursementProject>>.data(
            <ReimbursementProject>[],
          );
    final activeProjects =
        (projectsAsync.value ?? const <ReimbursementProject>[])
            .where((p) => p.status != ProjectStatus.reimbursed)
            .toList(growable: false);
    final availableProjects = activeProjects.isNotEmpty
        ? activeProjects
        : (projectsAsync.value ?? const <ReimbursementProject>[]);

    final inlineError =
        _validationError ??
        (eval.error == ArithmeticInputError.overflow
            ? l10n.ledgerCalcErrorOverflow
            : null);

    final compactHeader = screenWidth >= 380 && textScale < 1.3;

    final dateChip = _HeaderCompactChip(
      key: const ValueKey('quick_entry_date_chip'),
      icon: Icons.calendar_today_rounded,
      label: formatRelativeLedgerDate(context, _occurredAtUtc, todayUtc),
      onTap: _submitting ? null : _pickCustomDate,
    );

    final accountChip = _HeaderCompactChip(
      key: const ValueKey('quick_entry_account_chip'),
      leading: PaymentAccountBrandIcon(
        account: _account,
        size: 15,
        iconColor: colorScheme.primary,
        showBadge: false,
      ),
      label: paymentAccountLabel(l10n, _account),
      onTap: _submitting ? null : _pickAccount,
    );

    final bridgeChips = _type == LedgerTransactionType.expense
        ? <Widget>[
            _CompactTogglePill(
              key: const ValueKey('quick_entry_reimbursable_toggle'),
              icon: Icons.receipt_long_rounded,
              label: l10n.ledgerToggleReimbursable,
              selected: _isReimbursable,
              selectedBg: colorScheme.primaryContainer,
              selectedFg: colorScheme.onPrimaryContainer,
              onTap: _submitting || (widget.editing?.isLinkedToClaim ?? false)
                  ? null
                  : () {
                      CoinPouchHaptics.selection();
                      setState(() {
                        _isReimbursable = !_isReimbursable;
                        if (!_isReimbursable) {
                          _selectedClaimProjectId = null;
                        }
                      });
                    },
            ),
            if (!(widget.editing?.isFromSubscription ?? false))
              _CompactTogglePill(
                key: const ValueKey('quick_entry_make_sub_toggle'),
                icon: Icons.event_repeat_rounded,
                label: l10n.ledgerToggleMakeSub,
                selected: _makeSubscription,
                selectedBg: theme.categoryColors.subscription.background,
                selectedFg: theme.categoryColors.subscription.foreground,
                onTap: _submitting
                    ? null
                    : () {
                        CoinPouchHaptics.selection();
                        setState(() => _makeSubscription = !_makeSubscription);
                      },
              ),
          ]
        : const <Widget>[];

    final headerBlock = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Top header row: [ 支出 | 收入 ] + Date + Account + (Delete?) + Close ×
        Row(
          children: <Widget>[
            if (compactHeader)
              SizedBox(
                width: 122,
                child: _TypeSegmentedPill(
                  selected: _type,
                  compact: true,
                  onChanged: _switchType,
                ),
              )
            else
              Expanded(
                child: _TypeSegmentedPill(
                  selected: _type,
                  compact: false,
                  onChanged: _switchType,
                ),
              ),
            if (compactHeader) ...<Widget>[
              const SizedBox(width: CoinPouchSpacing.xs),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      dateChip,
                      const SizedBox(width: 6),
                      accountChip,
                    ],
                  ),
                ),
              ),
            ] else
              const SizedBox(width: CoinPouchSpacing.xs),
            if (_isEditing)
              IconButton(
                key: const ValueKey('quick_entry_delete'),
                tooltip: l10n.actionDelete,
                visualDensity: VisualDensity.compact,
                onPressed: _submitting ? null : _deleteEditing,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: colorScheme.error,
                ),
              ),
            IconButton(
              key: const ValueKey('quick_entry_close_button'),
              tooltip: l10n.actionClose,
              visualDensity: VisualDensity.compact,
              onPressed: _submitting ? null : () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),

        // Secondary compact strip: Date + Account (on narrow/large-text) + Bridge toggles
        if (!compactHeader || bridgeChips.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                if (!compactHeader) ...<Widget>[
                  dateChip,
                  const SizedBox(width: 6),
                  accountChip,
                  if (bridgeChips.isNotEmpty) const SizedBox(width: 6),
                ],
                for (var i = 0; i < bridgeChips.length; i++) ...<Widget>[
                  bridgeChips[i],
                  if (i < bridgeChips.length - 1) const SizedBox(width: 6),
                ],
              ],
            ),
          ),
        ],

        if (_type == LedgerTransactionType.expense)
          AnimatedSize(
            duration: CoinPouchMotion.resolveDuration(
              context,
              CoinPouchMotion.stateChange,
            ),
            curve: CoinPouchMotion.emphasizedDecel,
            alignment: Alignment.topCenter,
            child: _isReimbursable && !(widget.editing?.isLinkedToClaim ?? false)
                ? Padding(
                    padding: const EdgeInsets.only(top: CoinPouchSpacing.xs),
                    child: _InlineClaimProjectSelector(
                      projects: availableProjects,
                      selectedProjectId: _selectedClaimProjectId,
                      onSelected: (projectId) {
                        CoinPouchHaptics.selection();
                        setState(() {
                          _selectedClaimProjectId = projectId;
                        });
                      },
                    ),
                  )
                : const SizedBox.shrink(),
          ),

        const SizedBox(height: CoinPouchSpacing.xs),

        // Amount row: selected category icon + currency selector + tabular readout
        AnimatedBuilder(
          animation: _shakeController,
          builder: (context, child) {
            final t = _shakeController.value;
            final dx = (t >= 1.0 || MediaQuery.disableAnimationsOf(context))
                ? 0.0
                : math.sin(t * math.pi * 3) * (1.0 - t) * 8.0;
            return Transform.translate(
              offset: Offset(dx, 0),
              child: child,
            );
          },
          child: Container(
            key: const ValueKey('quick_entry_display'),
            padding: const EdgeInsets.symmetric(
              horizontal: CoinPouchSpacing.sm,
              vertical: CoinPouchSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLow,
              borderRadius: const BorderRadius.all(Radius.circular(14)),
              border: Border.all(
                color: inlineError != null
                    ? colorScheme.error
                    : colorScheme.outlineVariant,
              ),
            ),
            child: Row(
              children: <Widget>[
                CategorySquircle.byKey(
                  categoryKey: _category.dbValue,
                  size: CategorySquircleSize.compact,
                ),
                const SizedBox(width: 6),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Material(
                      color: colorScheme.surfaceContainerHighest.withValues(
                        alpha: 0.65,
                      ),
                      borderRadius: const BorderRadius.all(
                        Radius.circular(CoinPouchRadius.sm),
                      ),
                      child: InkWell(
                        key: const ValueKey('quick_entry_currency_button'),
                        borderRadius: const BorderRadius.all(
                          Radius.circular(CoinPouchRadius.sm),
                        ),
                        onTap: _submitting ? null : _pickCurrency,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                '${currencyInfo.code} ${currencyInfo.symbol}',
                                style: textTheme.labelMedium?.tabular.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const Icon(Icons.arrow_drop_down_rounded, size: 16),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (_subCategory.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        CategoryCatalog.localizedSubCategoryLabel(
                          _subCategory,
                          isEnglish: isEnglish,
                        ),
                        key: const ValueKey('quick_entry_selected_sub_badge'),
                        style: textTheme.labelSmall?.copyWith(
                          color: ledgerCategoryStyle(context, _category).foreground,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
                const SizedBox(width: CoinPouchSpacing.sm),
                Expanded(
                  child: _ExpressionReadout(
                    expression: _expression,
                    eval: eval,
                    currencyInfo: currencyInfo,
                    locale: locale,
                  ),
                ),
              ],
            ),
          ),
        ),

        AnimatedSize(
          duration: CoinPouchMotion.resolveDuration(
            context,
            CoinPouchMotion.stateChange,
          ),
          curve: CoinPouchMotion.emphasizedDecel,
          alignment: Alignment.topCenter,
          child: inlineError != null
              ? Padding(
                  padding: const EdgeInsets.only(top: CoinPouchSpacing.xxs),
                  child: Text(
                    inlineError,
                    key: const ValueKey('quick_entry_error_text'),
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),

        AnimatedSize(
          duration: CoinPouchMotion.resolveDuration(
            context,
            CoinPouchMotion.stateChange,
          ),
          curve: CoinPouchMotion.emphasizedDecel,
          alignment: Alignment.topCenter,
          child: _savedFlashText != null
              ? Padding(
                  padding: const EdgeInsets.only(top: CoinPouchSpacing.xxs),
                  child: Container(
                    key: const ValueKey('quick_entry_saved_flash'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: semantic.successContainer,
                      borderRadius: CoinPouchRadius.badgeBorderRadius,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.check_circle_rounded,
                          size: 16,
                          color: semantic.onSuccessContainer,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            _savedFlashText!,
                            style: textTheme.labelMedium?.tabular.copyWith(
                              color: semantic.onSuccessContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );

    // 5-column scrollable category grid with inline expandable sub-category tray
    final categoryGridSection = _CategoryGridWithSubTray(
      categories: categories,
      selectedCategory: _category,
      selectedSubCategory: _subCategory,
      expandedOwner: expandedOwner,
      customSubCategories: customSubsForExpanded,
      isEnglish: isEnglish,
      textScale: textScale,
      disabled: _submitting,
      onCategoryTap: _onCategoryTapped,
      onSubCategoryTap: (sub) {
        CoinPouchHaptics.selection();
        setState(() {
          _subCategory = _subCategory == sub ? '' : sub;
        });
      },
      onAddSubCategoryTap: (cat, existingNames) {
        // ignore: discarded_futures
        _showAddSubCategoryDialog(cat, existingNames);
      },
    );

    // Dedicated note bar + exact 4x4 keypad (NO redundant bottom action bar!)
    final noteAndKeypadBlock = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: CoinPouchSpacing.xs),
        TextField(
          key: const ValueKey('quick_entry_note_field'),
          controller: _noteController,
          focusNode: _noteFocusNode,
          enabled: !_submitting,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _noteFocusNode.unfocus(),
          decoration: InputDecoration(
            hintText: l10n.calcNoteHint,
            isDense: true,
            filled: true,
            fillColor: colorScheme.surfaceContainerLow,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            border: OutlineInputBorder(
              borderRadius: CoinPouchRadius.pillBorderRadius,
              borderSide: BorderSide(color: colorScheme.outlineVariant),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: CoinPouchRadius.pillBorderRadius,
              borderSide: BorderSide(color: colorScheme.outlineVariant),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: CoinPouchRadius.pillBorderRadius,
              borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
            ),
            prefixIcon: const Icon(Icons.edit_note_rounded, size: 20),
            suffixIcon: _noteHasFocus
                ? TextButton(
                    onPressed: () => _noteFocusNode.unfocus(),
                    child: Text(l10n.ledgerCalcDone),
                  )
                : null,
          ),
        ),
        if (!_noteHasFocus) ...<Widget>[
          const SizedBox(height: CoinPouchSpacing.xs),
          RepaintBoundary(
            child: _ArithmeticNumpad(
              allowDecimal: currencyInfo.minorUnits > 0,
              hasPendingOperator: eval.hasPendingOperator,
              isEditing: _isEditing,
              submitting: _submitting,
              onDigit: _onDigitPressed,
              onDecimal: _onDecimalPressed,
              onOperator: _onOperatorPressed,
              onBackspace: _onBackspacePressed,
              onClear: _onClearPressed,
              onSaveAndNext: () {
                // ignore: discarded_futures
                _submit(keepOpen: true);
              },
              onEvaluateOrSave: _onEvaluateOrSavePressed,
            ),
          ),
        ],
      ],
    );

    final useSingleScrollable = screenHeight < 620 || textScale >= 1.65;

    return GlassSurface(
      key: const ValueKey('quick_entry_glass_sheet'),
      variant: GlassSurfaceVariant.sheet,
      borderRadius: CoinPouchRadius.sheetTopBorderRadius,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: screenHeight * 0.92),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                CoinPouchSpacing.md,
                CoinPouchSpacing.xs,
                CoinPouchSpacing.md,
                CoinPouchSpacing.sm,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 4),
                      decoration: BoxDecoration(
                        color: colorScheme.onSurfaceVariant.withValues(alpha: 0.35),
                        borderRadius: CoinPouchRadius.pillBorderRadius,
                      ),
                    ),
                  ),
                  if (useSingleScrollable)
                    Flexible(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            headerBlock,
                            const SizedBox(height: CoinPouchSpacing.xs),
                            categoryGridSection,
                            noteAndKeypadBlock,
                          ],
                        ),
                      ),
                    )
                  else ...<Widget>[
                    headerBlock,
                    const SizedBox(height: CoinPouchSpacing.xs),
                    Flexible(
                      child: SingleChildScrollView(
                        child: categoryGridSection,
                      ),
                    ),
                    noteAndKeypadBlock,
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

class _AddSubCategoryDialog extends StatefulWidget {
  const _AddSubCategoryDialog();

  @override
  State<_AddSubCategoryDialog> createState() => _AddSubCategoryDialogState();
}

class _AddSubCategoryDialogState extends State<_AddSubCategoryDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _controller.text.trim();
    if (trimmed.isNotEmpty) {
      Navigator.of(context).pop(trimmed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.calcAddSubCategoryTitle),
      content: TextField(
        key: const ValueKey('calc_add_sub_category_input'),
        controller: _controller,
        autofocus: true,
        maxLength: 20,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          hintText: l10n.calcAddSubCategoryHint,
          counterText: '',
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(
          key: const ValueKey('calc_add_sub_category_confirm'),
          onPressed: _submit,
          child: Text(l10n.actionSave),
        ),
      ],
    );
  }
}

class _HeaderCompactChip extends StatelessWidget {
  const _HeaderCompactChip({
    super.key,
    this.icon,
    this.leading,
    required this.label,
    required this.onTap,
  }) : assert(icon != null || leading != null);

  final IconData? icon;
  final Widget? leading;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Material(
      color: colorScheme.surfaceContainerLow,
      shape: StadiumBorder(
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              leading ?? Icon(icon, size: 14, color: colorScheme.primary),
              const SizedBox(width: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 110),
                child: Text(
                  label,
                  style: theme.textTheme.labelMedium?.tabular.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(
                Icons.arrow_drop_down_rounded,
                size: 16,
                color: colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactTogglePill extends StatelessWidget {
  const _CompactTogglePill({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.selectedBg,
    required this.selectedFg,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final Color selectedBg;
  final Color selectedFg;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? selectedBg : colorScheme.surfaceContainerLow,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected
                ? selectedFg.withValues(alpha: 0.45)
                : colorScheme.outlineVariant,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  icon,
                  size: 15,
                  color: selected ? selectedFg : colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: selected ? selectedFg : colorScheme.onSurfaceVariant,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryGridWithSubTray extends StatelessWidget {
  const _CategoryGridWithSubTray({
    required this.categories,
    required this.selectedCategory,
    required this.selectedSubCategory,
    required this.expandedOwner,
    required this.customSubCategories,
    required this.isEnglish,
    required this.textScale,
    required this.disabled,
    required this.onCategoryTap,
    required this.onSubCategoryTap,
    required this.onAddSubCategoryTap,
  });

  final List<LedgerCategory> categories;
  final LedgerCategory selectedCategory;
  final String selectedSubCategory;
  final LedgerCategory? expandedOwner;
  final List<CustomSubCategory> customSubCategories;
  final bool isEnglish;
  final double textScale;
  final bool disabled;
  final ValueChanged<LedgerCategory> onCategoryTap;
  final ValueChanged<String> onSubCategoryTap;
  final void Function(LedgerCategory category, Set<String> existingNames)
      onAddSubCategoryTap;

  @override
  Widget build(BuildContext context) {
    const columns = 5;
    final rowCount = (categories.length + columns - 1) ~/ columns;
    final expandedIndex = expandedOwner == null
        ? -1
        : categories.indexOf(expandedOwner!);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (var row = 0; row < rowCount; row++) ...<Widget>[
          _buildCategoryRow(context, row, columns),
          if (expandedOwner != null &&
              expandedIndex >= row * columns &&
              expandedIndex < (row + 1) * columns)
            AnimatedSize(
              duration: CoinPouchMotion.resolveDuration(
                context,
                CoinPouchMotion.stateChange,
              ),
              curve: CoinPouchMotion.emphasizedDecel,
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 4),
                child: _SubCategoryBubbleTray(
                  key: ValueKey('calc_sub_category_tray_${expandedOwner!.dbValue}'),
                  category: expandedOwner!,
                  selectedSubCategory: selectedSubCategory,
                  customSubCategories: customSubCategories,
                  isEnglish: isEnglish,
                  textScale: textScale,
                  disabled: disabled,
                  onSubCategoryTap: onSubCategoryTap,
                  onAddTap: onAddSubCategoryTap,
                ),
              ),
            ),
          if (row < rowCount - 1) const SizedBox(height: 6),
        ],
      ],
    );
  }

  Widget _buildCategoryRow(BuildContext context, int row, int columns) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final start = row * columns;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (var col = 0; col < columns; col++)
          Expanded(
            child: start + col < categories.length
                ? _buildCategoryCell(
                    context,
                    categories[start + col],
                    colorScheme: colorScheme,
                    textTheme: textTheme,
                  )
                : const SizedBox.shrink(),
          ),
      ],
    );
  }

  Widget _buildCategoryCell(
    BuildContext context,
    LedgerCategory cat, {
    required ColorScheme colorScheme,
    required TextTheme textTheme,
  }) {
    final isSelected = cat == selectedCategory;
    final isExpanded = cat == expandedOwner;
    final hasSubs = CategoryCatalog.defaultSubCategoriesFor(cat).isNotEmpty;
    final label = ledgerCategoryLabel(context.l10n, cat);
    final style = ledgerCategoryStyle(context, cat);

    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('ledger_cat_${cat.dbValue}'),
          borderRadius: const BorderRadius.all(
            Radius.circular(CoinPouchRadius.md),
          ),
          onTap: disabled ? null : () => onCategoryTap(cat),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                SizedBox(
                  width: 44,
                  height: 44,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: <Widget>[
                      CategorySquircle.byKey(
                        categoryKey: cat.dbValue,
                        size: CategorySquircleSize.standard,
                        selected: isSelected,
                      ),
                      if (hasSubs)
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            key: ValueKey('ledger_cat_sub_badge_${cat.dbValue}'),
                            width: 15,
                            height: 15,
                            decoration: BoxDecoration(
                              color: isExpanded
                                  ? style.foreground
                                  : colorScheme.surfaceContainerLowest,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isExpanded
                                    ? style.foreground
                                    : colorScheme.outlineVariant,
                                width: 1,
                              ),
                            ),
                            child: Center(
                              child: Icon(
                                isExpanded
                                    ? Icons.arrow_drop_up_rounded
                                    : Icons.arrow_drop_down_rounded,
                                size: 13,
                                color: isExpanded
                                    ? colorScheme.onPrimary
                                    : colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  style: textTheme.labelSmall?.copyWith(
                    color: isSelected
                        ? style.foreground
                        : colorScheme.onSurfaceVariant,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SubCategoryBubbleTray extends StatelessWidget {
  const _SubCategoryBubbleTray({
    super.key,
    required this.category,
    required this.selectedSubCategory,
    required this.customSubCategories,
    required this.isEnglish,
    required this.textScale,
    required this.disabled,
    required this.onSubCategoryTap,
    required this.onAddTap,
  });

  final LedgerCategory category;
  final String selectedSubCategory;
  final List<CustomSubCategory> customSubCategories;
  final bool isEnglish;
  final double textScale;
  final bool disabled;
  final ValueChanged<String> onSubCategoryTap;
  final void Function(LedgerCategory category, Set<String> existingNames)
      onAddTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final style = ledgerCategoryStyle(context, category);
    final isDark = theme.brightness == Brightness.dark;

    final defaults = CategoryCatalog.defaultSubCategoriesFor(category);
    final seen = <String>{...defaults};
    final items = <String>[...defaults];
    for (final custom in customSubCategories) {
      final name = custom.name.trim();
      if (name.isNotEmpty && seen.add(name)) {
        items.add(name);
      }
    }

    // Total slots include trailing "+ 添加" button.
    final totalItems = items.length + 1;
    final cols = textScale >= 1.65 ? 3 : 5;
    final rows = (totalItems + cols - 1) ~/ cols;

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: isDark
            ? colorScheme.surfaceContainerHigh.withValues(alpha: 0.72)
            : Color.alphaBlend(
                style.background.withValues(alpha: 0.35),
                colorScheme.surfaceContainerLow,
              ),
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        border: Border.all(
          color: style.foreground.withValues(alpha: isDark ? 0.28 : 0.22),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (var r = 0; r < rows; r++) ...<Widget>[
            Row(
              children: <Widget>[
                for (var c = 0; c < cols; c++) ...<Widget>[
                  Expanded(
                    child: _buildSlot(
                      context,
                      index: r * cols + c,
                      items: items,
                      existingNames: seen,
                      style: style,
                      addLabel: l10n.calcAddSubCategory,
                    ),
                  ),
                  if (c < cols - 1) const SizedBox(width: 6),
                ],
              ],
            ),
            if (r < rows - 1) const SizedBox(height: 6),
          ],
        ],
      ),
    );
  }

  Widget _buildSlot(
    BuildContext context, {
    required int index,
    required List<String> items,
    required Set<String> existingNames,
    required CategoryStyleToken style,
    required String addLabel,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (index > items.length) {
      return const SizedBox.shrink();
    }

    if (index == items.length) {
      return Semantics(
        button: true,
        label: addLabel,
        child: Material(
          color: colorScheme.surfaceContainerLowest.withValues(alpha: 0.8),
          shape: StadiumBorder(
            side: BorderSide(
              color: colorScheme.outlineVariant,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: const ValueKey('calc_add_sub_category_button'),
            onTap: disabled ? null : () => onAddTap(category, existingNames),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.add_rounded,
                    size: 13,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: 2),
                  Flexible(
                    child: Text(
                      addLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final rawName = items[index];
    final display = CategoryCatalog.localizedSubCategoryLabel(
      rawName,
      isEnglish: isEnglish,
    );
    final isSelected = selectedSubCategory == rawName;

    return Semantics(
      button: true,
      selected: isSelected,
      label: display,
      child: Material(
        color: isSelected
            ? style.foreground
            : colorScheme.surfaceContainerLowest.withValues(alpha: 0.88),
        shape: StadiumBorder(
          side: BorderSide(
            color: isSelected
                ? style.foreground
                : colorScheme.outlineVariant.withValues(alpha: 0.8),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('calc_sub_cat_$rawName'),
          onTap: disabled ? null : () => onSubCategoryTap(rawName),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
            child: Text(
              display,
              style: theme.textTheme.labelSmall?.copyWith(
                color: isSelected
                    ? colorScheme.onPrimary
                    : colorScheme.onSurface,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}

class _TypeSegmentedPill extends StatelessWidget {
  const _TypeSegmentedPill({
    required this.selected,
    required this.onChanged,
    this.compact = false,
  });

  final LedgerTransactionType selected;
  final ValueChanged<LedgerTransactionType> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AnimatedPillToggle<LedgerTransactionType>(
      height: compact ? 36 : 40,
      compact: compact,
      selected: selected,
      onChanged: onChanged,
      options: <AnimatedPillOption<LedgerTransactionType>>[
        AnimatedPillOption<LedgerTransactionType>(
          key: const ValueKey('quick_entry_type_expense'),
          value: LedgerTransactionType.expense,
          label: l10n.ledgerTypeExpense,
        ),
        AnimatedPillOption<LedgerTransactionType>(
          key: const ValueKey('quick_entry_type_income'),
          value: LedgerTransactionType.income,
          label: l10n.ledgerTypeIncome,
        ),
      ],
    );
  }
}

class _InlineClaimProjectSelector extends StatelessWidget {
  const _InlineClaimProjectSelector({
    required this.projects,
    required this.selectedProjectId,
    required this.onSelected,
  });

  final List<ReimbursementProject> projects;
  final String? selectedProjectId;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (projects.isEmpty) {
      return Container(
        key: const ValueKey('quick_entry_claim_project_empty'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLow,
          borderRadius: CoinPouchRadius.cardBorderRadius,
        ),
        child: Text(
          l10n.claimEmptyTitle,
          style: theme.textTheme.bodySmall,
        ),
      );
    }

    return SingleChildScrollView(
      key: const ValueKey('quick_entry_claim_project_picker'),
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          for (var i = 0; i < projects.length; i++) ...<Widget>[
            ChoiceChip(
              key: ValueKey('quick_claim_project_${projects[i].id}'),
              avatar: const Icon(Icons.folder_outlined, size: 15),
              label: Text(projects[i].title),
              selected: selectedProjectId == projects[i].id,
              onSelected: (checked) =>
                  onSelected(checked ? projects[i].id : null),
            ),
            if (i < projects.length - 1)
              const SizedBox(width: CoinPouchSpacing.xs),
          ],
        ],
      ),
    );
  }
}

class _ExpressionReadout extends StatelessWidget {
  const _ExpressionReadout({
    required this.expression,
    required this.eval,
    required this.currencyInfo,
    required this.locale,
  });

  final String expression;
  final ArithmeticEvalResult eval;
  final CurrencyInfo currencyInfo;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    if (expression.isEmpty) {
      return Align(
        alignment: AlignmentDirectional.centerEnd,
        child: MoneyText(
          Money.zero(currencyInfo.code),
          key: const ValueKey('quick_entry_amount_text'),
          style: textTheme.headlineMedium?.tabular.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.end,
          scaleDown: true,
        ),
      );
    }

    if (eval.hasPendingOperator) {
      final resultText = eval.resultMinor != null
          ? '= ${Money(amountMinor: eval.resultMinor!, currencyCode: currencyInfo.code).format(locale: locale)}'
          : '= —';
      final resultColor = eval.isValidPositive
          ? colorScheme.primary
          : colorScheme.error;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Text(
            formatExpressionForDisplay(expression),
            key: const ValueKey('quick_entry_expression_text'),
            style: textTheme.bodyMedium?.tabular.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerEnd,
            child: Text(
              resultText,
              key: const ValueKey('quick_entry_amount_text'),
              style: textTheme.headlineMedium?.tabular.copyWith(
                color: resultColor,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 1,
            ),
          ),
        ],
      );
    }

    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerEnd,
        child: Text(
          '${currencyInfo.symbol} $expression',
          key: const ValueKey('quick_entry_amount_text'),
          style: textTheme.headlineMedium?.tabular.copyWith(
            color: colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
          maxLines: 1,
        ),
      ),
    );
  }
}

class _ArithmeticNumpad extends StatelessWidget {
  const _ArithmeticNumpad({
    required this.allowDecimal,
    required this.hasPendingOperator,
    required this.isEditing,
    required this.submitting,
    required this.onDigit,
    required this.onDecimal,
    required this.onOperator,
    required this.onBackspace,
    required this.onClear,
    required this.onSaveAndNext,
    required this.onEvaluateOrSave,
  });

  final bool allowDecimal;
  final bool hasPendingOperator;
  final bool isEditing;
  final bool submitting;
  final ValueChanged<String> onDigit;
  final VoidCallback onDecimal;
  final ValueChanged<String> onOperator;
  final VoidCallback onBackspace;
  final VoidCallback onClear;
  final VoidCallback onSaveAndNext;
  final VoidCallback onEvaluateOrSave;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final heroTokens = theme.heroTokens;
    const gap = 6.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // Row 1: 7 | 8 | 9 | ⌫ (tap=backspace, long-press=clear)
        Row(
          children: <Widget>[
            _digitKey(context, '7', heroTokens.cardSurface, colorScheme.onSurface),
            const SizedBox(width: gap),
            _digitKey(context, '8', heroTokens.cardSurface, colorScheme.onSurface),
            const SizedBox(width: gap),
            _digitKey(context, '9', heroTokens.cardSurface, colorScheme.onSurface),
            const SizedBox(width: gap),
            _NumpadKey(
              key: const ValueKey('calc_key_backspace'),
              semanticLabel: l10n.ledgerCalcBackspace,
              backgroundColor: colorScheme.surfaceContainerHigh,
              foregroundColor: colorScheme.onSurface,
              onTap: submitting ? null : onBackspace,
              onLongPress: submitting ? null : onClear,
              child: const Icon(Icons.backspace_outlined, size: 20),
            ),
          ],
        ),
        const SizedBox(height: gap),
        // Row 2: 4 | 5 | 6 | -
        Row(
          children: <Widget>[
            _digitKey(context, '4', heroTokens.cardSurface, colorScheme.onSurface),
            const SizedBox(width: gap),
            _digitKey(context, '5', heroTokens.cardSurface, colorScheme.onSurface),
            const SizedBox(width: gap),
            _digitKey(context, '6', heroTokens.cardSurface, colorScheme.onSurface),
            const SizedBox(width: gap),
            _NumpadKey(
              key: const ValueKey('calc_key_minus'),
              semanticLabel: '-',
              backgroundColor: colorScheme.primaryContainer,
              foregroundColor: colorScheme.onPrimaryContainer,
              onTap: submitting ? null : () => onOperator('-'),
              child: const Text('-'),
            ),
          ],
        ),
        const SizedBox(height: gap),
        // Row 3: 1 | 2 | 3 | +
        Row(
          children: <Widget>[
            _digitKey(context, '1', heroTokens.cardSurface, colorScheme.onSurface),
            const SizedBox(width: gap),
            _digitKey(context, '2', heroTokens.cardSurface, colorScheme.onSurface),
            const SizedBox(width: gap),
            _digitKey(context, '3', heroTokens.cardSurface, colorScheme.onSurface),
            const SizedBox(width: gap),
            _NumpadKey(
              key: const ValueKey('calc_key_plus'),
              semanticLabel: '+',
              backgroundColor: colorScheme.primaryContainer,
              foregroundColor: colorScheme.onPrimaryContainer,
              onTap: submitting ? null : () => onOperator('+'),
              child: const Text('+'),
            ),
          ],
        ),
        const SizedBox(height: gap),
        // Row 4: 再记一笔 | 0 | . | 保存 (or = when pending operator)
        Row(
          children: <Widget>[
            _NumpadKey(
              key: const ValueKey('quick_entry_save_and_next'),
              semanticLabel: l10n.calcSaveAndNext,
              backgroundColor: colorScheme.surfaceContainerHigh,
              foregroundColor: colorScheme.onSurface,
              dimmed: isEditing,
              onTap: (submitting || isEditing) ? null : onSaveAndNext,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  l10n.calcSaveAndNext,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(width: gap),
            _digitKey(context, '0', heroTokens.cardSurface, colorScheme.onSurface),
            const SizedBox(width: gap),
            _NumpadKey(
              key: const ValueKey('calc_key_dot'),
              semanticLabel: '.',
              backgroundColor: heroTokens.cardSurface,
              foregroundColor: colorScheme.onSurface,
              dimmed: !allowDecimal,
              onTap: (submitting || !allowDecimal) ? null : onDecimal,
              child: const Text('.'),
            ),
            const SizedBox(width: gap),
            _NumpadKey(
              key: ValueKey(
                hasPendingOperator ? 'calc_key_confirm' : 'quick_entry_save',
              ),
              semanticLabel: hasPendingOperator
                  ? l10n.ledgerCalcEvaluate
                  : l10n.calcSave,
              backgroundColor: hasPendingOperator
                  ? colorScheme.secondaryContainer
                  : colorScheme.primary,
              foregroundColor: hasPendingOperator
                  ? colorScheme.onSecondaryContainer
                  : colorScheme.onPrimary,
              onTap: submitting ? null : onEvaluateOrSave,
              child: submitting
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colorScheme.onPrimary,
                      ),
                    )
                  : hasPendingOperator
                  ? const Text('=')
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        l10n.calcSave,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: colorScheme.onPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _digitKey(
    BuildContext context,
    String digit,
    Color bg,
    Color fg,
  ) {
    return _NumpadKey(
      key: ValueKey('calc_key_$digit'),
      semanticLabel: digit,
      backgroundColor: bg,
      foregroundColor: fg,
      onTap: submitting ? null : () => onDigit(digit),
      child: Text(digit),
    );
  }
}

class _NumpadKey extends StatelessWidget {
  const _NumpadKey({
    super.key,
    required this.semanticLabel,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.dimmed = false,
  });

  final String semanticLabel;
  final Color backgroundColor;
  final Color foregroundColor;
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final borderColor = theme.colorScheme.outlineVariant;
    const radius = BorderRadius.all(Radius.circular(CoinPouchRadius.numpadKey));

    return Expanded(
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: semanticLabel,
        child: TactilePressScale(
          pressedScale: 0.93,
          duration: const Duration(milliseconds: 75),
          enabled: onTap != null && !dimmed,
          child: Opacity(
            opacity: dimmed ? 0.35 : 1.0,
            child: Material(
              color: backgroundColor,
              shape: RoundedRectangleBorder(
                borderRadius: radius,
                side: BorderSide(color: borderColor),
              ),
              child: InkWell(
                onTap: onTap,
                onLongPress: onLongPress,
                borderRadius: radius,
                child: Container(
                  height: 48,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: DefaultTextStyle.merge(
                    style: (theme.textTheme.titleLarge ?? const TextStyle(fontSize: 18))
                        .tabular
                        .copyWith(
                          color: foregroundColor,
                          fontWeight: FontWeight.w600,
                        ),
                    child: IconTheme.merge(
                      data: IconThemeData(color: foregroundColor),
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
