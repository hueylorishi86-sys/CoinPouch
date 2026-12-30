/// Stateless parser for 2023–2026 Alipay mobile CSV/XLSX statements and legacy
/// Alipay web CSV statements (`docs/BILL_IMPORT_SPEC.md` §1.3, §1.5, §3.2).
///
/// Strictly zero floating-point monetary arithmetic: all amounts and partial
/// refund deductions are calculated in exact integer minor units via [Money].
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';
import '../../piggy_bank/domain/piggy_bank_bill_matcher.dart';
import 'bill_category_classifier.dart';
import 'bill_import_models.dart';

/// Parses Alipay (`支付宝`) tables extracted from GBK/UTF-8 CSV or XLSX.
final class AlipayBillParser implements BillParser {
  const AlipayBillParser();

  static final RegExp _partialRefundRegex = RegExp(
    r'已(?:部分)?退款\s*[(（]\s*[¥￥]?\s*([\d,]+(?:\.\d+)?)\s*[)）]',
  );
  static final RegExp _isoDateRegex = RegExp(
    r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})(?:[\sT].*)?$',
  );
  static final RegExp _separatorLineRegex = RegExp(r'^-{4,}');
  static final RegExp _nonAlnumCjk = RegExp(r'[^a-z0-9\u4e00-\u9fff]+');

  static const List<String> _closedOrFullRefundStatuses = <String>[
    '交易关闭',
    '订单关闭',
    '已关闭',
    '已全额退款',
    '全额退款',
    '已退款',
    '已撤销',
    '还款成功',
    '冻结成功',
    '解冻成功',
  ];

  @override
  int detectConfidence(RawBillTable table) {
    if (table.rows.isEmpty) {
      return 0;
    }

    final scanLimit = table.rows.length < 50 ? table.rows.length : 50;
    var hasAlipayPreamble = false;
    var hasWeChatPreamble = false;

    for (var r = 0; r < scanLimit; r++) {
      final row = table.rows[r];
      final joined = row.join(' ').toLowerCase();
      if (joined.contains('微信支付账单') || joined.contains('微信昵称')) {
        hasWeChatPreamble = true;
      }
      if (joined.contains('支付宝') ||
          joined.contains('电子客户回单') ||
          joined.contains('alipay')) {
        hasAlipayPreamble = true;
      }

      final cols = _matchHeaderRow(row);
      if (cols != null) {
        if (hasWeChatPreamble && !hasAlipayPreamble) {
          return 0;
        }
        if (hasAlipayPreamble) {
          return 100;
        }
        return (cols.txIdCol != null || cols.categoryCol != null) ? 95 : 85;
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
    _AlipayColumns? columns;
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
        message: 'Alipay bill header row was not found.',
      );
    }

    final rawHeaders = List<String>.unmodifiable(
      _trimTrailingEmptyHeaders(table.rows[headerRowIndex]),
    );
    final sampleRows = <List<String>>[];
    final parsedRows = <ParsedBillRow>[];
    final sameDayOrdinals = <String, int>{};

    final resolvedDefaultCurrency =
        CurrencyRegistry.tryOf(defaultCurrency)?.code ?? 'CNY';
    final amountHeader = _cellAt(table.rows[headerRowIndex], columns.amountCol);
    final defaultAlipayCurrency =
        (amountHeader.contains('元') || amountHeader == '金额')
            ? 'CNY'
            : resolvedDefaultCurrency;

    for (var r = headerRowIndex + 1; r < table.rows.length; r++) {
      final row = table.rows[r];
      if (_isFooterOrSeparatorStart(row)) {
        break;
      }
      if (_isSkippableEmptyRow(row)) {
        continue;
      }

      if (sampleRows.length < 5) {
        sampleRows.add(List<String>.unmodifiable(row));
      }

      final rawTime = _firstNonEmpty(row, <int?>[
        columns.timeCol,
        columns.fallbackTimeCol,
      ]);
      final rawCategory = _cleanPlaceholder(_cellAt(row, columns.categoryCol));
      final rawCounterparty = _cleanPlaceholder(_cellAt(row, columns.counterpartyCol));
      final rawProduct = _cleanPlaceholder(_cellAt(row, columns.productCol));
      final rawDirection = _cellAt(row, columns.directionCol).trim();
      final rawAmount = _cellAt(row, columns.amountCol);
      final rawPayMethod = _cleanPlaceholder(_cellAt(row, columns.payMethodCol));
      final rawStatus = _cleanPlaceholder(_cellAt(row, columns.statusCol));
      final rawFundStatus = _cleanPlaceholder(_cellAt(row, columns.fundStatusCol));
      final rawTxId = _cleanExternalId(_cellAt(row, columns.txIdCol));
      final rawRefundAmount = _cellAt(row, columns.refundAmountCol);
      final rawRemark = _cleanPlaceholder(_cellAt(row, columns.notesCol));

      final occurredAtUtc = _parseDateUtc(rawTime);
      final rowCurrency =
          (rawAmount.contains('¥') || rawAmount.contains('￥'))
              ? 'CNY'
              : defaultAlipayCurrency;
      final parsedAmount = _parseUnsignedAmount(rawAmount, rowCurrency);

      var status = BillRowStatus.ready;
      BillSkipReason? skipReason;
      var type = LedgerTransactionType.expense;
      var effectiveAmount = parsedAmount ?? Money.zero(rowCurrency);
      final warnings = <BillRowWarning>[];
      String? partialRefundNote;
      PiggyBankImportKind? piggyBankKind;
      String? piggyBankJarName;

      if (occurredAtUtc == null || parsedAmount == null || !parsedAmount.isPositive) {
        status = BillRowStatus.skipped;
        skipReason = BillSkipReason.invalidAmountOrDate;
        effectiveAmount = Money.zero(rowCurrency);
      } else {
        final piggyMatch = PiggyBankBillMatcher.matchAlipayRow(
          counterparty: rawCounterparty,
          product: rawProduct,
          direction: rawDirection,
          paymentMethod: rawPayMethod,
          status: rawStatus,
          category: rawCategory,
          notes: rawRemark,
        );
        if (piggyMatch != null) {
          piggyBankKind = piggyMatch.kind;
          piggyBankJarName = piggyMatch.jarName;
          status = BillRowStatus.ready;
          skipReason = null;
          type = piggyMatch.kind == PiggyBankImportKind.withdraw
              ? LedgerTransactionType.income
              : LedgerTransactionType.expense;
        } else if (_isNeutralDirection(rawDirection, rawFundStatus)) {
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
      }

      if (status == BillRowStatus.ready) {
        if (_isStandaloneRefundRow(rawCategory, rawStatus)) {
          status = BillRowStatus.skipped;
          skipReason = BillSkipReason.refundRow;
        } else {
          final partialStatusMatch = _partialRefundRegex.firstMatch(rawStatus);
          final legacyRefund = _parseUnsignedAmount(rawRefundAmount, rowCurrency);
          final statusRefund = partialStatusMatch != null
              ? _parseUnsignedAmount(partialStatusMatch.group(1)!, rowCurrency)
              : null;
          final appliedRefund = (legacyRefund != null && legacyRefund.isPositive)
              ? legacyRefund
              : statusRefund;

          if (appliedRefund != null &&
              appliedRefund.isPositive &&
              type == LedgerTransactionType.expense) {
            final netMinor = effectiveAmount.amountMinor - appliedRefund.amountMinor;
            if (netMinor > 0) {
              final originalMoney = effectiveAmount;
              effectiveAmount = Money(
                amountMinor: netMinor,
                currencyCode: rowCurrency,
              );
              warnings.add(BillRowWarning.partialRefundAdjusted);
              partialRefundNote =
                  '[原额 ${originalMoney.format(includeSymbol: true)}，已退 ${appliedRefund.format(includeSymbol: true)}]';
            } else {
              status = BillRowStatus.skipped;
              skipReason = BillSkipReason.refundedOrClosed;
            }
          } else if (_isClosedOrFullRefund(rawStatus)) {
            status = BillRowStatus.skipped;
            skipReason = BillSkipReason.refundedOrClosed;
          }
        }
      }

      final merchant = _truncate(
        rawCounterparty.isNotEmpty ? rawCounterparty : rawProduct,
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
        notes: '$rawProduct $rawRemark',
        rawCategory: rawCategory,
      );

      final account = DefaultBillCategoryClassifier.classifyPaymentAccount(
        rawPayMethod,
        fallback: PaymentAccount.alipay,
      );

      final safeDateUtc = occurredAtUtc ?? DateTime.utc(1970, 1, 1);
      final fingerprint = _computeFingerprint(
        source: LedgerImportSource.alipay,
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
          billSource: BillSource.alipay,
          type: type,
          category: category,
          amount: effectiveAmount,
          account: account,
          occurredAtUtc: safeDateUtc,
          merchant: merchant,
          notes: notes,
          rawPaymentMethod: rawPayMethod,
          rawCategory: rawCategory,
          rawStatus: rawStatus,
          externalTxId: rawTxId,
          fingerprint: fingerprint,
          status: status,
          skipReason: skipReason,
          warnings: List<BillRowWarning>.unmodifiable(warnings),
          piggyBankKind: piggyBankKind,
          piggyBankJarName: piggyBankJarName,
        ),
      );
    }

    return BillParseOutput(
      detectedSource: BillSource.alipay,
      rows: List<ParsedBillRow>.unmodifiable(parsedRows),
      rawHeaders: rawHeaders,
      sampleRows: List<List<String>>.unmodifiable(sampleRows),
      headerRowIndex: headerRowIndex,
    );
  }

  static _AlipayColumns? _matchHeaderRow(List<String> row) {
    if (row.length < 6) {
      return null;
    }

    int? primaryTimeCol;
    int? fallbackTimeCol;
    int? categoryCol;
    int? counterpartyCol;
    int? productCol;
    int? directionCol;
    int? amountCol;
    int? payMethodCol;
    int? statusCol;
    int? fundStatusCol;
    int? txIdCol;
    int? refundAmountCol;
    int? notesCol;
    var hasWeChatOnlyCol = false;

    for (var i = 0; i < row.length; i++) {
      final h = _normalizeHeader(row[i]);
      switch (h) {
        case '交易时间':
        case '付款时间':
          primaryTimeCol ??= i;
        case '交易创建时间':
        case '最近修改时间':
          fallbackTimeCol ??= i;
        case '交易分类':
          categoryCol = i;
        case '交易对方':
          counterpartyCol = i;
        case '商品说明':
        case '商品名称':
          productCol = i;
        case '收/支':
          directionCol = i;
        case '金额':
        case '金额(元)':
          amountCol = i;
        case '收/付款方式':
        case '付款方式':
          payMethodCol = i;
        case '交易状态':
          statusCol = i;
        case '资金状态':
          fundStatusCol = i;
        case '交易订单号':
        case '交易号':
          txIdCol = i;
        case '成功退款(元)':
        case '退款金额':
        case '成功退款':
          refundAmountCol = i;
        case '备注':
          notesCol = i;
        case '交易单号':
        case '当前状态':
          hasWeChatOnlyCol = true;
      }
    }

    final timeCol = primaryTimeCol ?? fallbackTimeCol;
    if (timeCol == null || directionCol == null || amountCol == null) {
      return null;
    }

    if (hasWeChatOnlyCol && categoryCol == null && txIdCol == null && payMethodCol == null) {
      return null;
    }

    final hasAlipaySignature = categoryCol != null ||
        txIdCol != null ||
        payMethodCol != null ||
        refundAmountCol != null ||
        fundStatusCol != null ||
        (productCol != null && statusCol != null);

    if (!hasAlipaySignature) {
      return null;
    }

    return _AlipayColumns(
      timeCol: timeCol,
      fallbackTimeCol: fallbackTimeCol,
      categoryCol: categoryCol,
      counterpartyCol: counterpartyCol,
      productCol: productCol,
      directionCol: directionCol,
      amountCol: amountCol,
      payMethodCol: payMethodCol,
      statusCol: statusCol,
      fundStatusCol: fundStatusCol,
      txIdCol: txIdCol,
      refundAmountCol: refundAmountCol,
      notesCol: notesCol,
    );
  }

  static List<String> _trimTrailingEmptyHeaders(List<String> row) {
    var end = row.length;
    while (end > 0 && row[end - 1].trim().isEmpty) {
      end--;
    }
    return row.sublist(0, end);
  }

  static bool _isFooterOrSeparatorStart(List<String> row) {
    if (row.isEmpty) {
      return false;
    }
    final first = row.first.trim();
    if (_separatorLineRegex.hasMatch(first)) {
      return true;
    }
    if (first.startsWith('合计') ||
        first.startsWith('总计') ||
        first.startsWith('已支出') ||
        first.startsWith('已收入') ||
        first.startsWith('注：') ||
        first.startsWith('特别提示') ||
        (first.startsWith('共') && (first.contains('笔') || first.contains('条')))) {
      return true;
    }
    return false;
  }

  static bool _isSkippableEmptyRow(List<String> row) =>
      row.isEmpty || row.every((c) => c.trim().isEmpty);

  static bool _isNeutralDirection(String direction, String fundStatus) =>
      direction.isEmpty ||
      direction == '不计收支' ||
      direction == '/' ||
      direction == '其他' ||
      direction == '中性交易' ||
      fundStatus == '资金转移';

  static bool _isStandaloneRefundRow(String rawCategory, String rawStatus) =>
      rawCategory == '退款' || rawStatus.contains('退款成功');

  static bool _isClosedOrFullRefund(String rawStatus) {
    for (final keyword in _closedOrFullRefundStatuses) {
      if (rawStatus.contains(keyword)) {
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

  static String _firstNonEmpty(List<String> row, List<int?> indices) {
    for (final idx in indices) {
      final val = _cellAt(row, idx).trim();
      if (val.isNotEmpty) {
        return val;
      }
    }
    return '';
  }

  static String _cleanPlaceholder(String raw) {
    final trimmed = raw.trim();
    return (trimmed == '/' || trimmed == '&' || trimmed == '-') ? '' : trimmed;
  }

  static String? _cleanExternalId(String raw) {
    var cleaned = raw.replaceAll('\t', '').trim();
    if (cleaned.startsWith("'")) {
      cleaned = cleaned.substring(1).trim();
    }
    if (cleaned.isEmpty || cleaned == '/' || cleaned == '&') {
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
    if (cleaned.isEmpty || cleaned == '/' || cleaned == '-' || cleaned == '&') {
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

final class _AlipayColumns {
  const _AlipayColumns({
    required this.timeCol,
    required this.fallbackTimeCol,
    required this.categoryCol,
    required this.counterpartyCol,
    required this.productCol,
    required this.directionCol,
    required this.amountCol,
    required this.payMethodCol,
    required this.statusCol,
    required this.fundStatusCol,
    required this.txIdCol,
    required this.refundAmountCol,
    required this.notesCol,
  });

  final int timeCol;
  final int? fallbackTimeCol;
  final int? categoryCol;
  final int? counterpartyCol;
  final int? productCol;
  final int directionCol;
  final int amountCol;
  final int? payMethodCol;
  final int? statusCol;
  final int? fundStatusCol;
  final int? txIdCol;
  final int? refundAmountCol;
  final int? notesCol;
}
