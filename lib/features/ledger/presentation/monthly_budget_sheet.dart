import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/l10n_extensions.dart';
import '../../../app/theme/leakguard_theme.dart';
import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/widgets.dart';
import '../../subscriptions/domain/renewal_scheduler.dart';
import '../data/ledger_providers.dart';
import 'ledger_ui_helpers.dart';

/// Opens a modal bottom sheet to configure, update, or remove the overall
/// monthly spending budget for [yearMonth] (`'YYYY-MM'`) strictly via integer
/// [Money.tryParse] and [ledgerRepositoryProvider].
Future<MonthlyBudget?> showMonthlyBudgetSheet(
  BuildContext context, {
  required String yearMonth,
  required String currencyCode,
  Money? currentBudget,
  bool initialExcludeReimbursable = true,
  DateTime? referenceTodayUtc,
  Money? currentMonthEffectiveSpent,
}) {
  final enterDuration = LeakGuardMotion.resolveDuration(
    context,
    LeakGuardMotion.sheetEnter,
  );
  final exitDuration = LeakGuardMotion.resolveDuration(
    context,
    LeakGuardMotion.sheetExit,
  );
  return showModalBottomSheet<MonthlyBudget?>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    showDragHandle: false,
    sheetAnimationStyle: AnimationStyle(
      duration: enterDuration,
      reverseDuration: exitDuration,
      curve: LeakGuardMotion.emphasizedDecel,
    ),
    constraints: const BoxConstraints(
      maxWidth: LeakGuardBreakpoints.tabletSheetMaxWidth,
    ),
    builder: (sheetContext) => MonthlyBudgetSheet(
      yearMonth: yearMonth,
      currencyCode: currencyCode,
      currentBudget: currentBudget,
      initialExcludeReimbursable: initialExcludeReimbursable,
      referenceTodayUtc: referenceTodayUtc,
      currentMonthEffectiveSpent: currentMonthEffectiveSpent,
    ),
  );
}

/// Modal bottom sheet body for creating, editing, or clearing a monthly budget.
class MonthlyBudgetSheet extends ConsumerStatefulWidget {
  const MonthlyBudgetSheet({
    super.key,
    required this.yearMonth,
    required this.currencyCode,
    this.currentBudget,
    this.initialExcludeReimbursable = true,
    this.referenceTodayUtc,
    this.currentMonthEffectiveSpent,
  });

  final String yearMonth;
  final String currencyCode;
  final Money? currentBudget;
  final bool initialExcludeReimbursable;
  final DateTime? referenceTodayUtc;
  final Money? currentMonthEffectiveSpent;

  @override
  ConsumerState<MonthlyBudgetSheet> createState() => _MonthlyBudgetSheetState();
}

class _MonthlyBudgetSheetState extends ConsumerState<MonthlyBudgetSheet> {
  late final TextEditingController _amountController;
  late final String _currencyCode;
  late bool _excludeReimbursable;
  bool _submitting = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _currencyCode = CurrencyRegistry.of(widget.currencyCode).code;
    _excludeReimbursable = widget.initialExcludeReimbursable;
    _amountController = TextEditingController(
      text: widget.currentBudget != null && widget.currentBudget!.isPositive
          ? widget.currentBudget!.toDecimalString()
          : '',
    );
    _amountController.addListener(_handleAmountChanged);
  }

  @override
  void dispose() {
    _amountController
      ..removeListener(_handleAmountChanged)
      ..dispose();
    super.dispose();
  }

  void _handleAmountChanged() {
    if (!mounted) {
      return;
    }
    setState(() {
      if (_errorText != null) {
        _errorText = null;
      }
    });
  }

  ({int year, int month}) _parseYearMonth() {
    final parts = widget.yearMonth.split('-');
    if (parts.length == 2) {
      final y = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (y != null && m != null && m >= 1 && m <= 12) {
        return (year: y, month: m);
      }
    }
    final now = ref.read(ledgerClockProvider)().toUtc();
    return (year: now.year, month: now.month);
  }

  int _remainingDaysInTargetMonth() {
    final target = _parseYearMonth();
    final today = toUtcCalendarDate(
      (widget.referenceTodayUtc ?? ref.read(ledgerClockProvider)()).toUtc(),
    );
    const scheduler = DefaultRenewalScheduler();
    final totalDays = scheduler.daysInMonth(target.year, target.month);
    if (target.year < today.year ||
        (target.year == today.year && target.month < today.month)) {
      return 0;
    }
    if (target.year == today.year && target.month == today.month) {
      return totalDays - today.day + 1;
    }
    return totalDays;
  }

  Money? _parsedPositiveBudget() {
    final raw = _amountController.text.trim();
    if (raw.isEmpty) {
      return null;
    }
    final parsed = Money.tryParse(raw, currencyCode: _currencyCode);
    if (parsed == null || !parsed.isPositive) {
      return null;
    }
    return parsed;
  }

  void _applyPreset(Money preset) {
    LeakGuardHaptics.selection();
    final text = preset.toDecimalString();
    _amountController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  Future<void> _save() async {
    if (_submitting) {
      return;
    }
    final l10n = context.l10n;
    final parsed = _parsedPositiveBudget();
    if (parsed == null) {
      unawaited(LeakGuardHaptics.error());
      setState(() {
        _errorText = l10n.ledgerCalcErrorPositive;
      });
      return;
    }

    setState(() {
      _submitting = true;
      _errorText = null;
    });

    try {
      final repo = ref.read(ledgerRepositoryProvider);
      final saved = await repo.upsertMonthlyBudget(
        yearMonth: widget.yearMonth,
        budget: parsed,
        excludeReimbursable: _excludeReimbursable,
      );
      unawaited(LeakGuardHaptics.confirm());
      if (mounted) {
        Navigator.of(context).pop(saved);
      }
    } catch (_) {
      unawaited(LeakGuardHaptics.error());
      if (mounted) {
        setState(() {
          _submitting = false;
          _errorText = l10n.errorUnexpected;
        });
      }
    }
  }

  Future<void> _clearBudget() async {
    if (_submitting) {
      return;
    }
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    try {
      await ref.read(ledgerRepositoryProvider).deleteMonthlyBudget(widget.yearMonth);
      if (mounted) {
        Navigator.of(context).pop(null);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _errorText = context.l10n.errorUnexpected;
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
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
    final currencyInfo = CurrencyRegistry.of(_currencyCode);
    final target = _parseYearMonth();
    final presets = ledgerBudgetPresets(_currencyCode);

    final parsedBudget = _parsedPositiveBudget();
    final remainingDays = _remainingDaysInTargetMonth();
    Money? previewDailySafe;
    if (parsedBudget != null && remainingDays > 0) {
      final spentMinor =
          (widget.currentMonthEffectiveSpent != null &&
              widget.currentMonthEffectiveSpent!.currencyCode == _currencyCode)
          ? widget.currentMonthEffectiveSpent!.amountMinor
          : 0;
      final remainingMinor = parsedBudget.amountMinor - spentMinor;
      previewDailySafe = remainingMinor > 0
          ? Money(
              amountMinor: remainingMinor ~/ remainingDays,
              currencyCode: _currencyCode,
            )
          : Money.zero(_currencyCode);
    }

    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return GlassSurface(
      key: const ValueKey('monthly_budget_glass_sheet'),
      variant: GlassSurfaceVariant.sheet,
      borderRadius: LeakGuardRadius.sheetTopBorderRadius,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              LeakGuardSpacing.lg,
              LeakGuardSpacing.xs,
              LeakGuardSpacing.lg,
              LeakGuardSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: LeakGuardSpacing.sm),
                    decoration: BoxDecoration(
                      color: colorScheme.onSurfaceVariant.withValues(alpha: 0.35),
                      borderRadius: LeakGuardRadius.pillBorderRadius,
                    ),
                  ),
                ),
                Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                const CategorySquircle.byKey(
                  categoryKey: 'salary',
                  iconOverride: Icons.savings_rounded,
                  size: CategorySquircleSize.standard,
                ),
                const SizedBox(width: LeakGuardSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        l10n.budgetSheetTitle,
                        style: textTheme.headlineSmall,
                      ),
                      Text(
                        formatLedgerYearMonth(context, target.year, target.month),
                        style: textTheme.labelMedium?.tabular.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: l10n.actionClose,
                  onPressed: _submitting ? null : () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: LeakGuardSpacing.xs),
            Text(
              l10n.budgetSheetSubtitle,
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: LeakGuardSpacing.md),
            TextField(
              key: const ValueKey('monthly_budget_amount_field'),
              controller: _amountController,
              enabled: !_submitting,
              keyboardType: TextInputType.numberWithOptions(
                decimal: currencyInfo.minorUnits > 0,
              ),
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
              style: textTheme.headlineMedium?.tabular,
              decoration: InputDecoration(
                labelText: l10n.budgetAmountLabel,
                prefixText: '${currencyInfo.symbol} ',
                suffixText: currencyInfo.code,
                errorText: _errorText,
              ),
            ),
            const SizedBox(height: LeakGuardSpacing.md),
            Text(
              l10n.budgetPresetsLabel,
              style: textTheme.labelLarge,
            ),
            const SizedBox(height: LeakGuardSpacing.xs),
            Wrap(
              spacing: LeakGuardSpacing.xs,
              runSpacing: LeakGuardSpacing.xs,
              children: presets.map((preset) {
                final isMatched = parsedBudget == preset;
                return ChoiceChip(
                  key: ValueKey('budget_preset_${preset.amountMinor}'),
                  label: Text(
                    preset.format(locale: locale),
                    style: textTheme.labelLarge?.tabular,
                  ),
                  selected: isMatched,
                  onSelected: _submitting ? null : (_) => _applyPreset(preset),
                );
              }).toList(growable: false),
            ),
            const SizedBox(height: LeakGuardSpacing.md),
            ElevatedSurfaceCard(
              padding: const EdgeInsets.symmetric(
                horizontal: LeakGuardSpacing.sm,
                vertical: LeakGuardSpacing.xxs,
              ),
              shadows: const <BoxShadow>[],
              backgroundColor: colorScheme.surfaceContainerLow,
              child: Material(
                type: MaterialType.transparency,
                child: SwitchListTile.adaptive(
                  key: const ValueKey('monthly_budget_exclude_reimb_switch'),
                  contentPadding: EdgeInsets.zero,
                  value: _excludeReimbursable,
                  onChanged: _submitting
                      ? null
                      : (value) {
                          LeakGuardHaptics.selection();
                          setState(() => _excludeReimbursable = value);
                        },
                  title: Text(
                    l10n.budgetExcludeReimbursable,
                    style: textTheme.titleSmall,
                  ),
                ),
              ),
            ),
            if (previewDailySafe != null) ...<Widget>[
              const SizedBox(height: LeakGuardSpacing.sm),
              Container(
                key: const ValueKey('monthly_budget_safe_preview'),
                padding: const EdgeInsets.symmetric(
                  horizontal: LeakGuardSpacing.sm,
                  vertical: LeakGuardSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: semantic.successContainer,
                  borderRadius: LeakGuardRadius.cardBorderRadius,
                  border: Border.all(
                    color: semantic.successBorder.withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    ExcludeSemantics(
                      child: Icon(
                        Icons.verified_rounded,
                        size: 18,
                        color: semantic.onSuccessContainer,
                      ),
                    ),
                    const SizedBox(width: LeakGuardSpacing.xs),
                    Expanded(
                      child: Text(
                        l10n.budgetDailySafePreview(
                          remainingDays,
                          previewDailySafe.format(locale: locale),
                        ),
                        style: textTheme.labelLarge?.tabular.copyWith(
                          color: semantic.onSuccessContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: LeakGuardSpacing.lg),
            Row(
              children: <Widget>[
                if (widget.currentBudget != null) ...<Widget>[
                  Expanded(
                    flex: 2,
                    child: OutlinedButton(
                      key: const ValueKey('monthly_budget_clear_button'),
                      onPressed: _submitting ? null : _clearBudget,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colorScheme.error,
                        side: BorderSide(
                          color: colorScheme.error.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Text(
                        l10n.budgetClearAction,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: LeakGuardSpacing.xs),
                ],
                Expanded(
                  flex: 3,
                  child: FilledButton(
                    key: const ValueKey('monthly_budget_save_button'),
                    onPressed: _submitting ? null : _save,
                    child: _submitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(l10n.actionSave),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
        ),
      ),
    );
  }
}
