/// Stateless parser for 2024–2026 WeChat Pay CSV & XLSX bill statements
/// (`docs/BILL_IMPORT_SPEC.md` §1.3, §1.5, §3.2).
///
/// Strictly zero floating-point monetary arithmetic: all amounts and partial
/// refund deductions are calculated in exact integer minor units via [Money].
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';
import 'bill_category_classifier.dart';
import 'bill_import_models.dart';

/// Parses WeChat Pay (`微信支付账单`) tables extracted from CSV or XLSX.
final class WeChatBillParser implements BillParser {
  const WeChatBillParser();

  static final RegExp _partialRefundRegex = RegExp(
    r'已(?:部分)?退款\s*[(（]\s*[¥￥]?\s*([\d,]+(?:\.\d+)?)\s*[)）]',
  );
  static final RegExp _isoDateRegex = RegExp(
    r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})(?:[\sT].*)?$',
  );
  static final RegExp _separatorLineRegex = RegExp(r'^-{4,}');
  static final RegExp _nonAlnumCjk = RegExp(r'[^a-z0-9\u4e00-\u9fff]+');

  static const List<String> _fullRefundOrClosedStatuses = <String>[
    '已全额退款',
    '全额退款',
    '已退还',
    '对方已退还',
    '已撤销',
    '交易关闭',
    '订单关闭',
    '还款成功',
    '冻结成功',
    '解冻成功',
  ];

  static const List<String> _internalTransferTxTypes = <String>[
    '信用卡还款',
    '零钱提现',
    '零钱充值',
    '转入零钱通',
    '零钱通转出',
    '理财通购买',
    '理财通赎回',
  ];

  @override
  int detectConfidence(RawBillTable table) {
    if (table.rows.isEmpty) {
      return 0;
    }

    final scanLimit = table.rows.length < 50 ? table.rows.length : 50;
    var hasWeChatPreamble = false;
    var hasAlipayPreamble = false;

    for (var r = 0; r < scanLimit; r++) {
      final row = table.rows[r];
      final joined = row.join(' ');
      if (joined.contains('支付宝') || joined.contains('电子客户回单')) {
        hasAlipayPreamble = true;
      }
      if (joined.contains('微信支付账单') || joined.contains('微信昵称')) {
        hasWeChatPreamble = true;
      }

      final cols = _matchHeaderRow(row);
      if (cols != null) {
        if (hasAlipayPreamble && !hasWeChatPreamble) {
          return 0;
        }
        if (hasWeChatPreamble) {
          return 100;
        }
        return cols.txIdCol != null ? 95 : 85;
      }
    }

    return 0;
  }

  @override
  BillParseOutput parse(
    RawBillTable table, {
    required String defaultCurrency,
    BillCategoryClassifier? classifier,
  }) {
    final effectiveClassifier = classifier ?? const DefaultBillCategoryClassifier();
    final scanLimit = table.rows.length < 50 ? table.rows.length : 50;

    int? headerRowIndex;
    _WeChatColumns? columns;
    for (var r = 0; r < scanLimit; r++) {
      final matched = _matchHeaderRow(table.rows[r]);
      if (matched != null) {
        headerRowIndex = r;
        columns = matched;
        break;
      }
    }

    if (headerRowIndex == null || columns == null) {
      throw const BillImportException(
        BillImportErrorCode.unrecognizedHeaders,
        message: 'WeChat Pay bill header row was not found.',
      );
    }

    final rawHeaders = List<String>.unmodifiable(table.rows[headerRowIndex]);
    final sampleRows = <List<String>>[];
    final parsedRows = <ParsedBillRow>[];
    final sameDayOrdinals = <String, int>{};

    final resolvedDefaultCurrency =
        CurrencyRegistry.tryOf(defaultCurrency)?.code ?? 'CNY';
    final amountHeader = _cellAt(rawHeaders, columns.amountCol);
    final defaultWeChatCurrency =
        amountHeader.contains('元') ? 'CNY' : resolvedDefaultCurrency;

    for (var r = headerRowIndex + 1; r < table.rows.length; r++) {
      final row = table.rows[r];
      if (_isSkippableNonDataRow(row)) {
        continue;
      }

      if (sampleRows.length < 5) {
        sampleRows.add(List<String>.unmodifiable(row));
      }

      final rawTime = _cellAt(row, columns.timeCol);
      final rawTxType = _unslash(_cellAt(row, columns.txTypeCol));
      final rawCounterparty = _unslash(_cellAt(row, columns.counterpartyCol));
      final rawProduct = _unslash(_cellAt(row, columns.productCol));
      final rawDirection = _cellAt(row, columns.directionCol).trim();
      final rawAmount = _cellAt(row, columns.amountCol);
      final rawPayMethod = _unslash(_cellAt(row, columns.payMethodCol));
      final rawStatus = _unslash(_cellAt(row, columns.statusCol));
      final rawTxId = _cleanExternalId(_cellAt(row, columns.txIdCol));
      final rawRemark = _unslash(_cellAt(row, columns.notesCol));

      final occurredAtUtc = _parseDateUtc(rawTime);
      final rowCurrency =
          (rawAmount.contains('¥') || rawAmount.contains('￥')) ? 'CNY' : defaultWeChatCurrency;
      final parsedAmount = _parseUnsignedAmount(rawAmount, rowCurrency);

      var status = BillRowStatus.ready;
      BillSkipReason? skipReason;
      var type = LedgerTransactionType.expense;
      var effectiveAmount = parsedAmount ?? Money.zero(rowCurrency);
      final warnings = <BillRowWarning>[];
      String? partialRefundNote;

      if (occurredAtUtc == null || parsedAmount == null || !parsedAmount.isPositive) {
        status = BillRowStatus.skipped;
        skipReason = BillSkipReason.invalidAmountOrDate;
        effectiveAmount = Money.zero(rowCurrency);
      } else if (_isNeutralDirection(rawDirection)) {
        status = BillRowStatus.skipped;
        skipReason = BillSkipReason.neutralTransfer;
      } else {
        if (rawDirection == '收入') {
          type = LedgerTransactionType.income;
        } else if (rawDirection == '支出') {
          type = LedgerTransactionType.expense;
        } else {
          status = BillRowStatus.skipped;
          skipReason = BillSkipReason.neutralTransfer;
        }
      }

      if (status == BillRowStatus.ready) {
        final partialMatch = _partialRefundRegex.firstMatch(rawStatus);
        if (_isStandaloneRefund(rawTxType, rawStatus, type)) {
          status = BillRowStatus.skipped;
          skipReason = BillSkipReason.refundRow;
        } else if (_isFullRefundOrClosed(rawStatus)) {
          status = BillRowStatus.skipped;
          skipReason = BillSkipReason.refundedOrClosed;
        } else if (partialMatch != null && type == LedgerTransactionType.expense) {
          final refunded = _parseUnsignedAmount(partialMatch.group(1)!, rowCurrency);
          if (refunded != null && refunded.isPositive) {
            final netMinor = effectiveAmount.amountMinor - refunded.amountMinor;
            if (netMinor > 0) {
              final originalMoney = effectiveAmount;
              effectiveAmount = Money(
                amountMinor: netMinor,
                currencyCode: rowCurrency,
              );
              warnings.add(BillRowWarning.partialRefundAdjusted);
              partialRefundNote =
                  '[原额 ${originalMoney.format(includeSymbol: true)}，已退 ${refunded.format(includeSymbol: true)}]';
            } else {
              status = BillRowStatus.skipped;
              skipReason = BillSkipReason.refundedOrClosed;
            }
          }
        } else if (_isInternalTransfer(rawTxType)) {
          status = BillRowStatus.skipped;
          skipReason = BillSkipReason.internalTransferOrRepayment;
        }
      }

      final merchant = _truncate(
        rawCounterparty.isNotEmpty
            ? rawCounterparty
            : (rawProduct.isNotEmpty ? rawProduct : rawTxType),
        200,
      );

      final noteParts = <String>[];
      if (rawProduct.isNotEmpty && rawProduct != merchant) {
        noteParts.add(rawProduct);
      }
      if (rawRemark.isNotEmpty) {
        noteParts.add(rawRemark);
      }
      if (partialRefundNote != null) {
        noteParts.add(partialRefundNote);
      }
      final notes = _truncate(noteParts.join(' · '), 500);

      final category = effectiveClassifier.classify(
        type: type,
        merchant: merchant,
        notes: '$rawTxType $rawProduct $rawRemark',
        rawCategory: '',
      );

      final account = DefaultBillCategoryClassifier.classifyPaymentAccount(
        rawPayMethod,
        fallback: PaymentAccount.wechat,
      );

      final safeDateUtc = occurredAtUtc ?? DateTime.utc(1970, 1, 1);
      final fingerprint = _computeFingerprint(
        source: LedgerImportSource.wechat,
        dateUtc: safeDateUtc,
        type: type,
        amount: effectiveAmount,
        merchant: merchant,
        notes: notes,
        sameDayOrdinals: sameDayOrdinals,
      );

      parsedRows.add(
        ParsedBillRow(
          rowId: 'row_${parsedRows.length}',
          sourceRowNumber: r + 1,
          billSource: BillSource.wechat,
          type: type,
          category: category,
          amount: effectiveAmount,
          account: account,
          occurredAtUtc: safeDateUtc,
          merchant: merchant,
          notes: notes,
          rawPaymentMethod: rawPayMethod,
          rawCategory: '',
          rawStatus: rawStatus,
          externalTxId: rawTxId,
          fingerprint: fingerprint,
          status: status,
          skipReason: skipReason,
          warnings: List<BillRowWarning>.unmodifiable(warnings),
        ),
      );
    }

    return BillParseOutput(
      detectedSource: BillSource.wechat,
      rows: List<ParsedBillRow>.unmodifiable(parsedRows),
      rawHeaders: rawHeaders,
      sampleRows: List<List<String>>.unmodifiable(sampleRows),
      headerRowIndex: headerRowIndex,
    );
  }

  static _WeChatColumns? _matchHeaderRow(List<String> row) {
    if (row.length < 6) {
      return null;
    }

    int? timeCol;
    int? txTypeCol;
    int? counterpartyCol;
    int? productCol;
    int? directionCol;
    int? amountCol;
    int? payMethodCol;
    int? statusCol;
    int? txIdCol;
    int? notesCol;

    for (var i = 0; i < row.length; i++) {
      final h = _normalizeHeader(row[i]);
      switch (h) {
        case '交易时间':
          timeCol = i;
        case '交易类型':
          txTypeCol = i;
        case '交易对方':
          counterpartyCol = i;
        case '商品':
        case '商品说明':
        case '商品名称':
          productCol = i;
        case '收/支':
          directionCol = i;
        case '金额(元)':
        case '金额':
          amountCol = i;
        case '支付方式':
          payMethodCol = i;
        case '当前状态':
        case '交易状态':
          statusCol = i;
        case '交易单号':
          txIdCol = i;
        case '备注':
          notesCol = i;
      }
    }

    if (timeCol == null || amountCol == null || directionCol == null) {
      return null;
    }

    // Require WeChat-specific signature (`交易单号` or `交易类型`+`交易对方`+`当前状态`/`支付方式`)
    // so Alipay headers (`交易订单号`, `交易分类`, `收/付款方式`) never match here.
    final hasWeChatSignature = txIdCol != null ||
        (txTypeCol != null &&
            counterpartyCol != null &&
            (payMethodCol != null || statusCol != null));

    if (!hasWeChatSignature) {
      return null;
    }

    return _WeChatColumns(
      timeCol: timeCol,
      txTypeCol: txTypeCol,
      counterpartyCol: counterpartyCol,
      productCol: productCol,
      directionCol: directionCol,
      amountCol: amountCol,
      payMethodCol: payMethodCol,
      statusCol: statusCol,
      txIdCol: txIdCol,
      notesCol: notesCol,
    );
  }

  static bool _isSkippableNonDataRow(List<String> row) {
    if (row.isEmpty || row.every((c) => c.trim().isEmpty)) {
      return true;
    }
    final first = row.first.trim();
    if (_separatorLineRegex.hasMatch(first)) {
      return true;
    }
    if (first.startsWith('合计') ||
        first.startsWith('总计') ||
        first.startsWith('注：') ||
        first.startsWith('特别提示') ||
        (first.startsWith('共') && (first.contains('笔') || first.contains('条')))) {
      return true;
    }
    return false;
  }

  static bool _isNeutralDirection(String direction) =>
      direction.isEmpty ||
      direction == '/' ||
      direction == '中性交易' ||
      direction == '不计收支' ||
      direction == '其他';

  static bool _isStandaloneRefund(
    String txType,
    String status,
    LedgerTransactionType type,
  ) {
    if (txType.contains('退款')) {
      return true;
    }
    if (type == LedgerTransactionType.income &&
        (status.contains('退还') || status.contains('退款'))) {
      return true;
    }
    return false;
  }

  static bool _isFullRefundOrClosed(String status) {
    for (final keyword in _fullRefundOrClosedStatuses) {
      if (status.contains(keyword)) {
        return true;
      }
    }
    return false;
  }

  static bool _isInternalTransfer(String txType) {
    for (final keyword in _internalTransferTxTypes) {
      if (txType.contains(keyword)) {
        return true;
      }
    }
    return false;
  }

  static String _normalizeHeader(String raw) => raw
      .trim()
      .replaceAll('（', '(')
      .replaceAll('）', ')')
      .replaceAll(RegExp(r'\s+'), '');

  static String _cellAt(List<String> row, int? index) =>
      index != null && index >= 0 && index < row.length ? row[index] : '';

  static String _unslash(String raw) {
    final trimmed = raw.trim();
    return (trimmed == '/' || trimmed == '-' || trimmed == '&') ? '' : trimmed;
  }

  static String? _cleanExternalId(String raw) {
    var cleaned = raw.replaceAll('\t', '').trim();
    if (cleaned.startsWith("'")) {
      cleaned = cleaned.substring(1).trim();
    }
    if (cleaned.isEmpty || cleaned == '/') {
      return null;
    }
    return _truncate(cleaned, 128);
  }

  static DateTime? _parseDateUtc(String raw) {
    final trimmed = raw.trim();
    final match = _isoDateRegex.firstMatch(trimmed);
    if (match == null) {
      return null;
    }
    final year = int.tryParse(match.group(1)!);
    final month = int.tryParse(match.group(2)!);
    final day = int.tryParse(match.group(3)!);
    if (year == null || month == null || day == null) {
      return null;
    }
    if (year < 1970 || year > 2100 || month < 1 || month > 12 || day < 1 || day > 31) {
      return null;
    }
    final dt = DateTime.utc(year, month, day);
    if (dt.year != year || dt.month != month || dt.day != day) {
      return null;
    }
    return dt;
  }

  static Money? _parseUnsignedAmount(String raw, String currencyCode) {
    final cleaned = raw.replaceAll('¥', '').replaceAll('￥', '').trim();
    if (cleaned.isEmpty || cleaned == '/' || cleaned == '-') {
      return null;
    }
    final money = Money.tryParse(
      cleaned,
      currencyCode: currencyCode,
      allowTruncatingZeroFraction: true,
    );
    return money?.abs();
  }

  static String _truncate(String value, int maxLen) =>
      value.length <= maxLen ? value : value.substring(0, maxLen);

  static String _computeFingerprint({
    required LedgerImportSource source,
    required DateTime dateUtc,
    required LedgerTransactionType type,
    required Money amount,
    required String merchant,
    required String notes,
    required Map<String, int> sameDayOrdinals,
  }) {
    final dateStr =
        '${dateUtc.year.toString().padLeft(4, '0')}-${dateUtc.month.toString().padLeft(2, '0')}-${dateUtc.day.toString().padLeft(2, '0')}';
    final normMerchant = merchant.toLowerCase().replaceAll(_nonAlnumCjk, '');
    final normNotes = notes.toLowerCase().replaceAll(_nonAlnumCjk, '');
    final normNotesPrefix40 = normNotes.length <= 40 ? normNotes : normNotes.substring(0, 40);
    final baseKey =
        'v1|${source.dbValue}|$dateStr|${type.dbValue}|${amount.currencyCode}|${amount.amountMinor}|$normMerchant|$normNotesPrefix40';
    final ordinal = sameDayOrdinals[baseKey] ?? 0;
    sameDayOrdinals[baseKey] = ordinal + 1;
    return sha256.convert(utf8.encode('$baseKey|$ordinal')).toString();
  }
}

final class _WeChatColumns {
  const _WeChatColumns({
    required this.timeCol,
    required this.txTypeCol,
    required this.counterpartyCol,
    required this.productCol,
    required this.directionCol,
    required this.amountCol,
    required this.payMethodCol,
    required this.statusCol,
    required this.txIdCol,
    required this.notesCol,
  });

  final int timeCol;
  final int? txTypeCol;
  final int? counterpartyCol;
  final int? productCol;
  final int directionCol;
  final int amountCol;
  final int? payMethodCol;
  final int? statusCol;
  final int? txIdCol;
  final int? notesCol;
}
