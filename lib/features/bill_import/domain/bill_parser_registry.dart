/// Parser registry orchestrating magic-byte format detection, CSV/XLSX table
/// extraction, highest-confidence parser selection, and manual column mapping
/// fallback (`docs/BILL_IMPORT_SPEC.md` §3.2).
library;

import 'dart:typed_data';

import 'alipay_bill_parser.dart';
import 'bank_statement_parser.dart';
import 'bill_category_classifier.dart';
import 'bill_encoding_decoder.dart';
import 'bill_import_models.dart';
import 'csv_table_reader.dart';
import 'wechat_bill_parser.dart';
import 'xlsx_table_reader.dart';

/// Stateless registry dispatching bill statement bytes or [RawBillTable]s to
/// the highest-confidence [BillParser], or signaling manual column mapping when
/// headers cannot be recognized automatically.
final class BillParserRegistry {
  const BillParserRegistry({
    this.parsers = const <BillParser>[
      WeChatBillParser(),
      AlipayBillParser(),
      BankStatementParser(),
    ],
    this.encodingDecoder = const BillEncodingDecoder(),
    this.csvReader = const CsvTableReader(),
    this.xlsxReader = const XlsxTableReader(),
    this.bankParser = const BankStatementParser(),
  });

  final List<BillParser> parsers;
  final BillEncodingDecoder encodingDecoder;
  final CsvTableReader csvReader;
  final XlsxTableReader xlsxReader;
  final BankStatementParser bankParser;

  /// Sniffs [bytes] and extracts a normalized [RawBillTable] via either
  /// [XlsxTableReader] or [CsvTableReader].
  RawBillTable readTable({
    required Uint8List bytes,
    required String filename,
  }) {
    final format = encodingDecoder.sniffFormat(bytes, filename: filename);
    return switch (format) {
      BillFileFormat.xlsx => xlsxReader.readBytes(bytes, filename: filename),
      BillFileFormat.csv => csvReader.readBytes(bytes, filename: filename),
    };
  }

  /// Selects the [BillParser] reporting the highest positive confidence score
  /// (`1..100`) for [table], or `null` if no parser recognizes the table.
  BillParser? selectBestParser(RawBillTable table) {
    BillParser? best;
    var bestScore = 0;

    for (final parser in parsers) {
      final score = parser.detectConfidence(table);
      if (score > bestScore) {
        bestScore = score;
        best = parser;
      }
    }

    return best;
  }

  /// Parses [table] using the highest-confidence registered parser, or returns
  /// a [BillParseOutput] with `requiresManualMapping == true`, candidate
  /// [BillParseOutput.rawHeaders], and [BillParseOutput.sampleRows].
  BillParseOutput parseTable(
    RawBillTable table, {
    required String defaultCurrency,
    BillCategoryClassifier? classifier,
  }) {
    if (table.rows.isEmpty) {
      throw const BillImportException(
        BillImportErrorCode.emptyFile,
        message: 'Bill table has no rows.',
      );
    }

    final bestParser = selectBestParser(table);
    if (bestParser != null) {
      return bestParser.parse(
        table,
        defaultCurrency: defaultCurrency,
        classifier: classifier ?? const DefaultBillCategoryClassifier(),
      );
    }

    final (candidateHeaderIdx, candidateHeaders, sampleRows) =
        _extractManualMappingPreview(table);

    return BillParseOutput(
      detectedSource: BillSource.bankGeneric,
      rows: const <ParsedBillRow>[],
      rawHeaders: candidateHeaders,
      sampleRows: sampleRows,
      headerRowIndex: candidateHeaderIdx,
      requiresManualMapping: true,
    );
  }

  /// Convenience end-to-end helper: reads [bytes] into a [RawBillTable] and
  /// parses it via [parseTable].
  BillParseOutput parseBytes({
    required Uint8List bytes,
    required String filename,
    required String defaultCurrency,
    BillCategoryClassifier? classifier,
  }) {
    final table = readTable(bytes: bytes, filename: filename);
    return parseTable(
      table,
      defaultCurrency: defaultCurrency,
      classifier: classifier,
    );
  }

  /// Re-parses [table] using an explicit user-supplied [ManualColumnMapping].
  BillParseOutput parseTableWithManualMapping(
    RawBillTable table,
    ManualColumnMapping mapping, {
    BillCategoryClassifier? classifier,
    BillSource source = BillSource.bankGeneric,
  }) =>
      bankParser.parseWithManualMapping(
        table,
        mapping,
        classifier: classifier ?? const DefaultBillCategoryClassifier(),
        source: source,
      );

  /// Convenience end-to-end helper: reads [bytes] into a [RawBillTable] and
  /// parses it with [mapping].
  BillParseOutput parseBytesWithManualMapping({
    required Uint8List bytes,
    required String filename,
    required ManualColumnMapping mapping,
    BillCategoryClassifier? classifier,
    BillSource source = BillSource.bankGeneric,
  }) {
    final table = readTable(bytes: bytes, filename: filename);
    return parseTableWithManualMapping(
      table,
      mapping,
      classifier: classifier,
      source: source,
    );
  }

  static (int, List<String>, List<List<String>>) _extractManualMappingPreview(
    RawBillTable table,
  ) {
    final scanLimit = table.rows.length < 30 ? table.rows.length : 30;
    var bestRowIdx = 0;
    var bestNonEmptyCount = -1;

    for (var r = 0; r < scanLimit; r++) {
      final nonEmptyCount = table.rows[r].where((c) => c.trim().isNotEmpty).length;
      if (nonEmptyCount > bestNonEmptyCount) {
        bestNonEmptyCount = nonEmptyCount;
        bestRowIdx = r;
      }
    }

    final rawHeaders = List<String>.unmodifiable(table.rows[bestRowIdx]);
    final sampleRows = <List<String>>[];
    for (var r = bestRowIdx + 1; r < table.rows.length && sampleRows.length < 5; r++) {
      if (table.rows[r].any((c) => c.trim().isNotEmpty)) {
        sampleRows.add(List<String>.unmodifiable(table.rows[r]));
      }
    }

    return (
      bestRowIdx,
      rawHeaders,
      List<List<String>>.unmodifiable(sampleRows),
    );
  }
}
