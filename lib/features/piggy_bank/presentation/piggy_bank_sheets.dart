import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/l10n_extensions.dart';
import '../../../app/theme/leakguard_theme.dart';
import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/widgets.dart';
import '../../ledger/data/ledger_providers.dart'
    show ledgerBaseCurrencyProvider, ledgerClockProvider;
import '../../ledger/presentation/ledger_ui_helpers.dart';
import '../data/piggy_bank_providers.dart';
import '../domain/piggy_bank_models.dart';
import 'piggy_bank_visuals.dart';

enum _OutflowMode { spend, withdraw }

Future<T?> _showFrostedPiggySheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  final enterDuration = LeakGuardMotion.resolveDuration(
    context,
    LeakGuardMotion.sheetEnter,
  );
  final exitDuration = LeakGuardMotion.resolveDuration(
    context,
    LeakGuardMotion.sheetExit,
  );

  return showModalBottomSheet<T>(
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
    builder: builder,
  );
}

/// Opens the frosted Liquid Glass sheet to create a new [SavingsJar] or edit
/// an [existingJar].
Future<SavingsJar?> showPiggyJarEditorSheet(
  BuildContext context, {
  SavingsJar? existingJar,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  return _showFrostedPiggySheet<SavingsJar>(
    context,
    builder: (_) => _PiggyJarEditorSheet(
      existingJar: existingJar,
      messenger: messenger,
    ),
  );
}

/// Opens the frosted Liquid Glass Deposit sheet for [summary].
Future<bool?> showPiggyDepositSheet(
  BuildContext context, {
  required SavingsJarSummary summary,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  return _showFrostedPiggySheet<bool>(
    context,
    builder: (_) => _PiggyDepositSheet(
      summary: summary,
      messenger: messenger,
    ),
  );
}

/// Opens the frosted Liquid Glass Spend / Withdraw sheet for [summary].
Future<bool?> showPiggySpendWithdrawSheet(
  BuildContext context, {
  required SavingsJarSummary summary,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  return _showFrostedPiggySheet<bool>(
    context,
    builder: (_) => _PiggySpendWithdrawSheet(
      summary: summary,
      messenger: messenger,
    ),
  );
}

/// Opens the frosted Liquid Glass Jar Detail & Activity sheet for [summary].
Future<void> showPiggyJarDetailSheet(
  BuildContext context, {
  required SavingsJarSummary summary,
}) {
  final parentContext = context;
  final messenger = ScaffoldMessenger.maybeOf(context);
  return _showFrostedPiggySheet<void>(
    context,
    builder: (_) => _PiggyJarDetailSheet(
      initialSummary: summary,
      parentContext: parentContext,
      messenger: messenger,
    ),
  );
}

// -----------------------------------------------------------------------------
// Sheet Frame Helper
// -----------------------------------------------------------------------------

class _FrostedSheetFrame extends StatelessWidget {
  const _FrostedSheetFrame({
    required this.title,
    required this.child,
    this.trailing,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = context.l10n;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: maxHeight,
            maxWidth: LeakGuardBreakpoints.tabletSheetMaxWidth,
          ),
          child: GlassSurface(
            variant: GlassSurfaceVariant.sheet,
            borderRadius: LeakGuardRadius.sheetTopBorderRadius,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  LeakGuardSpacing.md,
                  LeakGuardSpacing.xs,
                  LeakGuardSpacing.md,
                  LeakGuardSpacing.md,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        margin: const EdgeInsets.only(
                          bottom: LeakGuardSpacing.sm,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.onSurfaceVariant.withValues(
                            alpha: 0.35,
                          ),
                          borderRadius: LeakGuardRadius.pillBorderRadius,
                        ),
                      ),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                title,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (subtitle != null &&
                                  subtitle!.isNotEmpty) ...<Widget>[
                                const SizedBox(height: 2),
                                Text(
                                  subtitle!,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        ?trailing,
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          tooltip: l10n.actionClose,
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: LeakGuardSpacing.sm),
                    Flexible(child: child),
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

// -----------------------------------------------------------------------------
// 1. Create / Edit Jar Sheet
// -----------------------------------------------------------------------------

class _PiggyJarEditorSheet extends ConsumerStatefulWidget {
  const _PiggyJarEditorSheet({
    this.existingJar,
    this.messenger,
  });

  final SavingsJar? existingJar;
  final ScaffoldMessengerState? messenger;

  @override
  ConsumerState<_PiggyJarEditorSheet> createState() =>
      _PiggyJarEditorSheetState();
}

class _PiggyJarEditorSheetState extends ConsumerState<_PiggyJarEditorSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _targetController;
  late String _iconKey;
  late String _colorKey;
  String? _nameError;
  String? _targetError;
  bool _saving = false;

  bool get _isEditing => widget.existingJar != null;

  @override
  void initState() {
    super.initState();
    final jar = widget.existingJar;
    _nameController = TextEditingController(text: jar?.name ?? '');
    _targetController = TextEditingController(
      text: jar?.targetAmount?.toDecimalString() ?? '',
    );
    _iconKey = jar?.iconKey ?? kPiggyJarIconOptions.first.key;
    _colorKey = jar?.colorKey ?? kPiggyJarColorOptions.first.key;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _targetController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) {
      return;
    }
    final l10n = context.l10n;
    final trimmedName = _nameController.text.trim();
    if (trimmedName.isEmpty) {
      setState(() => _nameError = l10n.commonRequired);
      return;
    }

    final String currencyCode =
        widget.existingJar?.currency ?? ref.read(ledgerBaseCurrencyProvider);
    final rawTarget = _targetController.text.trim();
    int? targetMinor;
    if (rawTarget.isNotEmpty) {
      final parsed = Money.tryParse(
        rawTarget,
        currencyCode: currencyCode,
        allowTruncatingZeroFraction: true,
      );
      if (parsed == null || !parsed.isPositive) {
        setState(() {
          _nameError = null;
          _targetError = l10n.ledgerCalcErrorPositive;
        });
        return;
      }
      targetMinor = parsed.amountMinor;
    }

    setState(() {
      _nameError = null;
      _targetError = null;
      _saving = true;
    });

    try {
      final service = ref.read(piggyBankServiceProvider);
      final SavingsJar saved;
      if (_isEditing) {
        saved = await service.updateJar(
          jarId: widget.existingJar!.id,
          name: trimmedName,
          iconKey: _iconKey,
          colorKey: _colorKey,
          targetAmountMinor: targetMinor,
          clearTargetAmount: targetMinor == null,
        );
      } else {
        saved = await service.createJar(
          name: trimmedName,
          iconKey: _iconKey,
          colorKey: _colorKey,
          targetAmountMinor: targetMinor,
          currency: currencyCode,
        );
      }
      unawaited(LeakGuardHaptics.confirm());
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(saved);
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
        _nameError = l10n.errorDatabaseLoad;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = context.l10n;
    final brightness = theme.brightness;
    final selectedColor = resolvePiggyJarColor(_colorKey);
    final String currencyCode =
        widget.existingJar?.currency ?? ref.watch(ledgerBaseCurrencyProvider);
    final currencyInfo = CurrencyRegistry.of(currencyCode);

    return _FrostedSheetFrame(
      title: _isEditing ? l10n.piggyEditJar : l10n.piggyNewJar,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            TextField(
              key: const Key('piggy_jar_name_field'),
              controller: _nameController,
              maxLength: 40,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: l10n.piggyJarNameLabel,
                hintText: l10n.piggyJarNameHint,
                errorText: _nameError,
                counterText: '',
              ),
              onChanged: (_) {
                if (_nameError != null) {
                  setState(() => _nameError = null);
                }
              },
            ),
            const SizedBox(height: LeakGuardSpacing.sm),
            TextField(
              key: const Key('piggy_jar_target_field'),
              controller: _targetController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.done,
              style: theme.textTheme.titleMedium?.tabular,
              decoration: InputDecoration(
                labelText: l10n.piggyJarTargetLabel,
                prefixText: '${currencyInfo.symbol} ',
                errorText: _targetError,
              ),
              onChanged: (_) {
                if (_targetError != null) {
                  setState(() => _targetError = null);
                }
              },
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: LeakGuardSpacing.md),
            Wrap(
              spacing: LeakGuardSpacing.xs,
              runSpacing: LeakGuardSpacing.xs,
              children: <Widget>[
                for (final option in kPiggyJarIconOptions)
                  _SelectableIconChip(
                    key: ValueKey<String>('piggy_icon_${option.key}'),
                    icon: option.icon,
                    selected: _iconKey == option.key,
                    accentColor: selectedColor.accentFor(brightness),
                    containerColor: selectedColor.containerFor(brightness),
                    onTap: () {
                      LeakGuardHaptics.selection();
                      setState(() => _iconKey = option.key);
                    },
                  ),
              ],
            ),
            const SizedBox(height: LeakGuardSpacing.sm),
            Wrap(
              spacing: LeakGuardSpacing.xs,
              runSpacing: LeakGuardSpacing.xs,
              children: <Widget>[
                for (final option in kPiggyJarColorOptions)
                  _SelectableColorSwatch(
                    key: ValueKey<String>('piggy_color_${option.key}'),
                    color: option.accentFor(brightness),
                    selected: _colorKey == option.key,
                    ringColor: colorScheme.onSurface,
                    onTap: () {
                      LeakGuardHaptics.selection();
                      setState(() => _colorKey = option.key);
                    },
                  ),
              ],
            ),
            const SizedBox(height: LeakGuardSpacing.lg),
            FilledButton.icon(
              key: const Key('piggy_jar_save_button'),
              onPressed: _saving ? null : _submit,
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
    );
  }
}

class _SelectableIconChip extends StatelessWidget {
  const _SelectableIconChip({
    super.key,
    required this.icon,
    required this.selected,
    required this.accentColor,
    required this.containerColor,
    required this.onTap,
  });

  final IconData icon;
  final bool selected;
  final Color accentColor;
  final Color containerColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    const radius = BorderRadius.all(Radius.circular(12));

    return Material(
      color: selected ? containerColor : colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: selected ? accentColor : colorScheme.outlineVariant,
          width: selected ? 1.6 : 1.0,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(
            icon,
            size: 22,
            color: selected ? accentColor : colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _SelectableColorSwatch extends StatelessWidget {
  const _SelectableColorSwatch({
    super.key,
    required this.color,
    required this.selected,
    required this.ringColor,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final Color ringColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: SizedBox(
        width: 48,
        height: 48,
        child: Center(
          child: AnimatedContainer(
            duration: LeakGuardMotion.resolveDuration(
              context,
              LeakGuardMotion.stateChange,
            ),
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? ringColor : Colors.transparent,
                width: 2.2,
              ),
            ),
            child: selected
                ? const Icon(
                    Icons.check_rounded,
                    size: 16,
                    color: Colors.white,
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 2. Deposit Sheet
// -----------------------------------------------------------------------------

class _PiggyDepositSheet extends ConsumerStatefulWidget {
  const _PiggyDepositSheet({
    required this.summary,
    this.messenger,
  });

  final SavingsJarSummary summary;
  final ScaffoldMessengerState? messenger;

  @override
  ConsumerState<_PiggyDepositSheet> createState() => _PiggyDepositSheetState();
}

class _PiggyDepositSheetState extends ConsumerState<_PiggyDepositSheet> {
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  String? _amountError;
  bool _saving = false;

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) {
      return;
    }
    final l10n = context.l10n;
    final jar = widget.summary.jar;
    final parsed = Money.tryParse(
      _amountController.text.trim(),
      currencyCode: jar.currency,
      allowTruncatingZeroFraction: true,
    );
    if (parsed == null || !parsed.isPositive) {
      setState(() => _amountError = l10n.ledgerCalcErrorPositive);
      return;
    }

    setState(() {
      _amountError = null;
      _saving = true;
    });

    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
    final formattedAmount = parsed.format(locale: locale);

    try {
      final nowUtc = ref.read(ledgerClockProvider)();
      await ref.read(piggyBankServiceProvider).depositToJar(
        jarId: jar.id,
        amountMinor: parsed.amountMinor,
        currency: jar.currency,
        occurredAtUtc: nowUtc,
        title: _noteController.text.trim(),
        notes: _noteController.text.trim(),
      );
      unawaited(LeakGuardHaptics.confirm());
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
      showLeakGuardSnackBarWithMessenger(
        widget.messenger,
        message: l10n.piggyDepositSuccess(formattedAmount, jar.name),
      );
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
        _amountError = l10n.errorDatabaseLoad;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final jar = widget.summary.jar;
    final currencyInfo = CurrencyRegistry.of(jar.currency);
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';

    return _FrostedSheetFrame(
      title: l10n.piggyDepositTitle,
      subtitle:
          '${jar.name} · ${l10n.piggyBalanceLabel} ${widget.summary.balance.format(locale: locale)}',
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            TextField(
              key: const Key('piggy_deposit_amount_field'),
              controller: _amountController,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.next,
              style: theme.textTheme.headlineSmall?.tabular,
              decoration: InputDecoration(
                labelText: l10n.piggyAmountLabel,
                prefixText: '${currencyInfo.symbol} ',
                errorText: _amountError,
              ),
              onChanged: (_) {
                if (_amountError != null) {
                  setState(() => _amountError = null);
                }
              },
            ),
            const SizedBox(height: LeakGuardSpacing.sm),
            TextField(
              key: const Key('piggy_deposit_note_field'),
              controller: _noteController,
              maxLength: 80,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: l10n.piggyNoteLabel,
                counterText: '',
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: LeakGuardSpacing.lg),
            FilledButton.icon(
              key: const Key('piggy_deposit_submit_button'),
              onPressed: _saving ? null : _submit,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.savings_rounded),
              label: Text(l10n.piggyDepositAction),
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 3. Spend / Withdraw Sheet
// -----------------------------------------------------------------------------

class _PiggySpendWithdrawSheet extends ConsumerStatefulWidget {
  const _PiggySpendWithdrawSheet({
    required this.summary,
    this.messenger,
  });

  final SavingsJarSummary summary;
  final ScaffoldMessengerState? messenger;

  @override
  ConsumerState<_PiggySpendWithdrawSheet> createState() =>
      _PiggySpendWithdrawSheetState();
}

class _PiggySpendWithdrawSheetState
    extends ConsumerState<_PiggySpendWithdrawSheet> {
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  _OutflowMode _mode = _OutflowMode.spend;
  bool _alsoLogExpense = true;
  LedgerCategory _selectedCategory = LedgerCategory.shopping;
  String? _amountError;
  bool _saving = false;

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) {
      return;
    }
    final l10n = context.l10n;
    final jar = widget.summary.jar;
    final parsed = Money.tryParse(
      _amountController.text.trim(),
      currencyCode: jar.currency,
      allowTruncatingZeroFraction: true,
    );
    if (parsed == null || !parsed.isPositive) {
      setState(() => _amountError = l10n.ledgerCalcErrorPositive);
      return;
    }
    if (parsed.amountMinor > widget.summary.balanceMinor) {
      setState(() => _amountError = l10n.piggyInsufficientBalance);
      return;
    }

    setState(() {
      _amountError = null;
      _saving = true;
    });

    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
    final formattedAmount = parsed.format(locale: locale);
    final noteText = _noteController.text.trim();

    try {
      final nowUtc = ref.read(ledgerClockProvider)();
      final service = ref.read(piggyBankServiceProvider);
      final String toastMessage;

      if (_mode == _OutflowMode.spend) {
        final merchant = noteText.isNotEmpty ? noteText : jar.name;
        await service.spendFromJar(
          jarId: jar.id,
          amountMinor: parsed.amountMinor,
          currency: jar.currency,
          occurredAtUtc: nowUtc,
          category: _selectedCategory,
          merchant: merchant,
          notes: noteText,
          alsoLogExpense: _alsoLogExpense,
          baseCurrency: ref.read(ledgerBaseCurrencyProvider),
        );
        toastMessage = l10n.piggySpendSuccess(formattedAmount, jar.name);
      } else {
        await service.withdrawFromJar(
          jarId: jar.id,
          amountMinor: parsed.amountMinor,
          currency: jar.currency,
          occurredAtUtc: nowUtc,
          title: noteText,
          notes: noteText,
        );
        toastMessage = l10n.piggyWithdrawSuccess(formattedAmount, jar.name);
      }

      unawaited(LeakGuardHaptics.confirm());
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
      showLeakGuardSnackBarWithMessenger(
        widget.messenger,
        message: toastMessage,
      );
    } on InsufficientJarBalanceException {
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
        _amountError = l10n.piggyInsufficientBalance;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
        _amountError = l10n.errorDatabaseLoad;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = context.l10n;
    final jar = widget.summary.jar;
    final currencyInfo = CurrencyRegistry.of(jar.currency);
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
    final isSpend = _mode == _OutflowMode.spend;

    return _FrostedSheetFrame(
      title: isSpend ? l10n.piggySpendTitle : l10n.piggyWithdrawTitle,
      subtitle:
          '${jar.name} · ${l10n.piggyBalanceLabel} ${widget.summary.balance.format(locale: locale)}',
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SegmentedButton<_OutflowMode>(
              segments: <ButtonSegment<_OutflowMode>>[
                ButtonSegment<_OutflowMode>(
                  value: _OutflowMode.spend,
                  icon: const Icon(Icons.shopping_bag_outlined, size: 18),
                  label: Text(l10n.piggySpendAction),
                ),
                ButtonSegment<_OutflowMode>(
                  value: _OutflowMode.withdraw,
                  icon: const Icon(Icons.output_rounded, size: 18),
                  label: Text(l10n.piggyWithdrawAction),
                ),
              ],
              selected: <_OutflowMode>{_mode},
              onSelectionChanged: (selection) {
                if (selection.isEmpty) {
                  return;
                }
                LeakGuardHaptics.selection();
                setState(() {
                  _mode = selection.first;
                  _amountError = null;
                });
              },
            ),
            const SizedBox(height: LeakGuardSpacing.md),
            TextField(
              key: const Key('piggy_spend_amount_field'),
              controller: _amountController,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.next,
              style: theme.textTheme.headlineSmall?.tabular,
              decoration: InputDecoration(
                labelText: l10n.piggyAmountLabel,
                prefixText: '${currencyInfo.symbol} ',
                errorText: _amountError,
              ),
              onChanged: (_) {
                if (_amountError != null) {
                  setState(() => _amountError = null);
                }
              },
            ),
            const SizedBox(height: LeakGuardSpacing.sm),
            TextField(
              key: const Key('piggy_spend_note_field'),
              controller: _noteController,
              maxLength: 80,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: l10n.piggyNoteLabel,
                counterText: '',
              ),
            ),
            if (isSpend) ...<Widget>[
              const SizedBox(height: LeakGuardSpacing.sm),
              Material(
                color: colorScheme.surfaceContainerLowest.withValues(
                  alpha: 0.72,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: LeakGuardRadius.cardBorderRadius,
                  side: BorderSide(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.65),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: SwitchListTile(
                  key: const Key('piggy_also_log_expense_switch'),
                  value: _alsoLogExpense,
                  onChanged: (value) {
                    LeakGuardHaptics.selection();
                    setState(() => _alsoLogExpense = value);
                  },
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: LeakGuardSpacing.sm,
                  ),
                  title: Text(
                    l10n.piggyAlsoLogExpense,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              if (_alsoLogExpense) ...<Widget>[
                const SizedBox(height: LeakGuardSpacing.sm),
                Text(
                  l10n.piggyCategoryLabel,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: LeakGuardSpacing.xs),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: <Widget>[
                      for (
                        var i = 0;
                        i < LedgerCategory.expenseCategories.length;
                        i++
                      ) ...<Widget>[
                        if (i > 0) const SizedBox(width: LeakGuardSpacing.xs),
                        ChoiceChip(
                          key: ValueKey<String>(
                            'piggy_spend_cat_${LedgerCategory.expenseCategories[i].dbValue}',
                          ),
                          label: Text(
                            ledgerCategoryLabel(
                              l10n,
                              LedgerCategory.expenseCategories[i],
                            ),
                          ),
                          selected:
                              _selectedCategory ==
                              LedgerCategory.expenseCategories[i],
                          onSelected: (_) {
                            LeakGuardHaptics.selection();
                            setState(
                              () => _selectedCategory =
                                  LedgerCategory.expenseCategories[i],
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
            const SizedBox(height: LeakGuardSpacing.lg),
            FilledButton.icon(
              key: const Key('piggy_spend_submit_button'),
              onPressed: _saving ? null : _submit,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      isSpend
                          ? Icons.shopping_bag_rounded
                          : Icons.output_rounded,
                    ),
              label: Text(
                isSpend ? l10n.piggySpendAction : l10n.piggyWithdrawAction,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 4. Jar Detail & Activity Sheet
// -----------------------------------------------------------------------------

class _PiggyJarDetailSheet extends ConsumerWidget {
  const _PiggyJarDetailSheet({
    required this.initialSummary,
    required this.parentContext,
    this.messenger,
  });

  final SavingsJarSummary initialSummary;
  final BuildContext parentContext;
  final ScaffoldMessengerState? messenger;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;
    final l10n = context.l10n;
    final brightness = theme.brightness;

    final overviewAsync = ref.watch(piggyBankOverviewProvider);
    final liveSummary = overviewAsync.asData?.value.jars
            .cast<SavingsJarSummary?>()
            .firstWhere(
              (s) => s?.jar.id == initialSummary.jar.id,
              orElse: () => null,
            ) ??
        initialSummary;
    final jar = liveSummary.jar;
    final jarColor = resolvePiggyJarColor(jar.colorKey);
    final entriesAsync = ref.watch(jarEntriesStreamProvider(jar.id));

    Future<void> confirmDelete() async {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: Text(l10n.piggyDeleteJar),
            content: Text(l10n.piggyDeleteJarConfirm(jar.name)),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(l10n.actionCancel),
              ),
              FilledButton(
                key: const Key('piggy_delete_confirm_button'),
                style: FilledButton.styleFrom(
                  backgroundColor: colorScheme.error,
                  foregroundColor: colorScheme.onError,
                ),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(l10n.actionDelete),
              ),
            ],
          );
        },
      );
      if (confirmed != true || !context.mounted) {
        return;
      }
      await ref.read(piggyBankServiceProvider).deleteJar(jar.id);
      unawaited(LeakGuardHaptics.confirm());
      if (context.mounted) {
        Navigator.of(context).pop();
      }
    }

    return _FrostedSheetFrame(
      title: jar.name,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          IconButton(
            key: const Key('piggy_detail_edit_button'),
            tooltip: l10n.piggyEditJar,
            onPressed: () {
              LeakGuardHaptics.selection();
              Navigator.of(context).pop();
              if (parentContext.mounted) {
                unawaited(
                  showPiggyJarEditorSheet(parentContext, existingJar: jar),
                );
              }
            },
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            key: const Key('piggy_detail_delete_button'),
            tooltip: l10n.piggyDeleteJar,
            onPressed: confirmDelete,
            icon: Icon(Icons.delete_outline_rounded, color: colorScheme.error),
          ),
        ],
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            ElevatedSurfaceCard(
              padding: const EdgeInsets.all(LeakGuardSpacing.md),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: jarColor.containerFor(brightness),
                      borderRadius: LeakGuardRadius.squircleBorderRadius,
                    ),
                    child: Icon(
                      resolvePiggyJarIcon(jar.iconKey),
                      color: jarColor.accentFor(brightness),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: LeakGuardSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          l10n.piggyBalanceLabel,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 2),
                        MoneyText(
                          liveSummary.balance,
                          scaleDown: true,
                          style: theme.textTheme.headlineSmall?.tabular
                              .copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: LeakGuardSpacing.sm),
            Wrap(
              spacing: LeakGuardSpacing.xs,
              runSpacing: LeakGuardSpacing.xs,
              children: <Widget>[
                FilledButton.tonalIcon(
                  onPressed: () {
                    LeakGuardHaptics.selection();
                    Navigator.of(context).pop();
                    if (parentContext.mounted) {
                      unawaited(
                        showPiggyDepositSheet(
                          parentContext,
                          summary: liveSummary,
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(l10n.piggyDepositAction),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    LeakGuardHaptics.selection();
                    Navigator.of(context).pop();
                    if (parentContext.mounted) {
                      unawaited(
                        showPiggySpendWithdrawSheet(
                          parentContext,
                          summary: liveSummary,
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.shopping_bag_outlined, size: 18),
                  label: Text(
                    '${l10n.piggySpendAction} / ${l10n.piggyWithdrawAction}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: LeakGuardSpacing.md),
            Text(
              l10n.piggyHistoryTitle,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: LeakGuardSpacing.xs),
            entriesAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: LeakGuardSpacing.md),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, _) => Text(
                l10n.errorDatabaseLoad,
                style: theme.textTheme.bodyMedium,
              ),
              data: (entries) {
                if (entries.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: LeakGuardSpacing.md,
                    ),
                    child: Text(
                      l10n.piggyNoGoalSet,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (final entry in entries) ...<Widget>[
                      _JarActivityTile(entry: entry, semantic: semantic),
                      const SizedBox(height: LeakGuardSpacing.xs),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _JarActivityTile extends StatelessWidget {
  const _JarActivityTile({
    required this.entry,
    required this.semantic,
  });

  final SavingsJarEntry entry;
  final LeakGuardSemanticColors semantic;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = context.l10n;

    final (String kindLabel, StatusBadgeTone tone, IconData icon, Color amountColor, String prefix) =
        switch (entry.kind) {
          SavingsJarKind.deposit => (
            l10n.piggyKindDeposit,
            StatusBadgeTone.success,
            Icons.arrow_downward_rounded,
            semantic.success,
            '+',
          ),
          SavingsJarKind.spend => (
            l10n.piggyKindSpend,
            StatusBadgeTone.danger,
            Icons.shopping_bag_outlined,
            semantic.danger,
            '-',
          ),
          SavingsJarKind.withdraw => (
            l10n.piggyKindWithdraw,
            StatusBadgeTone.warning,
            Icons.arrow_upward_rounded,
            semantic.warning,
            '-',
          ),
        };

    final displayTitle = entry.title.trim().isNotEmpty
        ? entry.title.trim()
        : (entry.notes.trim().isNotEmpty ? entry.notes.trim() : kindLabel);
    final dateText = formatLedgerShortDate(context, entry.occurredAtUtc);

    return ElevatedSurfaceCard(
      padding: const EdgeInsets.symmetric(
        horizontal: LeakGuardSpacing.sm,
        vertical: LeakGuardSpacing.xs,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Wrap(
                  spacing: LeakGuardSpacing.xs,
                  runSpacing: LeakGuardSpacing.xxs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    StatusBadge(
                      label: kindLabel,
                      icon: icon,
                      tone: tone,
                      compact: true,
                    ),
                    Text(
                      dateText,
                      style: theme.textTheme.labelSmall?.tabular.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  displayTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (entry.notes.trim().isNotEmpty &&
                    entry.notes.trim() != displayTitle) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    entry.notes.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: LeakGuardSpacing.xs),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 120),
            child: MoneyText(
              entry.amount,
              prefix: prefix,
              scaleDown: true,
              textAlign: TextAlign.end,
              style: theme.textTheme.titleSmall?.tabular.copyWith(
                color: amountColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
