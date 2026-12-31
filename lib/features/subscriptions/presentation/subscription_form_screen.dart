import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/l10n_extensions.dart';
import '../../../app/theme/coinpouch_theme.dart';
import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/widgets.dart';
import '../../ledger/data/ledger_providers.dart';
import '../../ledger/domain/ledger_subscription_bridge.dart';
import '../data/subscription_providers.dart';
import '../domain/subscription_repository.dart';
import '../domain/subscription_templates.dart';
import 'subscription_ui_helpers.dart';

/// Opens a searchable modal bottom sheet displaying all curated China & Global
/// [SubscriptionTemplates] for 1-tap form prefill.
Future<SubscriptionTemplate?> showSubscriptionTemplatePickerSheet(
  BuildContext context, {
  required List<SubscriptionTemplate> templates,
}) {
  return showModalBottomSheet<SubscriptionTemplate>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) {
      return _TemplatePickerSheetBody(templates: templates);
    },
  );
}

/// Create & Edit Subscription screen (`/subscriptions/new` and
/// `/subscriptions/:subscriptionId/edit`, `docs/UI_SPECS.md` §7.4).
class SubscriptionFormScreen extends ConsumerStatefulWidget {
  const SubscriptionFormScreen({
    super.key,
    this.subscriptionId,
    this.templateId,
    this.prefill,
    this.onSaved,
  });

  final String? subscriptionId;
  final String? templateId;

  /// Optional prefill payload when promoting a Ledger expense into a recurring
  /// subscription via 1-tap "Set as Subscription".
  final SubscriptionPrefillFromLedger? prefill;
  final ValueChanged<Subscription>? onSaved;

  bool get isEditing => subscriptionId != null;

  @override
  ConsumerState<SubscriptionFormScreen> createState() => _SubscriptionFormScreenState();
}

class _SubscriptionFormScreenState extends ConsumerState<SubscriptionFormScreen> {
  static const List<int> _availableRemindOffsets = [7, 3, 1, 0];

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  final _customDaysController = TextEditingController(text: '30');
  final _cancelGuideController = TextEditingController();
  final _notesController = TextEditingController();
  final _errorBannerFocusNode = FocusNode();

  Subscription? _existingSubscription;
  bool _isLoadingExisting = false;
  bool _didApplyInitialTemplate = false;
  bool _isDirty = false;
  bool _isSaving = false;
  bool _hasSubmittedOnce = false;
  bool _remindDaysCustomized = false;
  List<String> _validationErrors = const [];

  String? _selectedTemplateKey;
  String _currencyCode = 'CNY';
  BillingCycle _billingCycle = BillingCycle.monthly;
  SubscriptionCategory _category = SubscriptionCategory.other;
  BillingChannel _channel = BillingChannel.other;
  SubscriptionStatus _status = SubscriptionStatus.active;
  late DateTime _nextBillingDateUtc;
  bool _isTrial = false;
  DateTime? _trialEndsDateUtc;
  Set<int> _selectedRemindDays = {3, 1};

  @override
  void initState() {
    super.initState();
    final todayUtc = toUtcCalendarDate(ref.read(subscriptionsClockProvider)().toUtc());
    _nextBillingDateUtc = DateTime.utc(todayUtc.year, todayUtc.month, todayUtc.day + 30);

    if (widget.isEditing) {
      _isLoadingExisting = true;
      _loadExistingSubscription();
    } else if (widget.prefill != null) {
      _applyLedgerPrefill(widget.prefill!);
      _didApplyInitialTemplate = true;
    }
  }

  void _applyLedgerPrefill(SubscriptionPrefillFromLedger prefill) {
    _nameController.text = prefill.name;
    _currencyCode = CurrencyRegistry.of(prefill.amount.currencyCode).code;
    _amountController.text = prefill.amount.toDecimalString();
    _billingCycle = BillingCycle.monthly;
    _category = prefill.category;
    _channel = prefill.providerChannel;
    _nextBillingDateUtc = toUtcCalendarDate(prefill.nextBillingAtUtc);
    _notesController.text = prefill.notes;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.isEditing && !_didApplyInitialTemplate && widget.templateId != null) {
      _didApplyInitialTemplate = true;
      final template = SubscriptionTemplates.byKey(widget.templateId!);
      if (template != null) {
        _applyTemplate(template, markDirty: false);
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _customDaysController.dispose();
    _cancelGuideController.dispose();
    _notesController.dispose();
    _errorBannerFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadExistingSubscription() async {
    final repo = ref.read(subscriptionRepositoryProvider);
    final existing = await repo.getSubscription(widget.subscriptionId!);
    if (!mounted) return;

    if (existing != null) {
      _existingSubscription = existing;
      _selectedTemplateKey = existing.templateKey;
      _nameController.text = existing.name;
      _currencyCode = existing.amount.currencyCode;
      _amountController.text = existing.amount.toDecimalString();
      _billingCycle = existing.billingCycle;
      if (existing.customCycleDays != null) {
        _customDaysController.text = existing.customCycleDays.toString();
      }
      _category = existing.category;
      _channel = existing.providerChannel;
      _status = existing.status;
      _nextBillingDateUtc = toUtcCalendarDate(existing.nextBillingAtUtc);
      _isTrial = existing.isTrial;
      _trialEndsDateUtc = existing.trialEndsAtUtc == null
          ? null
          : toUtcCalendarDate(existing.trialEndsAtUtc!);
      _selectedRemindDays = existing.remindDays.toSet();
      _remindDaysCustomized = true;
      _cancelGuideController.text = existing.cancelGuideNote;
      _notesController.text = existing.notes;
    }

    setState(() {
      _isLoadingExisting = false;
      _isDirty = false;
    });
  }

  void _applyTemplate(SubscriptionTemplate template, {bool markDirty = true}) {
    final localeCode = Localizations.maybeLocaleOf(context)?.languageCode ?? 'en';
    setState(() {
      _selectedTemplateKey = template.key;
      _nameController.text = template.localizedName(localeCode);
      _currencyCode = template.defaultCurrency;
      _amountController.text = template.suggestedAmount.toDecimalString();
      _billingCycle = template.defaultBillingCycle;
      _category = template.category;
      _channel = template.defaultChannel;
      _cancelGuideController.text = template.localizedCancelGuide(localeCode);
      if (markDirty) {
        _isDirty = true;
      }
    });
  }

  void _resetToCustom() {
    setState(() {
      _selectedTemplateKey = null;
      _nameController.clear();
      _amountController.clear();
      _cancelGuideController.clear();
      _category = SubscriptionCategory.other;
      _channel = BillingChannel.other;
      _billingCycle = BillingCycle.monthly;
      _isDirty = true;
    });
  }

  Future<void> _openTemplateSheet() async {
    final templates = ref.read(subscriptionTemplatesProvider);
    final selected = await showSubscriptionTemplatePickerSheet(
      context,
      templates: templates,
    );
    if (selected != null && mounted) {
      _applyTemplate(selected);
    }
  }

  Future<void> _pickDate({required bool isTrialEnd}) async {
    final initial = isTrialEnd
        ? (_trialEndsDateUtc ?? _nextBillingDateUtc)
        : _nextBillingDateUtc;
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(initial.year, initial.month, initial.day),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    final pickedUtc = DateTime.utc(picked.year, picked.month, picked.day);
    setState(() {
      if (isTrialEnd) {
        _trialEndsDateUtc = pickedUtc;
      } else {
        _nextBillingDateUtc = pickedUtc;
      }
      _isDirty = true;
    });
  }

  Future<void> _confirmDiscardAndPop() async {
    if (!_isDirty || _isSaving) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    final l10n = context.l10n;
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.discardChangesTitle),
        content: Text(l10n.discardChangesBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.discardChangesKeep),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.discardChangesConfirm),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      setState(() => _isDirty = false);
      Navigator.of(context).pop();
    }
  }

  List<String> _collectValidationErrors() {
    final l10n = context.l10n;
    final errors = <String>[];
    if (_nameController.text.trim().isEmpty) {
      errors.add(l10n.errorNameRequired);
    }
    final parsedAmount = Money.tryParse(
      _amountController.text,
      currencyCode: _currencyCode,
    );
    if (parsedAmount == null || !parsedAmount.isPositive) {
      errors.add(l10n.errorAmountRequired);
    }
    if (_billingCycle == BillingCycle.customDays) {
      final days = int.tryParse(_customDaysController.text.trim());
      if (days == null || days < 1 || days > 3650) {
        errors.add(l10n.errorCustomDaysInvalid);
      }
    }
    return errors;
  }

  Future<void> _handleSave() async {
    if (_isSaving) return;
    setState(() => _hasSubmittedOnce = true);

    final errors = _collectValidationErrors();
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid || errors.isNotEmpty) {
      setState(() => _validationErrors = errors);
      if (errors.length >= 2) {
        _errorBannerFocusNode.requestFocus();
      }
      return;
    }

    setState(() {
      _validationErrors = const [];
      _isSaving = true;
    });

    final parsedMoney = Money.tryParse(
      _amountController.text,
      currencyCode: _currencyCode,
    )!;
    final customDays = _billingCycle == BillingCycle.customDays
        ? int.parse(_customDaysController.text.trim())
        : null;
    final effectiveTrialEnd = _isTrial
        ? toUtcCalendarDate(_trialEndsDateUtc ?? _nextBillingDateUtc)
        : null;
    final sortedRemindDays = _selectedRemindDays.toList()..sort((a, b) => b.compareTo(a));

    try {
      final repo = ref.read(subscriptionRepositoryProvider);
      final Subscription saved;

      if (widget.isEditing && _existingSubscription != null) {
        final updated = _existingSubscription!.copyWith(
          name: _nameController.text.trim(),
          templateKey: _selectedTemplateKey,
          providerChannel: _channel,
          category: _category,
          amount: parsedMoney,
          billingCycle: _billingCycle,
          customCycleDays: customDays,
          anchorDayOfMonth: _nextBillingDateUtc.day,
          nextBillingAtUtc: _nextBillingDateUtc,
          isTrial: _isTrial,
          trialEndsAtUtc: effectiveTrialEnd,
          status: _status,
          remindDays: sortedRemindDays,
          cancelGuideNote: _cancelGuideController.text.trim(),
          notes: _notesController.text.trim(),
        );
        saved = await repo.updateSubscription(updated);
      } else {
        final draft = SubscriptionDraft(
          name: _nameController.text.trim(),
          templateKey: _selectedTemplateKey,
          providerChannel: _channel,
          category: _category,
          amount: parsedMoney,
          billingCycle: _billingCycle,
          customCycleDays: customDays,
          anchorDayOfMonth: _nextBillingDateUtc.day,
          nextBillingAtUtc: _nextBillingDateUtc,
          isTrial: _isTrial,
          trialEndsAtUtc: effectiveTrialEnd,
          status: _status,
          remindDays: sortedRemindDays,
          cancelGuideNote: _cancelGuideController.text.trim(),
          notes: _notesController.text.trim(),
        );
        saved = await repo.createSubscription(draft);

        final prefill = widget.prefill;
        if (prefill != null && prefill.sourceLedgerTransactionId.isNotEmpty) {
          try {
            await ref
                .read(ledgerSubscriptionBridgeProvider)
                .linkExistingTransactionToSubscription(
                  ledgerTransactionId: prefill.sourceLedgerTransactionId,
                  subscriptionId: saved.id,
                  cycleDateUtc: prefill.sourceOccurredAtUtc,
                  nowUtc: ref.read(subscriptionsClockProvider)().toUtc(),
                );
          } catch (_) {
            // Do not fail subscription creation if the source ledger row is absent.
          }
        }
      }

      final remindersOk = await reconcileSubscriptionRemindersSafely(ref);

      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _isDirty = false;
      });
      if (!remindersOk) {
        showCoinPouchSnackBar(
          context,
          message: context.l10n.errorNotificationSchedule,
        );
      }
      widget.onSaved?.call(saved);
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(saved);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      showCoinPouchSnackBar(context, message: context.l10n.errorUnexpected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final templates = ref.watch(subscriptionTemplatesProvider);
    final localeCode = Localizations.maybeLocaleOf(context)?.languageCode ?? 'en';

    return PopScope(
      canPop: !_isDirty || _isSaving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          // ignore: discarded_futures
          _confirmDiscardAndPop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: l10n.actionBack,
            onPressed: _confirmDiscardAndPop,
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: Text(widget.isEditing ? l10n.subsEditTitle : l10n.subsNewTitle),
        ),
        body: _isLoadingExisting
            ? Center(
                child: Semantics(
                  label: l10n.commonLoading,
                  child: const CircularProgressIndicator(),
                ),
              )
            : SafeArea(
                top: false,
                child: Column(
                  children: [
                    Expanded(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: CoinPouchBreakpoints.tabletSheetMaxWidth,
                          ),
                          child: Form(
                            key: _formKey,
                            autovalidateMode: _hasSubmittedOnce
                                ? AutovalidateMode.onUserInteraction
                                : AutovalidateMode.disabled,
                            child: ListView(
                              padding: const EdgeInsets.all(CoinPouchSpacing.md),
                              children: [
                                if (!widget.isEditing) ...[
                                  _TemplateQuickStrip(
                                    templates: templates,
                                    localeCode: localeCode,
                                    selectedTemplateKey: _selectedTemplateKey,
                                    onSelectTemplate: _applyTemplate,
                                    onSelectCustom: _resetToCustom,
                                    onOpenPickerSheet: _openTemplateSheet,
                                  ),
                                  const SizedBox(height: CoinPouchSpacing.lg),
                                ],
                                if (_validationErrors.length >= 2) ...[
                                  Focus(
                                    focusNode: _errorBannerFocusNode,
                                    child: Container(
                                      padding: const EdgeInsets.all(CoinPouchSpacing.md),
                                      decoration: BoxDecoration(
                                        color: colorScheme.errorContainer,
                                        borderRadius: CoinPouchRadius.cardBorderRadius,
                                        border: Border.all(
                                          color: colorScheme.error,
                                          width: 1.5,
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            l10n.errorSummaryTitle,
                                            style: theme.textTheme.titleSmall?.copyWith(
                                              color: colorScheme.onErrorContainer,
                                            ),
                                          ),
                                          const SizedBox(height: CoinPouchSpacing.xs),
                                          for (final err in _validationErrors)
                                            Padding(
                                              padding: const EdgeInsets.only(top: 2),
                                              child: Row(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  ExcludeSemantics(
                                                    child: Icon(
                                                      Icons.error_outline_rounded,
                                                      size: 14,
                                                      color: colorScheme.onErrorContainer,
                                                    ),
                                                  ),
                                                  const SizedBox(width: CoinPouchSpacing.xxs),
                                                  Expanded(
                                                    child: Text(
                                                      err,
                                                      style: theme.textTheme.bodySmall?.copyWith(
                                                        color: colorScheme.onErrorContainer,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: CoinPouchSpacing.md),
                                ],

                                // 1. Service Name
                                TextFormField(
                                  key: const ValueKey('sub_form_name'),
                                  controller: _nameController,
                                  textInputAction: TextInputAction.next,
                                  decoration: InputDecoration(
                                    labelText: l10n.fieldMerchantLabel,
                                    hintText: l10n.errorNameRequired,
                                    prefixIcon: const Icon(Icons.subscriptions_outlined),
                                  ),
                                  onChanged: (_) => _markDirty(),
                                  validator: (value) {
                                    if (value == null || value.trim().isEmpty) {
                                      return l10n.errorNameRequired;
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: CoinPouchSpacing.md),

                                // 2. ISO 4217 Currency + Integer Money Input
                                LayoutBuilder(
                                  builder: (context, fieldConstraints) {
                                    final currencyField = DropdownButtonFormField<String>(
                                      key: ValueKey('sub_form_currency_$_currencyCode'),
                                      initialValue: _currencyCode,
                                      isExpanded: true,
                                      decoration: InputDecoration(
                                        labelText: l10n.claimBaseCurrencyLabel,
                                      ),
                                      items: [
                                        for (final info in CurrencyRegistry.all.values)
                                          DropdownMenuItem<String>(
                                            value: info.code,
                                            child: Text(
                                              '${info.code} ${info.symbol}',
                                              style: theme.textTheme.labelLarge?.tabular,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                      ],
                                      onChanged: (value) {
                                        if (value != null && value != _currencyCode) {
                                          setState(() {
                                            _currencyCode = value;
                                            _isDirty = true;
                                          });
                                        }
                                      },
                                    );

                                    final amountField = TextFormField(
                                      key: const ValueKey('sub_form_amount'),
                                      controller: _amountController,
                                      keyboardType: const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      style: CoinPouchTypography.kpiMoney(context),
                                      decoration: InputDecoration(
                                        labelText: l10n.fieldAmountLabel,
                                        prefixText:
                                            '${CurrencyRegistry.of(_currencyCode).symbol} ',
                                      ),
                                      onChanged: (_) => _markDirty(),
                                      validator: (value) {
                                        final parsed = Money.tryParse(
                                          value ?? '',
                                          currencyCode: _currencyCode,
                                        );
                                        if (parsed == null || !parsed.isPositive) {
                                          return l10n.errorAmountRequired;
                                        }
                                        return null;
                                      },
                                    );

                                    final stackCurrency =
                                        MediaQuery.textScalerOf(context).scale(16) >= 24 ||
                                        fieldConstraints.maxWidth < 320;
                                    if (stackCurrency) {
                                      return Column(
                                        crossAxisAlignment: CrossAxisAlignment.stretch,
                                        children: [
                                          currencyField,
                                          const SizedBox(height: CoinPouchSpacing.md),
                                          amountField,
                                        ],
                                      );
                                    }

                                    return Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        SizedBox(width: 136, child: currencyField),
                                        const SizedBox(width: CoinPouchSpacing.sm),
                                        Expanded(child: amountField),
                                      ],
                                    );
                                  },
                                ),
                                const SizedBox(height: CoinPouchSpacing.md),

                                // 3. Billing Cycle
                                Text(
                                  l10n.subsBillingCycleLabel,
                                  style: theme.textTheme.titleSmall,
                                ),
                                const SizedBox(height: CoinPouchSpacing.xs),
                                Wrap(
                                  spacing: CoinPouchSpacing.xs,
                                  runSpacing: CoinPouchSpacing.xs,
                                  children: [
                                    for (final cycle in BillingCycle.values)
                                      ChoiceChip(
                                        key: ValueKey('sub_form_cycle_${cycle.name}'),
                                        selected: _billingCycle == cycle,
                                        onSelected: (_) {
                                          setState(() {
                                            _billingCycle = cycle;
                                            _isDirty = true;
                                          });
                                        },
                                        label: Text(billingCycleLabel(cycle, l10n)),
                                      ),
                                  ],
                                ),
                                if (_billingCycle == BillingCycle.customDays) ...[
                                  const SizedBox(height: CoinPouchSpacing.md),
                                  TextFormField(
                                    key: const ValueKey('sub_form_custom_days'),
                                    controller: _customDaysController,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                    style: theme.textTheme.bodyLarge?.tabular,
                                    decoration: InputDecoration(
                                      labelText: l10n.subsCustomDaysLabel,
                                    ),
                                    onChanged: (_) => _markDirty(),
                                    validator: (value) {
                                      if (_billingCycle != BillingCycle.customDays) {
                                        return null;
                                      }
                                      final days = int.tryParse(value?.trim() ?? '');
                                      if (days == null || days < 1 || days > 3650) {
                                        return l10n.errorCustomDaysInvalid;
                                      }
                                      return null;
                                    },
                                  ),
                                ],
                                const SizedBox(height: CoinPouchSpacing.md),

                                // 4. Next Billing Date
                                _DatePickerField(
                                  key: const ValueKey('sub_form_next_billing_date'),
                                  label: l10n.subsNextBillingLabel,
                                  valueText: formatCalendarDate(_nextBillingDateUtc),
                                  onTap: () => _pickDate(isTrialEnd: false),
                                ),
                                const SizedBox(height: CoinPouchSpacing.md),

                                // 5. Free Trial Toggle & Trial End Date
                                ElevatedSurfaceCard(
                                  child: Material(
                                    type: MaterialType.transparency,
                                    child: Column(
                                      children: [
                                        SwitchListTile(
                                          key: const ValueKey('sub_form_trial_switch'),
                                          title: Text(l10n.subsFreeTrialToggle),
                                          secondary: const Icon(Icons.timer_outlined),
                                          value: _isTrial,
                                          onChanged: (enabled) {
                                            setState(() {
                                              _isTrial = enabled;
                                              if (enabled) {
                                                _trialEndsDateUtc ??= _nextBillingDateUtc;
                                                if (!_remindDaysCustomized) {
                                                  _selectedRemindDays = {3, 1, 0};
                                                }
                                              }
                                              _isDirty = true;
                                            });
                                          },
                                        ),
                                        if (_isTrial)
                                          Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                              CoinPouchSpacing.md,
                                              0,
                                              CoinPouchSpacing.md,
                                              CoinPouchSpacing.md,
                                            ),
                                            child: _DatePickerField(
                                              key: const ValueKey('sub_form_trial_end_date'),
                                              label: l10n.subsTrialEndsLabel,
                                              valueText: formatCalendarDate(
                                                _trialEndsDateUtc ?? _nextBillingDateUtc,
                                              ),
                                              onTap: () => _pickDate(isTrialEnd: true),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: CoinPouchSpacing.md),

                                // 6. Remind Days Multi-Select Chips (7/3/1/0)
                                Text(
                                  l10n.subsReminderOffsetsLabel,
                                  style: theme.textTheme.titleSmall,
                                ),
                                const SizedBox(height: CoinPouchSpacing.xs),
                                Wrap(
                                  spacing: CoinPouchSpacing.xs,
                                  runSpacing: CoinPouchSpacing.xs,
                                  children: [
                                    for (final offset in _availableRemindOffsets)
                                      FilterChip(
                                        key: ValueKey('sub_form_remind_$offset'),
                                        selected: _selectedRemindDays.contains(offset),
                                        onSelected: (selected) {
                                          setState(() {
                                            _remindDaysCustomized = true;
                                            if (selected) {
                                              _selectedRemindDays.add(offset);
                                            } else {
                                              _selectedRemindDays.remove(offset);
                                            }
                                            _isDirty = true;
                                          });
                                        },
                                        label: Text(
                                          remindOffsetLabel(offset, l10n),
                                          style: theme.textTheme.labelLarge?.tabular,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: CoinPouchSpacing.md),

                                // 7. Payment Channel
                                DropdownButtonFormField<BillingChannel>(
                                  key: ValueKey('sub_form_channel_${_channel.name}'),
                                  initialValue: _channel,
                                  isExpanded: true,
                                  decoration: InputDecoration(
                                    labelText: l10n.subsPaymentChannelLabel,
                                    prefixIcon: const Icon(Icons.payment_rounded),
                                  ),
                                  items: [
                                    for (final channel in BillingChannel.values)
                                      DropdownMenuItem<BillingChannel>(
                                        value: channel,
                                        child: Text(billingChannelLabel(channel, l10n)),
                                      ),
                                  ],
                                  onChanged: (value) {
                                    if (value != null) {
                                      setState(() {
                                        _channel = value;
                                        _isDirty = true;
                                      });
                                    }
                                  },
                                ),
                                const SizedBox(height: CoinPouchSpacing.md),

                                // 8. Category Chips
                                Text(
                                  l10n.fieldCategoryLabel,
                                  style: theme.textTheme.titleSmall,
                                ),
                                const SizedBox(height: CoinPouchSpacing.xs),
                                Wrap(
                                  spacing: CoinPouchSpacing.xs,
                                  runSpacing: CoinPouchSpacing.xs,
                                  children: [
                                    for (final category in SubscriptionCategory.values)
                                      ChoiceChip(
                                        avatar: Icon(
                                          subscriptionCategoryIcon(category),
                                          size: CoinPouchIconSize.xs,
                                        ),
                                        selected: _category == category,
                                        onSelected: (_) {
                                          setState(() {
                                            _category = category;
                                            _isDirty = true;
                                          });
                                        },
                                        label: Text(subscriptionCategoryLabel(category, l10n)),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: CoinPouchSpacing.md),

                                // 9. Cancel Guide Memo
                                TextFormField(
                                  key: const ValueKey('sub_form_cancel_guide'),
                                  controller: _cancelGuideController,
                                  minLines: 2,
                                  maxLines: 4,
                                  decoration: InputDecoration(
                                    labelText: l10n.subsCancelGuideLabel,
                                    hintText: l10n.subsCancelGuideHint,
                                    prefixIcon: const Icon(Icons.route_rounded),
                                  ),
                                  onChanged: (_) => _markDirty(),
                                ),
                                const SizedBox(height: CoinPouchSpacing.md),

                                // 10. Notes
                                TextFormField(
                                  key: const ValueKey('sub_form_notes'),
                                  controller: _notesController,
                                  minLines: 2,
                                  maxLines: 4,
                                  decoration: InputDecoration(
                                    labelText: l10n.fieldNotesLabel,
                                    prefixIcon: const Icon(Icons.notes_rounded),
                                  ),
                                  onChanged: (_) => _markDirty(),
                                ),

                                if (widget.isEditing) ...[
                                  const SizedBox(height: CoinPouchSpacing.md),
                                  Wrap(
                                    spacing: CoinPouchSpacing.xs,
                                    runSpacing: CoinPouchSpacing.xs,
                                    children: [
                                      for (final status in SubscriptionStatus.values)
                                        ChoiceChip(
                                          selected: _status == status,
                                          onSelected: (_) {
                                            setState(() {
                                              _status = status;
                                              _isDirty = true;
                                            });
                                          },
                                          label: Text(
                                            switch (status) {
                                              SubscriptionStatus.active => l10n.statusSubActive,
                                              SubscriptionStatus.pendingCancel =>
                                                l10n.statusSubPendingCancel,
                                              SubscriptionStatus.cancelled =>
                                                l10n.statusSubCancelled,
                                            },
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                                const SizedBox(height: CoinPouchSpacing.xl),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Pinned Save Bar
                    Container(
                      decoration: BoxDecoration(
                        color: colorScheme.surface,
                        border: Border(
                          top: BorderSide(color: colorScheme.outlineVariant),
                        ),
                      ),
                      padding: const EdgeInsets.all(CoinPouchSpacing.md),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: CoinPouchBreakpoints.tabletSheetMaxWidth,
                          ),
                          child: SizedBox(
                            width: double.infinity,
                            height: 52,
                            child: FilledButton(
                              key: const ValueKey('sub_form_save'),
                              onPressed: _isSaving ? null : _handleSave,
                              child: _isSaving
                                  ? Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(strokeWidth: 2),
                                        ),
                                        const SizedBox(width: CoinPouchSpacing.xs),
                                        Text(l10n.receiptSavingCta),
                                      ],
                                    )
                                  : Text(l10n.actionSave),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  void _markDirty() {
    if (!_isDirty) {
      setState(() => _isDirty = true);
    }
  }
}

class _DatePickerField extends StatelessWidget {
  const _DatePickerField({
    super.key,
    required this.label,
    required this.valueText,
    required this.onTap,
  });

  final String label;
  final String valueText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: CoinPouchRadius.cardBorderRadius,
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.calendar_today_rounded),
          suffixIcon: const Icon(Icons.edit_calendar_outlined),
        ),
        child: Text(
          valueText,
          style: theme.textTheme.bodyLarge?.tabular,
        ),
      ),
    );
  }
}

class _TemplateQuickStrip extends StatelessWidget {
  const _TemplateQuickStrip({
    required this.templates,
    required this.localeCode,
    required this.selectedTemplateKey,
    required this.onSelectTemplate,
    required this.onSelectCustom,
    required this.onOpenPickerSheet,
  });

  final List<SubscriptionTemplate> templates;
  final String localeCode;
  final String? selectedTemplateKey;
  final ValueChanged<SubscriptionTemplate> onSelectTemplate;
  final VoidCallback onSelectCustom;
  final VoidCallback onOpenPickerSheet;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final preferChina = localeCode.toLowerCase().startsWith('zh');
    final ordered = [
      ...templates.where(
        (t) =>
            t.region ==
            (preferChina ? SubscriptionTemplateRegion.china : SubscriptionTemplateRegion.global),
      ),
      ...templates.where(
        (t) =>
            t.region !=
            (preferChina ? SubscriptionTemplateRegion.china : SubscriptionTemplateRegion.global),
      ),
    ];
    final quickPresets = ordered.take(6).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: l10n.subsTemplatesHeader,
          trailing: OutlinedButton.icon(
            key: const ValueKey('sub_form_open_templates'),
            onPressed: onOpenPickerSheet,
            icon: const Icon(Icons.search_rounded, size: CoinPouchIconSize.sm),
            label: Text(l10n.commonAll),
          ),
        ),
        const SizedBox(height: CoinPouchSpacing.xs),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ChoiceChip(
                key: const ValueKey('sub_template_chip_custom'),
                selected: selectedTemplateKey == null,
                onSelected: (_) => onSelectCustom(),
                label: Text(l10n.subsTemplateCustom),
              ),
              for (final template in quickPresets) ...[
                const SizedBox(width: CoinPouchSpacing.xs),
                ChoiceChip(
                  key: ValueKey('sub_template_chip_${template.key}'),
                  avatar: Icon(
                    subscriptionCategoryIcon(template.category),
                    size: CoinPouchIconSize.xs,
                  ),
                  selected: selectedTemplateKey == template.key,
                  onSelected: (_) => onSelectTemplate(template),
                  label: Text(template.localizedName(localeCode)),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _TemplatePickerSheetBody extends StatefulWidget {
  const _TemplatePickerSheetBody({required this.templates});

  final List<SubscriptionTemplate> templates;

  @override
  State<_TemplatePickerSheetBody> createState() => _TemplatePickerSheetBodyState();
}

class _TemplatePickerSheetBodyState extends State<_TemplatePickerSheetBody> {
  final _searchController = TextEditingController();
  SubscriptionCategory? _selectedCategory;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final localeCode = Localizations.maybeLocaleOf(context)?.languageCode ?? 'en';
    final preferChina = localeCode.toLowerCase().startsWith('zh');

    final query = _searchController.text;
    final filtered = widget.templates
        .where((t) {
          if (_selectedCategory != null && t.category != _selectedCategory) {
            return false;
          }
          return t.matchesQuery(query);
        })
        .toList(growable: false);

    final ordered = [
      ...filtered.where(
        (t) =>
            t.region ==
            (preferChina ? SubscriptionTemplateRegion.china : SubscriptionTemplateRegion.global),
      ),
      ...filtered.where(
        (t) =>
            t.region !=
            (preferChina ? SubscriptionTemplateRegion.china : SubscriptionTemplateRegion.global),
      ),
    ];

    final maxSheetHeight = MediaQuery.sizeOf(context).height * 0.8;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: maxSheetHeight,
          maxWidth: CoinPouchBreakpoints.tabletSheetMaxWidth,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            CoinPouchSpacing.md,
            0,
            CoinPouchSpacing.md,
            CoinPouchSpacing.md + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.subsTemplatesHeader,
                      style: theme.textTheme.headlineSmall,
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.actionClose,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: CoinPouchSpacing.xs),
              TextField(
                key: const ValueKey('template_picker_search'),
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: l10n.subsTemplatesSearchHint,
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: query.isNotEmpty
                      ? IconButton(
                          tooltip: l10n.actionClearFilter,
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.close_rounded),
                        )
                      : null,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: CoinPouchSpacing.xs),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoiceChip(
                      selected: _selectedCategory == null,
                      onSelected: (_) => setState(() => _selectedCategory = null),
                      label: Text(l10n.commonAll),
                    ),
                    for (final category in SubscriptionCategory.values) ...[
                      const SizedBox(width: CoinPouchSpacing.xs),
                      ChoiceChip(
                        selected: _selectedCategory == category,
                        onSelected: (_) => setState(() => _selectedCategory = category),
                        label: Text(subscriptionCategoryLabel(category, l10n)),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: CoinPouchSpacing.sm),
              Expanded(
                child: ordered.isEmpty
                    ? Center(
                        child: Text(
                          l10n.subsFilterEmpty(query),
                          style: theme.textTheme.bodyMedium,
                        ),
                      )
                    : ListView.separated(
                        itemCount: ordered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: CoinPouchSpacing.xs),
                        itemBuilder: (context, index) {
                          final template = ordered[index];
                          return ElevatedSurfaceCard(
                            key: ValueKey('template_sheet_item_${template.key}'),
                            onTap: () => Navigator.of(context).pop(template),
                            padding: const EdgeInsets.all(CoinPouchSpacing.sm),
                            child: Row(
                              children: [
                                CategorySquircle.byKey(
                                  categoryKey: template.category.dbValue,
                                  size: CategorySquircleSize.standard,
                                ),
                                const SizedBox(width: CoinPouchSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        template.localizedName(localeCode),
                                        style: theme.textTheme.titleSmall,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${billingChannelLabel(template.defaultChannel, l10n)} · ${template.localizedCancelGuide(localeCode)}',
                                        style: theme.textTheme.bodySmall,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: CoinPouchSpacing.sm),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    MoneyText(
                                      template.suggestedAmount,
                                      showCode: true,
                                      style: CoinPouchTypography.ledgerMoney(context),
                                      textAlign: TextAlign.end,
                                    ),
                                    Text(
                                      billingCycleLabel(template.defaultBillingCycle, l10n),
                                      style: theme.textTheme.labelSmall,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
