import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show immutable;

import '../../../core/money/money.dart';

/// UTF-8 Byte Order Mark (`0xEF 0xBB 0xBF`) ensuring Microsoft Excel and WPS
/// decode Chinese / Unicode CSV fields without mojibake.
const List<int> kUtf8Bom = <int>[0xEF, 0xBB, 0xBF];

/// Escapes a single CSV field strictly per RFC 4180.
///
/// Wraps [value] in double quotes (doubling any embedded `"` to `""`) whenever
/// it contains `,`, `"`, `\n`, or `\r`. Leaves plain numbers, currency codes,
/// and ISO-8601 dates completely untouched.
String escapeCsvField(String value) {
  final needsQuoting =
      value.contains(',') ||
      value.contains('"') ||
      value.contains('\n') ||
      value.contains('\r');
  if (!needsQuoting) {
    return value;
  }
  final escaped = value.replaceAll('"', '""');
  return '"$escaped"';
}

/// Encodes [headers] and [rows] as a UTF-8 BOM-prefixed RFC 4180 CSV byte
/// stream with `\r\n` line endings.
Uint8List encodeCsvWithBom(List<String> headers, List<List<String>> rows) {
  final buffer = StringBuffer();
  _writeCsvLine(buffer, headers);
  for (final row in rows) {
    _writeCsvLine(buffer, row);
  }

  final builder = BytesBuilder(copy: false)
    ..add(kUtf8Bom)
    ..add(utf8.encode(buffer.toString()));
  return builder.toBytes();
}

void _writeCsvLine(StringBuffer buffer, List<String> fields) {
  for (var i = 0; i < fields.length; i++) {
    if (i > 0) {
      buffer.write(',');
    }
    buffer.write(escapeCsvField(fields[i]));
  }
  buffer.write('\r\n');
}

/// Formats an integer minor-unit monetary value strictly via [Money]
/// (zero floating-point math).
String formatMinorAmount(int amountMinor, String currencyCode) {
  return Money(
    amountMinor: amountMinor,
    currencyCode: currencyCode,
  ).toDecimalString();
}

/// Formats a UTC epoch-millisecond timestamp as an ISO-8601 calendar date
/// (`YYYY-MM-DD`).
String formatIsoDateUtc(int epochMs) {
  final utc = DateTime.fromMillisecondsSinceEpoch(epochMs, isUtc: true);
  final y = utc.year.toString().padLeft(4, '0');
  final m = utc.month.toString().padLeft(2, '0');
  final d = utc.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Formats a UTC epoch-millisecond timestamp as a full ISO-8601 UTC instant.
String formatIsoDateTimeUtc(int epochMs) {
  return DateTime.fromMillisecondsSinceEpoch(epochMs, isUtc: true)
      .toIso8601String();
}

/// Immutable summary of a completed plaintext CSV bundle export.
@immutable
final class PlaintextCsvExportResult {
  const PlaintextCsvExportResult({
    required this.outputDirectoryPath,
    required this.filePaths,
    required this.totalFileSizeBytes,
    required this.exportedAtUtc,
    required this.rowCountsByFile,
  });

  /// Absolute path to the generated `coinpouch_plaintext_<YYYYMMDD_HHmmss>` directory.
  final String outputDirectoryPath;

  /// Absolute paths of all exported CSV files in deterministic order.
  final List<String> filePaths;

  /// Sum of byte lengths across all exported CSV files (including UTF-8 BOM).
  final int totalFileSizeBytes;

  /// UTC timestamp recorded when the export ran.
  final DateTime exportedAtUtc;

  /// Data row count (excluding header row) keyed by CSV basename (e.g. `'transactions.csv'`).
  final Map<String, int> rowCountsByFile;
}
