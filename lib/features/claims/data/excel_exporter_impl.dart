import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';
import '../domain/excel_exporter.dart';

/// Callback type for writing bytes to the atomic `.tmp` target file.
typedef ExcelTempFileWriter = Future<void> Function(File tempFile, Uint8List bytes);

/// Pure Dart implementation of [ExcelExporter] using `package:excel`.
final class ExcelExporterImpl implements ExcelExporter {
  const ExcelExporterImpl({
    @visibleForTesting this.writeTempFile,
  });

  final ExcelTempFileWriter? writeTempFile;

  static final RegExp _illegalSheetNameChars = RegExp(r'[:\\/?*\[\]]');
  static final CustomNumFormat _threeDecimalFormat = NumFormat.custom(formatCode: '#,##0.000');
  static final CustomNumFormat _exchangeRateFormat = NumFormat.custom(formatCode: '0.000000');

  @override
  Uint8List buildWorkbookBytes(ExcelExportRequest request) {
    final prepared = _prepareExport(request);
    final isZh = _isChineseLocale(request.config.locale);
    final baseInfo = CurrencyRegistry.of(request.project.baseCurrency);
    final baseNumFormat = _moneyNumFormat(baseInfo);

    final excel = Excel.createExcel();
    final initialSheet = excel.getDefaultSheet() ?? 'Sheet1';
    if (initialSheet != prepared.sheetName) {
      excel.rename(initialSheet, prepared.sheetName);
    }
    excel.setDefaultSheet(prepared.sheetName);
    final sheet = excel[prepared.sheetName];

    // Row 1 (index 0): Project title
    sheet.updateCell(
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0),
      TextCellValue(ExcelExporter.sanitizeTextCell(request.project.title)),
      cellStyle: CellStyle(bold: true, fontSize: 14),
    );

    // Row 2 (index 1): Project metadata summary
    final metaLine = _buildMetadataLine(
      project: request.project,
      exportedAtUtc: request.exportedAtUtc,
      itemCount: prepared.sortedItems.length,
      missingAttachmentCount: prepared.missingAttachmentExpenseCount,
      isZh: isZh,
    );
    sheet.updateCell(
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1),
      TextCellValue(metaLine),
      cellStyle: CellStyle(fontSize: 10),
    );

    // Row 3 (index 2): intentional blank spacer row

    // Row 4 (index 3): Header row A4:K4 (11 columns)
    final headers = isZh
        ? <String>[
            '序号',
            '消费日期',
            '费用类别',
            '商户/事由',
            '原币种',
            '原币金额',
            '汇率',
            '折算金额 (${baseInfo.code})',
            '发票号码',
            '票据附件',
            '备注',
          ]
        : <String>[
            '#',
            'Date',
            'Category',
            'Merchant',
            'Currency',
            'Original Amount',
            'Exchange Rate',
            'Converted (${baseInfo.code})',
            'Invoice No.',
            'Receipt Status',
            'Notes',
          ];

    final headerStyle = CellStyle(
      bold: true,
      backgroundColorHex: ExcelColor.fromHexString('#E8EEF5'),
      horizontalAlign: HorizontalAlign.Center,
      verticalAlign: VerticalAlign.Center,
    );
    for (var col = 0; col < headers.length; col++) {
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: col, rowIndex: 3),
        TextCellValue(headers[col]),
        cellStyle: headerStyle,
      );
    }

    // Rows 5 .. 4 + N (indices 4 .. 3 + N): Expense data rows
    final rightAlignRateStyle = CellStyle(
      horizontalAlign: HorizontalAlign.Right,
      numberFormat: _exchangeRateFormat,
    );
    final rightAlignBaseStyle = CellStyle(
      horizontalAlign: HorizontalAlign.Right,
      numberFormat: baseNumFormat,
    );

    for (var i = 0; i < prepared.sortedItems.length; i++) {
      final item = prepared.sortedItems[i];
      final rowIndex = 4 + i;
      final attachmentCount = request.attachmentCountsByExpenseId[item.id] ?? 0;

      // Col A (0): 1-based serial number
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIndex),
        IntCellValue(i + 1),
      );
      // Col B (1): Date (YYYY-MM-DD from UTC midnight)
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rowIndex),
        TextCellValue(_formatUtcDate(item.incurredAtUtc)),
      );
      // Col C (2): Localized category
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: rowIndex),
        TextCellValue(_localizeCategory(item.category, isZh)),
      );
      // Col D (3): Sanitized merchant
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: rowIndex),
        TextCellValue(ExcelExporter.sanitizeTextCell(item.merchant)),
      );
      // Col E (4): Original ISO 4217 currency code
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: rowIndex),
        TextCellValue(item.amount.currencyCode),
      );
      // Col F (5): Original amount (strictly via integer minor / Money.toDecimalString)
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: rowIndex),
        _moneyCellValue(item.amount),
        cellStyle: CellStyle(
          horizontalAlign: HorizontalAlign.Right,
          numberFormat: _moneyNumFormat(item.amount.currency),
        ),
      );
      // Col G (6): Exchange rate (strictly via integer rateMicros.toDecimalString)
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: rowIndex),
        DoubleCellValue(double.parse(item.exchangeRate.toDecimalString())),
        cellStyle: rightAlignRateStyle,
      );
      // Col H (7): Converted amount in project.baseCurrency
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: rowIndex),
        _moneyCellValue(item.convertedAmount),
        cellStyle: rightAlignBaseStyle,
      );
      // Col I (8): Invoice number strictly as TextCellValue (never numeric!)
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 8, rowIndex: rowIndex),
        TextCellValue(ExcelExporter.sanitizeTextCell(item.invoiceNumber ?? '')),
      );
      // Col J (9): Receipt attachment status
      final receiptStatus = attachmentCount > 0
          ? (isZh ? '已附 ($attachmentCount)' : 'Attached ($attachmentCount)')
          : (isZh ? '缺票' : 'Missing');
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 9, rowIndex: rowIndex),
        TextCellValue(receiptStatus),
      );
      // Col K (10): Sanitized notes
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: 10, rowIndex: rowIndex),
        TextCellValue(ExcelExporter.sanitizeTextCell(item.notes)),
      );
    }

    // Summary row 5 + N (index 4 + N)
    final summaryRowIndex = 4 + prepared.sortedItems.length;
    sheet.updateCell(
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: summaryRowIndex),
      TextCellValue(isZh ? '合计' : 'Total'),
      cellStyle: CellStyle(bold: true),
    );
    final summaryCellValue = prepared.sumFormula != null
        ? FormulaCellValue(prepared.sumFormula!)
        : const IntCellValue(0);
    sheet.updateCell(
      CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: summaryRowIndex),
      summaryCellValue,
      cellStyle: CellStyle(
        bold: true,
        horizontalAlign: HorizontalAlign.Right,
        numberFormat: baseNumFormat,
      ),
    );

    // Readable default column widths
    const columnWidths = <double>[8, 13, 12, 26, 10, 15, 13, 17, 24, 14, 24];
    for (var col = 0; col < columnWidths.length; col++) {
      sheet.setColumnWidth(col, columnWidths[col]);
    }

    final encoded = excel.encode();
    if (encoded == null) {
      throw StateError('Failed to encode Excel workbook bytes.');
    }
    return Uint8List.fromList(encoded);
  }

  @override
  Future<ExcelExportResult> export(ExcelExportRequest request) async {
    final prepared = _prepareExport(request);
    final bytes = buildWorkbookBytes(request);

    final targetFile = File(request.outputFilePath);
    final tempFile = File('${request.outputFilePath}.tmp');
    await targetFile.parent.create(recursive: true);

    try {
      if (writeTempFile != null) {
        await writeTempFile!(tempFile, bytes);
      } else {
        await tempFile.writeAsBytes(bytes, flush: true);
      }
      await tempFile.rename(targetFile.path);
    } catch (_) {
      if (await tempFile.exists()) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }
      rethrow;
    }

    return ExcelExportResult(
      outputFilePath: request.outputFilePath,
      sheetName: prepared.sheetName,
      dataRowCount: prepared.sortedItems.length,
      sumCellRef: prepared.sumCellRef,
      sumFormula: prepared.sumFormula,
      totalConverted: prepared.totalConverted,
      missingAttachmentExpenseCount: prepared.missingAttachmentExpenseCount,
      fileSizeBytes: bytes.length,
    );
  }

  _PreparedExcelData _prepareExport(ExcelExportRequest request) {
    final sheetName = _resolveSheetName(request.config);
    final sortedItems = List<ExpenseItem>.of(request.items)
      ..sort((a, b) {
        final dateCmp = a.incurredAtUtc.compareTo(b.incurredAtUtc);
        if (dateCmp != 0) {
          return dateCmp;
        }
        final createdCmp = a.createdAtUtc.compareTo(b.createdAtUtc);
        if (createdCmp != 0) {
          return createdCmp;
        }
        return a.id.compareTo(b.id);
      });

    final totalConverted = Money.sum(
      sortedItems.map((e) => e.convertedAmount),
      currencyCode: request.project.baseCurrency,
    );

    var missingCount = 0;
    for (final item in sortedItems) {
      if ((request.attachmentCountsByExpenseId[item.id] ?? 0) <= 0) {
        missingCount++;
      }
    }

    final n = sortedItems.length;
    final sumRow1Based = 5 + n;
    final sumCellRef = 'H$sumRow1Based';
    final sumFormula = n > 0 ? 'SUM(H5:H${4 + n})' : null;

    return _PreparedExcelData(
      sheetName: sheetName,
      sortedItems: sortedItems,
      totalConverted: totalConverted,
      missingAttachmentExpenseCount: missingCount,
      sumCellRef: sumCellRef,
      sumFormula: sumFormula,
    );
  }

  static bool _isChineseLocale(String locale) => locale.trim().toLowerCase().startsWith('zh');

  static String _resolveSheetName(ExcelExportConfig config) {
    final fallback = _isChineseLocale(config.locale) ? '报销明细' : 'Expense Details';
    final override = config.sheetNameOverride;
    if (override == null) {
      return fallback;
    }
    final sanitized = override.replaceAll(_illegalSheetNameChars, '').trim();
    if (sanitized.isEmpty) {
      return fallback;
    }
    return sanitized.length <= 31 ? sanitized : sanitized.substring(0, 31);
  }

  static CellValue _moneyCellValue(Money money) {
    if (money.currency.minorUnits == 0) {
      return IntCellValue(money.amountMinor);
    }
    return DoubleCellValue(double.parse(money.toDecimalString()));
  }

  static NumFormat _moneyNumFormat(CurrencyInfo currency) => switch (currency.minorUnits) {
    0 => NumFormat.standard_3,
    2 => NumFormat.standard_4,
    3 => _threeDecimalFormat,
    _ => NumFormat.standard_4,
  };

  static String _formatUtcDate(DateTime dateTime) {
    final utc = dateTime.toUtc();
    final y = utc.year.toString().padLeft(4, '0');
    final m = utc.month.toString().padLeft(2, '0');
    final d = utc.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String _localizeStatus(ProjectStatus status, bool isZh) => switch (status) {
    ProjectStatus.draft => isZh ? '草稿' : 'Draft',
    ProjectStatus.pending => isZh ? '待报销' : 'Pending',
    ProjectStatus.submitted => isZh ? '已提交' : 'Submitted',
    ProjectStatus.reimbursed => isZh ? '已报销' : 'Reimbursed',
  };

  static String _localizeCategory(ExpenseCategory category, bool isZh) => switch (category) {
    ExpenseCategory.transport => isZh ? '交通' : 'Transport',
    ExpenseCategory.meal => isZh ? '餐饮' : 'Meal',
    ExpenseCategory.lodging => isZh ? '住宿' : 'Lodging',
    ExpenseCategory.office => isZh ? '办公' : 'Office',
    ExpenseCategory.telecom => isZh ? '通讯' : 'Telecom',
    ExpenseCategory.other => isZh ? '其他' : 'Other',
  };

  static String _buildMetadataLine({
    required ReimbursementProject project,
    required DateTime exportedAtUtc,
    required int itemCount,
    required int missingAttachmentCount,
    required bool isZh,
  }) {
    final statusLabel = _localizeStatus(project.status, isZh);
    final exportDate = _formatUtcDate(exportedAtUtc);
    if (isZh) {
      return '状态: $statusLabel | 主币种: ${project.baseCurrency} | '
          '导出日期: $exportDate | 笔数: $itemCount | 缺票: $missingAttachmentCount';
    }
    return 'Status: $statusLabel | Base Currency: ${project.baseCurrency} | '
        'Exported: $exportDate | Items: $itemCount | Missing Receipts: $missingAttachmentCount';
  }
}

final class _PreparedExcelData {
  const _PreparedExcelData({
    required this.sheetName,
    required this.sortedItems,
    required this.totalConverted,
    required this.missingAttachmentExpenseCount,
    required this.sumCellRef,
    required this.sumFormula,
  });

  final String sheetName;
  final List<ExpenseItem> sortedItems;
  final Money totalConverted;
  final int missingAttachmentExpenseCount;
  final String sumCellRef;
  final String? sumFormula;
}
