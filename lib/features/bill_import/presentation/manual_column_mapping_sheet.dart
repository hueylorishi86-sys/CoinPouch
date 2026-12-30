import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/l10n_extensions.dart';
import '../../../app/theme/leakguard_theme.dart';
import '../../../core/domain/enums.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/widgets.dart';
import '../../ledger/presentation/ledger_ui_helpers.dart';
import '../domain/bill_import_models.dart';

/// Interactive fallback column mapper rendered when automatic parser detection
/// cannot identify a custom bank CSV/XLSX header layout
/// (`preview.requiresManualMapping == true`).
///
/// Lets the user choose header row index, Date column, Amount mode (single
/// signed column vs split Debit/Credit columns), Merchant/Notes/Currency
/// columns, sign convention, and default currency before calling
/// `BillImportService.parseWithManualMapping`.
class ManualColumnMappingSheet extends StatefulWidget {
  const ManualColumnMappingSheet({
    super.key,
    required this.preview,
    required this.initialCurrency,
    required this.onApply,
    this.isParsing = false,
    this.errorMessage,
    this.onPickAnother,
  });

  final BillImportPreview preview;
  final String initialCurrency;
  final ValueChanged<ManualColumnMapping> onApply;
  final bool isParsing;
  final String? errorMessage;
  final VoidCallback? onPickAnother;

  @override
  State<ManualColumnMappingSheet> createState() =>
      _ManualColumnMappingSheetState();
}

class _ManualColumnMappingSheetState extends State<ManualColumnMappingSheet> {
  static const int _maxHeaderRowIndex = 30;

  late int _headerRowIndex;
  late int _columnCount;
  late int _dateColumnIndex;
  late bool _splitAmountMode;
  int? _singleAmountColumnIndex;
  int? _debitColumnIndex;
  int? _creditColumnIndex;
  int? _merchantColumnIndex;
  int? _notesColumnIndex;
  int? _currencyColumnIndex;
  late BankAmountSignConvention _signConvention;
  late String _defaultCurrency;

  @override
  void initState() {
    super.initState();
    _initFromPreview(widget.preview);
  }

  @override
  void didUpdateWidget(covariant ManualColumnMappingSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.preview.filename != widget.preview.filename ||
        oldWidget.preview.rawHeaders.length !=
            widget.preview.rawHeaders.length) {
      _initFromPreview(widget.preview);
    }
  }

  void _initFromPreview(BillImportPreview preview) {
    var maxCols = preview.rawHeaders.length;
    for (final row in preview.sampleRows) {
      if (row.length > maxCols) {
        maxCols = row.length;
      }
    }
    _columnCount = maxCols < 1 ? 1 : maxCols;

    final applied = preview.appliedManualMapping;
    _headerRowIndex = (applied?.headerRowIndex ?? preview.headerRowIndex)
        .clamp(0, _maxHeaderRowIndex);
    _dateColumnIndex = (applied?.dateColumnIndex ?? 0).clamp(
      0,
      _columnCount - 1,
    );

    if (applied != null) {
      _splitAmountMode = applied.singleAmountColumnIndex == null;
      _singleAmountColumnIndex = _clampNullableCol(
        applied.singleAmountColumnIndex,
      );
      _debitColumnIndex = _clampNullableCol(applied.debitColumnIndex);
      _creditColumnIndex = _clampNullableCol(applied.creditColumnIndex);
      _merchantColumnIndex = _clampNullableCol(applied.merchantColumnIndex);
      _notesColumnIndex = _clampNullableCol(applied.notesColumnIndex);
      _currencyColumnIndex = _clampNullableCol(applied.currencyColumnIndex);
      _signConvention = applied.signConvention;
      _defaultCurrency = CurrencyRegistry.of(applied.defaultCurrency).code;
    } else {
      _splitAmountMode = false;
      _singleAmountColumnIndex = _columnCount > 1 ? 1 : 0;
      _debitColumnIndex = _columnCount > 1 ? 1 : 0;
      _creditColumnIndex = _columnCount > 2 ? 2 : null;
      _merchantColumnIndex = _columnCount > 2 ? 2 : null;
      _notesColumnIndex = null;
      _currencyColumnIndex = null;
      _signConvention = BankAmountSignConvention.negativeIsExpense;
      _defaultCurrency = CurrencyRegistry.of(widget.initialCurrency).code;
    }
  }

  int? _clampNullableCol(int? index) {
    if (index == null || index < 0 || index >= _columnCount) {
      return null;
    }
    return index;
  }

  String _columnLabel(int index) {
    final header = index < widget.preview.rawHeaders.length
        ? widget.preview.rawHeaders[index].trim()
        : '';
    if (header.isEmpty) {
      return '#${index + 1}';
    }
    return '${index + 1}. $header';
  }

  bool get _canApply {
    if (widget.isParsing || _columnCount == 0) {
      return false;
    }
    if (_splitAmountMode) {
      return _debitColumnIndex != null || _creditColumnIndex != null;
    }
    return _singleAmountColumnIndex != null;
  }

  void _submit() {
    if (!_canApply) {
      return;
    }
    final isCreditCard =
        !_splitAmountMode &&
        _signConvention == BankAmountSignConvention.positiveIsExpense;
    final mapping = ManualColumnMapping(
      headerRowIndex: _headerRowIndex,
      dateColumnIndex: _dateColumnIndex,
      singleAmountColumnIndex: _splitAmountMode
          ? null
          : _singleAmountColumnIndex,
      debitColumnIndex: _splitAmountMode ? _debitColumnIndex : null,
      creditColumnIndex: _splitAmountMode ? _creditColumnIndex : null,
      merchantColumnIndex: _merchantColumnIndex,
      notesColumnIndex: _notesColumnIndex,
      currencyColumnIndex: _currencyColumnIndex,
      signConvention: _signConvention,
      defaultCurrency: _defaultCurrency,
      defaultAccount: isCreditCard
          ? PaymentAccount.creditCard
          : PaymentAccount.bankCard,
    );
    widget.onApply(mapping);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;

    final columnIndices = List<int>.generate(_columnCount, (i) => i);

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: LeakGuardBreakpoints.tabletContentMaxWidth,
        ),
        child: Padding(
          padding: const EdgeInsets.only(top: LeakGuardSpacing.xs),
          child: GlassSurface(
            variant: GlassSurfaceVariant.sheet,
            borderRadius: LeakGuardRadius.sheetTopBorderRadius,
            child: ListView(
              key: const ValueKey('bill_import_manual_mapping_sheet'),
              padding: const EdgeInsets.fromLTRB(
                LeakGuardSpacing.md,
                LeakGuardSpacing.md,
                LeakGuardSpacing.md,
                LeakGuardSpacing.xl,
              ),
              children: <Widget>[
            // Intro header card
            ElevatedSurfaceCard(
              padding: const EdgeInsets.all(LeakGuardSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const CategorySquircle.byKey(
                        categoryKey: 'education',
                        iconOverride: Icons.table_chart_rounded,
                        size: CategorySquircleSize.standard,
                      ),
                      const SizedBox(width: LeakGuardSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              l10n.billImportManualMapTitle,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: LeakGuardSpacing.xxs),
                            Text(
                              l10n.billImportManualMapSub,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: LeakGuardSpacing.sm),
                  Wrap(
                    spacing: LeakGuardSpacing.xs,
                    runSpacing: LeakGuardSpacing.xs,
                    children: <Widget>[
                      StatusBadge(
                        label: widget.preview.filename,
                        icon: Icons.description_outlined,
                        tone: StatusBadgeTone.neutral,
                        compact: true,
                      ),
                    ],
                  ),
                ],
              ),
            ),

            if (widget.errorMessage != null) ...<Widget>[
              const SizedBox(height: LeakGuardSpacing.sm),
              ElevatedSurfaceCard(
                key: const ValueKey('bill_import_manual_error_banner'),
                backgroundColor: semantic.dangerContainer,
                borderColor: semantic.dangerBorder,
                padding: const EdgeInsets.all(LeakGuardSpacing.sm),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      Icons.error_outline_rounded,
                      color: semantic.onDangerContainer,
                      size: LeakGuardIconSize.sm,
                    ),
                    const SizedBox(width: LeakGuardSpacing.xs),
                    Expanded(
                      child: Text(
                        widget.errorMessage!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: semantic.onDangerContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Sample rows preview table
            if (widget.preview.rawHeaders.isNotEmpty ||
                widget.preview.sampleRows.isNotEmpty) ...<Widget>[
              const SizedBox(height: LeakGuardSpacing.md),
              ElevatedSurfaceCard(
                padding: const EdgeInsets.all(LeakGuardSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.billImportManualMapPreviewSample,
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: LeakGuardSpacing.xs),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowHeight: 36,
                        dataRowMinHeight: 32,
                        dataRowMaxHeight: 44,
                        columnSpacing: LeakGuardSpacing.md,
                        horizontalMargin: LeakGuardSpacing.xs,
                        headingRowColor: WidgetStatePropertyAll<Color>(
                          colorScheme.surfaceContainerLow,
                        ),
                        columns: <DataColumn>[
                          for (final col in columnIndices)
                            DataColumn(
                              label: Text(
                                _columnLabel(col),
                                style: theme.textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                        rows: <DataRow>[
                          for (final sample in widget.preview.sampleRows.take(3))
                            DataRow(
                              cells: <DataCell>[
                                for (final col in columnIndices)
                                  DataCell(
                                    ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 160,
                                      ),
                                      child: Text(
                                        col < sample.length ? sample[col] : '',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodySmall?.tabular,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: LeakGuardSpacing.md),

            // Column mapping controls card
            ElevatedSurfaceCard(
              child: Material(
                type: MaterialType.transparency,
                child: Padding(
                  padding: const EdgeInsets.all(LeakGuardSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                  // Header row stepper
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          l10n.billImportManualMapHeaderRow,
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      IconButton(
                        key: const ValueKey('bill_import_manual_header_dec'),
                        onPressed: _headerRowIndex > 0
                            ? () => setState(() => _headerRowIndex--)
                            : null,
                        icon: const Icon(Icons.remove_circle_outline_rounded),
                      ),
                      Text(
                        '${_headerRowIndex + 1}',
                        key: const ValueKey('bill_import_manual_header_row'),
                        style: theme.textTheme.titleMedium?.tabular.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      IconButton(
                        key: const ValueKey('bill_import_manual_header_inc'),
                        onPressed: _headerRowIndex < _maxHeaderRowIndex
                            ? () => setState(() => _headerRowIndex++)
                            : null,
                        icon: const Icon(Icons.add_circle_outline_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: LeakGuardSpacing.sm),

                  // Date column
                  DropdownButtonFormField<int>(
                    key: ValueKey(
                      'bill_import_manual_date_col_$_dateColumnIndex',
                    ),
                    initialValue: _dateColumnIndex,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: l10n.billImportManualMapDateCol,
                    ),
                    items: <DropdownMenuItem<int>>[
                      for (final col in columnIndices)
                        DropdownMenuItem<int>(
                          value: col,
                          child: Text(
                            _columnLabel(col),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _dateColumnIndex = value);
                      }
                    },
                  ),
                  const SizedBox(height: LeakGuardSpacing.md),

                  // Single vs Split Debit/Credit toggle
                  SegmentedButton<bool>(
                    key: const ValueKey('bill_import_manual_amount_mode'),
                    showSelectedIcon: false,
                    segments: <ButtonSegment<bool>>[
                      ButtonSegment<bool>(
                        value: false,
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            l10n.billImportManualMapAmountModeSingle,
                            maxLines: 1,
                          ),
                        ),
                      ),
                      ButtonSegment<bool>(
                        value: true,
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            l10n.billImportManualMapAmountModeSplit,
                            maxLines: 1,
                          ),
                        ),
                      ),
                    ],
                    selected: <bool>{_splitAmountMode},
                    onSelectionChanged: (selection) {
                      setState(() {
                        _splitAmountMode = selection.first;
                      });
                    },
                  ),
                  const SizedBox(height: LeakGuardSpacing.md),

                  if (!_splitAmountMode) ...<Widget>[
                    DropdownButtonFormField<int>(
                      key: ValueKey(
                        'bill_import_manual_amount_col_$_singleAmountColumnIndex',
                      ),
                      initialValue: _singleAmountColumnIndex,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: l10n.billImportManualMapAmountCol,
                      ),
                      items: <DropdownMenuItem<int>>[
                        for (final col in columnIndices)
                          DropdownMenuItem<int>(
                            value: col,
                            child: Text(
                              _columnLabel(col),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (value) {
                        setState(() => _singleAmountColumnIndex = value);
                      },
                    ),
                    const SizedBox(height: LeakGuardSpacing.xs),
                    SwitchListTile(
                      key: const ValueKey('bill_import_manual_credit_sign'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        l10n.billImportManualMapCreditCardSign,
                        style: theme.textTheme.bodyMedium,
                      ),
                      value:
                          _signConvention ==
                          BankAmountSignConvention.positiveIsExpense,
                      onChanged: (positiveIsExpense) {
                        setState(() {
                          _signConvention = positiveIsExpense
                              ? BankAmountSignConvention.positiveIsExpense
                              : BankAmountSignConvention.negativeIsExpense;
                        });
                      },
                    ),
                  ] else ...<Widget>[
                    _NullableColumnDropdown(
                      fieldKey: ValueKey(
                        'bill_import_manual_debit_col_$_debitColumnIndex',
                      ),
                      label: l10n.billImportManualMapDebitCol,
                      noneLabel: l10n.billImportManualMapNone,
                      value: _debitColumnIndex,
                      columnCount: _columnCount,
                      labelBuilder: _columnLabel,
                      onChanged: (value) =>
                          setState(() => _debitColumnIndex = value),
                    ),
                    const SizedBox(height: LeakGuardSpacing.sm),
                    _NullableColumnDropdown(
                      fieldKey: ValueKey(
                        'bill_import_manual_credit_col_$_creditColumnIndex',
                      ),
                      label: l10n.billImportManualMapCreditCol,
                      noneLabel: l10n.billImportManualMapNone,
                      value: _creditColumnIndex,
                      columnCount: _columnCount,
                      labelBuilder: _columnLabel,
                      onChanged: (value) =>
                          setState(() => _creditColumnIndex = value),
                    ),
                  ],

                  const SizedBox(height: LeakGuardSpacing.sm),

                  // Merchant column
                  _NullableColumnDropdown(
                    fieldKey: ValueKey(
                      'bill_import_manual_merchant_col_$_merchantColumnIndex',
                    ),
                    label: l10n.billImportManualMapMerchantCol,
                    noneLabel: l10n.billImportManualMapNone,
                    value: _merchantColumnIndex,
                    columnCount: _columnCount,
                    labelBuilder: _columnLabel,
                    onChanged: (value) =>
                        setState(() => _merchantColumnIndex = value),
                  ),
                  const SizedBox(height: LeakGuardSpacing.sm),

                  // Notes column (optional)
                  _NullableColumnDropdown(
                    fieldKey: ValueKey(
                      'bill_import_manual_notes_col_$_notesColumnIndex',
                    ),
                    label: l10n.billImportManualMapNotesCol,
                    noneLabel: l10n.billImportManualMapNone,
                    value: _notesColumnIndex,
                    columnCount: _columnCount,
                    labelBuilder: _columnLabel,
                    onChanged: (value) =>
                        setState(() => _notesColumnIndex = value),
                  ),
                  const SizedBox(height: LeakGuardSpacing.sm),

                  // Currency column (optional)
                  _NullableColumnDropdown(
                    fieldKey: ValueKey(
                      'bill_import_manual_currency_col_$_currencyColumnIndex',
                    ),
                    label: l10n.billImportManualMapCurrencyCol,
                    noneLabel: l10n.billImportManualMapNone,
                    value: _currencyColumnIndex,
                    columnCount: _columnCount,
                    labelBuilder: _columnLabel,
                    onChanged: (value) =>
                        setState(() => _currencyColumnIndex = value),
                  ),
                  const SizedBox(height: LeakGuardSpacing.sm),

                  // Default currency
                  DropdownButtonFormField<String>(
                    key: ValueKey(
                      'bill_import_manual_default_currency_$_defaultCurrency',
                    ),
                    initialValue: _defaultCurrency,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: l10n.settingsDefaultCurrencyLabel,
                    ),
                    items: <DropdownMenuItem<String>>[
                      for (final info in CurrencyRegistry.all.values)
                        DropdownMenuItem<String>(
                          value: info.code,
                          child: Text(
                            formatLedgerCurrencyOption(context, info),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _defaultCurrency = value);
                      }
                    },
                  ),
                  const SizedBox(height: LeakGuardSpacing.lg),

                  FilledButton.icon(
                    key: const ValueKey('bill_import_manual_apply_cta'),
                    onPressed: _canApply ? _submit : null,
                    icon: widget.isParsing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check_rounded),
                    label: Text(l10n.billImportManualMapApplyCta),
                  ),
                  if (widget.onPickAnother != null) ...<Widget>[
                    const SizedBox(height: LeakGuardSpacing.xs),
                    TextButton(
                      onPressed: widget.isParsing ? null : widget.onPickAnother,
                      child: Text(l10n.billImportPickAnotherCta),
                    ),
                  ],
                ],
              ),
                ),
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

class _NullableColumnDropdown extends StatelessWidget {
  const _NullableColumnDropdown({
    required this.fieldKey,
    required this.label,
    required this.noneLabel,
    required this.value,
    required this.columnCount,
    required this.labelBuilder,
    required this.onChanged,
  });

  final Key fieldKey;
  final String label;
  final String noneLabel;
  final int? value;
  final int columnCount;
  final String Function(int index) labelBuilder;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<int?>(
      key: fieldKey,
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: <DropdownMenuItem<int?>>[
        DropdownMenuItem<int?>(
          value: null,
          child: Text(noneLabel, overflow: TextOverflow.ellipsis),
        ),
        for (var i = 0; i < columnCount; i++)
          DropdownMenuItem<int?>(
            value: i,
            child: Text(labelBuilder(i), overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: onChanged,
    );
  }
}
