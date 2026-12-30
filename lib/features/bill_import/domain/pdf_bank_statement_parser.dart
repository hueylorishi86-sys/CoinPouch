/// Pure-Dart multi-page PDF bank statement parser supporting spatial OCR
/// bounding-box table reconstruction and plain-text parsing for ICBC
/// (中国工商银行), Bank of Chengdu (成都银行), and generic CN/EN bank statements.
///
/// Strictly zero floating-point monetary arithmetic: all amounts are parsed as
/// exact integer [Money] values via `Money.tryParse`. (`double` is used solely
/// for OCR bounding-box geometry.)
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show immutable, listEquals;

import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';
import '../../piggy_bank/domain/piggy_bank_bill_matcher.dart';
import 'bank_statement_parser.dart';
import 'bill_category_classifier.dart';
import 'bill_deduplicator.dart';
import 'bill_import_models.dart';

/// Single OCR text line with bounding-box geometry from a rasterized PDF page.
@immutable
final class PdfBillTextLine {
  const PdfBillTextLine({
    required this.text,
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
    this.angle,
  });

  final String text;
  final double left;
  final double top;
  final double right;
  final double bottom;

  /// Optional clockwise rotation angle in degrees (reported by Android ML Kit).
  final double? angle;

  double get centerX => (left + right) / 2.0;
  double get centerY => (top + bottom) / 2.0;
  double get width => (right - left).abs();
  double get height => (bottom - top).abs();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PdfBillTextLine &&
          other.text == text &&
          other.left == left &&
          other.top == top &&
          other.right == right &&
          other.bottom == bottom &&
          other.angle == angle;

  @override
  int get hashCode => Object.hash(text, left, top, right, bottom, angle);

  @override
  String toString() =>
      'PdfBillTextLine("$text", [$left,$top,$right,$bottom], angle: $angle)';
}

/// Extracted text payload for a single PDF page.
@immutable
final class PdfBillPage {
  const PdfBillPage({
    required this.pageNumber,
    this.pageWidth = 0.0,
    this.pageHeight = 0.0,
    this.lines = const <PdfBillTextLine>[],
    this.rawText = '',
  });

  /// 1-based PDF page index.
  final int pageNumber;
  final double pageWidth;
  final double pageHeight;
  final List<PdfBillTextLine> lines;
  final String rawText;

  bool get hasSpatialLines => lines.isNotEmpty;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PdfBillPage &&
          other.pageNumber == pageNumber &&
          other.pageWidth == pageWidth &&
          other.pageHeight == pageHeight &&
          listEquals(other.lines, lines) &&
          other.rawText == rawText;

  @override
  int get hashCode => Object.hash(
    pageNumber,
    pageWidth,
    pageHeight,
    Object.hashAll(lines),
    rawText,
  );

  @override
  String toString() =>
      'PdfBillPage(page: $pageNumber, lines: ${lines.length}, rawLen: ${rawText.length})';
}

/// Abstract port for offline PDF page text & bounding-box extraction.
abstract interface class PdfBillTextExtractor {
  Future<List<PdfBillPage>> extractPages(
    Uint8List pdfBytes, {
    void Function(int currentPage, int totalPages)? onProgress,
  });
}

enum _PdfBankProfile {
  icbc,
  chengduBank,
  generic,
}

enum _ColKind {
  date,
  channel,
  txType,
  summary,
  currency,
  amount,
  debit,
  credit,
  balance,
  counterpartyName,
  direction,
  notes,
  ignore,
}

final class _ColumnSpec {
  const _ColumnSpec({
    required this.kind,
    required this.headerText,
    required this.centerX,
  });

  final _ColKind kind;
  final String headerText;
  final double centerX;
}

final class _ExtractedRecord {
  const _ExtractedRecord({
    required this.sourceRowNumber,
    required this.occurredAtUtc,
    required this.type,
    required this.amount,
    required this.merchant,
    required this.notes,
    required this.combinedNarrative,
    this.warnings = const <BillRowWarning>[],
  });

  final int sourceRowNumber;
  final DateTime occurredAtUtc;
  final LedgerTransactionType type;
  final Money amount;
  final String merchant;
  final String notes;
  final String combinedNarrative;
  final List<BillRowWarning> warnings;
}

/// Stateless pure-Dart parser for multi-page PDF bank statements.
final class PdfBankStatementParser {
  const PdfBankStatementParser();

  static const double _maxHorizontalAngleDeg = 10.0;

  static final RegExp _isoDatePrefix = RegExp(
    r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})(?:\b|[\sT]|$)',
  );
  static final RegExp _compactDatePrefix = RegExp(
    r'^(20\d{2}|19\d{2})(\d{2})(\d{2})(?:\b|\s|$)',
  );
  static final RegExp _cjkDatePrefix = RegExp(
    r'^(\d{4})年(\d{1,2})月(\d{1,2})日?(?:\s|$)',
  );
  static final RegExp _slashDatePrefix = RegExp(
    r'^(\d{1,2})[/-](\d{1,2})[/-](\d{4})(?:\s|$)',
  );
  static final RegExp _timeOnlyRegex = RegExp(r'^\d{2}:\d{2}(?::\d{2})?$');

  static final RegExp _signedAmountRegex = RegExp(
    r'([+-])\s*(?:¥|￥|\$|€|£)?\s*(\d{1,3}(?:,\d{3})+\.\d{2}|\d+\.\d{2})(?!\d)',
  );
  static final RegExp _anyDecimalAmountRegex = RegExp(
    r'([+-])?\s*(?:¥|￥|\$|€|£)?\s*(\d{1,3}(?:,\d{3})+\.\d{2}|\d+\.\d{2})(?!\d)',
  );
  static final RegExp _cjkInnerSpaceRegex = RegExp(
    r'(?<=[\u4e00-\u9fff\u3000-\u303f\uff00-\uffef])\s+(?=[\u4e00-\u9fff\u3000-\u303f\uff00-\uffef])',
  );
  static final RegExp _cjkPunctSpaceRegex = RegExp(
    r'(?<=[\u4e00-\u9fff])\s*([/\-])\s*(?=[\u4e00-\u9fff])',
  );
  static final RegExp _icbcWatermarkRegex = RegExp(
    r'中国工商银行\s*\d{6,}\s+\d{4}-\d{2}-\d{2}\s+\d{2}:\d{2}:\d{2}',
  );
  static final RegExp _hexStampWatermarkRegex = RegExp(
    r'\b\d{6,10}\s+\d{4}-\d{2}-\d{2}\s+\d{2}:\d{2}:\d{2}\s+[0-9A-Fa-f]{8,}\b',
  );
  static final RegExp _pageFooterRegex = RegExp(
    r'^(?:第\s*\d+\s*页(?:\s*/\s*共\s*\d+\s*页)?|共\s*\d+\s*页|page\s+\d+\s*(?:of|/)\s*\d+)$',
    caseSensitive: false,
  );
  static final RegExp _summaryFooterPrefixRegex = RegExp(
    r'^(?:本页支出算术合计|本页收入算术合计|本页合计|支出交易总额|收入交易总额|合计笔数|总计|合计|小计|打印日期|打印时间|查验码|防伪码|电子回单编号|注[:：]|备注说明|温馨提示)',
  );
  static final RegExp _preambleLineRegex = RegExp(
    r'^(?:卡号|账号|户名|姓名|起止日期|查询开始日期|查询终止日期|开户行|开户网点|账户类型|币种[:：]|中国工商银行借记账户|成都银行交易明细|transaction\s+statement\s+of\s+bank\s+of\s+chengdu)',
    caseSensitive: false,
  );
  static final RegExp _maskedAccountRegex = RegExp(r'^\d{3,6}\*{2,}\d{3,6}$');
  static final RegExp _longDigitsRegex = RegExp(r'^\d{10,}$');

  /// Generic ICBC `摘要` labels where `对方户名` is far more informative.
  static const Set<String> _icbcGenericSummaries = <String>{
    '消费',
    'pos消费',
    '刷卡消费',
    '网上消费',
    '转账',
    '转账存入',
    '转账支取',
    '充值',
    '银联入账',
    '无卡支付',
    '还款',
    '网转',
    '退款',
    '快捷支付',
    '网联快捷支付',
    '银联快捷支付',
    '代扣',
    '代付',
    '入账',
    '出账',
    '支取',
    '存入',
    '支付',
  };

  /// Blank / placeholder tokens emitted for missing counterparty names.
  static const Set<String> _emptyCounterpartyTokens = <String>{
    '',
    '（空）',
    '(空)',
    '空',
    '-',
    '--',
    '/',
    '无',
    'n/a',
    'null',
  };

  /// Channel tokens that must NEVER become a transaction's primary merchant.
  static const Set<String> _channelTokens = <String>{
    '网联前置',
    '内部业务',
    '银联前置',
    '网上银行',
    '手机银行',
    '快捷支付',
    'atm交易',
    '柜面',
    '自助终端',
    '电子渠道',
    '第三方支付',
  };

  static const List<String> _internalTransferKeywords = <String>[
    '信用卡还款',
    '自动还款',
    '还款存入',
    '本行同名转',
    '同名转账',
    '零钱提现',
    '余额提现',
    '转入零钱通',
    '余额宝转入',
    '余额宝转出',
    '还信用卡',
    'credit card payment',
    'autopay payment',
    'payment thank you',
  ];

  static const Set<String> _expenseDirTokens = <String>{
    '借',
    '支',
    '支出',
    '借方',
    '出',
    'dr',
    'debit',
    'expense',
    'out',
  };

  static const Set<String> _incomeDirTokens = <String>{
    '贷',
    '收',
    '收入',
    '贷方',
    '入',
    'cr',
    'credit',
    'income',
    'in',
  };

  /// Parses extracted multi-page PDF content into a standard [BillParseOutput]
  /// ready for canonical fingerprinting and 3-tier deduplication.
  BillParseOutput parse(
    List<PdfBillPage> pages, {
    required String filename,
    required String defaultCurrency,
    BillCategoryClassifier? classifier,
  }) {
    if (pages.isEmpty) {
      throw const BillImportException(
        BillImportErrorCode.emptyFile,
        message: 'PDF statement has no pages.',
      );
    }

    final resolvedDefaultCurrency =
        CurrencyRegistry.tryOf(defaultCurrency)?.code ?? 'CNY';
    final effectiveClassifier =
        classifier ?? const DefaultBillCategoryClassifier();

    final fullCorpus = _collectCorpus(pages, filename);
    if (fullCorpus.trim().isEmpty) {
      throw const BillImportException(
        BillImportErrorCode.emptyFile,
        message: 'No readable text could be extracted from the PDF.',
      );
    }

    final profile = _detectProfile(fullCorpus);
    final detectedSource = _detectBillSource(fullCorpus, profile);
    final isCreditCard = _isCreditCardCorpus(fullCorpus);
    final defaultAccount = isCreditCard
        ? PaymentAccount.creditCard
        : PaymentAccount.bankCard;

    final records = <_ExtractedRecord>[];
    List<_ColumnSpec>? inheritedColumns;

    for (final page in pages) {
      List<_ExtractedRecord> pageRecords = const <_ExtractedRecord>[];

      if (page.hasSpatialLines) {
        final spatialResult = _parseSpatialPage(
          page: page,
          profile: profile,
          defaultCurrency: resolvedDefaultCurrency,
          isCreditCard: isCreditCard,
          inheritedColumns: inheritedColumns,
          startingRowNumber: records.length + 1,
        );
        if (spatialResult.columns != null) {
          inheritedColumns = spatialResult.columns;
        }
        pageRecords = spatialResult.records;
      }

      if (pageRecords.isEmpty) {
        final textSource = page.rawText.trim().isNotEmpty
            ? page.rawText
            : _linesToPlainText(page.lines);
        if (textSource.trim().isNotEmpty) {
          pageRecords = _parsePlainTextPage(
            rawText: textSource,
            profile: profile,
            defaultCurrency: resolvedDefaultCurrency,
            isCreditCard: isCreditCard,
            startingRowNumber: records.length + 1,
          );
        }
      }

      records.addAll(pageRecords);
    }

    if (records.isEmpty) {
      throw const BillImportException(
        BillImportErrorCode.emptyFile,
        message: 'No bank statement transactions were detected in the PDF.',
      );
    }

    final parsedRows = <ParsedBillRow>[];
    for (var i = 0; i < records.length; i++) {
      final rec = records[i];
      var status = BillRowStatus.ready;
      BillSkipReason? skipReason;
      PiggyBankImportKind? piggyBankKind;
      String? piggyBankJarName;

      if (!rec.amount.isPositive) {
        status = BillRowStatus.skipped;
        skipReason = BillSkipReason.invalidAmountOrDate;
      } else {
        final piggyMatch = PiggyBankBillMatcher.matchBankRow(
          summary: rec.merchant,
          merchant: rec.merchant,
          notes: rec.combinedNarrative,
          direction: rec.type,
        );
        if (piggyMatch != null) {
          piggyBankKind = piggyMatch.kind;
          piggyBankJarName = piggyMatch.jarName;
        } else if (_isInternalTransferOrRepayment(rec.combinedNarrative)) {
          status = BillRowStatus.skipped;
          skipReason = BillSkipReason.internalTransferOrRepayment;
        }
      }

      final category = effectiveClassifier.classify(
        type: rec.type,
        merchant: rec.merchant,
        notes: rec.combinedNarrative,
        rawCategory: '',
      );

      final normalizedMerchant = _truncate(rec.merchant, 200);
      final normalizedNotes = _truncate(rec.notes, 500);

      parsedRows.add(
        ParsedBillRow(
          rowId: 'row_$i',
          sourceRowNumber: rec.sourceRowNumber,
          billSource: detectedSource,
          type: rec.type,
          category: category,
          amount: rec.amount,
          account: defaultAccount,
          occurredAtUtc: rec.occurredAtUtc,
          merchant: normalizedMerchant,
          notes: normalizedNotes,
          rawPaymentMethod:
              defaultAccount == PaymentAccount.creditCard ? '信用卡' : '银行卡',
          rawCategory: '',
          rawStatus: '',
          fingerprint: '',
          status: status,
          skipReason: skipReason,
          warnings: List<BillRowWarning>.unmodifiable(rec.warnings),
          piggyBankKind: piggyBankKind,
          piggyBankJarName: piggyBankJarName,
        ),
      );
    }

    final fingerprintedRows = DefaultBillDeduplicator.assignFingerprints(
      parsedRows,
    );

    final rawHeaders = _canonicalHeadersForProfile(profile);
    final sampleRows = <List<String>>[
      for (final r in fingerprintedRows.take(5))
        List<String>.unmodifiable(<String>[
          _formatIsoDate(r.occurredAtUtc),
          r.merchant,
          r.type == LedgerTransactionType.expense
              ? '-${r.amount.format()}'
              : '+${r.amount.format()}',
          r.notes,
        ]),
    ];

    return BillParseOutput(
      detectedSource: detectedSource,
      rows: fingerprintedRows,
      rawHeaders: rawHeaders,
      sampleRows: List<List<String>>.unmodifiable(sampleRows),
      headerRowIndex: 0,
      requiresManualMapping: false,
    );
  }

  // ---------------------------------------------------------------------------
  // Spatial Page Parsing (ML Kit OCR bounding boxes)
  // ---------------------------------------------------------------------------

  ({List<_ColumnSpec>? columns, List<_ExtractedRecord> records})
  _parseSpatialPage({
    required PdfBillPage page,
    required _PdfBankProfile profile,
    required String defaultCurrency,
    required bool isCreditCard,
    required List<_ColumnSpec>? inheritedColumns,
    required int startingRowNumber,
  }) {
    final cleanedLines = _filterNoiseLines(page.lines);
    if (cleanedLines.isEmpty) {
      return (columns: inheritedColumns, records: const <_ExtractedRecord>[]);
    }

    final pageWidth = _inferPageWidth(page, cleanedLines);
    final medianHeight = _medianLineHeight(cleanedLines);

    // 1. Locate header band & derive X column centers.
    final headerDetection = _detectSpatialHeader(
      lines: cleanedLines,
      profile: profile,
      medianHeight: medianHeight,
    );
    final columns = headerDetection?.columns ?? inheritedColumns;
    if (columns == null || columns.isEmpty) {
      return (columns: null, records: const <_ExtractedRecord>[]);
    }

    final headerBottomY = headerDetection?.headerBottomY ?? 0.0;
    final bodyLines = cleanedLines
        .where((line) {
          if (headerDetection != null && line.centerY <= headerBottomY) {
            return false;
          }
          if (_isHeaderOnlyLine(line.text)) {
            return false;
          }
          if (_isFooterOrWatermarkText(line.text)) {
            return false;
          }
          if (headerDetection == null && _isPreambleText(line.text)) {
            return false;
          }
          return true;
        })
        .toList(growable: false);

    if (bodyLines.isEmpty) {
      return (columns: columns, records: const <_ExtractedRecord>[]);
    }

    // 2. Find date column bounds & locate row anchors.
    final sortedColumns = List<_ColumnSpec>.of(columns)
      ..sort((a, b) => a.centerX.compareTo(b.centerX));
    final dateColIdx = sortedColumns.indexWhere((c) => c.kind == _ColKind.date);
    final (double dateMinX, double dateMaxX) = dateColIdx >= 0
        ? _columnInterval(sortedColumns, dateColIdx, pageWidth)
        : (0.0, pageWidth * 0.22);

    final anchors = <PdfBillTextLine>[];
    for (final line in bodyLines) {
      if (line.centerX >= dateMinX - medianHeight * 0.5 &&
          line.centerX <= dateMaxX + medianHeight * 0.5 &&
          _extractDatePrefix(line.text) != null) {
        anchors.add(line);
      }
    }
    if (anchors.isEmpty) {
      return (columns: sortedColumns, records: const <_ExtractedRecord>[]);
    }

    anchors.sort((a, b) => a.centerY.compareTo(b.centerY));
    // Deduplicate anchors that sit on the same visual row.
    final mergedAnchors = <PdfBillTextLine>[anchors.first];
    for (var i = 1; i < anchors.length; i++) {
      if ((anchors[i].centerY - mergedAnchors.last.centerY).abs() >
          medianHeight * 0.7) {
        mergedAnchors.add(anchors[i]);
      }
    }

    // Determine whether table rows are vertically middle-aligned (e.g. Chengdu
    // Bank multi-line 摘要 extending above and below the date) or top-aligned
    // (e.g. ICBC where date is at the top of each row).
    final firstAnchorY = mergedAnchors.first.centerY;
    final hasBodyAboveFirstAnchor = bodyLines.any(
      (l) =>
          l.centerY < firstAnchorY - medianHeight * 0.65 &&
          l.centerY > headerBottomY + medianHeight * 0.1 &&
          l.centerX > dateMaxX,
    );
    final isMiddleAligned =
        profile == _PdfBankProfile.chengduBank || hasBodyAboveFirstAnchor;

    // 3. Assign every body line to its owning row anchor.
    final rowBuckets = List<List<PdfBillTextLine>>.generate(
      mergedAnchors.length,
      (_) => <PdfBillTextLine>[],
      growable: false,
    );

    final maxRowSpan = _estimateMaxRowSpan(mergedAnchors, medianHeight);
    final topTolerance = medianHeight * 0.55;

    for (final line in bodyLines) {
      final y = line.centerY;
      int? ownerIdx;

      if (isMiddleAligned) {
        var bestDist = double.infinity;
        for (var i = 0; i < mergedAnchors.length; i++) {
          final dist = (y - mergedAnchors[i].centerY).abs();
          if (dist < bestDist) {
            bestDist = dist;
            ownerIdx = i;
          }
        }
        if (ownerIdx != null && bestDist > maxRowSpan) {
          ownerIdx = null;
        }
      } else {
        // Top-aligned: row i owns [anchor_i - topTolerance, anchor_{i+1} - topTolerance).
        for (var i = mergedAnchors.length - 1; i >= 0; i--) {
          if (y >= mergedAnchors[i].centerY - topTolerance) {
            final distBelow = y - mergedAnchors[i].centerY;
            if (distBelow <= maxRowSpan) {
              ownerIdx = i;
            }
            break;
          }
        }
      }

      if (ownerIdx != null) {
        rowBuckets[ownerIdx].add(line);
      }
    }

    // 4. Bin each row's lines into columns and build structured records.
    final records = <_ExtractedRecord>[];
    var rowCounter = startingRowNumber;

    for (var r = 0; r < mergedAnchors.length; r++) {
      final bucket = rowBuckets[r];
      if (bucket.isEmpty) {
        continue;
      }

      final cellsByCol = List<List<PdfBillTextLine>>.generate(
        sortedColumns.length,
        (_) => <PdfBillTextLine>[],
        growable: false,
      );

      for (final line in bucket) {
        final colIdx = _nearestColumnIndex(sortedColumns, line.centerX);
        cellsByCol[colIdx].add(line);
      }

      final cellStrings = <int, String>{};
      for (var c = 0; c < sortedColumns.length; c++) {
        final cellLines = cellsByCol[c];
        if (cellLines.isEmpty) {
          cellStrings[c] = '';
          continue;
        }
        cellLines.sort((a, b) {
          final yDiff = a.centerY - b.centerY;
          if (yDiff.abs() > medianHeight * 0.45) {
            return yDiff < 0 ? -1 : 1;
          }
          return a.left.compareTo(b.left);
        });
        cellStrings[c] = _joinCellLines(cellLines.map((l) => l.text));
      }

      final record = _buildRecordFromSpatialCells(
        columns: sortedColumns,
        cellStrings: cellStrings,
        profile: profile,
        defaultCurrency: defaultCurrency,
        isCreditCard: isCreditCard,
        sourceRowNumber: rowCounter,
      );
      if (record != null) {
        records.add(record);
        rowCounter++;
      }
    }

    return (columns: sortedColumns, records: records);
  }

  _ExtractedRecord? _buildRecordFromSpatialCells({
    required List<_ColumnSpec> columns,
    required Map<int, String> cellStrings,
    required _PdfBankProfile profile,
    required String defaultCurrency,
    required bool isCreditCard,
    required int sourceRowNumber,
  }) {
    String cellOf(_ColKind kind) {
      final parts = <String>[];
      for (var i = 0; i < columns.length; i++) {
        if (columns[i].kind == kind) {
          final v = (cellStrings[i] ?? '').trim();
          if (v.isNotEmpty) {
            parts.add(v);
          }
        }
      }
      return _joinCellLines(parts);
    }

    final rawDate = cellOf(_ColKind.date);
    final occurredAtUtc = _extractDatePrefix(rawDate);
    if (occurredAtUtc == null) {
      return null;
    }

    final warnings = <BillRowWarning>[];
    final rawCurrency = cellOf(_ColKind.currency);
    var currency = defaultCurrency;
    if (rawCurrency.isNotEmpty) {
      final resolved = BankStatementParser.resolveCurrencyCode(rawCurrency);
      if (resolved != null) {
        currency = resolved;
      } else {
        warnings.add(BillRowWarning.fallbackCurrencyUsed);
      }
    }

    final rawAmount = cellOf(_ColKind.amount);
    final rawDebit = cellOf(_ColKind.debit);
    final rawCredit = cellOf(_ColKind.credit);
    final rawDirection = cellOf(_ColKind.direction);

    final resolvedAmount = _resolveAmount(
      rawAmount: rawAmount,
      rawDebit: rawDebit,
      rawCredit: rawCredit,
      rawDirection: rawDirection,
      currencyCode: currency,
      isCreditCard: isCreditCard,
      warnings: warnings,
    );
    if (resolvedAmount == null) {
      return null;
    }

    final rawSummary = cleanCjkWrapSpaces(cellOf(_ColKind.summary));
    final rawCounterparty = _cleanCounterparty(
      cellOf(_ColKind.counterpartyName),
    );
    final rawTxType = cleanCjkWrapSpaces(cellOf(_ColKind.txType));
    final rawNotes = cleanCjkWrapSpaces(cellOf(_ColKind.notes));

    return _assembleRecord(
      profile: profile,
      sourceRowNumber: sourceRowNumber,
      occurredAtUtc: occurredAtUtc,
      type: resolvedAmount.$1,
      amount: resolvedAmount.$2,
      summary: rawSummary,
      counterparty: rawCounterparty,
      txType: rawTxType,
      notes: rawNotes,
      warnings: warnings,
    );
  }

  // ---------------------------------------------------------------------------
  // Plain-Text Page Parsing (pipe-delimited, space-delimited, multi-line OCR)
  // ---------------------------------------------------------------------------

  List<_ExtractedRecord> _parsePlainTextPage({
    required String rawText,
    required _PdfBankProfile profile,
    required String defaultCurrency,
    required bool isCreditCard,
    required int startingRowNumber,
  }) {
    final rawLines = rawText
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n');

    final filteredLines = <String>[];
    for (final raw in rawLines) {
      final line = raw.trim();
      if (line.isEmpty) {
        continue;
      }
      if (_isFooterOrWatermarkText(line) || _isPreambleText(line)) {
        continue;
      }
      if (_isHeaderOnlyLine(line)) {
        continue;
      }
      filteredLines.add(line);
    }

    if (filteredLines.isEmpty) {
      return const <_ExtractedRecord>[];
    }

    // Group lines into logical transaction records anchored by a leading date.
    final recordChunks = <List<String>>[];
    for (final line in filteredLines) {
      if (_startsWithDate(line)) {
        recordChunks.add(<String>[line]);
      } else if (recordChunks.isNotEmpty) {
        recordChunks.last.add(line);
      }
    }

    if (recordChunks.isEmpty) {
      return const <_ExtractedRecord>[];
    }

    final records = <_ExtractedRecord>[];
    var rowCounter = startingRowNumber;

    for (final chunk in recordChunks) {
      final record = switch (profile) {
        _PdfBankProfile.icbc => _parseIcbcTextChunk(
          chunk: chunk,
          defaultCurrency: defaultCurrency,
          sourceRowNumber: rowCounter,
        ),
        _PdfBankProfile.chengduBank => _parseChengduTextChunk(
          chunk: chunk,
          defaultCurrency: defaultCurrency,
          sourceRowNumber: rowCounter,
        ),
        _PdfBankProfile.generic => _parseGenericTextChunk(
          chunk: chunk,
          defaultCurrency: defaultCurrency,
          isCreditCard: isCreditCard,
          sourceRowNumber: rowCounter,
        ),
      };
      if (record != null) {
        records.add(record);
        rowCounter++;
      }
    }

    return records;
  }

  _ExtractedRecord? _parseIcbcTextChunk({
    required List<String> chunk,
    required String defaultCurrency,
    required int sourceRowNumber,
  }) {
    final firstLine = chunk.first;
    // Pipe-delimited ICBC row (13 columns or compact variant with `|`).
    if (firstLine.contains('|')) {
      final merged = _mergePipeChunk(chunk);
      final cols = merged.split('|').map((c) => c.trim()).toList(growable: false);
      return _parseIcbcPipeColumns(
        cols: cols,
        defaultCurrency: defaultCurrency,
        sourceRowNumber: sourceRowNumber,
      );
    }

    // Unstructured / whitespace-separated OCR text chunk.
    final joined = chunk.join(' ');
    final occurredAtUtc = _extractDatePrefix(joined);
    if (occurredAtUtc == null) {
      return null;
    }

    final signedMatch = _signedAmountRegex.firstMatch(joined);
    if (signedMatch == null) {
      return null;
    }
    final amountStr = '${signedMatch.group(1)}${signedMatch.group(2)}';

    final currency = _detectCurrencyInText(joined) ?? defaultCurrency;
    final money = _parseSignedMoney(amountStr, currency);
    if (money == null || money.isZero) {
      return null;
    }
    final type = money.isNegative
        ? LedgerTransactionType.expense
        : LedgerTransactionType.income;

    // Extract text before signed amount (contains summary) and after amount+balance (counterparty).
    final beforeAmount = joined.substring(0, signedMatch.start);
    final afterAmount = joined.substring(signedMatch.end);

    final summary = _extractIcbcSummaryFromPrefix(beforeAmount);
    final counterparty = _extractIcbcCounterpartyFromSuffix(afterAmount);

    return _assembleRecord(
      profile: _PdfBankProfile.icbc,
      sourceRowNumber: sourceRowNumber,
      occurredAtUtc: occurredAtUtc,
      type: type,
      amount: money.abs(),
      summary: summary,
      counterparty: counterparty,
      txType: '',
      notes: '',
      warnings: const <BillRowWarning>[],
    );
  }

  _ExtractedRecord? _parseIcbcPipeColumns({
    required List<String> cols,
    required String defaultCurrency,
    required int sourceRowNumber,
  }) {
    if (cols.length < 4) {
      return null;
    }

    final occurredAtUtc = _extractDatePrefix(cols.first);
    if (occurredAtUtc == null) {
      return null;
    }

    // Locate the signed amount column (starts with `+` or `-` and has decimal).
    var amountColIdx = -1;
    for (var i = 1; i < cols.length; i++) {
      if (_signedAmountRegex.hasMatch(cols[i])) {
        amountColIdx = i;
        break;
      }
    }
    if (amountColIdx < 0) {
      return null;
    }

    var currency = defaultCurrency;
    for (var i = 1; i < amountColIdx; i++) {
      final resolved = BankStatementParser.resolveCurrencyCode(cols[i]);
      if (resolved != null) {
        currency = resolved;
        break;
      }
    }

    final signedMatch = _signedAmountRegex.firstMatch(cols[amountColIdx])!;
    final money = _parseSignedMoney(
      '${signedMatch.group(1)}${signedMatch.group(2)}',
      currency,
    );
    if (money == null || money.isZero) {
      return null;
    }
    final type = money.isNegative
        ? LedgerTransactionType.expense
        : LedgerTransactionType.income;

    // Summary sits before region/amount: scan backwards from amountColIdx - 1
    // skipping pure numeric region codes (e.g. `4402`, `3301`) & `钞`/`汇`.
    var summary = '';
    for (var i = amountColIdx - 1; i >= 1; i--) {
      final candidate = cleanCjkWrapSpaces(cols[i]);
      if (candidate.isEmpty ||
          RegExp(r'^\d{3,6}$').hasMatch(candidate) ||
          candidate == '钞' ||
          candidate == '汇' ||
          candidate == '活期' ||
          candidate == '人民币' ||
          _longDigitsRegex.hasMatch(candidate)) {
        continue;
      }
      summary = candidate;
      break;
    }

    // Counterparty sits after balance (`amountColIdx + 2`), skipping numeric
    // balance, masked account, and channel tokens.
    var counterparty = '';
    for (var i = amountColIdx + 1; i < cols.length; i++) {
      final raw = cols[i].trim();
      if (raw.isEmpty) {
        continue;
      }
      // First decimal value after amount is balance — skip it.
      if (i == amountColIdx + 1 && _isPureNumber(raw)) {
        continue;
      }
      if (_maskedAccountRegex.hasMatch(raw) || _longDigitsRegex.hasMatch(raw)) {
        continue;
      }
      if (_isChannelToken(raw)) {
        continue;
      }
      counterparty = _cleanCounterparty(raw);
      break;
    }

    return _assembleRecord(
      profile: _PdfBankProfile.icbc,
      sourceRowNumber: sourceRowNumber,
      occurredAtUtc: occurredAtUtc,
      type: type,
      amount: money.abs(),
      summary: summary,
      counterparty: counterparty,
      txType: '',
      notes: '',
      warnings: const <BillRowWarning>[],
    );
  }

  _ExtractedRecord? _parseChengduTextChunk({
    required List<String> chunk,
    required String defaultCurrency,
    required int sourceRowNumber,
  }) {
    final firstLine = chunk.first;
    if (firstLine.contains('|')) {
      final merged = _mergePipeChunk(chunk);
      final cols = merged.split('|').map((c) => c.trim()).toList(growable: false);
      return _parseChengduPipeColumns(
        cols: cols,
        defaultCurrency: defaultCurrency,
        sourceRowNumber: sourceRowNumber,
      );
    }

    // Plain-text / space-separated OCR Chengdu Bank record:
    // `20261223 网联前置 支付宝支付 -2.00 2.09 2088000000000001 测试用户 支付宝-支付宝小荷包-自动攒`
    final joined = chunk.join(' ');
    final occurredAtUtc = _extractDatePrefix(joined);
    if (occurredAtUtc == null) {
      return null;
    }

    final signedMatch = _signedAmountRegex.firstMatch(joined);
    if (signedMatch == null) {
      return null;
    }
    final money = _parseSignedMoney(
      '${signedMatch.group(1)}${signedMatch.group(2)}',
      defaultCurrency,
    );
    if (money == null || money.isZero) {
      return null;
    }
    final type = money.isNegative
        ? LedgerTransactionType.expense
        : LedgerTransactionType.income;

    // Extract txType from between date/channel and amount.
    final beforeAmount = joined.substring(0, signedMatch.start).trim();
    final beforeTokens = beforeAmount
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList(growable: false);
    var txType = '';
    for (var i = beforeTokens.length - 1; i >= 1; i--) {
      if (!_isChannelToken(beforeTokens[i])) {
        txType = cleanCjkWrapSpaces(beforeTokens[i]);
        break;
      }
    }

    // After amount: skip balance, optional counterparty account, optional counterparty name -> summary.
    var afterAmount = joined.substring(signedMatch.end).trim();
    // Strip leading balance number.
    final balMatch = RegExp(
      r'^[+-]?(?:\d{1,3}(?:,\d{3})+|\d+)\.\d{2}\s*',
    ).firstMatch(afterAmount);
    if (balMatch != null) {
      afterAmount = afterAmount.substring(balMatch.end).trim();
    }

    var counterparty = '';
    var summary = '';
    final accMatch = RegExp(r'^(\d{8,24})\s+').firstMatch(afterAmount);
    if (accMatch != null) {
      final rest = afterAmount.substring(accMatch.end).trim();
      final parts = rest.split(RegExp(r'\s+'));
      if (parts.length >= 2) {
        counterparty = _cleanCounterparty(parts.first);
        summary = cleanCjkWrapSpaces(parts.sublist(1).join(' '));
      } else {
        summary = cleanCjkWrapSpaces(rest);
      }
    } else {
      summary = cleanCjkWrapSpaces(afterAmount);
    }

    return _assembleRecord(
      profile: _PdfBankProfile.chengduBank,
      sourceRowNumber: sourceRowNumber,
      occurredAtUtc: occurredAtUtc,
      type: type,
      amount: money.abs(),
      summary: summary,
      counterparty: counterparty,
      txType: txType,
      notes: '',
      warnings: const <BillRowWarning>[],
    );
  }

  _ExtractedRecord? _parseChengduPipeColumns({
    required List<String> cols,
    required String defaultCurrency,
    required int sourceRowNumber,
  }) {
    if (cols.length < 4) {
      return null;
    }
    final occurredAtUtc = _extractDatePrefix(cols.first);
    if (occurredAtUtc == null) {
      return null;
    }

    // Standard Chengdu Bank 8-column order:
    // 0: 交易日期, 1: 渠道, 2: 交易类型, 3: 交易金额, 4: 余额,
    // 5: 对方账号, 6: 对方名称, 7: 摘要
    var amountColIdx = -1;
    for (var i = 1; i < cols.length; i++) {
      if (_signedAmountRegex.hasMatch(cols[i])) {
        amountColIdx = i;
        break;
      }
    }
    if (amountColIdx < 0) {
      return null;
    }

    final signedMatch = _signedAmountRegex.firstMatch(cols[amountColIdx])!;
    final money = _parseSignedMoney(
      '${signedMatch.group(1)}${signedMatch.group(2)}',
      defaultCurrency,
    );
    if (money == null || money.isZero) {
      return null;
    }
    final type = money.isNegative
        ? LedgerTransactionType.expense
        : LedgerTransactionType.income;

    final txType = amountColIdx >= 2 && !_isChannelToken(cols[amountColIdx - 1])
        ? cleanCjkWrapSpaces(cols[amountColIdx - 1])
        : '';

    String counterparty = '';
    String summary = '';

    if (cols.length >= 8 && amountColIdx == 3) {
      counterparty = _cleanCounterparty(cols[6]);
      summary = cleanCjkWrapSpaces(cols.sublist(7).join(' '));
    } else {
      // Fallback: last non-empty column is summary; second-to-last non-account is counterparty.
      final trailing = cols.sublist(amountColIdx + 1);
      final nonBalance = trailing.length > 1 ? trailing.sublist(1) : const <String>[];
      if (nonBalance.isNotEmpty) {
        summary = cleanCjkWrapSpaces(nonBalance.last);
        if (nonBalance.length >= 2) {
          final maybeCp = nonBalance[nonBalance.length - 2];
          if (!_longDigitsRegex.hasMatch(maybeCp) &&
              !_maskedAccountRegex.hasMatch(maybeCp)) {
            counterparty = _cleanCounterparty(maybeCp);
          }
        }
      }
    }

    return _assembleRecord(
      profile: _PdfBankProfile.chengduBank,
      sourceRowNumber: sourceRowNumber,
      occurredAtUtc: occurredAtUtc,
      type: type,
      amount: money.abs(),
      summary: summary,
      counterparty: counterparty,
      txType: txType,
      notes: '',
      warnings: const <BillRowWarning>[],
    );
  }

  _ExtractedRecord? _parseGenericTextChunk({
    required List<String> chunk,
    required String defaultCurrency,
    required bool isCreditCard,
    required int sourceRowNumber,
  }) {
    final firstLine = chunk.first;
    final joined = firstLine.contains('|')
        ? _mergePipeChunk(chunk)
        : chunk.join(' ');
    final occurredAtUtc = _extractDatePrefix(joined);
    if (occurredAtUtc == null) {
      return null;
    }

    final currency = _detectCurrencyInText(joined) ?? defaultCurrency;
    final warnings = <BillRowWarning>[];

    // Prefer an explicit signed decimal amount (`-45.00` or `+1200.00`).
    final signedMatch = _signedAmountRegex.firstMatch(joined);
    LedgerTransactionType? type;
    Money? amount;
    int amountStart;
    int amountEnd;

    if (signedMatch != null) {
      final money = _parseSignedMoney(
        '${signedMatch.group(1)}${signedMatch.group(2)}',
        currency,
      );
      if (money == null || money.isZero) {
        return null;
      }
      if (isCreditCard) {
        type = money.isPositive
            ? LedgerTransactionType.expense
            : LedgerTransactionType.income;
        warnings.add(BillRowWarning.inferredCreditCardSign);
      } else {
        type = money.isNegative
            ? LedgerTransactionType.expense
            : LedgerTransactionType.income;
      }
      amount = money.abs();
      amountStart = signedMatch.start;
      amountEnd = signedMatch.end;
    } else {
      final allAmounts = _anyDecimalAmountRegex.allMatches(joined).toList();
      if (allAmounts.isEmpty) {
        return null;
      }
      final firstAmount = allAmounts.first;
      final money = _parseSignedMoney(firstAmount.group(2)!, currency);
      if (money == null || money.isZero) {
        return null;
      }
      amount = money.abs();
      amountStart = firstAmount.start;
      amountEnd = firstAmount.end;

      final lower = joined.toLowerCase();
      if (lower.contains('收入') ||
          lower.contains('存入') ||
          lower.contains('贷方') ||
          lower.contains('credit') ||
          lower.contains('deposit') ||
          lower.contains('payroll') ||
          lower.contains('salary') ||
          RegExp(r'\bcr\b').hasMatch(lower)) {
        type = LedgerTransactionType.income;
      } else {
        type = LedgerTransactionType.expense;
      }
    }

    // Build description from non-date, non-amount, non-balance fragments.
    final descParts = <String>[];
    if (joined.contains('|')) {
      final cols = joined.split('|').map((c) => c.trim()).toList();
      var skippedAmount = false;
      var skippedBalance = false;
      for (var i = 1; i < cols.length; i++) {
        final col = cols[i];
        if (col.isEmpty || _timeOnlyRegex.hasMatch(col)) {
          continue;
        }
        if (!skippedAmount && _anyDecimalAmountRegex.hasMatch(col)) {
          skippedAmount = true;
          continue;
        }
        if (skippedAmount && !skippedBalance && _isPureNumber(col)) {
          skippedBalance = true;
          continue;
        }
        if (_isChannelToken(col) ||
            _maskedAccountRegex.hasMatch(col) ||
            _longDigitsRegex.hasMatch(col) ||
            BankStatementParser.resolveCurrencyCode(col) != null) {
          continue;
        }
        final cleaned = _cleanCounterparty(col);
        if (cleaned.isNotEmpty) {
          descParts.add(cleaned);
        }
      }
    } else {
      final dateMatch = _matchDatePrefix(joined);
      final before = dateMatch != null
          ? joined.substring(dateMatch.end, amountStart).trim()
          : joined.substring(0, amountStart).trim();
      var after = joined.substring(amountEnd).trim();
      // Strip trailing balance if present.
      after = after
          .replaceFirst(RegExp(r'^[+-]?(?:\d{1,3}(?:,\d{3})+|\d+)\.\d{2}\s*'), '')
          .trim();
      final cleanedBefore = _stripDateTimeAndMetaTokens(before);
      final cleanedAfter = _stripDateTimeAndMetaTokens(after);
      if (cleanedBefore.isNotEmpty) {
        descParts.add(cleanedBefore);
      }
      if (cleanedAfter.isNotEmpty) {
        descParts.add(cleanedAfter);
      }
    }

    final merchant = descParts.isNotEmpty ? descParts.first : '银行交易';
    final notes = descParts.length > 1 ? descParts.sublist(1).join(' · ') : '';

    return _assembleRecord(
      profile: _PdfBankProfile.generic,
      sourceRowNumber: sourceRowNumber,
      occurredAtUtc: occurredAtUtc,
      type: type,
      amount: amount,
      summary: merchant,
      counterparty: '',
      txType: '',
      notes: notes,
      warnings: warnings,
    );
  }

  // ---------------------------------------------------------------------------
  // Merchant / Notes Assembly Rules (ICBC, Bank of Chengdu, Generic)
  // ---------------------------------------------------------------------------

  _ExtractedRecord _assembleRecord({
    required _PdfBankProfile profile,
    required int sourceRowNumber,
    required DateTime occurredAtUtc,
    required LedgerTransactionType type,
    required Money amount,
    required String summary,
    required String counterparty,
    required String txType,
    required String notes,
    required List<BillRowWarning> warnings,
  }) {
    final cleanSummary = cleanCjkWrapSpaces(summary);
    final cleanCounterparty = _cleanCounterparty(counterparty);
    final cleanTxType = cleanCjkWrapSpaces(txType);
    final cleanNotes = cleanCjkWrapSpaces(notes);

    late final String merchant;
    final secondaryParts = <String>[];

    switch (profile) {
      case _PdfBankProfile.icbc:
        // ICBC rule: when 摘要 is generic (`消费`, `转账`, `充值`, `银联入账`,
        // `无卡支付`, `还款`, `网转`, `退款`, etc.), prefer 对方户名 unless blank/（空）;
        // when 摘要 is descriptive (`ATM存款`, `微信零钱提现`, `测试用户支付宝余额提现`),
        // prefer 摘要!
        final isGenericSummary =
            cleanSummary.isEmpty ||
            _icbcGenericSummaries.contains(cleanSummary.toLowerCase());
        if (isGenericSummary && cleanCounterparty.isNotEmpty) {
          merchant = cleanCounterparty;
          if (cleanSummary.isNotEmpty && cleanSummary != merchant) {
            secondaryParts.add(cleanSummary);
          }
        } else if (cleanSummary.isNotEmpty) {
          merchant = cleanSummary;
          if (cleanCounterparty.isNotEmpty && cleanCounterparty != merchant) {
            secondaryParts.add(cleanCounterparty);
          }
        } else if (cleanCounterparty.isNotEmpty) {
          merchant = cleanCounterparty;
        } else {
          merchant = cleanTxType.isNotEmpty ? cleanTxType : '工商银行交易';
        }
        if (cleanNotes.isNotEmpty &&
            cleanNotes != merchant &&
            !secondaryParts.contains(cleanNotes)) {
          secondaryParts.add(cleanNotes);
        }

      case _PdfBankProfile.chengduBank:
        // Chengdu Bank rule: ALWAYS prefer 摘要 as primary merchant (NEVER
        // 渠道 like `网联前置`/`内部业务`), and format notes identically to
        // Chengdu Bank `.xlsx` (`[counterparty, notes, txType]` excluding
        // merchant) so cross-format `.xlsx` <-> `.pdf` dedup matches 100%!
        if (cleanSummary.isNotEmpty && !_isChannelToken(cleanSummary)) {
          merchant = cleanSummary;
        } else if (cleanCounterparty.isNotEmpty &&
            !_isChannelToken(cleanCounterparty)) {
          merchant = cleanCounterparty;
        } else if (cleanTxType.isNotEmpty && !_isChannelToken(cleanTxType)) {
          merchant = cleanTxType;
        } else {
          merchant = '成都银行交易';
        }
        for (final candidate in <String>[
          cleanCounterparty,
          cleanNotes,
          cleanTxType,
        ]) {
          if (candidate.isNotEmpty &&
              candidate != merchant &&
              !_isChannelToken(candidate) &&
              !secondaryParts.contains(candidate)) {
            secondaryParts.add(candidate);
          }
        }

      case _PdfBankProfile.generic:
        final isGenericSummary =
            cleanSummary.isNotEmpty &&
            cleanCounterparty.isNotEmpty &&
            _icbcGenericSummaries.contains(cleanSummary.toLowerCase());
        if (isGenericSummary) {
          merchant = cleanCounterparty;
          secondaryParts.add(cleanSummary);
        } else if (cleanSummary.isNotEmpty && !_isChannelToken(cleanSummary)) {
          merchant = cleanSummary;
        } else if (cleanCounterparty.isNotEmpty) {
          merchant = cleanCounterparty;
        } else if (cleanNotes.isNotEmpty) {
          merchant = cleanNotes;
        } else if (cleanTxType.isNotEmpty) {
          merchant = cleanTxType;
        } else {
          merchant = '银行交易';
        }
        for (final candidate in <String>[
          cleanCounterparty,
          cleanNotes,
          cleanTxType,
        ]) {
          if (candidate.isNotEmpty &&
              candidate != merchant &&
              !_isChannelToken(candidate) &&
              !secondaryParts.contains(candidate)) {
            secondaryParts.add(candidate);
          }
        }
    }

    final joinedNotes = secondaryParts.join(' · ');
    final combinedNarrative =
        '$cleanSummary $cleanCounterparty $cleanNotes $cleanTxType'.trim();

    return _ExtractedRecord(
      sourceRowNumber: sourceRowNumber,
      occurredAtUtc: occurredAtUtc,
      type: type,
      amount: amount,
      merchant: merchant,
      notes: joinedNotes,
      combinedNarrative: combinedNarrative,
      warnings: warnings,
    );
  }

  // ---------------------------------------------------------------------------
  // Spatial Header & Column Utilities
  // ---------------------------------------------------------------------------

  ({List<_ColumnSpec> columns, double headerBottomY})? _detectSpatialHeader({
    required List<PdfBillTextLine> lines,
    required _PdfBankProfile profile,
    required double medianHeight,
  }) {
    // Sort top-to-bottom and scan for lines that classify as table headers.
    final sorted = List<PdfBillTextLine>.of(lines)
      ..sort((a, b) => a.centerY.compareTo(b.centerY));

    final headerCandidates = <PdfBillTextLine>[];
    for (final line in sorted) {
      if (_classifyHeaderToken(line.text, profile) != null) {
        headerCandidates.add(line);
      }
    }
    if (headerCandidates.length < 3) {
      return null;
    }

    // Cluster header candidates by Y band (allow up to 3.0 * medianHeight for
    // bilingual 2-line headers such as Chengdu Bank `交易日期 / Transaction Date`).
    final bandTolerance = medianHeight * 3.0;
    List<PdfBillTextLine> bestCluster = const <PdfBillTextLine>[];

    for (var i = 0; i < headerCandidates.length; i++) {
      final baseY = headerCandidates[i].centerY;
      final cluster = headerCandidates
          .where((l) => l.centerY >= baseY - medianHeight * 0.5 &&
              l.centerY <= baseY + bandTolerance)
          .toList(growable: false);
      final kinds = cluster
          .map((l) => _classifyHeaderToken(l.text, profile)!)
          .toSet();
      final hasDate = kinds.contains(_ColKind.date);
      final hasMoney =
          kinds.contains(_ColKind.amount) ||
          kinds.contains(_ColKind.debit) ||
          kinds.contains(_ColKind.credit);
      if (hasDate && hasMoney && cluster.length > bestCluster.length) {
        bestCluster = cluster;
      }
    }

    if (bestCluster.isEmpty) {
      return null;
    }

    var headerBottomY = 0.0;
    for (final line in bestCluster) {
      if (line.bottom > headerBottomY) {
        headerBottomY = line.bottom;
      }
    }

    // Merge vertical bilingual header pairs sharing similar X (e.g. `交易日期`
    // directly above `Transaction Date`) into a single `_ColumnSpec`.
    final ordered = List<PdfBillTextLine>.of(bestCluster)
      ..sort((a, b) => a.centerX.compareTo(b.centerX));
    final columns = <_ColumnSpec>[];

    for (final line in ordered) {
      final kind = _classifyHeaderToken(line.text, profile)!;
      if (columns.isNotEmpty &&
          columns.last.kind == kind &&
          (columns.last.centerX - line.centerX).abs() <= medianHeight * 4.0) {
        final prev = columns.removeLast();
        columns.add(
          _ColumnSpec(
            kind: kind,
            headerText: '${prev.headerText} ${line.text.trim()}',
            centerX: (prev.centerX + line.centerX) / 2.0,
          ),
        );
      } else {
        columns.add(
          _ColumnSpec(
            kind: kind,
            headerText: line.text.trim(),
            centerX: line.centerX,
          ),
        );
      }
    }

    return (columns: columns, headerBottomY: headerBottomY);
  }

  static _ColKind? _classifyHeaderToken(String raw, _PdfBankProfile profile) {
    final norm = raw
        .trim()
        .toLowerCase()
        .replaceAll('（', '(')
        .replaceAll('）', ')')
        .replaceAll(RegExp(r'\s+'), ' ');
    if (norm.isEmpty) {
      return null;
    }

    if (norm == '交易日期' ||
        norm == '交易时间' ||
        norm == '记账日期' ||
        norm == 'transaction date' ||
        norm == 'date') {
      return _ColKind.date;
    }
    if (norm == '渠道' ||
        norm == '交易渠道' ||
        norm == 'transaction channel' ||
        norm == 'channel') {
      return _ColKind.channel;
    }
    if (norm == '交易类型' ||
        norm == '业务类型' ||
        norm == 'transaction type' ||
        norm == 'type') {
      return _ColKind.txType;
    }
    if (norm == '摘要' ||
        norm == '交易摘要' ||
        norm == '业务摘要' ||
        norm == 'business summary' ||
        norm == 'summary') {
      return _ColKind.summary;
    }
    if (norm == '币种' || norm == '币别' || norm == 'currency') {
      return _ColKind.currency;
    }
    if (norm == '余额' ||
        norm == '账户余额' ||
        norm == '联机余额' ||
        norm == 'account balance' ||
        norm == 'balance') {
      return _ColKind.balance;
    }
    if (norm.contains('收入/支出') ||
        norm == '交易金额' ||
        norm == '记账金额' ||
        norm == '发生额' ||
        norm == '金额' ||
        norm == 'transaction amount' ||
        norm == 'amount') {
      return _ColKind.amount;
    }
    if (norm == '支出' ||
        norm == '支出金额' ||
        norm == '支取金额' ||
        norm == '借方发生额' ||
        norm == 'debit' ||
        norm == 'withdrawal') {
      return _ColKind.debit;
    }
    if (norm == '收入' ||
        norm == '收入金额' ||
        norm == '存入金额' ||
        norm == '贷方发生额' ||
        norm == 'credit' ||
        norm == 'deposit') {
      return _ColKind.credit;
    }
    if (norm == '借贷标志' ||
        norm == '收/支' ||
        norm == '收支' ||
        norm == 'direction') {
      return _ColKind.direction;
    }
    if (norm == '对方户名' ||
        norm == '对方名称' ||
        norm == '对方账号名称' ||
        norm == '交易对方' ||
        norm == '商户名称' ||
        norm == 'counterparty account name' ||
        norm == 'counterparty name' ||
        norm == 'merchant' ||
        norm == 'payee') {
      return _ColKind.counterpartyName;
    }
    if (norm == '对方账号' ||
        norm == 'counterparty account' ||
        norm == '账号' ||
        norm == '储种' ||
        norm == '序号' ||
        norm == '钞汇' ||
        norm == '钞/汇' ||
        norm == '地区') {
      return _ColKind.ignore;
    }
    if (norm == '备注' ||
        norm == '交易备注' ||
        norm == '附言' ||
        norm == 'description' ||
        norm == 'memo' ||
        norm == 'notes') {
      return _ColKind.notes;
    }

    // Handle merged bilingual header cell e.g. `交易日期 / Transaction Date`.
    if (norm.contains('/')) {
      for (final part in norm.split('/')) {
        final k = _classifyHeaderToken(part, profile);
        if (k != null) {
          return k;
        }
      }
    }

    return null;
  }

  static (double, double) _columnInterval(
    List<_ColumnSpec> sortedColumns,
    int index,
    double pageWidth,
  ) {
    final leftBound = index == 0
        ? 0.0
        : (sortedColumns[index - 1].centerX + sortedColumns[index].centerX) /
              2.0;
    final rightBound = index == sortedColumns.length - 1
        ? pageWidth
        : (sortedColumns[index].centerX + sortedColumns[index + 1].centerX) /
              2.0;
    return (leftBound, rightBound);
  }

  static int _nearestColumnIndex(List<_ColumnSpec> sortedColumns, double x) {
    var bestIdx = 0;
    var bestDist = (x - sortedColumns.first.centerX).abs();
    for (var i = 1; i < sortedColumns.length; i++) {
      final dist = (x - sortedColumns[i].centerX).abs();
      if (dist < bestDist) {
        bestDist = dist;
        bestIdx = i;
      }
    }
    return bestIdx;
  }

  static List<PdfBillTextLine> _filterNoiseLines(List<PdfBillTextLine> lines) {
    final result = <PdfBillTextLine>[];
    for (final line in lines) {
      final text = line.text.trim();
      if (text.isEmpty) {
        continue;
      }
      // Drop diagonal / rotated watermarks reported by ML Kit.
      if (line.angle != null && line.angle!.abs() > _maxHorizontalAngleDeg) {
        continue;
      }
      if (_isFooterOrWatermarkText(text)) {
        continue;
      }
      result.add(line);
    }
    return result;
  }

  static double _inferPageWidth(
    PdfBillPage page,
    List<PdfBillTextLine> lines,
  ) {
    if (page.pageWidth > 0) {
      return page.pageWidth;
    }
    var maxRight = 1.0;
    for (final l in lines) {
      if (l.right > maxRight) {
        maxRight = l.right;
      }
    }
    return maxRight;
  }

  static double _medianLineHeight(List<PdfBillTextLine> lines) {
    final heights = lines
        .map((l) => l.height)
        .where((h) => h > 0)
        .toList(growable: false)
      ..sort();
    if (heights.isEmpty) {
      return 12.0;
    }
    return heights[heights.length ~/ 2];
  }

  static double _estimateMaxRowSpan(
    List<PdfBillTextLine> anchors,
    double medianHeight,
  ) {
    if (anchors.length < 2) {
      return medianHeight * 4.5;
    }
    final gaps = <double>[];
    for (var i = 1; i < anchors.length; i++) {
      final gap = anchors[i].centerY - anchors[i - 1].centerY;
      if (gap > 0) {
        gaps.add(gap);
      }
    }
    if (gaps.isEmpty) {
      return medianHeight * 4.5;
    }
    gaps.sort();
    final medianGap = gaps[gaps.length ~/ 2];
    return math.max(medianGap * 2.5, medianHeight * 4.5);
  }

  // ---------------------------------------------------------------------------
  // Amount, Date, Text Cleanup & Detection Helpers
  // ---------------------------------------------------------------------------

  static (LedgerTransactionType, Money)? _resolveAmount({
    required String rawAmount,
    required String rawDebit,
    required String rawCredit,
    required String rawDirection,
    required String currencyCode,
    required bool isCreditCard,
    required List<BillRowWarning> warnings,
  }) {
    if (rawDebit.isNotEmpty || rawCredit.isNotEmpty) {
      final debitMoney = _parseSignedMoney(rawDebit, currencyCode);
      if (debitMoney != null && !debitMoney.isZero) {
        return (LedgerTransactionType.expense, debitMoney.abs());
      }
      final creditMoney = _parseSignedMoney(rawCredit, currencyCode);
      if (creditMoney != null && !creditMoney.isZero) {
        return (LedgerTransactionType.income, creditMoney.abs());
      }
    }

    if (rawAmount.isEmpty) {
      return null;
    }

    final signedMoney = _parseSignedMoney(rawAmount, currencyCode);
    if (signedMoney == null || signedMoney.isZero) {
      return null;
    }

    final dirLower = rawDirection.trim().toLowerCase();
    if (_expenseDirTokens.contains(dirLower)) {
      return (LedgerTransactionType.expense, signedMoney.abs());
    }
    if (_incomeDirTokens.contains(dirLower)) {
      return (LedgerTransactionType.income, signedMoney.abs());
    }

    if (isCreditCard) {
      warnings.add(BillRowWarning.inferredCreditCardSign);
      final type = signedMoney.isPositive
          ? LedgerTransactionType.expense
          : LedgerTransactionType.income;
      return (type, signedMoney.abs());
    }

    final type = signedMoney.isNegative
        ? LedgerTransactionType.expense
        : LedgerTransactionType.income;
    return (type, signedMoney.abs());
  }

  static Money? _parseSignedMoney(String raw, String currencyCode) {
    var cleaned = raw.trim();
    if (cleaned.isEmpty ||
        cleaned == '-' ||
        cleaned == '--' ||
        cleaned == '/' ||
        cleaned == '&') {
      return null;
    }
    // Remove stray spaces between sign and digits (`- 5.59` -> `-5.59`).
    cleaned = cleaned.replaceFirstMapped(
      RegExp(r'^([+-])\s+'),
      (m) => m.group(1)!,
    );
    if (cleaned.startsWith('(') && cleaned.endsWith(')') && cleaned.length > 2) {
      cleaned = '-${cleaned.substring(1, cleaned.length - 1).trim()}';
    }
    return Money.tryParse(
      cleaned,
      currencyCode: currencyCode,
      allowTruncatingZeroFraction: true,
    );
  }

  /// Cleans stray OCR line-wrap spaces inside Chinese text while preserving
  /// legitimate spaces between Latin words (e.g. `支付宝支付科技有 限公司` ->
  /// `支付宝支付科技有限公司`, `Blue Bottle Coffee` -> `Blue Bottle Coffee`).
  static String cleanCjkWrapSpaces(String raw) {
    var s = raw.replaceAll('\r', ' ').replaceAll('\n', ' ').trim();
    if (s.isEmpty) {
      return '';
    }
    s = s.replaceAll(RegExp(r'\s{2,}'), ' ');
    s = s.replaceAll(_cjkInnerSpaceRegex, '');
    s = s.replaceAllMapped(_cjkPunctSpaceRegex, (m) => m.group(1)!);
    // Also remove spaces immediately inside CJK brackets `（特约） 滴滴` -> `（特约）滴滴`.
    s = s.replaceAll(RegExp(r'(?<=[（(【])\s+|\s+(?=[）)】])'), '');
    return s.trim();
  }

  static String _joinCellLines(Iterable<String> lines) {
    final nonEmpty = lines
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList(growable: false);
    if (nonEmpty.isEmpty) {
      return '';
    }
    return cleanCjkWrapSpaces(nonEmpty.join(' '));
  }

  static String _cleanCounterparty(String raw) {
    final cleaned = cleanCjkWrapSpaces(raw);
    if (_emptyCounterpartyTokens.contains(cleaned.toLowerCase())) {
      return '';
    }
    return cleaned;
  }

  static String _mergePipeChunk(List<String> chunk) {
    if (chunk.length == 1) {
      return chunk.first;
    }
    final buffer = StringBuffer(chunk.first.trimRight());
    for (var i = 1; i < chunk.length; i++) {
      final cont = chunk[i].trim();
      if (cont.isEmpty || _timeOnlyRegex.hasMatch(cont)) {
        continue;
      }
      if (cont.startsWith('|')) {
        buffer.write(cont);
      } else {
        buffer
          ..write(' ')
          ..write(cont);
      }
    }
    return buffer.toString();
  }

  static String _extractIcbcSummaryFromPrefix(String prefix) {
    var s = prefix.trim();
    // Strip leading date & time.
    final dateMatch = _matchDatePrefix(s);
    if (dateMatch != null) {
      s = s.substring(dateMatch.end).trim();
    }
    s = s.replaceFirst(RegExp(r'^\d{2}:\d{2}(?::\d{2})?\s*'), '').trim();
    final tokens = s.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    // Walk from right to left skipping region code (4 digits), currency, 钞/汇, 活期, account number.
    for (var i = tokens.length - 1; i >= 0; i--) {
      final tok = tokens[i];
      if (RegExp(r'^\d{3,6}$').hasMatch(tok) ||
          _longDigitsRegex.hasMatch(tok) ||
          tok == '钞' ||
          tok == '汇' ||
          tok == '活期' ||
          tok == '人民币' ||
          BankStatementParser.resolveCurrencyCode(tok) != null) {
        continue;
      }
      return cleanCjkWrapSpaces(tok);
    }
    return '';
  }

  static String _extractIcbcCounterpartyFromSuffix(String suffix) {
    var s = suffix.trim();
    // Strip leading balance number.
    s = s
        .replaceFirst(RegExp(r'^[+-]?(?:\d{1,3}(?:,\d{3})+|\d+)\.\d{2}\s*'), '')
        .trim();
    if (s.isEmpty) {
      return '';
    }
    final tokens = s.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    final kept = <String>[];
    for (final tok in tokens) {
      if (_maskedAccountRegex.hasMatch(tok) || _longDigitsRegex.hasMatch(tok)) {
        break;
      }
      if (_isChannelToken(tok)) {
        break;
      }
      kept.add(tok);
    }
    return _cleanCounterparty(kept.join(' '));
  }

  static String _stripDateTimeAndMetaTokens(String raw) {
    final s = raw.replaceFirst(RegExp(r'^\d{2}:\d{2}(?::\d{2})?\s*'), '').trim();
    final tokens = s.split(RegExp(r'\s+')).where((t) {
      if (t.isEmpty) return false;
      if (_maskedAccountRegex.hasMatch(t) || _longDigitsRegex.hasMatch(t)) {
        return false;
      }
      if (_isChannelToken(t)) {
        return false;
      }
      if (BankStatementParser.resolveCurrencyCode(t) != null) {
        return false;
      }
      return true;
    }).toList();
    return cleanCjkWrapSpaces(tokens.join(' '));
  }

  static String? _detectCurrencyInText(String text) {
    for (final token in text.split(RegExp(r'[\s|]+'))) {
      final resolved = BankStatementParser.resolveCurrencyCode(token);
      if (resolved != null) {
        return resolved;
      }
    }
    return null;
  }

  static bool _startsWithDate(String line) => _extractDatePrefix(line) != null;

  static RegExpMatch? _matchDatePrefix(String text) {
    final trimmed = text.trimLeft();
    return _isoDatePrefix.firstMatch(trimmed) ??
        _cjkDatePrefix.firstMatch(trimmed) ??
        _compactDatePrefix.firstMatch(trimmed) ??
        _slashDatePrefix.firstMatch(trimmed);
  }

  static DateTime? _extractDatePrefix(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final iso = _isoDatePrefix.firstMatch(trimmed);
    if (iso != null) {
      return _validatedUtcDate(
        int.tryParse(iso.group(1)!),
        int.tryParse(iso.group(2)!),
        int.tryParse(iso.group(3)!),
      );
    }
    final cjk = _cjkDatePrefix.firstMatch(trimmed);
    if (cjk != null) {
      return _validatedUtcDate(
        int.tryParse(cjk.group(1)!),
        int.tryParse(cjk.group(2)!),
        int.tryParse(cjk.group(3)!),
      );
    }
    final compact = _compactDatePrefix.firstMatch(trimmed);
    if (compact != null) {
      return _validatedUtcDate(
        int.tryParse(compact.group(1)!),
        int.tryParse(compact.group(2)!),
        int.tryParse(compact.group(3)!),
      );
    }
    final slash = _slashDatePrefix.firstMatch(trimmed);
    if (slash != null) {
      final a = int.tryParse(slash.group(1)!);
      final b = int.tryParse(slash.group(2)!);
      final year = int.tryParse(slash.group(3)!);
      if (a != null && a > 12) {
        return _validatedUtcDate(year, b, a);
      }
      return _validatedUtcDate(year, a, b);
    }
    return null;
  }

  static DateTime? _validatedUtcDate(int? year, int? month, int? day) {
    if (year == null || month == null || day == null) {
      return null;
    }
    if (year < 1970 ||
        year > 2100 ||
        month < 1 ||
        month > 12 ||
        day < 1 ||
        day > 31) {
      return null;
    }
    final dt = DateTime.utc(year, month, day);
    if (dt.year != year || dt.month != month || dt.day != day) {
      return null;
    }
    return dt;
  }

  static bool _isFooterOrWatermarkText(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return true;
    }
    if (_icbcWatermarkRegex.hasMatch(trimmed) ||
        _hexStampWatermarkRegex.hasMatch(trimmed) ||
        _pageFooterRegex.hasMatch(trimmed) ||
        _summaryFooterPrefixRegex.hasMatch(trimmed)) {
      return true;
    }
    if (trimmed.contains('支出算术合计') ||
        trimmed.contains('收入算术合计') ||
        trimmed.contains('支出交易总额') ||
        trimmed.contains('收入交易总额') ||
        trimmed.contains('合计笔数')) {
      return true;
    }
    return false;
  }

  static bool _isPreambleText(String text) {
    final trimmed = text.trim();
    if (_preambleLineRegex.hasMatch(trimmed)) {
      return true;
    }
    if (trimmed.contains('起止日期') && trimmed.contains('—')) {
      return true;
    }
    return false;
  }

  static bool _isHeaderOnlyLine(String text) {
    final norm = text.trim().toLowerCase();
    if (norm.contains('交易日期') &&
        (norm.contains('摘要') ||
            norm.contains('交易金额') ||
            norm.contains('收入/支出'))) {
      return true;
    }
    if (norm.contains('transaction date') &&
        (norm.contains('transaction amount') ||
            norm.contains('business summary') ||
            norm.contains('amount'))) {
      return true;
    }
    return false;
  }

  static bool _isChannelToken(String raw) =>
      _channelTokens.contains(raw.trim().toLowerCase());

  static bool _isPureNumber(String raw) => RegExp(
    r'^[+-]?(?:¥|￥|\$|€|£)?(?:\d{1,3}(?:,\d{3})+|\d+)(?:\.\d+)?$',
  ).hasMatch(raw.trim());

  static bool _isInternalTransferOrRepayment(String text) {
    final lower = text.toLowerCase();
    for (final keyword in _internalTransferKeywords) {
      if (lower.contains(keyword)) {
        return true;
      }
    }
    return false;
  }

  static String _collectCorpus(List<PdfBillPage> pages, String filename) {
    final buffer = StringBuffer(filename)..writeln();
    for (final page in pages) {
      if (page.rawText.trim().isNotEmpty) {
        buffer.writeln(page.rawText);
      } else {
        for (final line in page.lines) {
          buffer.writeln(line.text);
        }
      }
    }
    return buffer.toString();
  }

  static String _linesToPlainText(List<PdfBillTextLine> lines) {
    if (lines.isEmpty) {
      return '';
    }
    final sorted = List<PdfBillTextLine>.of(lines)
      ..sort((a, b) {
        final dy = a.centerY - b.centerY;
        if (dy.abs() > 6.0) {
          return dy < 0 ? -1 : 1;
        }
        return a.left.compareTo(b.left);
      });
    return sorted.map((l) => l.text).join('\n');
  }

  static _PdfBankProfile _detectProfile(String corpus) {
    final lower = corpus.toLowerCase();
    if (corpus.contains('中国工商银行') ||
        corpus.contains('工商银行') ||
        corpus.contains('借记账户历史明细') ||
        (corpus.contains('钞汇') &&
            corpus.contains('收入/支出金额') &&
            corpus.contains('对方户名')) ||
        RegExp(r'(?<![a-z0-9])icbc(?![a-z0-9])').hasMatch(lower)) {
      return _PdfBankProfile.icbc;
    }
    if (corpus.contains('成都银行') ||
        lower.contains('bank of chengdu') ||
        lower.contains('cdbank') ||
        (corpus.contains('网联前置') && corpus.contains('对方名称')) ||
        (lower.contains('transaction channel') &&
            lower.contains('business summary'))) {
      return _PdfBankProfile.chengduBank;
    }
    return _PdfBankProfile.generic;
  }

  static BillSource _detectBillSource(String corpus, _PdfBankProfile profile) {
    if (profile == _PdfBankProfile.icbc) {
      return BillSource.icbc;
    }
    if (profile == _PdfBankProfile.chengduBank) {
      return BillSource.bankGeneric;
    }
    final lower = corpus.toLowerCase();
    if (corpus.contains('招商银行') ||
        corpus.contains('招行') ||
        corpus.contains('一卡通') ||
        RegExp(r'(?<![a-z0-9])cmb(?![a-z0-9])').hasMatch(lower)) {
      return BillSource.cmb;
    }
    if (corpus.contains('建设银行') ||
        corpus.contains('建行') ||
        RegExp(r'(?<![a-z0-9])ccb(?![a-z0-9])').hasMatch(lower)) {
      return BillSource.ccb;
    }
    if (corpus.contains('农业银行') ||
        corpus.contains('农行') ||
        RegExp(r'(?<![a-z0-9])abc(?![a-z0-9])').hasMatch(lower)) {
      return BillSource.abc;
    }
    if (corpus.contains('中国银行') ||
        corpus.contains('中行') ||
        RegExp(r'(?<![a-z0-9])boc(?![a-z0-9])').hasMatch(lower)) {
      return BillSource.boc;
    }
    if (corpus.contains('交通银行') ||
        corpus.contains('交行') ||
        RegExp(r'(?<![a-z0-9])bocom(?![a-z0-9])').hasMatch(lower)) {
      return BillSource.bocom;
    }
    if (corpus.contains('微信支付账单')) {
      return BillSource.wechat;
    }
    if (corpus.contains('支付宝') && corpus.contains('交易明细')) {
      return BillSource.alipay;
    }
    return BillSource.bankGeneric;
  }

  static bool _isCreditCardCorpus(String corpus) {
    final lower = corpus.toLowerCase();
    return corpus.contains('信用卡') ||
        corpus.contains('贷记卡') ||
        lower.contains('credit card') ||
        lower.contains('creditcard');
  }

  static List<String> _canonicalHeadersForProfile(_PdfBankProfile profile) {
    return switch (profile) {
      _PdfBankProfile.icbc => const <String>[
        '交易日期',
        '摘要',
        '收入/支出金额',
        '对方户名',
      ],
      _PdfBankProfile.chengduBank => const <String>[
        '交易日期',
        '摘要',
        '交易金额',
        '对方名称',
      ],
      _PdfBankProfile.generic => const <String>[
        '交易日期',
        '商户/摘要',
        '交易金额',
        '备注',
      ],
    };
  }

  static String _formatIsoDate(DateTime utcDate) {
    final y = utcDate.year.toString().padLeft(4, '0');
    final m = utcDate.month.toString().padLeft(2, '0');
    final d = utcDate.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String _truncate(String value, int maxLen) =>
      value.length <= maxLen ? value : value.substring(0, maxLen);
}
