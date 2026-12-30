import 'package:flutter/foundation.dart' show immutable;

import '../../core/domain/enums.dart';
import '../../core/money/money.dart';

const Object _unset = Object();

/// Immutable single partial or full repayment/settlement entry linked to a
/// [SettlementRecord].
@immutable
final class SettlementPayment {
  const SettlementPayment({
    required this.id,
    required this.settlementId,
    required this.amount,
    required this.occurredAtUtc,
    this.notes = '',
    required this.createdAtUtc,
  });

  final String id;
  final String settlementId;
  final Money amount;
  final DateTime occurredAtUtc; // UTC midnight
  final String notes;
  final DateTime createdAtUtc;

  SettlementPayment copyWith({
    String? id,
    String? settlementId,
    Money? amount,
    DateTime? occurredAtUtc,
    String? notes,
    DateTime? createdAtUtc,
  }) {
    return SettlementPayment(
      id: id ?? this.id,
      settlementId: settlementId ?? this.settlementId,
      amount: amount ?? this.amount,
      occurredAtUtc: occurredAtUtc ?? this.occurredAtUtc,
      notes: notes ?? this.notes,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SettlementPayment &&
          other.id == id &&
          other.settlementId == settlementId &&
          other.amount == amount &&
          other.occurredAtUtc == occurredAtUtc &&
          other.notes == notes &&
          other.createdAtUtc == createdAtUtc;

  @override
  int get hashCode => Object.hash(
    id,
    settlementId,
    amount,
    occurredAtUtc,
    notes,
    createdAtUtc,
  );

  @override
  String toString() =>
      'SettlementPayment(id: $id, settlementId: $settlementId, amount: $amount, occurredAtUtc: $occurredAtUtc)';
}

/// Immutable personal reimbursement / IOU settlement record tracked outside
/// daily personal ledger spend.
@immutable
final class SettlementRecord {
  SettlementRecord({
    required this.id,
    required this.kind,
    this.status = SettlementStatus.open,
    required this.title,
    this.counterparty = '',
    required this.amount,
    Money? settledAmount,
    required this.occurredAtUtc,
    this.dueAtUtc,
    this.settledAtUtc,
    this.notes = '',
    this.linkedProjectId,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  }) : settledAmount =
           settledAmount ??
           (status == SettlementStatus.settled
               ? amount
               : Money.zero(amount.currencyCode));

  final String id;
  final SettlementKind kind;
  final SettlementStatus status;
  final String title;
  final String counterparty;
  final Money amount;
  final Money settledAmount;
  final DateTime occurredAtUtc; // UTC midnight
  final DateTime? dueAtUtc; // UTC midnight
  final DateTime? settledAtUtc; // UTC instant
  final String notes;
  final String? linkedProjectId;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;

  bool get isOpen => status == SettlementStatus.open;
  bool get isSettled => status == SettlementStatus.settled;
  bool get isReimburse => kind == SettlementKind.reimburse;
  bool get isLend => kind == SettlementKind.lend;
  bool get isBorrow => kind == SettlementKind.borrow;

  /// Pure-integer remaining amount clamped to `0..amount.amountMinor`.
  Money get remainingAmount {
    final raw = amount.amountMinor - settledAmount.amountMinor;
    final clamped = raw < 0
        ? 0
        : (raw > amount.amountMinor ? amount.amountMinor : raw);
    return Money(
      amountMinor: clamped,
      currencyCode: amount.currencyCode,
    );
  }

  /// True when the record is open and has positive settled and remaining amounts.
  bool get isPartiallySettled =>
      isOpen && settledAmount.amountMinor > 0 && remainingAmount.amountMinor > 0;

  /// Exact integer settlement progress in basis points (`0..10000`) via [BigInt].
  int get settledProgressBps {
    if (amount.amountMinor <= 0) {
      return 0;
    }
    final clampedSettled = settledAmount.amountMinor < 0
        ? 0
        : (settledAmount.amountMinor > amount.amountMinor
              ? amount.amountMinor
              : settledAmount.amountMinor);
    return ((BigInt.from(clampedSettled) * BigInt.from(10000)) ~/
            BigInt.from(amount.amountMinor))
        .toInt();
  }

  SettlementRecord copyWith({
    String? id,
    SettlementKind? kind,
    SettlementStatus? status,
    String? title,
    String? counterparty,
    Money? amount,
    Money? settledAmount,
    DateTime? occurredAtUtc,
    Object? dueAtUtc = _unset,
    Object? settledAtUtc = _unset,
    String? notes,
    Object? linkedProjectId = _unset,
    DateTime? createdAtUtc,
    DateTime? updatedAtUtc,
  }) {
    return SettlementRecord(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      status: status ?? this.status,
      title: title ?? this.title,
      counterparty: counterparty ?? this.counterparty,
      amount: amount ?? this.amount,
      settledAmount: settledAmount ?? this.settledAmount,
      occurredAtUtc: occurredAtUtc ?? this.occurredAtUtc,
      dueAtUtc: identical(dueAtUtc, _unset)
          ? this.dueAtUtc
          : dueAtUtc as DateTime?,
      settledAtUtc: identical(settledAtUtc, _unset)
          ? this.settledAtUtc
          : settledAtUtc as DateTime?,
      notes: notes ?? this.notes,
      linkedProjectId: identical(linkedProjectId, _unset)
          ? this.linkedProjectId
          : linkedProjectId as String?,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SettlementRecord &&
          other.id == id &&
          other.kind == kind &&
          other.status == status &&
          other.title == title &&
          other.counterparty == counterparty &&
          other.amount == amount &&
          other.settledAmount == settledAmount &&
          other.occurredAtUtc == occurredAtUtc &&
          other.dueAtUtc == dueAtUtc &&
          other.settledAtUtc == settledAtUtc &&
          other.notes == notes &&
          other.linkedProjectId == linkedProjectId &&
          other.createdAtUtc == createdAtUtc &&
          other.updatedAtUtc == updatedAtUtc;

  @override
  int get hashCode => Object.hash(
    id,
    kind,
    status,
    title,
    counterparty,
    amount,
    settledAmount,
    occurredAtUtc,
    dueAtUtc,
    settledAtUtc,
    notes,
    linkedProjectId,
    createdAtUtc,
    updatedAtUtc,
  );

  @override
  String toString() =>
      'SettlementRecord(id: $id, kind: ${kind.dbValue}, status: ${status.dbValue}, title: $title, amount: $amount, settledAmount: $settledAmount)';
}

/// Input payload for creating a new [SettlementRecord].
@immutable
final class SettlementDraft {
  const SettlementDraft({
    required this.kind,
    required this.title,
    this.counterparty = '',
    required this.amount,
    required this.occurredAtUtc,
    this.dueAtUtc,
    this.notes = '',
    this.linkedProjectId,
  });

  final SettlementKind kind;
  final String title;
  final String counterparty;
  final Money amount;
  final DateTime occurredAtUtc; // normalized to UTC midnight on persist
  final DateTime? dueAtUtc; // normalized to UTC midnight on persist
  final String notes;
  final String? linkedProjectId;

  SettlementDraft copyWith({
    SettlementKind? kind,
    String? title,
    String? counterparty,
    Money? amount,
    DateTime? occurredAtUtc,
    Object? dueAtUtc = _unset,
    String? notes,
    Object? linkedProjectId = _unset,
  }) {
    return SettlementDraft(
      kind: kind ?? this.kind,
      title: title ?? this.title,
      counterparty: counterparty ?? this.counterparty,
      amount: amount ?? this.amount,
      occurredAtUtc: occurredAtUtc ?? this.occurredAtUtc,
      dueAtUtc: identical(dueAtUtc, _unset)
          ? this.dueAtUtc
          : dueAtUtc as DateTime?,
      notes: notes ?? this.notes,
      linkedProjectId: identical(linkedProjectId, _unset)
          ? this.linkedProjectId
          : linkedProjectId as String?,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SettlementDraft &&
          other.kind == kind &&
          other.title == title &&
          other.counterparty == counterparty &&
          other.amount == amount &&
          other.occurredAtUtc == occurredAtUtc &&
          other.dueAtUtc == dueAtUtc &&
          other.notes == notes &&
          other.linkedProjectId == linkedProjectId;

  @override
  int get hashCode => Object.hash(
    kind,
    title,
    counterparty,
    amount,
    occurredAtUtc,
    dueAtUtc,
    notes,
    linkedProjectId,
  );
}

/// Strictly integer [Money] summary totals across settlement records.
@immutable
final class SettlementTotals {
  const SettlementTotals({
    required this.pendingReimburse,
    required this.pendingLend,
    required this.pendingBorrow,
    required this.settledTotal,
    required this.openCount,
    required this.settledCount,
    required this.openReimburseCount,
    required this.openLendCount,
    required this.openBorrowCount,
  });

  final Money pendingReimburse;
  final Money pendingLend;
  final Money pendingBorrow;
  final Money settledTotal;
  final int openCount;
  final int settledCount;
  final int openReimburseCount;
  final int openLendCount;
  final int openBorrowCount;

  /// Pure-integer total pending inflow (`pendingReimburse + pendingLend`).
  Money get pendingInflowTotal => pendingReimburse + pendingLend;

  /// Pure-integer net receivable (`pendingReimburse + pendingLend - pendingBorrow`).
  Money get netReceivable => Money(
    amountMinor:
        pendingReimburse.amountMinor +
        pendingLend.amountMinor -
        pendingBorrow.amountMinor,
    currencyCode: pendingReimburse.currencyCode,
  );

  /// Computes exact integer totals over [records] using [BigInt] accumulation
  /// (strictly zero floating-point arithmetic).
  ///
  /// - Open records contribute their [SettlementRecord.remainingAmount] to
  ///   [pendingReimburse] / [pendingLend] / [pendingBorrow].
  /// - Every record (both partially settled open records and fully settled
  ///   records) contributes its [SettlementRecord.settledAmount] to
  ///   [settledTotal].
  /// - Records in currencies matching [currencyCode] are summed directly;
  ///   records in other currencies are converted if [rateLookup] returns a
  ///   rate, otherwise skipped for those sums.
  static SettlementTotals compute(
    Iterable<SettlementRecord> records, {
    String currencyCode = 'CNY',
    ExchangeRate? Function(String fromCurrency, String toCurrency)? rateLookup,
  }) {
    final baseCode = CurrencyRegistry.of(currencyCode).code;
    var reimburseMinor = BigInt.zero;
    var lendMinor = BigInt.zero;
    var borrowMinor = BigInt.zero;
    var settledMinor = BigInt.zero;
    var openCount = 0;
    var settledCount = 0;
    var openReimburseCount = 0;
    var openLendCount = 0;
    var openBorrowCount = 0;

    for (final record in records) {
      if (record.isOpen) {
        openCount++;
        switch (record.kind) {
          case SettlementKind.reimburse:
            openReimburseCount++;
          case SettlementKind.lend:
            openLendCount++;
          case SettlementKind.borrow:
            openBorrowCount++;
        }
      } else {
        settledCount++;
      }

      final remaining = record.remainingAmount;
      final settled = record.settledAmount;
      final Money convertedRemaining;
      final Money convertedSettled;
      if (record.amount.currencyCode == baseCode) {
        convertedRemaining = remaining;
        convertedSettled = settled;
      } else {
        final rate = rateLookup?.call(record.amount.currencyCode, baseCode);
        if (rate == null) {
          continue;
        }
        convertedRemaining = remaining.convertTo(baseCode, rate);
        convertedSettled = settled.convertTo(baseCode, rate);
      }

      settledMinor += BigInt.from(convertedSettled.amountMinor);
      if (record.isOpen) {
        final remMinor = BigInt.from(convertedRemaining.amountMinor);
        switch (record.kind) {
          case SettlementKind.reimburse:
            reimburseMinor += remMinor;
          case SettlementKind.lend:
            lendMinor += remMinor;
          case SettlementKind.borrow:
            borrowMinor += remMinor;
        }
      }
    }

    return SettlementTotals(
      pendingReimburse: Money(
        amountMinor: reimburseMinor.toInt(),
        currencyCode: baseCode,
      ),
      pendingLend: Money(
        amountMinor: lendMinor.toInt(),
        currencyCode: baseCode,
      ),
      pendingBorrow: Money(
        amountMinor: borrowMinor.toInt(),
        currencyCode: baseCode,
      ),
      settledTotal: Money(
        amountMinor: settledMinor.toInt(),
        currencyCode: baseCode,
      ),
      openCount: openCount,
      settledCount: settledCount,
      openReimburseCount: openReimburseCount,
      openLendCount: openLendCount,
      openBorrowCount: openBorrowCount,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SettlementTotals &&
          other.pendingReimburse == pendingReimburse &&
          other.pendingLend == pendingLend &&
          other.pendingBorrow == pendingBorrow &&
          other.settledTotal == settledTotal &&
          other.openCount == openCount &&
          other.settledCount == settledCount &&
          other.openReimburseCount == openReimburseCount &&
          other.openLendCount == openLendCount &&
          other.openBorrowCount == openBorrowCount;

  @override
  int get hashCode => Object.hash(
    pendingReimburse,
    pendingLend,
    pendingBorrow,
    settledTotal,
    openCount,
    settledCount,
    openReimburseCount,
    openLendCount,
    openBorrowCount,
  );

  @override
  String toString() =>
      'SettlementTotals(reimburse: $pendingReimburse, lend: $pendingLend, borrow: $pendingBorrow, settled: $settledTotal)';
}
