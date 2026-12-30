/// Pure Dart `.xlsx` spreadsheet reader (`docs/BILL_IMPORT_SPEC.md` §1.4)
/// backed by `package:excel`.
///
/// Converts every `CellValue` sealed subtype immediately at the I/O boundary
/// into normalized exact decimal or calendar strings so downstream parsers never
/// touch floating-point types for monetary arithmetic.
library;

import 'dart:typed_data';

import 'package:excel/excel.dart';

import 'bill_encoding_decoder.dart';
import 'bill_import_models.dart';

/// Stateless OOXML `.xlsx` worksheet reader producing [RawBillTable].
final class XlsxTableReader {
  const XlsxTableReader({
    this.decoder = const BillEncodingDecoder(),
    this.maxRows = BillEncodingDecoder.defaultMaxRowCount,
  });

  final BillEncodingDecoder decoder;
  final int maxRows;

  static final RegExp _leadingEdgeWhitespace = RegExp(r'^[ \t\u00A0\u3000\uFEFF]+');
  static final RegExp _trailingEdgeWhitespace = RegExp(r'[ \t\u00A0\u3000\uFEFF]+$');
  static final RegExp _excelTextEscapedDigits = RegExp(r"^'(\d{6,})$");
  static final RegExp _scientificNotation = RegExp(
    r'^([+-]?)(\d+)(?:\.(\d+))?[eE]([+-]?\d+)$',
  );
  static final RegExp _plainDecimal = RegExp(r'^([+-]?)(\d+)(?:\.(\d+))?$');

  static const List<String> _headerScoreKeywords = <String>[
    '交易时间',
    '交易日期',
    '交易单号',
    '交易订单号',
    '交易对方',
    '金额',
    '支出',
    '收入',
    '借方',
    '贷方',
    'date',
    'amount',
    'debit',
    'credit',
  ];

  /// Decodes an OOXML `.xlsx` binary payload into a normalized [RawBillTable].
  RawBillTable readBytes(
    Uint8List bytes, {
    required String filename,
  }) {
    final format = decoder.sniffFormat(bytes, filename: filename);
    if (format != BillFileFormat.xlsx) {
      throw const BillImportException(
        BillImportErrorCode.unsupportedFormat,
        message: 'Expected an .xlsx spreadsheet file.',
      );
    }

    final Excel workbook;
    try {
      workbook = Excel.decodeBytes(bytes);
    } catch (e) {
      throw BillImportException(
        BillImportErrorCode.corruptedSpreadsheet,
        message: 'Failed to decode .xlsx workbook.',
        cause: e,
      );
    }

    final sheet = _selectBestSheet(workbook);
    if (sheet == null || sheet.maxRows == 0) {
      throw const BillImportException(
        BillImportErrorCode.emptyFile,
        message: 'Spreadsheet contains no readable worksheets.',
      );
    }

    if (sheet.maxRows > maxRows) {
      throw BillImportException(
        BillImportErrorCode.fileTooLarge,
        message: 'Spreadsheet exceeds $maxRows rows limit.',
      );
    }

    final extractedRows = <List<String>>[];
    for (final row in sheet.rows) {
      final cells = <String>[
        for (final Data? data in row) _cellValueToString(data?.value),
      ];
      extractedRows.add(cells);
    }

    if (extractedRows.every((r) => r.every((cell) => cell.isEmpty))) {
      throw const BillImportException(
        BillImportErrorCode.emptyFile,
        message: 'Worksheet contains only blank cells.',
      );
    }

    return RawBillTable(
      filename: filename,
      encoding: BillTextEncoding.xlsxBinary,
      rows: extractedRows,
    );
  }

  /// Normalizes a numeric decimal string (including scientific notation like
  /// `1.25e+3` / `5e-2` and IEEE-754 representation tails like
  /// `19.990000000000002` or `35.799999999999997`) using strictly string and
  /// [BigInt] integer manipulation.
  static String normalizeDecimalString(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return '';
    }

    String expanded;
    final sciMatch = _scientificNotation.firstMatch(trimmed);
    if (sciMatch != null) {
      expanded = _expandScientific(
        sign: sciMatch.group(1) ?? '',
        intPart: sciMatch.group(2)!,
        fracPart: sciMatch.group(3) ?? '',
        exponent: int.parse(sciMatch.group(4)!),
      );
    } else {
      expanded = trimmed;
    }

    final decMatch = _plainDecimal.firstMatch(expanded);
    if (decMatch == null) {
      return trimmed;
    }

    final rawSign = decMatch.group(1) ?? '';
    final negative = rawSign == '-';
    var intPart = decMatch.group(2)!;
    var fracPart = decMatch.group(3) ?? '';

    // Collapse long IEEE-754 binary serialization tails (e.g. .990000000000002
    // or .799999999999997) with exact BigInt half-up rounding to 6 decimals.
    if (fracPart.length > 8) {
      final rounded = _roundDecimalString(intPart, fracPart, 6);
      intPart = rounded.$1;
      fracPart = rounded.$2;
    }

    // Strip redundant leading zeros on integer part (keep at least one digit).
    intPart = intPart.replaceFirst(RegExp(r'^0+(?=\d)'), '');

    // Strip redundant trailing zeros on fractional part.
    fracPart = fracPart.replaceFirst(RegExp(r'0+$'), '');

    final isZero = intPart == '0' && fracPart.isEmpty;
    if (isZero) {
      return '0';
    }

    final signPrefix = negative ? '-' : '';
    return fracPart.isEmpty ? '$signPrefix$intPart' : '$signPrefix$intPart.$fracPart';
  }

  static Sheet? _selectBestSheet(Excel workbook) {
    final nonEmptyNames = <String>[];
    for (final entry in workbook.tables.entries) {
      if (entry.value.maxRows > 0) {
        nonEmptyNames.add(entry.key);
      }
    }
    if (nonEmptyNames.isEmpty) {
      return null;
    }
    if (nonEmptyNames.length == 1) {
      return workbook.tables[nonEmptyNames.first];
    }

    final defaultSheetName = workbook.getDefaultSheet();
    String? bestName;
    var bestScore = -1;

    for (final name in nonEmptyNames) {
      final sheet = workbook.tables[name]!;
      var score = 0;
      final limit = sheet.rows.length < 50 ? sheet.rows.length : 50;
      for (var r = 0; r < limit; r++) {
        for (final Data? data in sheet.rows[r]) {
          final text = _cellValueToString(data?.value).toLowerCase();
          if (text.isEmpty) {
            continue;
          }
          for (final kw in _headerScoreKeywords) {
            if (text.contains(kw)) {
              score++;
            }
          }
        }
      }
      if (score > bestScore || (score == bestScore && name == defaultSheetName)) {
        bestScore = score;
        bestName = name;
      }
    }

    return workbook.tables[bestName ?? defaultSheetName ?? nonEmptyNames.first];
  }

  static String _cellValueToString(CellValue? cell) {
    if (cell == null) {
      return '';
    }
    return switch (cell) {
      TextCellValue() => _cleanCell(cell.toString()),
      IntCellValue() => cell.value.toString(),
      DoubleCellValue() => normalizeDecimalString(cell.toString()),
      DateCellValue() => _formatDate(cell.year, cell.month, cell.day),
      DateTimeCellValue() => _formatDateTime(
        cell.year,
        cell.month,
        cell.day,
        cell.hour,
        cell.minute,
        cell.second,
      ),
      TimeCellValue() => _formatTime(cell.hour, cell.minute, cell.second),
      BoolCellValue() => cell.value ? 'true' : 'false',
      FormulaCellValue() => _cleanCell(cell.formula),
    };
  }

  static String _formatDate(int year, int month, int day) {
    final y = year.toString().padLeft(4, '0');
    final m = month.toString().padLeft(2, '0');
    final d = day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String _formatTime(int hour, int minute, int second) {
    final hh = hour.toString().padLeft(2, '0');
    final mm = minute.toString().padLeft(2, '0');
    final ss = second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  static String _formatDateTime(
    int year,
    int month,
    int day,
    int hour,
    int minute,
    int second,
  ) =>
      '${_formatDate(year, month, day)} ${_formatTime(hour, minute, second)}';

  static String _expandScientific({
    required String sign,
    required String intPart,
    required String fracPart,
    required int exponent,
  }) {
    final digits = '$intPart$fracPart';
    final decimalPos = intPart.length + exponent;
    final prefix = sign == '-' ? '-' : '';

    if (decimalPos <= 0) {
      return '${prefix}0.${'0' * (-decimalPos)}$digits';
    }
    if (decimalPos >= digits.length) {
      return '$prefix$digits${'0' * (decimalPos - digits.length)}';
    }
    return '$prefix${digits.substring(0, decimalPos)}.${digits.substring(decimalPos)}';
  }

  static (String, String) _roundDecimalString(
    String intPart,
    String fracPart,
    int keepDecimals,
  ) {
    if (fracPart.length <= keepDecimals) {
      return (intPart, fracPart);
    }
    final keptDigits = '$intPart${fracPart.substring(0, keepDecimals)}';
    final nextDigit = fracPart.codeUnitAt(keepDecimals) - 0x30;
    var scaled = BigInt.parse(keptDigits);
    if (nextDigit >= 5) {
      scaled += BigInt.one;
    }
    final scaledStr = scaled.toString().padLeft(keepDecimals + 1, '0');
    final splitAt = scaledStr.length - keepDecimals;
    return (scaledStr.substring(0, splitAt), scaledStr.substring(splitAt));
  }

  static String _cleanCell(String raw) {
    if (raw.isEmpty) {
      return '';
    }
    var cleaned = raw.replaceAll('\t', '');
    cleaned = cleaned.replaceFirst(_leadingEdgeWhitespace, '');
    cleaned = cleaned.replaceFirst(_trailingEdgeWhitespace, '');
    final match = _excelTextEscapedDigits.firstMatch(cleaned);
    if (match != null) {
      cleaned = match.group(1)!;
    }
    return cleaned;
  }
}
