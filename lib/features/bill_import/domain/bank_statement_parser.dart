/// Stateless parser for major Chinese banks (CMB, ICBC, CCB, ABC, BOC, BoCom),
/// international English/Chinese bank statements, and user-guided manual column
/// mapping (`docs/BILL_IMPORT_SPEC.md` §1.3, §1.5, §3.2).
///
/// Strictly zero floating-point monetary arithmetic: all amounts are parsed as
/// exact integer [Money] values via `Money.tryParse`.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';
import '../../piggy_bank/domain/piggy_bank_bill_matcher.dart';
import 'bill_category_classifier.dart';
import 'bill_import_models.dart';

/// Parses debit/checking and credit-card statements from major Chinese and
/// international banks, with a [parseWithManualMapping] fallback for arbitrary
/// custom spreadsheets.
final class BankStatementParser implements BillParser {
  const BankStatementParser();

  static final RegExp _ymdSepRegex = RegExp(
    r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})(?:[\sT].*)?$',
  );
  static final RegExp _ymdCjkRegex = RegExp(
    r'^(\d{4})年(\d{1,2})月(\d{1,2})日?(?:\s.*)?$',
  );
  static final RegExp _ymdCompactRegex = RegExp(
    r'^(\d{4})(\d{2})(\d{2})(?:\s.*)?$',
  );
  static final RegExp _mdyOrDmyRegex = RegExp(
    r'^(\d{1,2})[/-](\d{1,2})[/-](\d{4})(?:\s.*)?$',
  );
  static final RegExp _separatorLineRegex = RegExp(r'^-{4,}');
  static final RegExp _nonAlnumCjk = RegExp(r'[^a-z0-9\u4e00-\u9fff]+');

  static const Set<String> _dateExactPrimary = <String>{
    '交易日期',
    '交易时间',
    '交易日',
    'transaction date',
    'trans date',
    'trans. date',
    'date',
  };

  static const Set<String> _dateExactSecondary = <String>{
    '记账日期',
    '记账日',
    '入账日期',
    '发生日期',
    '起息日',
    '日期',
    'post date',
    'posting date',
    'booking date',
    'value date',
    'completed date',
    'started date',
  };

  static const Set<String> _debitHeaders = <String>{
    '交易金额(支出)',
    '记账金额(支出)',
    '支出金额',
    '支出(借方)',
    '借方发生额',
    '借方金额',
    '支取金额',
    '付出金额',
    '转出金额',
    '支出',
    '借方',
    '支取',
    'debit',
    'debit amount',
    'withdrawal',
    'withdrawals',
    'money out',
    'paid out',
    'outflow',
    'expense',
    'spent',
  };

  static const Set<String> _creditHeaders = <String>{
    '交易金额(收入)',
    '记账金额(收入)',
    '收入金额',
    '收入(贷方)',
    '贷方发生额',
    '贷方金额',
    '存入金额',
    '转入金额',
    '收入',
    '贷方',
    '存入',
    'credit',
    'credit amount',
    'deposit',
    'deposits',
    'money in',
    'paid in',
    'inflow',
    'income',
    'received',
  };

  static const Set<String> _singleAmountHeaders = <String>{
    '交易金额',
    '记账金额',
    '发生额',
    '人民币金额',
    '入账金额',
    '金额(元)',
    '金额',
    'amount',
    'transaction amount',
    'billing amount',
    'total',
    'value',
  };

  static const Set<String> _directionHeaders = <String>{
    '借贷标志',
    '收支标志',
    '收/支',
    '收支',
    '交易方向',
    '借/贷',
    '借贷',
    '方向',
    'direction',
    'dr/cr',
    'cr/dr',
    'debit/credit',
    'in/out',
  };

  static const Set<String> _summaryHeaders = <String>{
    '摘要',
    '交易摘要',
    '业务摘要',
    '交易说明',
    '商品说明',
  };

  /// Generic summary tokens emitted by major banks (CMB, ICBC, CCB, ABC, BOC,
  /// BoCom) in `摘要`/`交易摘要` when the real merchant lives in `对方户名`/`对方名称`.
  static const Set<String> _genericSummaryTokens = <String>{
    '消费',
    'pos消费',
    '刷卡消费',
    '网上消费',
    '快捷支付',
    '网联快捷支付',
    '银联快捷支付',
    '支付宝支付',
    '财付通支付',
    '微信支付',
    '转账',
    '转账存入',
    '转账支取',
    '入账',
    '出账',
    '支取',
    '存入',
    '代扣',
    '代付',
    '支付',
  };

  static const Set<String> _merchantHeaders = <String>{
    '对方账号名称',
    '对方户名',
    '交易对方',
    '交易对手',
    '对方单位名称/姓名',
    '对方名称',
    '商户名称',
    '商户',
    '收付款人名称',
    '收款人',
    '交易商户',
    '交易场所',
    'merchant',
    'payee',
    'counterparty',
    'vendor',
    'name',
  };

  static const Set<String> _notesHeaders = <String>{
    '交易备注',
    '备注',
    '附言',
    '用途',
    'description',
    'memo',
    'notes',
    'narrative',
    'details',
    'particulars',
  };

  static const Set<String> _txTypeHeaders = <String>{
    '交易类型',
    '业务类型',
    'transaction type',
    'type',
  };

  static const Set<String> _channelHeaders = <String>{
    '交易渠道',
    '渠道',
    'channel',
  };

  static const Set<String> _currencyHeaders = <String>{
    '记账币种',
    '交易币种',
    '币种',
    '币别',
    '货币',
    'currency',
    'ccy',
    'curr',
  };

  static const Set<String> _externalIdHeaders = <String>{
    '交易流水号',
    '流水号',
    '业务参考号',
    '凭证号',
    '交易单号',
    '交易订单号',
    '核心流水号',
    '参考号',
    'transaction id',
    'reference',
    'ref',
    'ref no',
    'reference number',
    'trace no',
  };

  static const Set<String> _expenseDirectionTokens = <String>{
    '借',
    '支',
    '支出',
    '借方',
    '出',
    '转出',
    '付款',
    '消费',
    'dr',
    'd',
    'debit',
    'out',
    'expense',
    'payment',
    'withdrawal',
  };

  static const Set<String> _incomeDirectionTokens = <String>{
    '贷',
    '收',
    '收入',
    '贷方',
    '入',
    '转入',
    '收款',
    '存入',
    'cr',
    'c',
    'credit',
    'in',
    'income',
    'deposit',
  };

  static const List<String> _internalTransferKeywords = <String>[
    '信用卡还款',
    '自动还款',
    '还款存入',
    '本行同名转',
    '同名转账',
    '零钱提现',
    '转入零钱通',
    '余额宝转入',
    '余额宝转出',
    '还信用卡',
    'credit card payment',
    'autopay payment',
    'payment thank you',
  ];

  static const Map<String, String> _currencyAliases = <String, String>{
    '人民币': 'CNY',
    '人民币元': 'CNY',
    'RMB': 'CNY',
    'CNY': 'CNY',
    'CNH': 'CNY',
    '元': 'CNY',
    '美元': 'USD',
    '美金': 'USD',
    'USD': 'USD',
    r'US$': 'USD',
    '欧元': 'EUR',
    'EUR': 'EUR',
    '英镑': 'GBP',
    'GBP': 'GBP',
    '日元': 'JPY',
    '日圆': 'JPY',
    'JPY': 'JPY',
    '韩元': 'KRW',
    '韩币': 'KRW',
    'KRW': 'KRW',
    '港币': 'HKD',
    '港元': 'HKD',
    'HKD': 'HKD',
    r'HK$': 'HKD',
    '新台币': 'TWD',
    '台币': 'TWD',
    'TWD': 'TWD',
    r'NT$': 'TWD',
    '新加坡元': 'SGD',
    '新元': 'SGD',
    '新币': 'SGD',
    'SGD': 'SGD',
    r'S$': 'SGD',
    '澳元': 'AUD',
    '澳大利亚元': 'AUD',
    'AUD': 'AUD',
    r'A$': 'AUD',
    '加元': 'CAD',
    '加拿大元': 'CAD',
    'CAD': 'CAD',
    r'C$': 'CAD',
    '瑞士法郎': 'CHF',
    '瑞郎': 'CHF',
    'CHF': 'CHF',
    '马来西亚林吉特': 'MYR',
    '林吉特': 'MYR',
    '马币': 'MYR',
    'MYR': 'MYR',
    'RM': 'MYR',
    '泰铢': 'THB',
    'THB': 'THB',
    '越南盾': 'VND',
    'VND': 'VND',
    '科威特第纳尔': 'KWD',
    'KWD': 'KWD',
  };

  @override
  int detectConfidence(RawBillTable table) {
    if (table.rows.isEmpty) {
      return 0;
    }

    final scanLimit = table.rows.length < 50 ? table.rows.length : 50;
    final preambleBuffer = StringBuffer(table.filename.toLowerCase());

    for (var r = 0; r < scanLimit; r++) {
      final row = table.rows[r];
      final joined = row.join(' ');
      if (joined.contains('微信支付账单') ||
          joined.contains('支付宝') ||
          joined.contains('电子客户回单')) {
        // Defer strictly to WeChat / Alipay parsers.
        return 0;
      }

      final mapped = _matchHeaderRow(row);
      if (mapped != null) {
        final source = _detectBankSource(
          preambleText: preambleBuffer.toString(),
          headerRow: row,
        );
        return source == BillSource.bankGeneric ? 75 : 90;
      }
      preambleBuffer
        ..write(' ')
        ..write(joined.toLowerCase());
    }

    return 0;
  }

  @override
  BillParseOutput parse(
    RawBillTable table, {
    required String defaultCurrency,
    BillCategoryClassifier? classifier,
  }) {
    final scanLimit = table.rows.length < 50 ? table.rows.length : 50;
    final preambleBuffer = StringBuffer(table.filename.toLowerCase());

    int? headerRowIndex;
    _BankColumns? columns;

    for (var r = 0; r < scanLimit; r++) {
      final row = table.rows[r];
      final matched = _matchHeaderRow(row);
      if (matched != null) {
        headerRowIndex = r;
        columns = matched;
        break;
      }
      preambleBuffer
        ..write(' ')
        ..write(row.join(' ').toLowerCase());
    }

    if (headerRowIndex == null || columns == null) {
      throw const BillImportException(
        BillImportErrorCode.unrecognizedHeaders,
        message: 'Could not auto-detect bank statement header columns.',
      );
    }

    final headerRow = table.rows[headerRowIndex];
    final preambleText = preambleBuffer.toString();
    final detectedSource = _detectBankSource(
      preambleText: preambleText,
      headerRow: headerRow,
    );
    final isCreditCard = _isCreditCardStatement(
      preambleText: preambleText,
      headerRow: headerRow,
    );

    final useCreditCardInvertedSign = isCreditCard &&
        columns.singleAmountCol != null &&
        columns.debitCol == null &&
        columns.creditCol == null &&
        columns.directionCol == null;

    final resolvedDefaultCurrency = _resolveCurrencyFromHeadersOrDefault(
      headerRow: headerRow,
      singleAmountCol: columns.singleAmountCol,
      defaultCurrency: defaultCurrency,
    );

    return _parseRows(
      table: table,
      headerRowIndex: headerRowIndex,
      columns: columns,
      source: detectedSource,
      defaultCurrency: resolvedDefaultCurrency,
      defaultAccount: isCreditCard ? PaymentAccount.creditCard : PaymentAccount.bankCard,
      signConvention: useCreditCardInvertedSign
          ? BankAmountSignConvention.positiveIsExpense
          : BankAmountSignConvention.negativeIsExpense,
      inferredCreditCardSign: useCreditCardInvertedSign,
      classifier: classifier ?? const DefaultBillCategoryClassifier(),
      appliedManualMapping: null,
    );
  }

  /// Parses [table] using an explicit user-supplied [ManualColumnMapping]
  /// fallback when automatic header recognition returns
  /// `requiresManualMapping == true`.
  BillParseOutput parseWithManualMapping(
    RawBillTable table,
    ManualColumnMapping mapping, {
    BillCategoryClassifier? classifier,
    BillSource source = BillSource.bankGeneric,
  }) {
    if (!mapping.hasValidAmountColumns ||
        mapping.headerRowIndex < 0 ||
        mapping.headerRowIndex >= table.rows.length ||
        mapping.dateColumnIndex < 0) {
      throw const BillImportException(
        BillImportErrorCode.unrecognizedHeaders,
        message: 'Manual column mapping is invalid or incomplete.',
      );
    }

    final columns = _BankColumns(
      dateCol: mapping.dateColumnIndex,
      singleAmountCol: mapping.singleAmountColumnIndex,
      debitCol: mapping.debitColumnIndex,
      creditCol: mapping.creditColumnIndex,
      directionCol: mapping.directionColumnIndex,
      summaryCol: null,
      merchantCol: mapping.merchantColumnIndex,
      notesCol: mapping.notesColumnIndex,
      txTypeCol: null,
      channelCol: null,
      currencyCol: mapping.currencyColumnIndex,
      externalIdCol: mapping.externalIdColumnIndex,
    );

    final resolvedDefaultCurrency =
        CurrencyRegistry.tryOf(mapping.defaultCurrency)?.code ?? 'CNY';

    return _parseRows(
      table: table,
      headerRowIndex: mapping.headerRowIndex,
      columns: columns,
      source: source,
      defaultCurrency: resolvedDefaultCurrency,
      defaultAccount: mapping.defaultAccount,
      signConvention: mapping.signConvention,
      inferredCreditCardSign: false,
      classifier: classifier ?? const DefaultBillCategoryClassifier(),
      appliedManualMapping: mapping,
    );
  }

  /// Resolves a Chinese/English currency name or ISO code to a supported 3-letter
  /// ISO 4217 currency code, returning `null` if unknown.
  static String? resolveCurrencyCode(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final exact = _currencyAliases[trimmed];
    if (exact != null) {
      return exact;
    }
    final upper = trimmed.toUpperCase();
    final upperAlias = _currencyAliases[upper];
    if (upperAlias != null) {
      return upperAlias;
    }
    final registered = CurrencyRegistry.tryOf(upper);
    if (registered != null) {
      return registered.code;
    }
    return null;
  }

  static BillParseOutput _parseRows({
    required RawBillTable table,
    required int headerRowIndex,
    required _BankColumns columns,
    required BillSource source,
    required String defaultCurrency,
    required PaymentAccount defaultAccount,
    required BankAmountSignConvention signConvention,
    required bool inferredCreditCardSign,
    required BillCategoryClassifier classifier,
    required ManualColumnMapping? appliedManualMapping,
  }) {
    final rawHeaders = List<String>.unmodifiable(table.rows[headerRowIndex]);
    final sampleRows = <List<String>>[];
    final parsedRows = <ParsedBillRow>[];
    final sameDayOrdinals = <String, int>{};

    final dayFirst = _inferDayFirstSlashDates(
      rows: table.rows,
      startIndex: headerRowIndex + 1,
      dateCol: columns.dateCol,
    );

    for (var r = headerRowIndex + 1; r < table.rows.length; r++) {
      final row = table.rows[r];
      if (_isSkippableFooterOrBlank(row)) {
        continue;
      }

      if (sampleRows.length < 5) {
        sampleRows.add(List<String>.unmodifiable(row));
      }

      final rawDate = _cellAt(row, columns.dateCol);
      final rawSummaryCell = _cellAt(row, columns.summaryCol).trim();
      final rawMerchantCell = _cellAt(row, columns.merchantCol).trim();
      final rawNotesCell = _cellAt(row, columns.notesCol).trim();
      final rawTxTypeCell = _cellAt(row, columns.txTypeCol).trim();
      final rawCurrencyCell = _cellAt(row, columns.currencyCol).trim();
      final rawExternalId = _cleanExternalId(_cellAt(row, columns.externalIdCol));

      final occurredAtUtc = _parseDateUtc(rawDate, dayFirst: dayFirst);
      final warnings = <BillRowWarning>[];

      var rowCurrency = defaultCurrency;
      if (rawCurrencyCell.isNotEmpty) {
        final resolved = resolveCurrencyCode(rawCurrencyCell);
        if (resolved != null) {
          rowCurrency = resolved;
        } else {
          warnings.add(BillRowWarning.fallbackCurrencyUsed);
        }
      }

      final amountResult = _resolveAmountAndDirection(
        row: row,
        columns: columns,
        currencyCode: rowCurrency,
        signConvention: signConvention,
      );

      var status = BillRowStatus.ready;
      BillSkipReason? skipReason;
      var type = amountResult?.$1 ?? LedgerTransactionType.expense;
      var effectiveAmount = amountResult?.$2 ?? Money.zero(rowCurrency);

      if (occurredAtUtc == null || amountResult == null || !effectiveAmount.isPositive) {
        status = BillRowStatus.skipped;
        skipReason = BillSkipReason.invalidAmountOrDate;
        effectiveAmount = Money.zero(rowCurrency);
        type = LedgerTransactionType.expense;
      }

      if (inferredCreditCardSign && status == BillRowStatus.ready) {
        warnings.add(BillRowWarning.inferredCreditCardSign);
      }

      // Prefer descriptive 摘要 (summary) as primary displayed merchant (e.g.,
      // Chengdu Bank), except when 摘要 is a generic transaction type token
      // (e.g., `POS消费`, `消费`, `快捷支付`) and counterparty (`对方户名`) is
      // present; fall back to counterparty -> notes -> transaction type.
      // NEVER use 交易渠道.
      final useCounterpartyOverGenericSummary =
          rawSummaryCell.isNotEmpty &&
          rawMerchantCell.isNotEmpty &&
          _genericSummaryTokens.contains(rawSummaryCell.toLowerCase());
      final merchantSource = useCounterpartyOverGenericSummary
          ? rawMerchantCell
          : (rawSummaryCell.isNotEmpty
                ? rawSummaryCell
                : (rawMerchantCell.isNotEmpty
                      ? rawMerchantCell
                      : (rawNotesCell.isNotEmpty ? rawNotesCell : rawTxTypeCell)));
      final merchant = _truncate(merchantSource, 200);

      final secondaryParts = <String>[];
      for (final candidate in <String>[
        if (useCounterpartyOverGenericSummary) rawSummaryCell,
        rawMerchantCell,
        rawNotesCell,
        rawTxTypeCell,
      ]) {
        if (candidate.isNotEmpty &&
            candidate != merchant &&
            !secondaryParts.contains(candidate)) {
          secondaryParts.add(candidate);
        }
      }
      final notes = _truncate(secondaryParts.join(' · '), 500);

      final combinedNarrative =
          '$rawSummaryCell $rawMerchantCell $rawNotesCell $rawTxTypeCell';

      PiggyBankImportKind? piggyBankKind;
      String? piggyBankJarName;
      if (status == BillRowStatus.ready) {
        final piggyMatch = PiggyBankBillMatcher.matchBankRow(
          summary: rawSummaryCell,
          merchant: rawMerchantCell,
          notes: '$rawNotesCell $rawTxTypeCell',
          direction: type,
        );
        if (piggyMatch != null) {
          piggyBankKind = piggyMatch.kind;
          piggyBankJarName = piggyMatch.jarName;
        } else if (_isInternalTransferOrRepayment(combinedNarrative)) {
          status = BillRowStatus.skipped;
          skipReason = BillSkipReason.internalTransferOrRepayment;
        }
      }

      final category = classifier.classify(
        type: type,
        merchant: merchant,
        notes: combinedNarrative,
        rawCategory: '',
      );

      final safeDateUtc = occurredAtUtc ?? DateTime.utc(1970, 1, 1);
      final fingerprint = _computeFingerprint(
        source: LedgerImportSource.bank,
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
          billSource: source,
          type: type,
          category: category,
          amount: effectiveAmount,
          account: defaultAccount,
          occurredAtUtc: safeDateUtc,
          merchant: merchant,
          notes: notes,
          rawPaymentMethod: defaultAccount == PaymentAccount.creditCard ? '信用卡' : '银行卡',
          rawCategory: '',
          rawStatus: '',
          externalTxId: rawExternalId,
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
      detectedSource: source,
      rows: List<ParsedBillRow>.unmodifiable(parsedRows),
      rawHeaders: rawHeaders,
      sampleRows: List<List<String>>.unmodifiable(sampleRows),
      headerRowIndex: headerRowIndex,
      requiresManualMapping: false,
      appliedManualMapping: appliedManualMapping,
    );
  }

  static _BankColumns? _matchHeaderRow(List<String> row) {
    if (row.length < 2) {
      return null;
    }

    int? primaryDateCol;
    int? secondaryDateCol;
    int? debitCol;
    int? creditCol;
    int? singleAmountCol;
    int? directionCol;
    int? summaryCol;
    int? merchantCol;
    int? notesCol;
    int? txTypeCol;
    int? channelCol;
    int? currencyCol;
    int? externalIdCol;

    for (var i = 0; i < row.length; i++) {
      final h = _normalizeHeader(row[i]);
      if (h.isEmpty) {
        continue;
      }

      if (_dateExactPrimary.contains(h)) {
        primaryDateCol ??= i;
        continue;
      }
      if (_dateExactSecondary.contains(h)) {
        secondaryDateCol ??= i;
        continue;
      }

      // Never treat balance columns (`余额` / `balance`) as transaction amounts.
      final isBalance = h.contains('余额') || h.contains('balance');
      if (!isBalance) {
        if (_debitHeaders.contains(h)) {
          debitCol ??= i;
          continue;
        }
        if (_creditHeaders.contains(h)) {
          creditCol ??= i;
          continue;
        }
        if (_singleAmountHeaders.contains(h)) {
          singleAmountCol ??= i;
          continue;
        }
      }

      if (_directionHeaders.contains(h)) {
        directionCol ??= i;
        continue;
      }
      // Explicitly capture channel column separately so it NEVER pollutes
      // summary or merchant columns.
      if (_channelHeaders.contains(h)) {
        channelCol ??= i;
        continue;
      }
      if (_summaryHeaders.contains(h)) {
        summaryCol ??= i;
        continue;
      }
      if (_merchantHeaders.contains(h)) {
        merchantCol ??= i;
        continue;
      }
      if (_notesHeaders.contains(h)) {
        notesCol ??= i;
        continue;
      }
      if (_txTypeHeaders.contains(h)) {
        txTypeCol ??= i;
        continue;
      }
      if (_currencyHeaders.contains(h)) {
        currencyCol ??= i;
        continue;
      }
      if (_externalIdHeaders.contains(h)) {
        externalIdCol ??= i;
        continue;
      }
    }

    final dateCol = primaryDateCol ?? secondaryDateCol;
    final hasAmount = singleAmountCol != null || debitCol != null || creditCol != null;
    if (dateCol == null || !hasAmount) {
      return null;
    }

    return _BankColumns(
      dateCol: dateCol,
      singleAmountCol: (debitCol != null || creditCol != null) ? null : singleAmountCol,
      debitCol: debitCol,
      creditCol: creditCol,
      directionCol: directionCol,
      summaryCol: summaryCol,
      merchantCol: merchantCol,
      notesCol: notesCol,
      txTypeCol: txTypeCol,
      channelCol: channelCol,
      currencyCol: currencyCol,
      externalIdCol: externalIdCol,
    );
  }

  static BillSource _detectBankSource({
    required String preambleText,
    required List<String> headerRow,
  }) {
    final normalizedHeaders = headerRow.map(_normalizeHeader).toSet();
    final joinedHeaders = normalizedHeaders.join(' ');
    final context = '$preambleText $joinedHeaders';

    if (context.contains('招商银行') ||
        context.contains('招行') ||
        context.contains('一卡通') ||
        context.contains('china merchants') ||
        _containsWord(context, 'cmb') ||
        (normalizedHeaders.contains('交易日') &&
            normalizedHeaders.contains('记账日') &&
            normalizedHeaders.contains('人民币金额')) ||
        (normalizedHeaders.contains('联机余额') && normalizedHeaders.contains('交易备注'))) {
      return BillSource.cmb;
    }

    if (context.contains('工商银行') ||
        context.contains('工行') ||
        _containsWord(context, 'icbc') ||
        (normalizedHeaders.contains('交易金额(支出)') &&
            normalizedHeaders.contains('交易金额(收入)')) ||
        (normalizedHeaders.contains('记账金额(支出)') &&
            normalizedHeaders.contains('记账币种'))) {
      return BillSource.icbc;
    }

    if (context.contains('建设银行') ||
        context.contains('建行') ||
        _containsWord(context, 'ccb') ||
        (normalizedHeaders.contains('支取金额') && normalizedHeaders.contains('存入金额')) ||
        normalizedHeaders.contains('对方单位名称/姓名')) {
      return BillSource.ccb;
    }

    if (context.contains('农业银行') ||
        context.contains('农行') ||
        _containsWord(context, 'abc') ||
        (normalizedHeaders.contains('本次余额') && normalizedHeaders.contains('交易摘要'))) {
      return BillSource.abc;
    }

    if (context.contains('中国银行') ||
        context.contains('中行') ||
        _containsWord(context, 'boc') ||
        (normalizedHeaders.contains('起息日') &&
            (normalizedHeaders.contains('币别') ||
                normalizedHeaders.contains('支出(借方)')))) {
      return BillSource.boc;
    }

    if (context.contains('交通银行') ||
        context.contains('交行') ||
        _containsWord(context, 'bocom') ||
        (normalizedHeaders.contains('借贷标志') && normalizedHeaders.contains('对方行名'))) {
      return BillSource.bocom;
    }

    return BillSource.bankGeneric;
  }

  static bool _isCreditCardStatement({
    required String preambleText,
    required List<String> headerRow,
  }) {
    final normalizedHeaders = headerRow.map(_normalizeHeader).toSet();
    final combined = '$preambleText ${normalizedHeaders.join(' ')}';

    if (combined.contains('信用卡') ||
        combined.contains('贷记卡') ||
        combined.contains('掌上生活') ||
        combined.contains('credit card') ||
        combined.contains('creditcard') ||
        combined.contains('american express') ||
        _containsWord(combined, 'amex')) {
      return true;
    }

    if (normalizedHeaders.contains('交易日') &&
        normalizedHeaders.contains('记账日') &&
        normalizedHeaders.contains('人民币金额')) {
      return true;
    }

    return false;
  }

  static String _resolveCurrencyFromHeadersOrDefault({
    required List<String> headerRow,
    required int? singleAmountCol,
    required String defaultCurrency,
  }) {
    if (singleAmountCol != null && singleAmountCol < headerRow.length) {
      final header = headerRow[singleAmountCol];
      if (header.contains('人民币') || header.contains('元')) {
        return 'CNY';
      }
      if (header.toUpperCase().contains('USD')) {
        return 'USD';
      }
    }
    return CurrencyRegistry.tryOf(defaultCurrency)?.code ?? 'CNY';
  }

  static (LedgerTransactionType, Money)? _resolveAmountAndDirection({
    required List<String> row,
    required _BankColumns columns,
    required String currencyCode,
    required BankAmountSignConvention signConvention,
  }) {
    // Mode A: Split debit (expense) / credit (income) columns
    if (columns.debitCol != null || columns.creditCol != null) {
      final debitMoney = _parseSignedMoney(_cellAt(row, columns.debitCol), currencyCode);
      final creditMoney = _parseSignedMoney(_cellAt(row, columns.creditCol), currencyCode);

      if (debitMoney != null && !debitMoney.isZero) {
        return (LedgerTransactionType.expense, debitMoney.abs());
      }
      if (creditMoney != null && !creditMoney.isZero) {
        return (LedgerTransactionType.income, creditMoney.abs());
      }
      return null;
    }

    // Mode B & C: Single amount column (+ optional direction flag column)
    final singleCol = columns.singleAmountCol;
    if (singleCol == null) {
      return null;
    }

    final signedMoney = _parseSignedMoney(_cellAt(row, singleCol), currencyCode);
    if (signedMoney == null || signedMoney.isZero) {
      return null;
    }

    if (columns.directionCol != null) {
      final dirToken = _cellAt(row, columns.directionCol).trim().toLowerCase();
      if (_expenseDirectionTokens.contains(dirToken)) {
        return (LedgerTransactionType.expense, signedMoney.abs());
      }
      if (_incomeDirectionTokens.contains(dirToken)) {
        return (LedgerTransactionType.income, signedMoney.abs());
      }
    }

    final type = switch (signConvention) {
      BankAmountSignConvention.negativeIsExpense =>
        signedMoney.isNegative
            ? LedgerTransactionType.expense
            : LedgerTransactionType.income,
      BankAmountSignConvention.positiveIsExpense =>
        signedMoney.isPositive
            ? LedgerTransactionType.expense
            : LedgerTransactionType.income,
    };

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

    // Accounting negative syntax: `($45.00)` or `(45.00)` -> `-45.00`
    if (cleaned.startsWith('(') && cleaned.endsWith(')') && cleaned.length > 2) {
      cleaned = '-${cleaned.substring(1, cleaned.length - 1).trim()}';
    } else if (cleaned.endsWith('-') && cleaned.length > 1) {
      cleaned = '-${cleaned.substring(0, cleaned.length - 1).trim()}';
    }

    return Money.tryParse(
      cleaned,
      currencyCode: currencyCode,
      allowTruncatingZeroFraction: true,
    );
  }

  /// Disambiguates `M/D/YYYY` vs `D/M/YYYY` by scanning the date column:
  /// if any sample has `first > 12` and `second <= 12`, treat column as `D/M/YYYY`;
  /// otherwise default to `M/D/YYYY`.
  static bool _inferDayFirstSlashDates({
    required List<List<String>> rows,
    required int startIndex,
    required int dateCol,
  }) {
    final limit = rows.length < startIndex + 200 ? rows.length : startIndex + 200;
    for (var r = startIndex; r < limit; r++) {
      final raw = _cellAt(rows[r], dateCol).trim();
      final m = _mdyOrDmyRegex.firstMatch(raw);
      if (m != null) {
        final first = int.tryParse(m.group(1)!) ?? 0;
        final second = int.tryParse(m.group(2)!) ?? 0;
        if (first > 12 && second >= 1 && second <= 12) {
          return true;
        }
        if (second > 12 && first >= 1 && first <= 12) {
          return false;
        }
      }
    }
    return false;
  }

  static DateTime? _parseDateUtc(String raw, {required bool dayFirst}) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return null;
    }

    final ymdSep = _ymdSepRegex.firstMatch(trimmed);
    if (ymdSep != null) {
      return _validatedUtcDate(
        int.tryParse(ymdSep.group(1)!),
        int.tryParse(ymdSep.group(2)!),
        int.tryParse(ymdSep.group(3)!),
      );
    }

    final ymdCjk = _ymdCjkRegex.firstMatch(trimmed);
    if (ymdCjk != null) {
      return _validatedUtcDate(
        int.tryParse(ymdCjk.group(1)!),
        int.tryParse(ymdCjk.group(2)!),
        int.tryParse(ymdCjk.group(3)!),
      );
    }

    final ymdCompact = _ymdCompactRegex.firstMatch(trimmed);
    if (ymdCompact != null) {
      return _validatedUtcDate(
        int.tryParse(ymdCompact.group(1)!),
        int.tryParse(ymdCompact.group(2)!),
        int.tryParse(ymdCompact.group(3)!),
      );
    }

    final slash = _mdyOrDmyRegex.firstMatch(trimmed);
    if (slash != null) {
      final a = int.tryParse(slash.group(1)!);
      final b = int.tryParse(slash.group(2)!);
      final year = int.tryParse(slash.group(3)!);
      if (dayFirst) {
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
    if (year < 1970 || year > 2100 || month < 1 || month > 12 || day < 1 || day > 31) {
      return null;
    }
    final dt = DateTime.utc(year, month, day);
    if (dt.year != year || dt.month != month || dt.day != day) {
      return null;
    }
    return dt;
  }

  static bool _isSkippableFooterOrBlank(List<String> row) {
    if (row.isEmpty || row.every((c) => c.trim().isEmpty)) {
      return true;
    }
    final first = row.first.trim();
    if (_separatorLineRegex.hasMatch(first)) {
      return true;
    }
    if (first.startsWith('合计') ||
        first.startsWith('总计') ||
        first.startsWith('小计') ||
        first.startsWith('支出合计') ||
        first.startsWith('收入合计') ||
        first.startsWith('注：') ||
        first.startsWith('备注说明') ||
        first.toLowerCase() == 'total' ||
        (first.startsWith('共') && (first.contains('笔') || first.contains('条')))) {
      return true;
    }
    return false;
  }

  static bool _isInternalTransferOrRepayment(String text) {
    final lower = text.toLowerCase();
    for (final keyword in _internalTransferKeywords) {
      if (lower.contains(keyword)) {
        return true;
      }
    }
    return false;
  }

  static bool _containsWord(String haystack, String word) {
    final pattern = RegExp('(?<![a-z0-9])${RegExp.escape(word)}(?![a-z0-9])');
    return pattern.hasMatch(haystack);
  }

  static String _normalizeHeader(String raw) => raw
      .trim()
      .toLowerCase()
      .replaceAll('（', '(')
      .replaceAll('）', ')')
      .replaceAll('：', ':')
      .replaceAll(RegExp(r'\s+'), ' ');

  static String _cellAt(List<String> row, int? index) =>
      index != null && index >= 0 && index < row.length ? row[index] : '';

  static String? _cleanExternalId(String raw) {
    var cleaned = raw.replaceAll('\t', '').trim();
    if (cleaned.startsWith("'")) {
      cleaned = cleaned.substring(1).trim();
    }
    if (cleaned.isEmpty || cleaned == '/' || cleaned == '-') {
      return null;
    }
    return _truncate(cleaned, 128);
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

final class _BankColumns {
  const _BankColumns({
    required this.dateCol,
    required this.singleAmountCol,
    required this.debitCol,
    required this.creditCol,
    required this.directionCol,
    required this.summaryCol,
    required this.merchantCol,
    required this.notesCol,
    required this.txTypeCol,
    required this.channelCol,
    required this.currencyCol,
    required this.externalIdCol,
  });

  final int dateCol;
  final int? singleAmountCol;
  final int? debitCol;
  final int? creditCol;
  final int? directionCol;
  final int? summaryCol;
  final int? merchantCol;
  final int? notesCol;
  final int? txTypeCol;
  final int? channelCol;
  final int? currencyCol;
  final int? externalIdCol;
}
