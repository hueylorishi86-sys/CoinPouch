/// Pure Dart 3-tier bill deduplication engine (`docs/BILL_IMPORT_SPEC.md` §3.4).
///
/// Strictly zero floating-point arithmetic: all amounts are exact integers and
/// similarity scores use integer basis points (`0..10000`).
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';

import '../../../core/domain/domain.dart';
import '../../piggy_bank/domain/piggy_bank_models.dart';
import 'bill_import_models.dart';

/// Lightweight pure-Dart snapshot of a persisted `savings_jar_entries` row
/// used for exact and same-day same-amount cross-source piggy-bank dedup.
final class ExistingJarEntryRef {
  const ExistingJarEntryRef({
    required this.id,
    required this.kind,
    required this.amountMinor,
    required this.currency,
    required this.occurredAtUtc,
    this.importSource = LedgerImportSource.manual,
    this.externalTxId,
    this.importFingerprint,
  });

  final String id;
  final SavingsJarKind kind;
  final int amountMinor;
  final String currency;
  final DateTime occurredAtUtc;
  final LedgerImportSource importSource;
  final String? externalTxId;
  final String? importFingerprint;
}

/// Default pure-Dart implementation of [BillDeduplicator].
final class DefaultBillDeduplicator implements BillDeduplicator {
  const DefaultBillDeduplicator();

  /// Minimum integer similarity in basis points (`7500` = `75%`) for Tier 3b
  /// probable manual-entry merchant matching.
  static const int manualMerchantThresholdBps = 7500;

  static final RegExp _englishCorporateSuffix = RegExp(
    r'(?:[\s,.\-]+(?:co\.?\s*,?\s*ltd\.?|pte\.?\s*ltd\.?|ltd\.?|inc\.?|llc\.?|gmbh|corp\.?|s\.a\.|plc))+$',
    caseSensitive: false,
  );
  static final RegExp _stripPunctuationAndSpace = RegExp(
    r'''[\s\u00A0\u3000\.,\-_\/\\()（）\[\]【】·・&*`'"!?:;+]+''',
  );
  static final RegExp _clearingPrefixPattern = RegExp(
    r'^(?:财付通支付|财付通|微信支付|微信零钱|支付宝|网联消费|网联|银联代扣|银联无卡|银联|快捷支付|线上支付|tenpay|wechat\s*pay|wechat|wxpay|alipay)[\s\-_:：/·・]+',
    caseSensitive: false,
  );
  static final RegExp _fourDigitCardTail = RegExp(r'(?:\(|（|\b)\d{4}(?:\)|）|\b)');

  static const List<String> _chineseCorporateSuffixes = [
    '有限责任公司',
    '股份有限公司',
    '有限公司',
  ];

  static const List<String> _wechatClearingKeywords = [
    '财付通',
    '微信支付',
    '微信零钱',
    '财付通支付',
    '微信',
    'tenpay',
    'wechat',
    'wxpay',
  ];

  static const List<String> _alipayClearingKeywords = [
    '支付宝',
    '花呗',
    '蚂蚁',
    'alipay',
  ];

  static const List<String> _genericClearingKeywords = [
    '网联',
    '快捷支付',
    '银联代扣',
    '线上支付',
    '银联无卡',
    'netsunion',
  ];

  static const List<String> _bankFundingIndicators = [
    '银行',
    '储蓄卡',
    '借记卡',
    '信用卡',
    '贷记卡',
    '招行',
    '工行',
    '建行',
    '农行',
    '中行',
    '交行',
    '邮储',
    '中信',
    '光大',
    '浦发',
    '兴业',
    '民生',
    '平安',
    '广发',
    '华夏',
    'visa',
    'mastercard',
    'amex',
    'unionpay',
    'bank',
    'card',
    'debit',
    'credit',
  ];

  static const List<String> _walletOnlyIndicators = [
    '零钱通',
    '微信零钱',
    '零钱',
    '余额宝',
    '账户余额',
    '余额',
    '花呗',
    '亲属卡',
    '红包',
    '代金券',
    'wallet',
    'balance',
  ];

  /// Normalizes a merchant name for deterministic fingerprinting and fuzzy
  /// matching (half-width, lowercase, stripped punctuation/spaces & corporate
  /// suffixes).
  static String normalizeMerchant(String raw) {
    var s = _toHalfWidthAscii(raw).trim().toLowerCase();
    if (s.isEmpty) {
      return '';
    }

    s = s.replaceAll(_englishCorporateSuffix, '').trim();
    s = s.replaceAll(_stripPunctuationAndSpace, '');

    var stripped = true;
    while (stripped && s.isNotEmpty) {
      stripped = false;
      for (final suffix in _chineseCorporateSuffixes) {
        if (s.endsWith(suffix) && s.length > suffix.length) {
          s = s.substring(0, s.length - suffix.length);
          stripped = true;
          break;
        }
      }
    }
    return s;
  }

  /// Normalizes a notes string and safely truncates by Unicode scalar value to
  /// at most [maxChars] runes.
  static String normalizeNotesPrefix(String raw, {int maxChars = 40}) {
    if (raw.isEmpty || maxChars <= 0) {
      return '';
    }
    final cleaned = _toHalfWidthAscii(
      raw,
    ).trim().toLowerCase().replaceAll(_stripPunctuationAndSpace, '');
    if (cleaned.isEmpty) {
      return '';
    }
    final runes = cleaned.runes;
    if (runes.length <= maxChars) {
      return cleaned;
    }
    return String.fromCharCodes(runes.take(maxChars));
  }

  /// Computes a deterministic 64-char lowercase SHA-256 hex fingerprint over
  /// `(source, dateUtc, type, currency, amountMinor, normalizedMerchant,
  /// normalizedNotesPrefix40, sameDayOrdinal)`.
  static String computeImportFingerprint({
    required LedgerImportSource source,
    required DateTime occurredAtUtc,
    required LedgerTransactionType type,
    required String currencyCode,
    required int amountMinor,
    required String merchant,
    String notes = '',
    int sameDayOrdinal = 0,
  }) {
    final baseKey = _canonicalFingerprintBaseKey(
      source: source,
      occurredAtUtc: occurredAtUtc,
      type: type,
      currencyCode: currencyCode,
      amountMinor: amountMinor,
      merchant: merchant,
      notes: notes,
    );
    return _sha256Hex('$baseKey|$sameDayOrdinal');
  }

  /// Assigns canonical same-day ordinal SHA-256 fingerprints to every row in
  /// [rows] so identical same-day charges (e.g. two ¥18 coffees) receive
  /// distinct ordinals (`0`, `1`, ...) while re-importing the same file
  /// reproduces identical fingerprints.
  ///
  /// Non-skipped rows are numbered first so skipped rows (e.g. refunds/neutral
  /// transfers) never shift active rows' ordinals.
  static List<ParsedBillRow> assignFingerprints(List<ParsedBillRow> rows) {
    if (rows.isEmpty) {
      return const <ParsedBillRow>[];
    }

    final baseKeys = List<String>.generate(
      rows.length,
      (i) => _canonicalFingerprintBaseKey(
        source: rows[i].billSource.importSource,
        occurredAtUtc: rows[i].occurredAtUtc,
        type: rows[i].type,
        currencyCode: rows[i].amount.currencyCode,
        amountMinor: rows[i].amount.amountMinor,
        merchant: rows[i].merchant,
        notes: rows[i].notes,
      ),
      growable: false,
    );

    final ordinalsByBaseKey = <String, int>{};
    final assignedFingerprints = List<String>.filled(rows.length, '');

    // Pass 1: assign ordinals to active (non-skipped) rows first.
    for (var i = 0; i < rows.length; i++) {
      if (rows[i].status == BillRowStatus.skipped) {
        continue;
      }
      final baseKey = baseKeys[i];
      final ordinal = ordinalsByBaseKey[baseKey] ?? 0;
      ordinalsByBaseKey[baseKey] = ordinal + 1;
      assignedFingerprints[i] = _sha256Hex('$baseKey|$ordinal');
    }

    // Pass 2: assign non-colliding ordinals to skipped rows.
    for (var i = 0; i < rows.length; i++) {
      if (rows[i].status != BillRowStatus.skipped) {
        continue;
      }
      final baseKey = baseKeys[i];
      final ordinal = ordinalsByBaseKey[baseKey] ?? 0;
      ordinalsByBaseKey[baseKey] = ordinal + 1;
      assignedFingerprints[i] = _sha256Hex('$baseKey|$ordinal');
    }

    return List<ParsedBillRow>.unmodifiable([
      for (var i = 0; i < rows.length; i++)
        rows[i].copyWith(fingerprint: assignedFingerprints[i]),
    ]);
  }

  @override
  List<ParsedBillRow> deduplicate({
    required List<ParsedBillRow> incomingRows,
    Map<LedgerImportSource, Set<String>> existingExternalTxIdsBySource =
        const <LedgerImportSource, Set<String>>{},
    Set<String> existingFingerprints = const <String>{},
    List<LedgerTransaction> existingTransactionsInWindow =
        const <LedgerTransaction>[],
  }) {
    if (incomingRows.isEmpty) {
      return const <ParsedBillRow>[];
    }

    final originalFingerprints = [
      for (final row in incomingRows) row.fingerprint.trim().toLowerCase(),
    ];
    final workingRows = assignFingerprints(incomingRows).toList(growable: false);

    // Prepare Tier 1 lookup: (source -> externalTxId -> optional matched txId).
    final dbExternalIdsBySource = <LedgerImportSource, Set<String>>{};
    final dbExternalTxIdToRowId = <LedgerImportSource, Map<String, String>>{};
    for (final entry in existingExternalTxIdsBySource.entries) {
      final cleaned = <String>{};
      for (final id in entry.value) {
        final trimmed = id.trim();
        if (trimmed.isNotEmpty) {
          cleaned.add(trimmed);
        }
      }
      if (cleaned.isNotEmpty) {
        dbExternalIdsBySource[entry.key] = cleaned;
      }
    }

    // Prepare Tier 2 lookup: fingerprint -> optional matched txId.
    final dbFingerprints = <String>{
      for (final fp in existingFingerprints)
        if (fp.trim().isNotEmpty) fp.trim().toLowerCase(),
    };
    final dbFingerprintToRowId = <String, String>{};

    for (final tx in existingTransactionsInWindow) {
      final extId = tx.externalTxId?.trim();
      if (extId != null && extId.isNotEmpty) {
        final src = tx.effectiveImportSource;
        dbExternalIdsBySource.putIfAbsent(src, () => <String>{}).add(extId);
        dbExternalTxIdToRowId.putIfAbsent(src, () => <String, String>{}).putIfAbsent(
          extId,
          () => tx.id,
        );
      }
      final fp = tx.importFingerprint?.trim().toLowerCase();
      if (fp != null && fp.isNotEmpty) {
        dbFingerprints.add(fp);
        dbFingerprintToRowId.putIfAbsent(fp, () => tx.id);
      }
    }

    final seenInFileExternalIds = <LedgerImportSource, Set<String>>{};
    final consumedExistingTxIds = <String>{};

    // Phase A: Tier 1 (Exact external ID) & Tier 2 (Canonical ordinal SHA-256 fingerprint).
    for (var i = 0; i < workingRows.length; i++) {
      final row = workingRows[i];
      if (row.status == BillRowStatus.skipped) {
        continue;
      }

      final source = row.billSource.importSource;
      final normalizedExtId = _normalizeExternalTxId(row.externalTxId);

      // Tier 1: Source-scoped external transaction ID.
      if (normalizedExtId != null) {
        final seenForSource = seenInFileExternalIds.putIfAbsent(
          source,
          () => <String>{},
        );
        if (!seenForSource.add(normalizedExtId)) {
          workingRows[i] = row.copyWith(
            status: BillRowStatus.duplicate,
            duplicateKind: BillDuplicateKind.inFileDuplicate,
            duplicateMatchedTxId: null,
            duplicateHint: normalizedExtId,
          );
          continue;
        }

        final dbIdsForSource = dbExternalIdsBySource[source];
        if (dbIdsForSource != null && dbIdsForSource.contains(normalizedExtId)) {
          final matchedTxId = dbExternalTxIdToRowId[source]?[normalizedExtId];
          if (matchedTxId != null) {
            consumedExistingTxIds.add(matchedTxId);
          }
          workingRows[i] = row.copyWith(
            status: BillRowStatus.duplicate,
            duplicateKind: BillDuplicateKind.exactExternalId,
            duplicateMatchedTxId: matchedTxId,
            duplicateHint: normalizedExtId,
          );
          continue;
        }
      }

      // Tier 2: Canonical same-day ordinal SHA-256 fingerprint.
      final canonicalFp = row.fingerprint;
      final originalFp = originalFingerprints[i];
      final matchedCanonical = dbFingerprints.contains(canonicalFp);
      final matchedOriginal =
          !matchedCanonical &&
          originalFp.isNotEmpty &&
          dbFingerprints.contains(originalFp);

      if (matchedCanonical || matchedOriginal) {
        final matchedFpKey = matchedCanonical ? canonicalFp : originalFp;
        final matchedTxId = dbFingerprintToRowId[matchedFpKey];
        if (matchedTxId != null) {
          consumedExistingTxIds.add(matchedTxId);
        }
        workingRows[i] = row.copyWith(
          status: BillRowStatus.duplicate,
          duplicateKind: BillDuplicateKind.exactFingerprint,
          duplicateMatchedTxId: matchedTxId,
          duplicateHint: row.merchant.trim().isNotEmpty
              ? row.merchant.trim()
              : source.dbValue,
        );
      }
    }

    // Phase B: Tier 3 (Probable cross-source T±1d & manual-entry same-day matches).
    if (existingTransactionsInWindow.isNotEmpty) {
      for (var i = 0; i < workingRows.length; i++) {
        final row = workingRows[i];
        if (row.status != BillRowStatus.ready) {
          continue;
        }
        // Pure piggy-bank deposit/withdraw rows live in `savings_jar_entries`,
        // not `ledger_transactions`, so they must NOT be matched against
        // unrelated daily ledger transactions.
        if (row.piggyBankKind == PiggyBankImportKind.deposit ||
            row.piggyBankKind == PiggyBankImportKind.withdraw) {
          continue;
        }

        // Tier 3a: Cross-source probable duplicate (T ± 1 day, expense only).
        final crossMatch = _findBestCrossSourceMatch(
          row: row,
          existingTransactions: existingTransactionsInWindow,
          consumedExistingTxIds: consumedExistingTxIds,
        );
        if (crossMatch != null) {
          consumedExistingTxIds.add(crossMatch.transaction.id);
          workingRows[i] = row.copyWith(
            status: BillRowStatus.duplicate,
            duplicateKind: BillDuplicateKind.probableCrossSource,
            duplicateMatchedTxId: crossMatch.transaction.id,
            duplicateHint: crossMatch.sourceHint,
          );
          continue;
        }

        // Tier 3b: Manual-entry probable duplicate (strictly same day).
        final manualMatch = _findBestManualMatch(
          row: row,
          existingTransactions: existingTransactionsInWindow,
          consumedExistingTxIds: consumedExistingTxIds,
        );
        if (manualMatch != null) {
          consumedExistingTxIds.add(manualMatch.transaction.id);
          final hint = manualMatch.transaction.merchant.trim();
          workingRows[i] = row.copyWith(
            status: BillRowStatus.duplicate,
            duplicateKind: BillDuplicateKind.probableManualMatch,
            duplicateMatchedTxId: manualMatch.transaction.id,
            duplicateHint: hint.isNotEmpty ? hint : LedgerImportSource.manual.dbValue,
          );
        }
      }
    }

    return List<ParsedBillRow>.unmodifiable(workingRows);
  }

  /// Deduplicates Piggy Bank (`小钱兜`) rows against persisted
  /// `savings_jar_entries` using:
  /// 1. Exact `externalTxId` match
  /// 2. Exact SHA-256 `importFingerprint` match
  /// 3. Same-day, same-amount, same-kind cross-source match (1-to-1) so
  ///    importing BOTH a bank statement (e.g. Chengdu Bank `小荷包-自动攒 ¥2.00`)
  ///    and an Alipay CSV (`支付宝小荷包(??攒钱去旅行) ¥2.00`) never double-deposits!
  static List<ParsedBillRow> deduplicatePiggyBankRows({
    required List<ParsedBillRow> rows,
    Set<String> existingJarExternalTxIds = const <String>{},
    Set<String> existingJarFingerprints = const <String>{},
    List<ExistingJarEntryRef> existingJarEntriesInWindow =
        const <ExistingJarEntryRef>[],
  }) {
    if (rows.isEmpty) {
      return const <ParsedBillRow>[];
    }

    final dbExtIds = <String>{
      for (final id in existingJarExternalTxIds)
        if (id.trim().isNotEmpty) id.trim(),
    };
    final dbExtIdToEntryId = <String, String>{};
    final dbFingerprints = <String>{
      for (final fp in existingJarFingerprints)
        if (fp.trim().isNotEmpty) fp.trim().toLowerCase(),
    };
    final dbFpToEntryId = <String, String>{};

    for (final entry in existingJarEntriesInWindow) {
      final extId = entry.externalTxId?.trim();
      if (extId != null && extId.isNotEmpty) {
        dbExtIds.add(extId);
        dbExtIdToEntryId.putIfAbsent(extId, () => entry.id);
      }
      final fp = entry.importFingerprint?.trim().toLowerCase();
      if (fp != null && fp.isNotEmpty) {
        dbFingerprints.add(fp);
        dbFpToEntryId.putIfAbsent(fp, () => entry.id);
      }
    }

    final working = List<ParsedBillRow>.of(rows, growable: false);
    final consumedExistingEntryIds = <String>{};

    // Pass 1: Exact externalTxId & fingerprint matches against savings_jar_entries.
    for (var i = 0; i < working.length; i++) {
      final row = working[i];
      if (row.status != BillRowStatus.ready || !row.isPiggyBankRow) {
        continue;
      }

      final extId = _normalizeExternalTxId(row.externalTxId);
      if (extId != null && dbExtIds.contains(extId)) {
        final matchedId = dbExtIdToEntryId[extId];
        if (matchedId != null) {
          consumedExistingEntryIds.add(matchedId);
        }
        working[i] = row.copyWith(
          status: BillRowStatus.duplicate,
          duplicateKind: BillDuplicateKind.exactExternalId,
          duplicateMatchedTxId: matchedId,
          duplicateHint: extId,
        );
        continue;
      }

      final fp = row.fingerprint.trim().toLowerCase();
      if (fp.isNotEmpty && dbFingerprints.contains(fp)) {
        final matchedId = dbFpToEntryId[fp];
        if (matchedId != null) {
          consumedExistingEntryIds.add(matchedId);
        }
        working[i] = row.copyWith(
          status: BillRowStatus.duplicate,
          duplicateKind: BillDuplicateKind.exactFingerprint,
          duplicateMatchedTxId: matchedId,
          duplicateHint: row.piggyBankJarName ?? row.merchant,
        );
      }
    }

    // Pass 2: Same-day, same-amount, same-kind cross-source match (1-to-1).
    if (existingJarEntriesInWindow.isNotEmpty) {
      for (var i = 0; i < working.length; i++) {
        final row = working[i];
        if (row.status != BillRowStatus.ready ||
            (row.piggyBankKind != PiggyBankImportKind.deposit &&
                row.piggyBankKind != PiggyBankImportKind.withdraw)) {
          continue;
        }

        final incomingKind = row.piggyBankKind == PiggyBankImportKind.deposit
            ? SavingsJarKind.deposit
            : SavingsJarKind.withdraw;
        final incomingSource = row.billSource.importSource;
        final incomingDate = toUtcCalendarDate(row.occurredAtUtc);
        final incomingCurrency = row.amount.currencyCode;
        final incomingMinor = row.amount.amountMinor;

        ExistingJarEntryRef? matched;
        for (final existing in existingJarEntriesInWindow) {
          if (consumedExistingEntryIds.contains(existing.id)) {
            continue;
          }
          if (existing.kind != incomingKind) {
            continue;
          }
          if (existing.currency != incomingCurrency ||
              existing.amountMinor != incomingMinor) {
            continue;
          }
          if (toUtcCalendarDate(existing.occurredAtUtc) != incomingDate) {
            continue;
          }
          // Cross-source match: bank <-> alipay/wechat (or manual).
          if (existing.importSource == incomingSource) {
            continue;
          }
          matched = existing;
          break;
        }

        if (matched != null) {
          consumedExistingEntryIds.add(matched.id);
          working[i] = row.copyWith(
            status: BillRowStatus.duplicate,
            duplicateKind: BillDuplicateKind.probableCrossSource,
            duplicateMatchedTxId: matched.id,
            duplicateHint: matched.importSource.dbValue,
          );
        }
      }
    }

    return List<ParsedBillRow>.unmodifiable(working);
  }

  _CrossSourceCandidate? _findBestCrossSourceMatch({
    required ParsedBillRow row,
    required List<LedgerTransaction> existingTransactions,
    required Set<String> consumedExistingTxIds,
  }) {
    if (row.type != LedgerTransactionType.expense) {
      return null;
    }

    final incomingSource = row.billSource.importSource;
    final incomingDate = toUtcCalendarDate(row.occurredAtUtc);
    final incomingCurrency = row.amount.currencyCode;
    final incomingAmountMinor = row.amount.amountMinor;
    final incomingTextLower = _toHalfWidthAscii(
      '${row.merchant} ${row.notes} ${row.rawPaymentMethod}',
    ).toLowerCase();
    final incomingMerchantStripped = normalizeMerchant(
      _stripClearingPrefix(row.merchant),
    );

    final incomingIsBank = incomingSource == LedgerImportSource.bank;
    final incomingIsWechat = incomingSource == LedgerImportSource.wechat;
    final incomingIsAlipay = incomingSource == LedgerImportSource.alipay;
    if (!incomingIsBank && !incomingIsWechat && !incomingIsAlipay) {
      return null;
    }

    // For Scenario B (incoming WeChat/Alipay), determine whether payment was
    // funded by a bank card (or unknown/empty) vs wallet-only balance.
    final _PaymentFundingKind incomingFunding = incomingIsBank
        ? _PaymentFundingKind.bankCard
        : _classifyPaymentMethodFunding(row.rawPaymentMethod);
    if (!incomingIsBank && incomingFunding == _PaymentFundingKind.walletOnly) {
      return null;
    }

    final incomingHasWechatClearing =
        incomingIsBank && _containsAny(incomingTextLower, _wechatClearingKeywords);
    final incomingHasAlipayClearing =
        incomingIsBank && _containsAny(incomingTextLower, _alipayClearingKeywords);
    final incomingHasGenericClearing =
        incomingIsBank && _containsAny(incomingTextLower, _genericClearingKeywords);

    if (incomingIsBank &&
        !incomingHasWechatClearing &&
        !incomingHasAlipayClearing &&
        !incomingHasGenericClearing) {
      return null;
    }

    _CrossSourceCandidate? best;

    for (final tx in existingTransactions) {
      if (consumedExistingTxIds.contains(tx.id)) {
        continue;
      }
      if (tx.type != LedgerTransactionType.expense) {
        continue;
      }
      if (tx.amount.currencyCode != incomingCurrency ||
          tx.amount.amountMinor != incomingAmountMinor) {
        continue;
      }

      final existingDate = toUtcCalendarDate(tx.occurredAtUtc);
      final dateDiffDays = incomingDate.difference(existingDate).inDays.abs();
      if (dateDiffDays > 1) {
        continue;
      }

      final existingSource = tx.effectiveImportSource;
      final existingMerchantStripped = normalizeMerchant(
        _stripClearingPrefix(tx.merchant),
      );
      final similarityBps = _merchantSimilarityBps(
        incomingMerchantStripped,
        existingMerchantStripped,
      );

      bool matched = false;
      bool specificMatch = false;
      String sourceHint = existingSource.dbValue;

      if (incomingIsBank) {
        final existingIsWechat =
            existingSource == LedgerImportSource.wechat ||
            tx.account == PaymentAccount.wechat;
        final existingIsAlipay =
            existingSource == LedgerImportSource.alipay ||
            tx.account == PaymentAccount.alipay;

        if (incomingHasWechatClearing && existingIsWechat) {
          matched = true;
          specificMatch = true;
          sourceHint = LedgerImportSource.wechat.dbValue;
        } else if (incomingHasAlipayClearing && existingIsAlipay) {
          matched = true;
          specificMatch = true;
          sourceHint = LedgerImportSource.alipay.dbValue;
        } else if (incomingHasGenericClearing &&
            (existingIsWechat || existingIsAlipay)) {
          matched = true;
          specificMatch = false;
          sourceHint = existingIsWechat
              ? LedgerImportSource.wechat.dbValue
              : LedgerImportSource.alipay.dbValue;
        }
      } else {
        // Scenario B: incoming WeChat/Alipay matching existing Bank row.
        final existingIsBank =
            existingSource == LedgerImportSource.bank ||
            tx.account == PaymentAccount.bankCard ||
            tx.account == PaymentAccount.creditCard;
        if (!existingIsBank) {
          continue;
        }

        final existingTextLower = _toHalfWidthAscii(
          '${tx.merchant} ${tx.notes}',
        ).toLowerCase();
        final existingHasPlatformClearing = incomingIsWechat
            ? _containsAny(existingTextLower, _wechatClearingKeywords)
            : _containsAny(existingTextLower, _alipayClearingKeywords);
        final existingHasGenericClearing = _containsAny(
          existingTextLower,
          _genericClearingKeywords,
        );

        if (existingHasPlatformClearing) {
          matched = true;
          specificMatch = true;
          sourceHint = LedgerImportSource.bank.dbValue;
        } else if (existingHasGenericClearing &&
            (incomingFunding == _PaymentFundingKind.bankCard ||
                similarityBps >= manualMerchantThresholdBps)) {
          matched = true;
          specificMatch = false;
          sourceHint = LedgerImportSource.bank.dbValue;
        }
      }

      if (!matched) {
        continue;
      }

      final candidate = _CrossSourceCandidate(
        transaction: tx,
        dateDiffDays: dateDiffDays,
        specificMatch: specificMatch,
        importedSource: existingSource.isImported,
        similarityBps: similarityBps,
        sourceHint: sourceHint,
      );

      if (best == null || candidate.comparePriorityTo(best) < 0) {
        best = candidate;
      }
    }

    return best;
  }

  _ManualCandidate? _findBestManualMatch({
    required ParsedBillRow row,
    required List<LedgerTransaction> existingTransactions,
    required Set<String> consumedExistingTxIds,
  }) {
    final incomingDate = toUtcCalendarDate(row.occurredAtUtc);
    final incomingCurrency = row.amount.currencyCode;
    final incomingAmountMinor = row.amount.amountMinor;
    final incomingMerchantNorm = normalizeMerchant(
      _stripClearingPrefix(row.merchant),
    );

    _ManualCandidate? best;

    for (final tx in existingTransactions) {
      if (consumedExistingTxIds.contains(tx.id)) {
        continue;
      }
      if (tx.effectiveImportSource != LedgerImportSource.manual) {
        continue;
      }
      if (tx.type != row.type) {
        continue;
      }
      if (tx.amount.currencyCode != incomingCurrency ||
          tx.amount.amountMinor != incomingAmountMinor) {
        continue;
      }
      if (toUtcCalendarDate(tx.occurredAtUtc) != incomingDate) {
        continue;
      }

      final existingMerchantNorm = normalizeMerchant(
        _stripClearingPrefix(tx.merchant),
      );
      final similarityBps = _merchantSimilarityBps(
        incomingMerchantNorm,
        existingMerchantNorm,
      );
      if (similarityBps < manualMerchantThresholdBps) {
        continue;
      }

      final candidate = _ManualCandidate(
        transaction: tx,
        similarityBps: similarityBps,
      );
      if (best == null || candidate.comparePriorityTo(best) < 0) {
        best = candidate;
      }
    }

    return best;
  }

  static String _canonicalFingerprintBaseKey({
    required LedgerImportSource source,
    required DateTime occurredAtUtc,
    required LedgerTransactionType type,
    required String currencyCode,
    required int amountMinor,
    required String merchant,
    required String notes,
  }) {
    final date = toUtcCalendarDate(occurredAtUtc);
    final dateIso =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final normCurrency = currencyCode.trim().toUpperCase();
    final normMerchant = normalizeMerchant(merchant);
    final normNotes = normalizeNotesPrefix(notes);
    return 'v1|${source.dbValue}|$dateIso|${type.dbValue}|$normCurrency|$amountMinor|$normMerchant|$normNotes';
  }

  static String _sha256Hex(String input) =>
      sha256.convert(utf8.encode(input)).toString();

  static String? _normalizeExternalTxId(String? raw) {
    if (raw == null) {
      return null;
    }
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static _PaymentFundingKind _classifyPaymentMethodFunding(
    String rawPaymentMethod,
  ) {
    final normalized = _toHalfWidthAscii(rawPaymentMethod).trim().toLowerCase();
    if (normalized.isEmpty || normalized == '/' || normalized == '&') {
      return _PaymentFundingKind.unknown;
    }
    if (_containsAny(normalized, _bankFundingIndicators) ||
        _fourDigitCardTail.hasMatch(normalized)) {
      return _PaymentFundingKind.bankCard;
    }
    if (_containsAny(normalized, _walletOnlyIndicators)) {
      return _PaymentFundingKind.walletOnly;
    }
    return _PaymentFundingKind.unknown;
  }

  static String _stripClearingPrefix(String raw) {
    var s = _toHalfWidthAscii(raw).trim();
    while (true) {
      final updated = s.replaceFirst(_clearingPrefixPattern, '').trim();
      if (updated == s) {
        return s;
      }
      s = updated;
    }
  }

  /// Pure integer merchant similarity in basis points (`0..10000`).
  static int _merchantSimilarityBps(String a, String b) {
    if (a.isEmpty || b.isEmpty) {
      return 8000;
    }
    if (a == b) {
      return 10000;
    }
    final minLen = math.min(a.runes.length, b.runes.length);
    if (minLen >= 2 && (a.contains(b) || b.contains(a))) {
      return 9000;
    }

    final runesA = a.runes.toList(growable: false);
    final runesB = b.runes.toList(growable: false);
    final maxLen = math.max(runesA.length, runesB.length);
    if (maxLen == 0) {
      return 8000;
    }
    final dist = _levenshteinDistance(runesA, runesB);
    return ((maxLen - dist) * 10000) ~/ maxLen;
  }

  static int _levenshteinDistance(List<int> a, List<int> b) {
    final n = a.length;
    final m = b.length;
    if (n == 0) return m;
    if (m == 0) return n;

    var prev = List<int>.generate(m + 1, (j) => j);
    var curr = List<int>.filled(m + 1, 0);

    for (var i = 1; i <= n; i++) {
      curr[0] = i;
      final ai = a[i - 1];
      for (var j = 1; j <= m; j++) {
        final cost = ai == b[j - 1] ? 0 : 1;
        final deletion = prev[j] + 1;
        final insertion = curr[j - 1] + 1;
        final substitution = prev[j - 1] + cost;
        curr[j] = math.min(math.min(deletion, insertion), substitution);
      }
      final swap = prev;
      prev = curr;
      curr = swap;
    }
    return prev[m];
  }

  static bool _containsAny(String haystack, List<String> needles) {
    for (final needle in needles) {
      if (haystack.contains(needle)) {
        return true;
      }
    }
    return false;
  }

  static String _toHalfWidthAscii(String input) {
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      if (rune == 0x3000) {
        buffer.write(' ');
      } else if (rune >= 0xFF01 && rune <= 0xFF5E) {
        buffer.writeCharCode(rune - 0xFEE0);
      } else {
        buffer.writeCharCode(rune);
      }
    }
    return buffer.toString();
  }
}

enum _PaymentFundingKind { bankCard, walletOnly, unknown }

final class _CrossSourceCandidate {
  const _CrossSourceCandidate({
    required this.transaction,
    required this.dateDiffDays,
    required this.specificMatch,
    required this.importedSource,
    required this.similarityBps,
    required this.sourceHint,
  });

  final LedgerTransaction transaction;
  final int dateDiffDays;
  final bool specificMatch;
  final bool importedSource;
  final int similarityBps;
  final String sourceHint;

  int comparePriorityTo(_CrossSourceCandidate other) {
    final byDate = dateDiffDays.compareTo(other.dateDiffDays);
    if (byDate != 0) return byDate;
    if (specificMatch != other.specificMatch) {
      return specificMatch ? -1 : 1;
    }
    if (importedSource != other.importedSource) {
      return importedSource ? -1 : 1;
    }
    final bySimilarity = other.similarityBps.compareTo(similarityBps);
    if (bySimilarity != 0) return bySimilarity;
    return transaction.id.compareTo(other.transaction.id);
  }
}

final class _ManualCandidate {
  const _ManualCandidate({
    required this.transaction,
    required this.similarityBps,
  });

  final LedgerTransaction transaction;
  final int similarityBps;

  int comparePriorityTo(_ManualCandidate other) {
    final bySimilarity = other.similarityBps.compareTo(similarityBps);
    if (bySimilarity != 0) return bySimilarity;
    return transaction.id.compareTo(other.transaction.id);
  }
}
