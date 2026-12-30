import 'dart:typed_data';

import 'package:flutter/foundation.dart' show immutable;

import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';

/// Configuration options for `.xlsx` financial detail export.
@immutable
final class ExcelExportConfig {
  const ExcelExportConfig({
    this.locale = 'zh_CN',
    this.sheetNameOverride,
  });

  final String locale;
  final String? sheetNameOverride;
}

/// Immutable input payload for [ExcelExporter].
@immutable
final class ExcelExportRequest {
  const ExcelExportRequest({
    required this.project,
    required this.items,
    required this.attachmentCountsByExpenseId,
    required this.outputFilePath,
    required this.exportedAtUtc,
    this.config = const ExcelExportConfig(),
  });

  final ReimbursementProject project;
  final List<ExpenseItem> items;
  final Map<String, int> attachmentCountsByExpenseId;
  final String outputFilePath;
  final DateTime exportedAtUtc;
  final ExcelExportConfig config;
}

/// Summary metadata returned by [ExcelExporter.export].
@immutable
final class ExcelExportResult {
  const ExcelExportResult({
    required this.outputFilePath,
    required this.sheetName,
    required this.dataRowCount,
    required this.sumCellRef,
    required this.sumFormula,
    required this.totalConverted,
    required this.missingAttachmentExpenseCount,
    required this.fileSizeBytes,
  });

  final String outputFilePath;
  final String sheetName;
  final int dataRowCount;

  /// Cell reference of the total cell, e.g. `'H8'` when `dataRowCount == 3`.
  final String sumCellRef;

  /// Formula string, e.g. `'SUM(H5:H7)'` when `dataRowCount == 3`, or `null`
  /// when `dataRowCount == 0`.
  final String? sumFormula;

  /// Exact integer [Money] sum in `project.baseCurrency`.
  final Money totalConverted;
  final int missingAttachmentExpenseCount;
  final int fileSizeBytes;
}

/// Standard finance `.xlsx` reimbursement detail exporter contract.
abstract interface class ExcelExporter {
  /// Pure in-memory workbook builder (ideal for fast unit testing with
  /// `Excel.decodeBytes`).
  Uint8List buildWorkbookBytes(ExcelExportRequest request);

  /// Atomically writes `.xlsx` via temporary file rename and returns metadata.
  Future<ExcelExportResult> export(ExcelExportRequest request);

  /// Sanitizes user/OCR strings against spreadsheet formula injection by
  /// prefixing values starting (directly or after leading whitespace) with
  /// `=`, `+`, `-`, `@`, `\t`, or `\r` using a leading single quote `'`.
  static String sanitizeTextCell(String raw) {
    if (raw.isEmpty) {
      return raw;
    }
    if (_isFormulaTriggerCodeUnit(raw.codeUnitAt(0))) {
      return "'$raw";
    }
    final trimmedLeft = raw.trimLeft();
    if (trimmedLeft.isNotEmpty && _isFormulaTriggerCodeUnit(trimmedLeft.codeUnitAt(0))) {
      return "'$raw";
    }
    return raw;
  }

  static bool _isFormulaTriggerCodeUnit(int codeUnit) =>
      codeUnit == 0x3D || // '='
      codeUnit == 0x2B || // '+'
      codeUnit == 0x2D || // '-'
      codeUnit == 0x40 || // '@'
      codeUnit == 0x09 || // '\t'
      codeUnit == 0x0D; // '\r'
}
