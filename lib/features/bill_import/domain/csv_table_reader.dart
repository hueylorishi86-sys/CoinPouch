/// RFC 4180 pure Dart CSV/TSV reader for bill statement files
/// (`docs/BILL_IMPORT_SPEC.md` §1.4).
///
/// Handles quoted commas, embedded newlines, escaped quotes (`""`),
/// CRLF/LF endings, trailing empty columns, and trailing `\t` / Excel apostrophe
/// artifacts without ever using `line.split(',')`.
library;

import 'dart:typed_data';

import 'bill_encoding_decoder.dart';
import 'bill_import_models.dart';

/// Stateless RFC 4180 character-level state-machine CSV/TSV table reader.
final class CsvTableReader {
  const CsvTableReader({
    this.decoder = const BillEncodingDecoder(),
    this.maxRows = BillEncodingDecoder.defaultMaxRowCount,
  });

  final BillEncodingDecoder decoder;
  final int maxRows;

  static final RegExp _leadingEdgeWhitespace = RegExp(r'^[ \t\u00A0\u3000\uFEFF]+');
  static final RegExp _trailingEdgeWhitespace = RegExp(r'[ \t\u00A0\u3000\uFEFF]+$');
  static final RegExp _excelTextEscapedDigits = RegExp(r"^'(\d{6,})$");

  /// Decodes raw [bytes] with [decoder] and parses the resulting text into a
  /// normalized [RawBillTable].
  RawBillTable readBytes(
    Uint8List bytes, {
    required String filename,
  }) {
    final decoded = decoder.decode(bytes, filename: filename);
    return readText(
      decoded.text,
      filename: filename,
      encoding: decoded.encoding,
    );
  }

  /// Parses already-decoded [text] into a [RawBillTable].
  RawBillTable readText(
    String text, {
    required String filename,
    BillTextEncoding encoding = BillTextEncoding.utf8,
  }) {
    var normalized = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    if (normalized.startsWith('\uFEFF')) {
      normalized = normalized.substring(1);
    }

    if (normalized.trim().isEmpty) {
      throw const BillImportException(
        BillImportErrorCode.emptyFile,
        message: 'CSV file contains no readable text.',
      );
    }

    final delimiter = _detectDelimiter(normalized);
    final rows = _parseRecords(normalized, delimiter);

    return RawBillTable(
      filename: filename,
      encoding: encoding,
      rows: rows,
    );
  }

  /// Detects `,` vs `\t` delimiter by scanning the first 50 non-empty lines.
  ///
  /// WeChat and Alipay CSVs contain trailing `\t` characters on order IDs inside
  /// comma-separated rows, so `,` strictly takes precedence whenever any sampled
  /// line contains at least two commas.
  static int _detectDelimiter(String text) {
    const comma = 0x2C;
    const tab = 0x09;
    const quote = 0x22;
    const newline = 0x0A;

    var inQuotes = false;
    var linesChecked = 0;
    var commasInLine = 0;
    var tabsInLine = 0;
    var sawMultiCommaLine = false;
    var sawMultiTabLine = false;
    var lineHasContent = false;

    for (var i = 0; i < text.length && linesChecked < 50; i++) {
      final code = text.codeUnitAt(i);
      if (code == quote) {
        inQuotes = !inQuotes;
        lineHasContent = true;
      } else if (!inQuotes && code == comma) {
        commasInLine++;
        lineHasContent = true;
      } else if (!inQuotes && code == tab) {
        tabsInLine++;
        lineHasContent = true;
      } else if (!inQuotes && code == newline) {
        if (lineHasContent) {
          linesChecked++;
          if (commasInLine >= 2) {
            sawMultiCommaLine = true;
            break;
          }
          if (tabsInLine >= 2) {
            sawMultiTabLine = true;
          }
        }
        commasInLine = 0;
        tabsInLine = 0;
        lineHasContent = false;
      } else if (code != 0x20) {
        lineHasContent = true;
      }
    }

    if (lineHasContent && !sawMultiCommaLine) {
      if (commasInLine >= 2) {
        sawMultiCommaLine = true;
      } else if (tabsInLine >= 2) {
        sawMultiTabLine = true;
      }
    }

    if (sawMultiCommaLine) {
      return comma;
    }
    if (sawMultiTabLine) {
      return tab;
    }
    return comma;
  }

  List<List<String>> _parseRecords(String text, int delimiterCode) {
    const quoteCode = 0x22;
    const newlineCode = 0x0A;

    final rows = <List<String>>[];
    var currentRow = <String>[];
    final field = StringBuffer();

    var inQuotes = false;
    var atFieldStart = true;
    var justClosedQuote = false;
    final len = text.length;

    void emitField() {
      currentRow.add(_cleanCell(field.toString()));
      field.clear();
      atFieldStart = true;
      justClosedQuote = false;
    }

    void emitRow() {
      emitField();
      rows.add(currentRow);
      if (rows.length > maxRows) {
        throw BillImportException(
          BillImportErrorCode.fileTooLarge,
          message: 'CSV exceeds $maxRows rows limit.',
        );
      }
      currentRow = <String>[];
    }

    for (var i = 0; i < len; i++) {
      final code = text.codeUnitAt(i);

      if (inQuotes) {
        if (code == quoteCode) {
          if (i + 1 < len && text.codeUnitAt(i + 1) == quoteCode) {
            field.writeCharCode(quoteCode);
            i++; // consume escaped second quote
          } else {
            inQuotes = false;
            justClosedQuote = true;
          }
        } else {
          field.writeCharCode(code);
        }
        continue;
      }

      if (atFieldStart && code == quoteCode) {
        inQuotes = true;
        atFieldStart = false;
        justClosedQuote = false;
        continue;
      }

      if (code == delimiterCode) {
        emitField();
        continue;
      }

      if (code == newlineCode) {
        emitRow();
        continue;
      }

      if (justClosedQuote && (code == 0x20 || code == 0x09)) {
        // Ignore stray horizontal whitespace immediately after a closing quote.
        continue;
      }

      atFieldStart = false;
      justClosedQuote = false;
      field.writeCharCode(code);
    }

    // Flush the final record unless we ended cleanly right after a trailing newline.
    if (currentRow.isNotEmpty || field.isNotEmpty || !atFieldStart) {
      emitRow();
    }

    return rows;
  }

  /// Cleans horizontal padding, stray tab characters (`\t` used by WeChat/Alipay
  /// to defeat Excel scientific notation), and leading single-quote numeric
  /// prefixes while preserving intentional embedded newlines inside cells.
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
