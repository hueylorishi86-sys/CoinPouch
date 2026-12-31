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
import '../settlements.dart';

/// Opens a translucent Liquid Glass modal bottom sheet for recording partial
/// repayments/collections, directly adjusting total/settled amounts, and
/// inspecting or reverting individual payment history entries.
///
/// Returns the latest persisted [SettlementRecord] when an update is saved,
/// or `null` if dismissed.
Future<SettlementRecord?> showSettlementPaymentSheet(
  BuildContext context, {
  required SettlementRecord record,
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
      return SettlementPaymentSheet(record: record);
    },
  );
}

enum _PaymentSheetTab { partial, adjust }

/// Content widget for [showSettlementPaymentSheet], cleanly testable standalone
/// or hosted inside a modal bottom sheet.
class SettlementPaymentSheet extends ConsumerStatefulWidget {
  const SettlementPaymentSheet({
    super.key,
    required this.record,
  });

  final SettlementRecord record;

  @override
  ConsumerState<SettlementPaymentSheet> createState() =>
      _SettlementPaymentSheetState();
}

class _SettlementPaymentSheetState
    extends ConsumerState<SettlementPaymentSheet> {
  _PaymentSheetTab _activeTab = _PaymentSheetTab.partial;
  late DateTime _occurredAtUtc;
  late final TextEditingController _paymentAmountController;
  late final TextEditingController _paymentNotesController;
  late final TextEditingController _adjustTotalController;
  late final TextEditingController _adjustSettledController;

  String? _paymentError;
  String? _adjustTotalError;
  String? _adjustSettledError;
  bool _saving = false;
  String? _deletingPaymentId;

  @override
  void initState() {
    super.initState();
    final record = widget.record;
    _occurredAtUtc = toUtcCalendarDate(ref.read(settlementClockProvider)());
    _paymentAmountController = TextEditingController();
    _paymentNotesController = TextEditingController();
    _adjustTotalController = TextEditingController(
      text: record.amount.toDecimalString(),
    );
    _adjustSettledController = TextEditingController(
      text: record.settledAmount.toDecimalString(),
    );
  }

  @override
  void dispose() {
    _paymentAmountController.dispose();
    _paymentNotesController.dispose();
    _adjustTotalController.dispose();
    _adjustSettledController.dispose();
    super.dispose();
  }

  SettlementRecord _resolveLiveRecord() {
    try {
      final list = ref.watch(settlementsStreamProvider).value;
      if (list != null) {
        for (final item in list) {
          if (item.id == widget.record.id) {
            return item;
          }
        }
      }
    } catch (_) {
      // Fall back to initial snapshot when provider is not overridden.
    }
    return widget.record;
  }

  void _applyQuickRatio(SettlementRecord record, int percent) {
    final remMinor = record.remainingAmount.amountMinor;
    if (remMinor <= 0) {
      return;
    }
    final int targetMinor;
    if (percent >= 100) {
      targetMinor = remMinor;
    } else {
      final computed =
          ((BigInt.from(remMinor) * BigInt.from(percent)) ~/ BigInt.from(100))
              .toInt();
      targetMinor = computed <= 0 ? 1 : computed;
    }
    final targetMoney = Money(
      amountMinor: targetMinor,
      currencyCode: record.amount.currencyCode,
    );
    unawaited(CoinPouchHaptics.selection());
    setState(() {
      _paymentAmountController.text = targetMoney.toDecimalString();
      _paymentError = null;
    });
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

  Future<void> _savePartialPayment(SettlementRecord record) async {
    if (_saving) {
      return;
    }
    final l10n = context.l10n;
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
    final currencyCode = record.amount.currencyCode;
    final remaining = record.remainingAmount;
    final parsed = Money.tryParse(
      _paymentAmountController.text.trim(),
      currencyCode: currencyCode,
      allowTruncatingZeroFraction: true,
    );

    if (parsed == null || !parsed.isPositive) {
      unawaited(CoinPouchHaptics.error());
      setState(() => _paymentError = l10n.errorAmountRequired);
      return;
    }
    if (parsed.amountMinor > remaining.amountMinor) {
      unawaited(CoinPouchHaptics.error());
      setState(() => _paymentError = l10n.settlementErrorExceedsRemaining);
      return;
    }

    final messenger = ScaffoldMessenger.maybeOf(context);
    final navigator = Navigator.of(context);
    setState(() {
      _saving = true;
      _paymentError = null;
    });

    try {
      final repo = ref.read(settlementRepositoryProvider);
      final updated = await repo.recordPayment(
        settlementId: record.id,
        amount: parsed,
        occurredAtUtc: _occurredAtUtc,
        notes: _paymentNotesController.text.trim(),
      );
      unawaited(CoinPouchHaptics.confirm());
      showCoinPouchSnackBarWithMessenger(
        messenger,
        message: l10n.settlementPaymentSavedToast(
          parsed.format(locale: locale),
        ),
      );
      if (!mounted) {
        return;
      }
      if (navigator.canPop()) {
        navigator.pop<SettlementRecord>(updated);
      } else {
        setState(() {
          _saving = false;
          _paymentAmountController.clear();
          _paymentNotesController.clear();
          _adjustTotalController.text = updated.amount.toDecimalString();
          _adjustSettledController.text =
              updated.settledAmount.toDecimalString();
        });
      }
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _saving = false);
      showCoinPouchSnackBarWithMessenger(
        messenger,
        message: l10n.errorUnexpected,
      );
    }
  }

  Future<void> _saveAdjustment(SettlementRecord record) async {
    if (_saving) {
      return;
    }
    final l10n = context.l10n;
    final currencyCode = record.amount.currencyCode;
    final parsedTotal = Money.tryParse(
      _adjustTotalController.text.trim(),
      currencyCode: currencyCode,
      allowTruncatingZeroFraction: true,
    );
    final parsedSettled = Money.tryParse(
      _adjustSettledController.text.trim(),
      currencyCode: currencyCode,
      allowTruncatingZeroFraction: true,
    );

    String? totalErr;
    String? settledErr;
    if (parsedTotal == null || !parsedTotal.isPositive) {
      totalErr = l10n.errorAmountRequired;
    }
    if (parsedSettled == null || parsedSettled.amountMinor < 0) {
      settledErr = l10n.errorAmountRequired;
    } else if (parsedTotal != null &&
        parsedSettled.amountMinor > parsedTotal.amountMinor) {
      settledErr = l10n.settlementErrorSettledExceedsTotal;
    }

    if (totalErr != null || settledErr != null) {
      unawaited(CoinPouchHaptics.error());
      setState(() {
        _adjustTotalError = totalErr;
        _adjustSettledError = settledErr;
      });
      return;
    }

    final messenger = ScaffoldMessenger.maybeOf(context);
    final navigator = Navigator.of(context);
    setState(() {
      _saving = true;
      _adjustTotalError = null;
      _adjustSettledError = null;
    });

    try {
      final repo = ref.read(settlementRepositoryProvider);
      var latest = record;
      if (parsedTotal!.amountMinor != latest.amount.amountMinor) {
        latest = await repo.update(latest.copyWith(amount: parsedTotal));
      }
      if (parsedSettled!.amountMinor != latest.settledAmount.amountMinor) {
        latest = await repo.setSettledAmount(
          settlementId: latest.id,
          settledAmount: parsedSettled,
        );
      }
      unawaited(CoinPouchHaptics.confirm());
      showCoinPouchSnackBarWithMessenger(
        messenger,
        message: l10n.settlementAdjustedToast,
      );
      if (!mounted) {
        return;
      }
      if (navigator.canPop()) {
        navigator.pop<SettlementRecord>(latest);
      } else {
        setState(() {
          _saving = false;
          _adjustTotalController.text = latest.amount.toDecimalString();
          _adjustSettledController.text =
              latest.settledAmount.toDecimalString();
        });
      }
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _saving = false);
      showCoinPouchSnackBarWithMessenger(
        messenger,
        message: l10n.errorUnexpected,
      );
    }
  }

  Future<void> _deletePayment(SettlementPayment payment) async {
    if (_deletingPaymentId != null) {
      return;
    }
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _deletingPaymentId = payment.id);
    try {
      final repo = ref.read(settlementRepositoryProvider);
      final updated = await repo.deletePayment(payment.id);
      unawaited(CoinPouchHaptics.selection());
      if (!mounted) {
        return;
      }
      setState(() {
        _deletingPaymentId = null;
        _adjustTotalController.text = updated.amount.toDecimalString();
        _adjustSettledController.text = updated.settledAmount.toDecimalString();
        _paymentError = null;
        _adjustSettledError = null;
      });
      showCoinPouchSnackBarWithMessenger(
        messenger,
        message: l10n.settlementPaymentDeletedToast,
      );
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _deletingPaymentId = null);
      showCoinPouchSnackBarWithMessenger(
        messenger,
        message: l10n.errorUnexpected,
      );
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

  (String, StatusBadgeTone, IconData) _kindMeta(
    BuildContext context,
    SettlementKind kind,
  ) {
    final l10n = context.l10n;
    return switch (kind) {
      SettlementKind.reimburse => (
        l10n.settlementKindReimburse,
        StatusBadgeTone.info,
        Icons.receipt_long_rounded,
      ),
      SettlementKind.lend => (
        l10n.settlementKindLend,
        StatusBadgeTone.success,
        Icons.call_made_rounded,
      ),
      SettlementKind.borrow => (
        l10n.settlementKindBorrow,
        StatusBadgeTone.warning,
        Icons.call_received_rounded,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;
    final record = _resolveLiveRecord();
    final currencyCode = record.amount.currencyCode;
    final currencyInfo = CurrencyRegistry.of(currencyCode);
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
    final accentColor = _accentForKind(context, record.kind);
    final (kindLabel, kindTone, kindIcon) = _kindMeta(context, record.kind);
    final isLargeText = MediaQuery.textScalerOf(context).scale(16) >= 24;
    final progressRatio = (record.settledProgressBps / 10000.0).clamp(0.0, 1.0);

    AsyncValue<List<SettlementPayment>> paymentsAsync;
    try {
      paymentsAsync = ref.watch(settlementPaymentsStreamProvider(record.id));
    } catch (_) {
      paymentsAsync = const AsyncValue.data(<SettlementPayment>[]);
    }

    return GlassSurface(
      key: const ValueKey('settlement_payment_glass_sheet'),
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
                      margin: const EdgeInsets.only(
                        bottom: CoinPouchSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.onSurfaceVariant.withValues(
                          alpha: 0.35,
                        ),
                        borderRadius: CoinPouchRadius.pillBorderRadius,
                      ),
                    ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              record.title,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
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
                      IconButton(
                        tooltip: l10n.actionClose,
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: CoinPouchSpacing.sm),
                  _buildProgressSummaryCard(
                    context,
                    record: record,
                    accentColor: record.isSettled
                        ? semantic.success
                        : accentColor,
                    progressRatio: progressRatio,
                  ),
                  const SizedBox(height: CoinPouchSpacing.md),
                  AnimatedPillToggle<_PaymentSheetTab>(
                    key: const ValueKey('settlement_payment_mode_toggle'),
                    selected: _activeTab,
                    height: isLargeText ? 48 : 42,
                    compact: isLargeText,
                    options: <AnimatedPillOption<_PaymentSheetTab>>[
                      AnimatedPillOption<_PaymentSheetTab>(
                        key: const ValueKey('settlement_tab_partial'),
                        value: _PaymentSheetTab.partial,
                        label: l10n.settlementTabPartialRecord,
                        icon: isLargeText ? null : Icons.add_card_rounded,
                      ),
                      AnimatedPillOption<_PaymentSheetTab>(
                        key: const ValueKey('settlement_tab_adjust'),
                        value: _PaymentSheetTab.adjust,
                        label: l10n.settlementTabAdjustAmount,
                        icon: isLargeText ? null : Icons.tune_rounded,
                      ),
                    ],
                    onChanged: (next) {
                      setState(() {
                        _activeTab = next;
                        if (next == _PaymentSheetTab.adjust) {
                          _adjustTotalController.text =
                              record.amount.toDecimalString();
                          _adjustSettledController.text =
                              record.settledAmount.toDecimalString();
                          _adjustTotalError = null;
                          _adjustSettledError = null;
                        } else {
                          _paymentError = null;
                        }
                      });
                    },
                  ),
                  const SizedBox(height: CoinPouchSpacing.md),
                  AnimatedSize(
                    duration: CoinPouchMotion.resolveDuration(
                      context,
                      CoinPouchMotion.stateChange,
                    ),
                    curve: CoinPouchMotion.fluidSpring,
                    alignment: Alignment.topCenter,
                    child: _activeTab == _PaymentSheetTab.partial
                        ? _buildPartialTab(
                            context,
                            record: record,
                            currencyInfo: currencyInfo,
                            accentColor: accentColor,
                            locale: locale,
                          )
                        : _buildAdjustTab(
                            context,
                            record: record,
                            currencyInfo: currencyInfo,
                            accentColor: accentColor,
                            locale: locale,
                          ),
                  ),
                  const SizedBox(height: CoinPouchSpacing.lg),
                  _buildPaymentsHistory(context, paymentsAsync),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProgressSummaryCard(
    BuildContext context, {
    required SettlementRecord record,
    required Color accentColor,
    required double progressRatio,
  }) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;
    final isLargeText = MediaQuery.textScalerOf(context).scale(16) >= 24;

    final totalCol = _CompactSummaryMetric(
      label: l10n.settlementAmountLabel,
      money: record.amount,
      valueColor: colorScheme.onSurface,
    );
    final paidCol = _CompactSummaryMetric(
      label: l10n.settlementPaidAmountLabel,
      money: record.settledAmount,
      valueColor: semantic.success,
    );
    final remainingCol = _CompactSummaryMetric(
      label: l10n.settlementRemainingLabel,
      money: record.remainingAmount,
      valueColor: record.isSettled ? colorScheme.onSurfaceVariant : accentColor,
    );

    return Container(
      padding: const EdgeInsets.all(CoinPouchSpacing.sm),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow.withValues(alpha: 0.72),
        borderRadius: CoinPouchRadius.cardBorderRadius,
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isLargeText) ...[
            totalCol,
            const SizedBox(height: CoinPouchSpacing.xs),
            paidCol,
            const SizedBox(height: CoinPouchSpacing.xs),
            remainingCol,
          ] else
            Row(
              children: [
                Expanded(child: totalCol),
                const SizedBox(width: CoinPouchSpacing.xs),
                Expanded(child: paidCol),
                const SizedBox(width: CoinPouchSpacing.xs),
                Expanded(child: remainingCol),
              ],
            ),
          const SizedBox(height: CoinPouchSpacing.sm),
          ClipRRect(
            borderRadius: CoinPouchRadius.pillBorderRadius,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: progressRatio),
              duration: CoinPouchMotion.resolveDuration(
                context,
                CoinPouchMotion.counterRoll,
              ),
              curve: CoinPouchMotion.fluidSpring,
              builder: (context, animatedValue, _) => LinearProgressIndicator(
                value: animatedValue.clamp(0.0, 1.0),
                minHeight: 7,
                color: accentColor,
                backgroundColor: colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.7,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPartialTab(
    BuildContext context, {
    required SettlementRecord record,
    required CurrencyInfo currencyInfo,
    required Color accentColor,
    required String locale,
  }) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;
    final remaining = record.remainingAmount;
    final hasRemaining = remaining.isPositive;

    final rawInput = _paymentAmountController.text.trim();
    final parsed = rawInput.isEmpty
        ? null
        : Money.tryParse(
            rawInput,
            currencyCode: currencyInfo.code,
            allowTruncatingZeroFraction: true,
          );

    Widget? previewWidget;
    if (parsed != null && parsed.isPositive) {
      if (parsed.amountMinor > remaining.amountMinor) {
        previewWidget = _PreviewBanner(
          icon: Icons.error_outline_rounded,
          text: l10n.settlementErrorExceedsRemaining,
          backgroundColor: colorScheme.errorContainer.withValues(alpha: 0.72),
          foregroundColor: colorScheme.onErrorContainer,
        );
      } else if (parsed.amountMinor == remaining.amountMinor) {
        previewWidget = _PreviewBanner(
          icon: Icons.check_circle_rounded,
          text: l10n.settlementPreviewAutoSettle,
          backgroundColor: semantic.successContainer.withValues(alpha: 0.78),
          foregroundColor: semantic.onSuccessContainer,
        );
      } else {
        final after = Money(
          amountMinor: remaining.amountMinor - parsed.amountMinor,
          currencyCode: currencyInfo.code,
        );
        previewWidget = _PreviewBanner(
          icon: Icons.info_outline_rounded,
          text: l10n.settlementPreviewRemaining(after.format(locale: locale)),
          backgroundColor: colorScheme.primaryContainer.withValues(alpha: 0.65),
          foregroundColor: colorScheme.onPrimaryContainer,
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('settlement_payment_amount_field'),
          controller: _paymentAmountController,
          enabled: hasRemaining && !_saving,
          autofocus: hasRemaining,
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
            labelText: l10n.settlementThisPaymentLabel,
            prefixText: '${currencyInfo.symbol} ',
            prefixStyle: CoinPouchTypography.ledgerMoney(
              context,
              color: accentColor,
            ).copyWith(fontSize: 20),
            errorText: _paymentError,
          ),
          onChanged: (_) => setState(() => _paymentError = null),
        ),
        const SizedBox(height: CoinPouchSpacing.xs),
        Wrap(
          spacing: CoinPouchSpacing.xs,
          runSpacing: CoinPouchSpacing.xs,
          children: [
            ActionChip(
              key: const ValueKey('settlement_quick_pay_quarter'),
              label: Text(l10n.settlementQuickPayQuarter),
              onPressed: hasRemaining && !_saving
                  ? () => _applyQuickRatio(record, 25)
                  : null,
            ),
            ActionChip(
              key: const ValueKey('settlement_quick_pay_half'),
              label: Text(l10n.settlementQuickPayHalf),
              onPressed: hasRemaining && !_saving
                  ? () => _applyQuickRatio(record, 50)
                  : null,
            ),
            ActionChip(
              key: const ValueKey('settlement_quick_pay_all'),
              label: Text(l10n.settlementQuickPayAll),
              onPressed: hasRemaining && !_saving
                  ? () => _applyQuickRatio(record, 100)
                  : null,
            ),
          ],
        ),
        if (previewWidget != null) ...[
          const SizedBox(height: CoinPouchSpacing.sm),
          previewWidget,
        ],
        const SizedBox(height: CoinPouchSpacing.sm),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ActionChip(
            key: const ValueKey('settlement_payment_date_pill'),
            avatar: Icon(
              Icons.calendar_today_rounded,
              size: 16,
              color: accentColor,
            ),
            label: Text(
              '${l10n.settlementDateLabel}: ${formatIsoDate(_occurredAtUtc)}',
              style: theme.textTheme.labelLarge?.tabular,
            ),
            onPressed: hasRemaining && !_saving ? _pickDate : null,
          ),
        ),
        const SizedBox(height: CoinPouchSpacing.sm),
        TextField(
          key: const ValueKey('settlement_payment_notes_field'),
          controller: _paymentNotesController,
          enabled: hasRemaining && !_saving,
          maxLines: 2,
          textInputAction: TextInputAction.done,
          inputFormatters: <TextInputFormatter>[
            LengthLimitingTextInputFormatter(300),
          ],
          decoration: InputDecoration(
            labelText: l10n.settlementNotesLabel,
          ),
        ),
        const SizedBox(height: CoinPouchSpacing.md),
        FilledButton.icon(
          key: const ValueKey('settlement_payment_save_button'),
          onPressed: hasRemaining && !_saving
              ? () => _savePartialPayment(record)
              : null,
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
    );
  }

  Widget _buildAdjustTab(
    BuildContext context, {
    required SettlementRecord record,
    required CurrencyInfo currencyInfo,
    required Color accentColor,
    required String locale,
  }) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;
    final parsedTotal = Money.tryParse(
      _adjustTotalController.text.trim(),
      currencyCode: currencyInfo.code,
      allowTruncatingZeroFraction: true,
    );
    final parsedSettled = Money.tryParse(
      _adjustSettledController.text.trim(),
      currencyCode: currencyInfo.code,
      allowTruncatingZeroFraction: true,
    );

    Widget? previewWidget;
    if (parsedTotal != null &&
        parsedTotal.isPositive &&
        parsedSettled != null &&
        parsedSettled.amountMinor >= 0) {
      if (parsedSettled.amountMinor > parsedTotal.amountMinor) {
        previewWidget = _PreviewBanner(
          icon: Icons.error_outline_rounded,
          text: l10n.settlementErrorSettledExceedsTotal,
          backgroundColor: colorScheme.errorContainer.withValues(alpha: 0.72),
          foregroundColor: colorScheme.onErrorContainer,
        );
      } else if (parsedSettled.amountMinor == parsedTotal.amountMinor) {
        previewWidget = _PreviewBanner(
          icon: Icons.check_circle_rounded,
          text: l10n.settlementPreviewAutoSettle,
          backgroundColor: semantic.successContainer.withValues(alpha: 0.78),
          foregroundColor: semantic.onSuccessContainer,
        );
      } else {
        final after = Money(
          amountMinor: parsedTotal.amountMinor - parsedSettled.amountMinor,
          currencyCode: currencyInfo.code,
        );
        previewWidget = _PreviewBanner(
          icon: Icons.info_outline_rounded,
          text: l10n.settlementPreviewRemaining(after.format(locale: locale)),
          backgroundColor: colorScheme.primaryContainer.withValues(alpha: 0.65),
          foregroundColor: colorScheme.onPrimaryContainer,
        );
      }
    }

    final inputFormatters = <TextInputFormatter>[
      FilteringTextInputFormatter.allow(
        currencyInfo.minorUnits > 0 ? RegExp(r'[\d.,]') : RegExp(r'[\d,]'),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('settlement_adjust_total_field'),
          controller: _adjustTotalController,
          enabled: !_saving,
          keyboardType: TextInputType.numberWithOptions(
            decimal: currencyInfo.minorUnits > 0,
          ),
          inputFormatters: inputFormatters,
          style: CoinPouchTypography.ledgerMoney(
            context,
            color: colorScheme.onSurface,
          ).copyWith(fontSize: 20),
          decoration: InputDecoration(
            labelText: l10n.settlementAdjustTotalLabel,
            prefixText: '${currencyInfo.symbol} ',
            errorText: _adjustTotalError,
          ),
          onChanged: (_) => setState(() {
            _adjustTotalError = null;
            _adjustSettledError = null;
          }),
        ),
        const SizedBox(height: CoinPouchSpacing.sm),
        TextField(
          key: const ValueKey('settlement_adjust_settled_field'),
          controller: _adjustSettledController,
          enabled: !_saving,
          keyboardType: TextInputType.numberWithOptions(
            decimal: currencyInfo.minorUnits > 0,
          ),
          inputFormatters: inputFormatters,
          style: CoinPouchTypography.ledgerMoney(
            context,
            color: accentColor,
          ).copyWith(fontSize: 20),
          decoration: InputDecoration(
            labelText: l10n.settlementAdjustSettledLabel,
            prefixText: '${currencyInfo.symbol} ',
            errorText: _adjustSettledError,
          ),
          onChanged: (_) => setState(() => _adjustSettledError = null),
        ),
        if (previewWidget != null) ...[
          const SizedBox(height: CoinPouchSpacing.sm),
          previewWidget,
        ],
        const SizedBox(height: CoinPouchSpacing.md),
        FilledButton.icon(
          key: const ValueKey('settlement_adjust_save_button'),
          onPressed: _saving ? null : () => _saveAdjustment(record),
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
    );
  }

  Widget _buildPaymentsHistory(
    BuildContext context,
    AsyncValue<List<SettlementPayment>> paymentsAsync,
  ) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final payments = paymentsAsync.value ?? const <SettlementPayment>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.settlementPaymentsHistoryTitle,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (payments.isNotEmpty)
              StatusBadge(
                label: l10n.settlementCardCount(payments.length),
                icon: Icons.history_rounded,
                tone: StatusBadgeTone.neutral,
                compact: true,
              ),
          ],
        ),
        const SizedBox(height: CoinPouchSpacing.xs),
        if (paymentsAsync.isLoading && payments.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: CoinPouchSpacing.md),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          )
        else if (payments.isEmpty)
          Container(
            padding: const EdgeInsets.all(CoinPouchSpacing.md),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLow.withValues(alpha: 0.6),
              borderRadius: CoinPouchRadius.cardBorderRadius,
              border: Border.all(
                color: colorScheme.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
            child: Text(
              l10n.settlementPaymentsEmpty,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLow.withValues(alpha: 0.65),
              borderRadius: CoinPouchRadius.cardBorderRadius,
              border: Border.all(
                color: colorScheme.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              children: [
                for (var i = 0; i < payments.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      indent: CoinPouchSpacing.md,
                      endIndent: CoinPouchSpacing.md,
                      color: colorScheme.outlineVariant.withValues(alpha: 0.35),
                    ),
                  _PaymentHistoryRow(
                    payment: payments[i],
                    deleting: _deletingPaymentId == payments[i].id,
                    onDelete: () => _deletePayment(payments[i]),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _CompactSummaryMetric extends StatelessWidget {
  const _CompactSummaryMetric({
    required this.label,
    required this.money,
    required this.valueColor,
  });

  final String label;
  final Money money;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        MoneyText(
          money,
          scaleDown: true,
          style: CoinPouchTypography.ledgerMoney(
            context,
            color: valueColor,
          ).copyWith(fontSize: 15),
        ),
      ],
    );
  }
}

class _PreviewBanner extends StatelessWidget {
  const _PreviewBanner({
    required this.icon,
    required this.text,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  final IconData icon;
  final String text;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: CoinPouchSpacing.sm,
        vertical: CoinPouchSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: CoinPouchRadius.cardBorderRadius,
      ),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Icon(icon, size: 16, color: foregroundColor),
          ),
          const SizedBox(width: CoinPouchSpacing.xs),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.labelMedium?.tabular.copyWith(
                color: foregroundColor,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentHistoryRow extends StatelessWidget {
  const _PaymentHistoryRow({
    required this.payment,
    required this.deleting,
    required this.onDelete,
  });

  final SettlementPayment payment;
  final bool deleting;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        CoinPouchSpacing.md,
        CoinPouchSpacing.xs,
        CoinPouchSpacing.xs,
        CoinPouchSpacing.xs,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MoneyText(
                  payment.amount,
                  style: CoinPouchTypography.ledgerMoney(
                    context,
                    color: semantic.success,
                  ).copyWith(fontSize: 15),
                ),
                const SizedBox(height: 2),
                Text(
                  payment.notes.trim().isEmpty
                      ? formatIsoDate(payment.occurredAtUtc)
                      : '${formatIsoDate(payment.occurredAtUtc)} · ${payment.notes}',
                  style: theme.textTheme.bodySmall?.tabular.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            key: ValueKey('settlement_payment_delete_${payment.id}'),
            tooltip: l10n.actionDelete,
            onPressed: deleting ? null : onDelete,
            icon: deleting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    Icons.delete_outline_rounded,
                    color: colorScheme.error,
                    size: 20,
                  ),
          ),
        ],
      ),
    );
  }
}
