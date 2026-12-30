/// Shared immutable DTOs, enums, exceptions, and domain interfaces for the
/// 1-tap offline bill statement import pipeline (`docs/BILL_IMPORT_SPEC.md` §3).
///
/// Strictly zero floating-point monetary arithmetic: all amounts are exact
/// integer [Money] values.
library;

import 'dart:typed_data';

import 'package:flutter/foundation.dart' show immutable, listEquals, mapEquals;

import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';
import '../../piggy_bank/domain/piggy_bank_bill_matcher.dart';

export '../../../core/domain/exceptions.dart'
    show BillImportErrorCode, BillImportException;
export '../../piggy_bank/domain/piggy_bank_bill_matcher.dart'
    show PiggyBankImportKind;

const Object _unset = Object();

/// Fine-grained detected format profile of an uploaded bill statement file.
enum BillSource {
  wechat(LedgerImportSource.wechat),
  alipay(LedgerImportSource.alipay),
  cmb(LedgerImportSource.bank),
  icbc(LedgerImportSource.bank),
  ccb(LedgerImportSource.bank),
  abc(LedgerImportSource.bank),
  boc(LedgerImportSource.bank),
  bocom(LedgerImportSource.bank),
  bankGeneric(LedgerImportSource.bank);

  const BillSource(this.importSource);

  final LedgerImportSource importSource;
}

/// Detected character encoding or container format of a bill statement file.
enum BillTextEncoding {
  utf8,
  utf8Bom,
  gbk,
  utf16,
  xlsxBinary,
  pdf,
}

/// Triage status of a parsed bill row in the interactive import preview.
enum BillRowStatus {
  /// Valid non-duplicate row; checked by default in preview.
  ready,

  /// Exact external ID / fingerprint duplicate OR probable cross-source/manual
  /// duplicate; unchecked by default.
  duplicate,

  /// Neutral transfer, full refund, closed order, or unparseable row;
  /// unchecked by default.
  skipped,
}

/// Reason why a parsed bill row was classified as [BillRowStatus.skipped].
enum BillSkipReason {
  neutralTransfer,
  internalTransferOrRepayment,
  refundedOrClosed,
  refundRow,
  invalidAmountOrDate,
}

/// Reason why a parsed bill row was classified as [BillRowStatus.duplicate].
enum BillDuplicateKind {
  exactExternalId,
  exactFingerprint,
  inFileDuplicate,
  probableCrossSource,
  probableManualMatch,
}

/// Non-fatal annotations surfaced to the user in the import preview.
enum BillRowWarning {
  partialRefundAdjusted,
  fallbackCurrencyUsed,
  inferredCreditCardSign,
}

/// Sign convention for single-column bank statements.
enum BankAmountSignConvention {
  /// Standard debit/checking: negative = expense, positive = income.
  negativeIsExpense,

  /// Credit card statements (e.g. CMB/Amex): positive = charge (expense),
  /// negative = refund/repayment (income).
  positiveIsExpense,
}

/// Decoded UTF-8/UTF-16/GBK text payload returned by `BillEncodingDecoder`.
@immutable
final class DecodedBillText {
  const DecodedBillText({
    required this.text,
    required this.encoding,
  });

  final String text;
  final BillTextEncoding encoding;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DecodedBillText &&
          other.text == text &&
          other.encoding == encoding;

  @override
  int get hashCode => Object.hash(text, encoding);

  @override
  String toString() =>
      'DecodedBillText(encoding: ${encoding.name}, length: ${text.length})';
}

/// Parsed raw tabular grid extracted from CSV or XLSX.
@immutable
final class RawBillTable {
  const RawBillTable({
    required this.filename,
    required this.encoding,
    required this.rows,
  });

  final String filename;
  final BillTextEncoding encoding;
  final List<List<String>> rows;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! RawBillTable ||
        other.filename != filename ||
        other.encoding != encoding ||
        other.rows.length != rows.length) {
      return false;
    }
    for (var i = 0; i < rows.length; i++) {
      if (!listEquals(other.rows[i], rows[i])) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    filename,
    encoding,
    Object.hashAll(rows.map(Object.hashAll)),
  );

  @override
  String toString() =>
      'RawBillTable(filename: $filename, encoding: ${encoding.name}, rows: ${rows.length})';
}

/// User-supplied fallback column mapping for non-standard bank CSV/XLSX files.
@immutable
final class ManualColumnMapping {
  const ManualColumnMapping({
    required this.headerRowIndex,
    required this.dateColumnIndex,
    this.singleAmountColumnIndex,
    this.debitColumnIndex,
    this.creditColumnIndex,
    this.directionColumnIndex,
    this.merchantColumnIndex,
    this.notesColumnIndex,
    this.currencyColumnIndex,
    this.externalIdColumnIndex,
    this.signConvention = BankAmountSignConvention.negativeIsExpense,
    this.defaultCurrency = 'CNY',
    this.defaultAccount = PaymentAccount.bankCard,
  });

  final int headerRowIndex;
  final int dateColumnIndex;
  final int? singleAmountColumnIndex;
  final int? debitColumnIndex;
  final int? creditColumnIndex;
  final int? directionColumnIndex;
  final int? merchantColumnIndex;
  final int? notesColumnIndex;
  final int? currencyColumnIndex;
  final int? externalIdColumnIndex;
  final BankAmountSignConvention signConvention;
  final String defaultCurrency;
  final PaymentAccount defaultAccount;

  /// True when at least one valid amount column configuration is present.
  bool get hasValidAmountColumns =>
      singleAmountColumnIndex != null ||
      debitColumnIndex != null ||
      creditColumnIndex != null;

  ManualColumnMapping copyWith({
    int? headerRowIndex,
    int? dateColumnIndex,
    Object? singleAmountColumnIndex = _unset,
    Object? debitColumnIndex = _unset,
    Object? creditColumnIndex = _unset,
    Object? directionColumnIndex = _unset,
    Object? merchantColumnIndex = _unset,
    Object? notesColumnIndex = _unset,
    Object? currencyColumnIndex = _unset,
    Object? externalIdColumnIndex = _unset,
    BankAmountSignConvention? signConvention,
    String? defaultCurrency,
    PaymentAccount? defaultAccount,
  }) {
    return ManualColumnMapping(
      headerRowIndex: headerRowIndex ?? this.headerRowIndex,
      dateColumnIndex: dateColumnIndex ?? this.dateColumnIndex,
      singleAmountColumnIndex: identical(singleAmountColumnIndex, _unset)
          ? this.singleAmountColumnIndex
          : singleAmountColumnIndex as int?,
      debitColumnIndex: identical(debitColumnIndex, _unset)
          ? this.debitColumnIndex
          : debitColumnIndex as int?,
      creditColumnIndex: identical(creditColumnIndex, _unset)
          ? this.creditColumnIndex
          : creditColumnIndex as int?,
      directionColumnIndex: identical(directionColumnIndex, _unset)
          ? this.directionColumnIndex
          : directionColumnIndex as int?,
      merchantColumnIndex: identical(merchantColumnIndex, _unset)
          ? this.merchantColumnIndex
          : merchantColumnIndex as int?,
      notesColumnIndex: identical(notesColumnIndex, _unset)
          ? this.notesColumnIndex
          : notesColumnIndex as int?,
      currencyColumnIndex: identical(currencyColumnIndex, _unset)
          ? this.currencyColumnIndex
          : currencyColumnIndex as int?,
      externalIdColumnIndex: identical(externalIdColumnIndex, _unset)
          ? this.externalIdColumnIndex
          : externalIdColumnIndex as int?,
      signConvention: signConvention ?? this.signConvention,
      defaultCurrency: defaultCurrency ?? this.defaultCurrency,
      defaultAccount: defaultAccount ?? this.defaultAccount,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ManualColumnMapping &&
          other.headerRowIndex == headerRowIndex &&
          other.dateColumnIndex == dateColumnIndex &&
          other.singleAmountColumnIndex == singleAmountColumnIndex &&
          other.debitColumnIndex == debitColumnIndex &&
          other.creditColumnIndex == creditColumnIndex &&
          other.directionColumnIndex == directionColumnIndex &&
          other.merchantColumnIndex == merchantColumnIndex &&
          other.notesColumnIndex == notesColumnIndex &&
          other.currencyColumnIndex == currencyColumnIndex &&
          other.externalIdColumnIndex == externalIdColumnIndex &&
          other.signConvention == signConvention &&
          other.defaultCurrency == defaultCurrency &&
          other.defaultAccount == defaultAccount;

  @override
  int get hashCode => Object.hash(
    headerRowIndex,
    dateColumnIndex,
    singleAmountColumnIndex,
    debitColumnIndex,
    creditColumnIndex,
    directionColumnIndex,
    merchantColumnIndex,
    notesColumnIndex,
    currencyColumnIndex,
    externalIdColumnIndex,
    signConvention,
    defaultCurrency,
    defaultAccount,
  );

  @override
  String toString() =>
      'ManualColumnMapping(headerRow: $headerRowIndex, dateCol: $dateColumnIndex, singleAmountCol: $singleAmountColumnIndex, debitCol: $debitColumnIndex, creditCol: $creditColumnIndex, sign: ${signConvention.name})';
}

/// Normalized, integer-only candidate row produced by parsers and enriched by
/// [BillCategoryClassifier] and [BillDeduplicator].
@immutable
final class ParsedBillRow {
  const ParsedBillRow({
    required this.rowId,
    required this.sourceRowNumber,
    required this.billSource,
    required this.type,
    required this.category,
    required this.amount,
    required this.account,
    required this.occurredAtUtc,
    required this.merchant,
    required this.notes,
    required this.rawPaymentMethod,
    required this.rawCategory,
    required this.rawStatus,
    this.externalTxId,
    required this.fingerprint,
    required this.status,
    this.skipReason,
    this.duplicateKind,
    this.duplicateMatchedTxId,
    this.duplicateHint,
    this.warnings = const <BillRowWarning>[],
    this.piggyBankKind,
    this.piggyBankJarName,
  });

  /// Deterministic per-preview ID (e.g. `'row_0'`, `'row_1'`).
  final String rowId;

  /// 1-based original CSV/spreadsheet row number.
  final int sourceRowNumber;

  final BillSource billSource;
  final LedgerTransactionType type;
  final LedgerCategory category;

  /// Strictly positive integer [Money] (zero permitted ONLY when
  /// [skipReason] == [BillSkipReason.invalidAmountOrDate]).
  final Money amount;

  final PaymentAccount account;

  /// UTC midnight calendar date (`DateTime.utc(y, m, d)`).
  final DateTime occurredAtUtc;

  final String merchant;
  final String notes;
  final String rawPaymentMethod;
  final String rawCategory;
  final String rawStatus;
  final String? externalTxId;

  /// Deterministic 64-char lowercase SHA-256 hex fingerprint.
  final String fingerprint;

  final BillRowStatus status;
  final BillSkipReason? skipReason;
  final BillDuplicateKind? duplicateKind;
  final String? duplicateMatchedTxId;
  final String? duplicateHint;
  final List<BillRowWarning> warnings;

  /// Optional Piggy Bank auto-recognition classification (`deposit`,
  /// `withdraw`, or `spendFromJar`). `null` for standard ledger rows.
  final PiggyBankImportKind? piggyBankKind;

  /// Cleaned target savings jar name when [piggyBankKind] is non-null.
  final String? piggyBankJarName;

  /// True if this row targets a Piggy Bank (`小钱兜`) savings jar.
  bool get isPiggyBankRow => piggyBankKind != null;

  /// True if the user is permitted to toggle-select this row in the Preview UI.
  bool get isSelectable =>
      skipReason != BillSkipReason.invalidAmountOrDate && amount.isPositive;

  /// Default checkbox state in the Preview UI: only [BillRowStatus.ready] rows
  /// are pre-selected.
  bool get defaultSelected => status == BillRowStatus.ready && isSelectable;

  ParsedBillRow copyWith({
    String? rowId,
    int? sourceRowNumber,
    BillSource? billSource,
    LedgerTransactionType? type,
    LedgerCategory? category,
    Money? amount,
    PaymentAccount? account,
    DateTime? occurredAtUtc,
    String? merchant,
    String? notes,
    String? rawPaymentMethod,
    String? rawCategory,
    String? rawStatus,
    Object? externalTxId = _unset,
    String? fingerprint,
    BillRowStatus? status,
    Object? skipReason = _unset,
    Object? duplicateKind = _unset,
    Object? duplicateMatchedTxId = _unset,
    Object? duplicateHint = _unset,
    List<BillRowWarning>? warnings,
    Object? piggyBankKind = _unset,
    Object? piggyBankJarName = _unset,
  }) {
    return ParsedBillRow(
      rowId: rowId ?? this.rowId,
      sourceRowNumber: sourceRowNumber ?? this.sourceRowNumber,
      billSource: billSource ?? this.billSource,
      type: type ?? this.type,
      category: category ?? this.category,
      amount: amount ?? this.amount,
      account: account ?? this.account,
      occurredAtUtc: occurredAtUtc ?? this.occurredAtUtc,
      merchant: merchant ?? this.merchant,
      notes: notes ?? this.notes,
      rawPaymentMethod: rawPaymentMethod ?? this.rawPaymentMethod,
      rawCategory: rawCategory ?? this.rawCategory,
      rawStatus: rawStatus ?? this.rawStatus,
      externalTxId: identical(externalTxId, _unset)
          ? this.externalTxId
          : externalTxId as String?,
      fingerprint: fingerprint ?? this.fingerprint,
      status: status ?? this.status,
      skipReason: identical(skipReason, _unset)
          ? this.skipReason
          : skipReason as BillSkipReason?,
      duplicateKind: identical(duplicateKind, _unset)
          ? this.duplicateKind
          : duplicateKind as BillDuplicateKind?,
      duplicateMatchedTxId: identical(duplicateMatchedTxId, _unset)
          ? this.duplicateMatchedTxId
          : duplicateMatchedTxId as String?,
      duplicateHint: identical(duplicateHint, _unset)
          ? this.duplicateHint
          : duplicateHint as String?,
      warnings: warnings ?? this.warnings,
      piggyBankKind: identical(piggyBankKind, _unset)
          ? this.piggyBankKind
          : piggyBankKind as PiggyBankImportKind?,
      piggyBankJarName: identical(piggyBankJarName, _unset)
          ? this.piggyBankJarName
          : piggyBankJarName as String?,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ParsedBillRow &&
          other.rowId == rowId &&
          other.sourceRowNumber == sourceRowNumber &&
          other.billSource == billSource &&
          other.type == type &&
          other.category == category &&
          other.amount == amount &&
          other.account == account &&
          other.occurredAtUtc == occurredAtUtc &&
          other.merchant == merchant &&
          other.notes == notes &&
          other.rawPaymentMethod == rawPaymentMethod &&
          other.rawCategory == rawCategory &&
          other.rawStatus == rawStatus &&
          other.externalTxId == externalTxId &&
          other.fingerprint == fingerprint &&
          other.status == status &&
          other.skipReason == skipReason &&
          other.duplicateKind == duplicateKind &&
          other.duplicateMatchedTxId == duplicateMatchedTxId &&
          other.duplicateHint == duplicateHint &&
          listEquals(other.warnings, warnings) &&
          other.piggyBankKind == piggyBankKind &&
          other.piggyBankJarName == piggyBankJarName;

  @override
  int get hashCode => Object.hashAll([
    rowId,
    sourceRowNumber,
    billSource,
    type,
    category,
    amount,
    account,
    occurredAtUtc,
    merchant,
    notes,
    rawPaymentMethod,
    rawCategory,
    rawStatus,
    externalTxId,
    fingerprint,
    status,
    skipReason,
    duplicateKind,
    duplicateMatchedTxId,
    duplicateHint,
    Object.hashAll(warnings),
    piggyBankKind,
    piggyBankJarName,
  ]);

  @override
  String toString() =>
      'ParsedBillRow(rowId: $rowId, source: ${billSource.name}, type: ${type.dbValue}, amount: $amount, status: ${status.name})';
}

/// Raw pre-dedup output returned by a [BillParser] implementation.
@immutable
final class BillParseOutput {
  const BillParseOutput({
    required this.detectedSource,
    required this.rows,
    required this.rawHeaders,
    required this.sampleRows,
    this.headerRowIndex = 0,
    this.requiresManualMapping = false,
    this.appliedManualMapping,
    this.parseWarnings = const <String>[],
  });

  final BillSource detectedSource;
  final List<ParsedBillRow> rows;
  final List<String> rawHeaders;
  final List<List<String>> sampleRows;
  final int headerRowIndex;
  final bool requiresManualMapping;
  final ManualColumnMapping? appliedManualMapping;
  final List<String> parseWarnings;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! BillParseOutput ||
        other.detectedSource != detectedSource ||
        !listEquals(other.rows, rows) ||
        !listEquals(other.rawHeaders, rawHeaders) ||
        other.sampleRows.length != sampleRows.length ||
        other.headerRowIndex != headerRowIndex ||
        other.requiresManualMapping != requiresManualMapping ||
        other.appliedManualMapping != appliedManualMapping ||
        !listEquals(other.parseWarnings, parseWarnings)) {
      return false;
    }
    for (var i = 0; i < sampleRows.length; i++) {
      if (!listEquals(other.sampleRows[i], sampleRows[i])) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    detectedSource,
    Object.hashAll(rows),
    Object.hashAll(rawHeaders),
    Object.hashAll(sampleRows.map(Object.hashAll)),
    headerRowIndex,
    requiresManualMapping,
    appliedManualMapping,
    Object.hashAll(parseWarnings),
  );
}

/// Complete parse + classification + dedup preview returned by
/// [BillImportService.parseFile].
@immutable
final class BillImportPreview {
  const BillImportPreview({
    required this.filename,
    required this.detectedSource,
    required this.detectedEncoding,
    required this.rows,
    required this.rawHeaders,
    required this.sampleRows,
    this.requiresManualMapping = false,
    this.appliedManualMapping,
    this.headerRowIndex = 0,
    this.earliestDateUtc,
    this.latestDateUtc,
    this.parseWarnings = const <String>[],
  });

  final String filename;
  final BillSource detectedSource;
  final BillTextEncoding detectedEncoding;
  final List<ParsedBillRow> rows;
  final List<String> rawHeaders;
  final List<List<String>> sampleRows;
  final bool requiresManualMapping;
  final ManualColumnMapping? appliedManualMapping;
  final int headerRowIndex;
  final DateTime? earliestDateUtc;
  final DateTime? latestDateUtc;
  final List<String> parseWarnings;

  int get readyCount => rows.where((r) => r.status == BillRowStatus.ready).length;
  int get duplicateCount =>
      rows.where((r) => r.status == BillRowStatus.duplicate).length;
  int get skippedCount =>
      rows.where((r) => r.status == BillRowStatus.skipped).length;

  BillImportPreview copyWith({
    String? filename,
    BillSource? detectedSource,
    BillTextEncoding? detectedEncoding,
    List<ParsedBillRow>? rows,
    List<String>? rawHeaders,
    List<List<String>>? sampleRows,
    bool? requiresManualMapping,
    Object? appliedManualMapping = _unset,
    int? headerRowIndex,
    Object? earliestDateUtc = _unset,
    Object? latestDateUtc = _unset,
    List<String>? parseWarnings,
  }) {
    return BillImportPreview(
      filename: filename ?? this.filename,
      detectedSource: detectedSource ?? this.detectedSource,
      detectedEncoding: detectedEncoding ?? this.detectedEncoding,
      rows: rows ?? this.rows,
      rawHeaders: rawHeaders ?? this.rawHeaders,
      sampleRows: sampleRows ?? this.sampleRows,
      requiresManualMapping: requiresManualMapping ?? this.requiresManualMapping,
      appliedManualMapping: identical(appliedManualMapping, _unset)
          ? this.appliedManualMapping
          : appliedManualMapping as ManualColumnMapping?,
      headerRowIndex: headerRowIndex ?? this.headerRowIndex,
      earliestDateUtc: identical(earliestDateUtc, _unset)
          ? this.earliestDateUtc
          : earliestDateUtc as DateTime?,
      latestDateUtc: identical(latestDateUtc, _unset)
          ? this.latestDateUtc
          : latestDateUtc as DateTime?,
      parseWarnings: parseWarnings ?? this.parseWarnings,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! BillImportPreview ||
        other.filename != filename ||
        other.detectedSource != detectedSource ||
        other.detectedEncoding != detectedEncoding ||
        !listEquals(other.rows, rows) ||
        !listEquals(other.rawHeaders, rawHeaders) ||
        other.sampleRows.length != sampleRows.length ||
        other.requiresManualMapping != requiresManualMapping ||
        other.appliedManualMapping != appliedManualMapping ||
        other.headerRowIndex != headerRowIndex ||
        other.earliestDateUtc != earliestDateUtc ||
        other.latestDateUtc != latestDateUtc ||
        !listEquals(other.parseWarnings, parseWarnings)) {
      return false;
    }
    for (var i = 0; i < sampleRows.length; i++) {
      if (!listEquals(other.sampleRows[i], sampleRows[i])) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    filename,
    detectedSource,
    detectedEncoding,
    Object.hashAll(rows),
    Object.hashAll(rawHeaders),
    Object.hashAll(sampleRows.map(Object.hashAll)),
    requiresManualMapping,
    appliedManualMapping,
    headerRowIndex,
    earliestDateUtc,
    latestDateUtc,
    Object.hashAll(parseWarnings),
  );

  @override
  String toString() =>
      'BillImportPreview(filename: $filename, source: ${detectedSource.name}, ready: $readyCount, duplicate: $duplicateCount, skipped: $skippedCount)';
}

/// Candidate recurring subscription discovered across imported and historical
/// expense transactions.
@immutable
final class LatentSubscriptionCandidate {
  const LatentSubscriptionCandidate({
    required this.candidateKey,
    required this.displayName,
    required this.amount,
    required this.billingCycle,
    required this.anchorDayOfMonth,
    required this.nextBillingAtUtc,
    required this.category,
    required this.providerChannel,
    required this.occurrenceDatesUtc,
    required this.matchedLedgerTxIds,
    required this.confidenceHigh,
    this.templateKey,
    this.cancelGuideNote = '',
  });

  final String candidateKey;
  final String displayName;
  final Money amount;
  final BillingCycle billingCycle;
  final int anchorDayOfMonth;
  final DateTime nextBillingAtUtc;
  final SubscriptionCategory category;
  final BillingChannel providerChannel;
  final List<DateTime> occurrenceDatesUtc;
  final List<String> matchedLedgerTxIds;
  final bool confidenceHigh;
  final String? templateKey;
  final String cancelGuideNote;

  LatentSubscriptionCandidate copyWith({
    String? candidateKey,
    String? displayName,
    Money? amount,
    BillingCycle? billingCycle,
    int? anchorDayOfMonth,
    DateTime? nextBillingAtUtc,
    SubscriptionCategory? category,
    BillingChannel? providerChannel,
    List<DateTime>? occurrenceDatesUtc,
    List<String>? matchedLedgerTxIds,
    bool? confidenceHigh,
    Object? templateKey = _unset,
    String? cancelGuideNote,
  }) {
    return LatentSubscriptionCandidate(
      candidateKey: candidateKey ?? this.candidateKey,
      displayName: displayName ?? this.displayName,
      amount: amount ?? this.amount,
      billingCycle: billingCycle ?? this.billingCycle,
      anchorDayOfMonth: anchorDayOfMonth ?? this.anchorDayOfMonth,
      nextBillingAtUtc: nextBillingAtUtc ?? this.nextBillingAtUtc,
      category: category ?? this.category,
      providerChannel: providerChannel ?? this.providerChannel,
      occurrenceDatesUtc: occurrenceDatesUtc ?? this.occurrenceDatesUtc,
      matchedLedgerTxIds: matchedLedgerTxIds ?? this.matchedLedgerTxIds,
      confidenceHigh: confidenceHigh ?? this.confidenceHigh,
      templateKey: identical(templateKey, _unset)
          ? this.templateKey
          : templateKey as String?,
      cancelGuideNote: cancelGuideNote ?? this.cancelGuideNote,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LatentSubscriptionCandidate &&
          other.candidateKey == candidateKey &&
          other.displayName == displayName &&
          other.amount == amount &&
          other.billingCycle == billingCycle &&
          other.anchorDayOfMonth == anchorDayOfMonth &&
          other.nextBillingAtUtc == nextBillingAtUtc &&
          other.category == category &&
          other.providerChannel == providerChannel &&
          listEquals(other.occurrenceDatesUtc, occurrenceDatesUtc) &&
          listEquals(other.matchedLedgerTxIds, matchedLedgerTxIds) &&
          other.confidenceHigh == confidenceHigh &&
          other.templateKey == templateKey &&
          other.cancelGuideNote == cancelGuideNote;

  @override
  int get hashCode => Object.hash(
    candidateKey,
    displayName,
    amount,
    billingCycle,
    anchorDayOfMonth,
    nextBillingAtUtc,
    category,
    providerChannel,
    Object.hashAll(occurrenceDatesUtc),
    Object.hashAll(matchedLedgerTxIds),
    confidenceHigh,
    templateKey,
    cancelGuideNote,
  );

  @override
  String toString() =>
      'LatentSubscriptionCandidate(key: $candidateKey, name: $displayName, amount: $amount, cycle: ${billingCycle.dbValue}, occurrences: ${occurrenceDatesUtc.length})';
}

/// Summary returned by [BillImportService.commitImport].
@immutable
final class ImportBatchResult {
  const ImportBatchResult({
    required this.batch,
    required this.insertedTransactions,
    required this.skippedByDbConflictCount,
    required this.totalExpenseByCurrency,
    required this.totalIncomeByCurrency,
    required this.latentSubscriptions,
    this.piggyBankCount = 0,
  });

  final ImportBatch batch;
  final List<LedgerTransaction> insertedTransactions;
  final int skippedByDbConflictCount;
  final Map<String, Money> totalExpenseByCurrency;
  final Map<String, Money> totalIncomeByCurrency;
  final List<LatentSubscriptionCandidate> latentSubscriptions;

  /// Number of Piggy Bank (`savings_jar_entries`) rows inserted by this batch
  /// (deposits, withdrawals, and linked spend-from-jar entries).
  final int piggyBankCount;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ImportBatchResult &&
          other.batch == batch &&
          listEquals(other.insertedTransactions, insertedTransactions) &&
          other.skippedByDbConflictCount == skippedByDbConflictCount &&
          mapEquals(other.totalExpenseByCurrency, totalExpenseByCurrency) &&
          mapEquals(other.totalIncomeByCurrency, totalIncomeByCurrency) &&
          listEquals(other.latentSubscriptions, latentSubscriptions) &&
          other.piggyBankCount == piggyBankCount;

  @override
  int get hashCode => Object.hash(
    batch,
    Object.hashAll(insertedTransactions),
    skippedByDbConflictCount,
    Object.hashAll(totalExpenseByCurrency.entries.map((e) => Object.hash(e.key, e.value))),
    Object.hashAll(totalIncomeByCurrency.entries.map((e) => Object.hash(e.key, e.value))),
    Object.hashAll(latentSubscriptions),
    piggyBankCount,
  );

  @override
  String toString() =>
      'ImportBatchResult(batch: ${batch.id}, inserted: ${insertedTransactions.length}, piggyBank: $piggyBankCount, conflicts: $skippedByDbConflictCount, latentSubs: ${latentSubscriptions.length})';
}

/// Alias for [ImportBatchResult].
typedef ImportBatchCommitResult = ImportBatchResult;

/// Summary returned by [BillImportService.undoImportBatch].
@immutable
final class UndoImportBatchResult {
  const UndoImportBatchResult({
    required this.batchId,
    required this.deletedTransactionsCount,
    this.deletedPiggyBankEntriesCount = 0,
  });

  final String batchId;
  final int deletedTransactionsCount;
  final int deletedPiggyBankEntriesCount;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UndoImportBatchResult &&
          other.batchId == batchId &&
          other.deletedTransactionsCount == deletedTransactionsCount &&
          other.deletedPiggyBankEntriesCount == deletedPiggyBankEntriesCount;

  @override
  int get hashCode =>
      Object.hash(batchId, deletedTransactionsCount, deletedPiggyBankEntriesCount);

  @override
  String toString() =>
      'UndoImportBatchResult(batchId: $batchId, deletedTx: $deletedTransactionsCount, deletedPiggy: $deletedPiggyBankEntriesCount)';
}

// -----------------------------------------------------------------------------
// Shared Abstract Domain Interfaces for Wave 2 & Wave 3
// -----------------------------------------------------------------------------

/// Deterministic rule-based classifier mapping bill rows onto the 18
/// [LedgerCategory] values while guaranteeing strict match with [type].
abstract interface class BillCategoryClassifier {
  LedgerCategory classify({
    required LedgerTransactionType type,
    String merchant = '',
    String notes = '',
    String rawCategory = '',
  });
}

/// Stateless parser for a specific bill statement format (WeChat, Alipay, Bank).
abstract interface class BillParser {
  /// Returns confidence score `0..100` (`0` = cannot parse).
  int detectConfidence(RawBillTable table);

  /// Parses [table] into raw [ParsedBillRow] items (pre-dedup).
  BillParseOutput parse(
    RawBillTable table, {
    required String defaultCurrency,
    BillCategoryClassifier? classifier,
  });
}

/// Pure Dart 3-tier deduplication engine (ZERO `double`, no DB dependency).
abstract interface class BillDeduplicator {
  /// Evaluates [incomingRows] against in-file rows, existing DB external IDs
  /// (scoped by [LedgerImportSource]), existing canonical SHA-256 fingerprints,
  /// and existing ledger transactions within the date window.
  List<ParsedBillRow> deduplicate({
    required List<ParsedBillRow> incomingRows,
    Map<LedgerImportSource, Set<String>> existingExternalTxIdsBySource =
        const <LedgerImportSource, Set<String>>{},
    Set<String> existingFingerprints = const <String>{},
    List<LedgerTransaction> existingTransactionsInWindow =
        const <LedgerTransaction>[],
  });
}

/// Pure Dart recurring subscription discovery engine (ZERO `double`).
abstract interface class LatentSubscriptionDetector {
  /// Scans [transactions] (imported + historical expenses within lookback
  /// window), excluding transactions already linked to subscriptions or
  /// matching [existingSubscriptions], and returns actionable
  /// [LatentSubscriptionCandidate]s sorted by
  /// `confidenceHigh DESC, occurrenceDatesUtc.length DESC, amount.amountMinor DESC`.
  List<LatentSubscriptionCandidate> detect({
    required Iterable<LedgerTransaction> transactions,
    required Iterable<Subscription> existingSubscriptions,
    required DateTime todayUtc,
    String localeCode = 'zh',
    int lookbackMonths = 12,
  });
}

/// End-to-end offline bill statement import service contract.
abstract interface class BillImportService {
  /// Parses raw file bytes (CSV, XLSX, or PDF), classifies categories, and runs
  /// 3-tier deduplication against existing SQLCipher ledger rows (read-only).
  Future<BillImportPreview> parseFile({
    required Uint8List bytes,
    required String filename,
    required String defaultCurrency,
    void Function(int currentPage, int totalPages)? onProgress,
  });

  /// Re-parses the same file bytes using user-specified [ManualColumnMapping]
  /// when [parseFile] returned `requiresManualMapping == true`.
  Future<BillImportPreview> parseWithManualMapping({
    required Uint8List bytes,
    required String filename,
    required ManualColumnMapping mapping,
  });

  /// Atomically inserts an [ImportBatch] row and all selected preview rows
  /// (with optional inline category overrides) into `ledger_transactions` using
  /// [BigInt] FX conversion into [baseCurrency], then runs
  /// [LatentSubscriptionDetector].
  Future<ImportBatchResult> commitImport({
    required BillImportPreview preview,
    required Set<String> selectedRowIds,
    required String baseCurrency,
    Map<String, LedgerCategory> categoryOverrides =
        const <String, LedgerCategory>{},
    DateTime? nowUtc,
  });

  /// Atomically deletes all ledger transactions belonging to [batchId] AND
  /// removes the [ImportBatch] record (1-tap full batch undo).
  /// Throws [BillImportException] with [BillImportErrorCode.batchNotFound]
  /// if missing.
  Future<UndoImportBatchResult> undoImportBatch(String batchId);

  /// Promotes a [LatentSubscriptionCandidate] into a saved [Subscription] and
  /// back-links its [LatentSubscriptionCandidate.matchedLedgerTxIds] inside
  /// one transaction.
  Future<Subscription> addLatentSubscription(
    LatentSubscriptionCandidate candidate, {
    DateTime? nowUtc,
  });

  /// Reactive history of all committed import batches ordered `createdAt DESC`.
  Stream<List<ImportBatch>> watchImportBatches();

  Future<List<ImportBatch>> getImportBatches();
}
