import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/l10n_extensions.dart';
import '../../../app/theme/coinpouch_theme.dart';
import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/widgets.dart';
import '../../claims/presentation/claims_ui_helpers.dart';
import '../../settings/presentation/settings_providers.dart';
import '../settlements.dart';
import 'settlement_payment_sheet.dart';

/// Opens a frosted Liquid Glass 1-step sheet to create or edit a
/// [SettlementRecord] (reimbursement, lend, or borrow) tracked strictly outside
/// daily personal bookkeeping (`ledger_transactions`).
///
/// Returns the persisted [SettlementRecord] on save, or `null` if dismissed.
Future<SettlementRecord?> showQuickSettlementSheet(
  BuildContext context, {
  SettlementRecord? editing,
  SettlementKind initialKind = SettlementKind.reimburse,
}) {
  final enterDuration = CoinPouchMotion.resolveDuration(
    context,
    CoinPouchMotion.sheetEnter,
  );
  final exitDuration = CoinPouchMotion.resolveDuration(
    context,
    CoinPouchMotion.sheetExit,
  );
  return showModalBottomSheet<SettlementRecord>(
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
    builder: (sheetContext) {
      return QuickSettlementSheet(
        editing: editing,
        initialKind: editing?.kind ?? initialKind,
      );
    },
  );
}

/// Content widget for [showQuickSettlementSheet], cleanly testable standalone
/// or hosted inside a modal bottom sheet.
class QuickSettlementSheet extends ConsumerStatefulWidget {
  const QuickSettlementSheet({
    super.key,
    this.editing,
    this.initialKind = SettlementKind.reimburse,
  });

  final SettlementRecord? editing;
  final SettlementKind initialKind;

  @override
  ConsumerState<QuickSettlementSheet> createState() =>
      _QuickSettlementSheetState();
}

class _QuickSettlementSheetState extends ConsumerState<QuickSettlementSheet> {
  late SettlementKind _kind;
  late String _currency;
  late DateTime _occurredAtUtc;
  DateTime? _dueAtUtc;
  late final TextEditingController _amountController;
  late final TextEditingController _titleController;
  late final TextEditingController _counterpartyController;
  late final TextEditingController _notesController;

  String? _amountError;
  String? _titleError;
  bool _saving = false;

  bool get _isEditing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    final editing = widget.editing;
    _kind = editing?.kind ?? widget.initialKind;
    _currency = _resolveInitialCurrency(editing);
    _occurredAtUtc = editing != null
        ? toUtcCalendarDate(editing.occurredAtUtc)
        : toUtcCalendarDate(ref.read(settlementClockProvider)());
    _dueAtUtc = editing?.dueAtUtc != null
        ? toUtcCalendarDate(editing!.dueAtUtc!)
        : null;
    _amountController = TextEditingController(
      text: editing != null ? editing.amount.toDecimalString() : '',
    );
    _titleController = TextEditingController(text: editing?.title ?? '');
    _counterpartyController = TextEditingController(
      text: editing?.counterparty ?? '',
    );
    _notesController = TextEditingController(text: editing?.notes ?? '');
  }

  String _resolveInitialCurrency(SettlementRecord? editing) {
    if (editing != null) {
      return CurrencyRegistry.tryOf(editing.amount.currencyCode)?.code ?? 'CNY';
    }
    try {
      final preferred = ref.read(defaultBaseCurrencyProvider);
      return CurrencyRegistry.tryOf(preferred)?.code ?? 'CNY';
    } catch (_) {
      return 'CNY';
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _titleController.dispose();
    _counterpartyController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final initialLocal = DateTime(
      _occurredAtUtc.year,
      _occurredAtUtc.month,
      _occurredAtUtc.day,
    );
    final picked = await showDatePicker(
      context: context,
      initialDate: initialLocal,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      unawaited(CoinPouchHaptics.selection());
      setState(() {
        _occurredAtUtc = toUtcCalendarDate(
          DateTime.utc(picked.year, picked.month, picked.day),
        );
      });
    }
  }

  DateTime _dueDateOffsetTargetUtc(int days) {
    final nowLocal = ref.read(settlementClockProvider)().toLocal();
    final targetLocal = DateTime(
      nowLocal.year,
      nowLocal.month,
      nowLocal.day + days,
    );
    return toUtcCalendarDate(
      DateTime.utc(targetLocal.year, targetLocal.month, targetLocal.day),
    );
  }

  void _setDueDateOffsetDays(int days) {
    unawaited(CoinPouchHaptics.selection());
    setState(() {
      _dueAtUtc = _dueDateOffsetTargetUtc(days);
    });
  }

  Future<void> _pickDueDate() async {
    final nowLocal = ref.read(settlementClockProvider)().toLocal();
    final initialLocal = _dueAtUtc != null
        ? DateTime(_dueAtUtc!.year, _dueAtUtc!.month, _dueAtUtc!.day)
        : DateTime(nowLocal.year, nowLocal.month, nowLocal.day + 7);
    final picked = await showDatePicker(
      context: context,
      initialDate: initialLocal,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      unawaited(CoinPouchHaptics.selection());
      setState(() {
        _dueAtUtc = toUtcCalendarDate(
          DateTime.utc(picked.year, picked.month, picked.day),
        );
      });
    }
  }

  void _clearDueDate() {
    unawaited(CoinPouchHaptics.selection());
    setState(() => _dueAtUtc = null);
  }

  Future<void> _save() async {
    if (_saving) {
      return;
    }
    final l10n = context.l10n;
    final rawAmount = _amountController.text.trim();
    final parsedMoney = Money.tryParse(
      rawAmount,
      currencyCode: _currency,
      allowTruncatingZeroFraction: true,
    );
    final title = _titleController.text.trim();

    String? amountErr;
    String? titleErr;
    if (parsedMoney == null || !parsedMoney.isPositive) {
      amountErr = l10n.errorAmountRequired;
    }
    if (title.isEmpty) {
      titleErr = l10n.errorNameRequired;
    }

    if (amountErr != null || titleErr != null) {
      unawaited(CoinPouchHaptics.error());
      setState(() {
        _amountError = amountErr;
        _titleError = titleErr;
      });
      return;
    }

    setState(() {
      _saving = true;
      _amountError = null;
      _titleError = null;
    });

    try {
      final repo = ref.read(settlementRepositoryProvider);
      final counterparty = _counterpartyController.text.trim();
      final notes = _notesController.text.trim();
      final SettlementRecord saved;
      final existing = widget.editing;

      if (existing != null) {
        saved = await repo.update(
          existing.copyWith(
            kind: _kind,
            title: title,
            counterparty: counterparty,
            amount: parsedMoney,
            occurredAtUtc: _occurredAtUtc,
            dueAtUtc: _dueAtUtc,
            notes: notes,
          ),
        );
      } else {
        saved = await repo.add(
          SettlementDraft(
            kind: _kind,
            title: title,
            counterparty: counterparty,
            amount: parsedMoney!,
            occurredAtUtc: _occurredAtUtc,
            dueAtUtc: _dueAtUtc,
            notes: notes,
          ),
        );
      }

      unawaited(CoinPouchHaptics.confirm());
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop<SettlementRecord>(saved);
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _saving = false);
      showCoinPouchSnackBar(context, message: l10n.errorUnexpected);
    }
  }

  Color _accentForKind(BuildContext context, SettlementKind kind) {
    final theme = Theme.of(context);
    final semantic = theme.semanticColors;
    return switch (kind) {
      SettlementKind.reimburse => theme.colorScheme.primary,
      SettlementKind.lend => semantic.success,
      SettlementKind.borrow => semantic.warning,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final locale = Localizations.maybeLocaleOf(context) ?? const Locale('zh');
    final currencyInfo = CurrencyRegistry.of(_currency);
    final accentColor = _accentForKind(context, _kind);
    final isLargeText = MediaQuery.textScalerOf(context).scale(16) >= 24;

    final amountField = TextField(
      key: const ValueKey('settlement_amount_field'),
      controller: _amountController,
      autofocus: !_isEditing,
      keyboardType: TextInputType.numberWithOptions(
        decimal: currencyInfo.minorUnits > 0,
      ),
      inputFormatters: <TextInputFormatter>[
        FilteringTextInputFormatter.allow(
          currencyInfo.minorUnits > 0 ? RegExp(r'[\d.,]') : RegExp(r'[\d,]'),
        ),
      ],
      style: CoinPouchTypography.ledgerMoney(
        context,
        color: colorScheme.onSurface,
      ).copyWith(fontSize: 22),
      decoration: InputDecoration(
        labelText: l10n.settlementAmountLabel,
        prefixText: '${currencyInfo.symbol} ',
        prefixStyle: CoinPouchTypography.ledgerMoney(
          context,
          color: accentColor,
        ).copyWith(fontSize: 20),
        errorText: _amountError,
      ),
      onChanged: (_) {
        if (_amountError != null) {
          setState(() => _amountError = null);
        }
      },
    );

    final currencySelector = PopupMenuButton<String>(
      key: const ValueKey('settlement_currency_pill'),
      tooltip: l10n.claimBaseCurrencyLabel,
      initialValue: _currency,
      onSelected: (selectedCode) {
        CoinPouchHaptics.selection();
        setState(() {
          _currency = selectedCode;
          _amountError = null;
        });
      },
      itemBuilder: (menuContext) => [
        for (final info in CurrencyRegistry.all.values)
          PopupMenuItem<String>(
            value: info.code,
            child: Text(
              formatCurrencyOption(info, locale),
              style: theme.textTheme.bodyMedium?.tabular,
            ),
          ),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: CoinPouchSpacing.minTouchTarget,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: CoinPouchSpacing.sm,
            vertical: CoinPouchSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerLow,
            borderRadius: CoinPouchRadius.cardBorderRadius,
            border: Border.all(
              color: accentColor.withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${currencyInfo.code} ${currencyInfo.symbol}',
                style: theme.textTheme.labelLarge?.tabular.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.arrow_drop_down_rounded,
                size: 18,
                color: colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );

    return GlassSurface(
      key: const ValueKey('quick_settlement_glass_sheet'),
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
                          _isEditing
                              ? l10n.settlementEditTitle
                              : l10n.settlementNewTitle,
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
                  const SizedBox(height: CoinPouchSpacing.xs),
                  AnimatedPillToggle<SettlementKind>(
                    key: const ValueKey('settlement_kind_toggle'),
                    selected: _kind,
                    height: isLargeText ? 48 : 42,
                    compact: isLargeText,
                    options: <AnimatedPillOption<SettlementKind>>[
                      AnimatedPillOption<SettlementKind>(
                        key: const ValueKey('settlement_kind_reimburse'),
                        value: SettlementKind.reimburse,
                        label: l10n.settlementKindReimburse,
                        icon: isLargeText ? null : Icons.receipt_long_rounded,
                      ),
                      AnimatedPillOption<SettlementKind>(
                        key: const ValueKey('settlement_kind_lend'),
                        value: SettlementKind.lend,
                        label: l10n.settlementKindLend,
                        icon: isLargeText ? null : Icons.call_made_rounded,
                      ),
                      AnimatedPillOption<SettlementKind>(
                        key: const ValueKey('settlement_kind_borrow'),
                        value: SettlementKind.borrow,
                        label: l10n.settlementKindBorrow,
                        icon: isLargeText ? null : Icons.call_received_rounded,
                      ),
                    ],
                    onChanged: (next) => setState(() => _kind = next),
                  ),
                  const SizedBox(height: CoinPouchSpacing.md),
                  if (isLargeText) ...[
                    amountField,
                    const SizedBox(height: CoinPouchSpacing.xs),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: currencySelector,
                    ),
                  ] else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: amountField),
                        const SizedBox(width: CoinPouchSpacing.xs),
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: currencySelector,
                        ),
                      ],
                    ),
                  const SizedBox(height: CoinPouchSpacing.sm),
                  TextField(
                    key: const ValueKey('settlement_title_field'),
                    controller: _titleController,
                    textInputAction: TextInputAction.next,
                    inputFormatters: <TextInputFormatter>[
                      LengthLimitingTextInputFormatter(120),
                    ],
                    decoration: InputDecoration(
                      labelText: l10n.settlementTitleLabel,
                      hintText: l10n.settlementTitleHint,
                      errorText: _titleError,
                    ),
                    onChanged: (_) {
                      if (_titleError != null) {
                        setState(() => _titleError = null);
                      }
                    },
                  ),
                  const SizedBox(height: CoinPouchSpacing.sm),
                  TextField(
                    key: const ValueKey('settlement_counterparty_field'),
                    controller: _counterpartyController,
                    textInputAction: TextInputAction.next,
                    inputFormatters: <TextInputFormatter>[
                      LengthLimitingTextInputFormatter(80),
                    ],
                    decoration: InputDecoration(
                      labelText: l10n.settlementCounterpartyLabel,
                      hintText: l10n.settlementCounterpartyHint,
                      prefixIcon: const Icon(Icons.person_outline_rounded),
                    ),
                  ),
                  const SizedBox(height: CoinPouchSpacing.sm),
                  Wrap(
                    spacing: CoinPouchSpacing.xs,
                    runSpacing: CoinPouchSpacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ActionChip(
                        key: const ValueKey('settlement_date_pill'),
                        avatar: Icon(
                          Icons.calendar_today_rounded,
                          size: 16,
                          color: accentColor,
                        ),
                        label: Text(
                          '${l10n.settlementDateLabel}: ${formatIsoDate(_occurredAtUtc)}',
                          style: theme.textTheme.labelLarge?.tabular,
                        ),
                        onPressed: _pickDate,
                      ),
                      StatusBadge(
                        key: const ValueKey('settlement_excluded_pill'),
                        label: l10n.settlementExcludedHint,
                        icon: Icons.info_outline_rounded,
                        tone: StatusBadgeTone.neutral,
                        compact: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: CoinPouchSpacing.sm),
                  Text(
                    l10n.settlementDueDateLabel,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: CoinPouchSpacing.xxs),
                  Builder(
                    builder: (context) {
                      final isZh = locale.languageCode == 'zh';
                      final plus7Target = _dueDateOffsetTargetUtc(7);
                      final plus15Target = _dueDateOffsetTargetUtc(15);
                      final isPlus7 = _dueAtUtc == plus7Target;
                      final isPlus15 = _dueAtUtc == plus15Target;
                      return Wrap(
                        spacing: CoinPouchSpacing.xs,
                        runSpacing: CoinPouchSpacing.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ChoiceChip(
                            key: const ValueKey('settlement_due_date_plus_7'),
                            label: Text(
                              isZh ? '+7天' : '+7d',
                              style: theme.textTheme.labelLarge?.tabular,
                            ),
                            selected: isPlus7,
                            onSelected: (_) => _setDueDateOffsetDays(7),
                          ),
                          ChoiceChip(
                            key: const ValueKey('settlement_due_date_plus_15'),
                            label: Text(
                              isZh ? '+15天' : '+15d',
                              style: theme.textTheme.labelLarge?.tabular,
                            ),
                            selected: isPlus15,
                            onSelected: (_) => _setDueDateOffsetDays(15),
                          ),
                          ActionChip(
                            key: const ValueKey('settlement_due_date_picker'),
                            avatar: Icon(
                              Icons.event_rounded,
                              size: 16,
                              color: accentColor,
                            ),
                            label: Text(
                              _dueAtUtc != null
                                  ? formatIsoDate(_dueAtUtc!)
                                  : l10n.settlementDateLabel,
                              style: theme.textTheme.labelLarge?.tabular,
                            ),
                            onPressed: _pickDueDate,
                          ),
                          if (_dueAtUtc != null)
                            ActionChip(
                              key: const ValueKey('settlement_due_date_clear'),
                              avatar: Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: colorScheme.onSurfaceVariant,
                              ),
                              label: Text(
                                l10n.settlementDueDateClear,
                                style: theme.textTheme.labelMedium,
                              ),
                              onPressed: _clearDueDate,
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: CoinPouchSpacing.sm),
                  TextField(
                    key: const ValueKey('settlement_notes_field'),
                    controller: _notesController,
                    maxLines: 2,
                    textInputAction: TextInputAction.done,
                    inputFormatters: <TextInputFormatter>[
                      LengthLimitingTextInputFormatter(500),
                    ],
                    decoration: InputDecoration(
                      labelText: l10n.settlementNotesLabel,
                    ),
                  ),
                  if (_isEditing) ...[
                    const SizedBox(height: CoinPouchSpacing.md),
                    OutlinedButton.icon(
                      key: const ValueKey(
                        'settlement_open_payment_sheet_button',
                      ),
                      onPressed: _saving
                          ? null
                          : () async {
                              final navigator = Navigator.of(context);
                              final updated = await showSettlementPaymentSheet(
                                context,
                                record: widget.editing!,
                              );
                              if (updated != null &&
                                  mounted &&
                                  navigator.canPop()) {
                                navigator.pop<SettlementRecord>(updated);
                              }
                            },
                      icon: const Icon(Icons.payments_outlined, size: 18),
                      label: Text(
                        switch (_kind) {
                          SettlementKind.borrow =>
                            l10n.settlementRecordRepayment,
                          SettlementKind.lend =>
                            l10n.settlementRecordCollection,
                          SettlementKind.reimburse =>
                            l10n.settlementPartialAction,
                        },
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                  const SizedBox(height: CoinPouchSpacing.sm),
                  FilledButton.icon(
                    key: const ValueKey('settlement_save_button'),
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check_rounded),
                    label: Text(l10n.actionSave),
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
