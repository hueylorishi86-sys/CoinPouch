import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/app_database.dart';
import '../../core/domain/domain.dart';
import '../../core/money/money.dart';
import 'settlement_models.dart';
import 'settlement_repository.dart';

/// Maps a Drift [SettlementRecordRow] into an immutable domain [SettlementRecord].
SettlementRecord mapSettlementRecordRow(SettlementRecordRow row) {
  return SettlementRecord(
    id: row.id,
    kind: row.kind,
    status: row.status,
    title: row.title,
    counterparty: row.counterparty,
    amount: Money(
      amountMinor: row.amountMinor,
      currencyCode: row.currency,
    ),
    settledAmount: Money(
      amountMinor: row.settledAmountMinor,
      currencyCode: row.currency,
    ),
    occurredAtUtc: DateTime.fromMillisecondsSinceEpoch(
      row.occurredAt,
      isUtc: true,
    ),
    dueAtUtc: row.dueAt == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(row.dueAt!, isUtc: true),
    settledAtUtc: row.settledAt == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(row.settledAt!, isUtc: true),
    notes: row.notes,
    linkedProjectId: row.linkedProjectId,
    createdAtUtc: DateTime.fromMillisecondsSinceEpoch(
      row.createdAt,
      isUtc: true,
    ),
    updatedAtUtc: DateTime.fromMillisecondsSinceEpoch(
      row.updatedAt,
      isUtc: true,
    ),
  );
}

/// Maps a Drift [SettlementPaymentRow] into an immutable domain [SettlementPayment].
SettlementPayment mapSettlementPaymentRow(
  SettlementPaymentRow row, {
  required String currencyCode,
}) {
  return SettlementPayment(
    id: row.id,
    settlementId: row.settlementId,
    amount: Money(
      amountMinor: row.amountMinor,
      currencyCode: currencyCode,
    ),
    occurredAtUtc: DateTime.fromMillisecondsSinceEpoch(
      row.occurredAt,
      isUtc: true,
    ),
    notes: row.notes,
    createdAtUtc: DateTime.fromMillisecondsSinceEpoch(
      row.createdAt,
      isUtc: true,
    ),
  );
}

/// Drift/SQLite-backed offline-first implementation of [SettlementRepository].
final class DriftSettlementRepository implements SettlementRepository {
  DriftSettlementRepository({
    required AppDatabase db,
    DateTime Function()? clockUtc,
    Uuid? uuid,
  }) : this._(
         db,
         clockUtc ?? _defaultClockUtc,
         uuid ?? const Uuid(),
       );

  DriftSettlementRepository._(
    this._db,
    this._clockUtc,
    this._uuid,
  );

  final AppDatabase _db;
  final DateTime Function() _clockUtc;
  final Uuid _uuid;

  static const int _maxTitleLength = 120;
  static const int _maxCounterpartyLength = 80;
  static const int _maxNotesLength = 500;
  static const int _maxPaymentNotesLength = 300;

  static DateTime _defaultClockUtc() => DateTime.now().toUtc();

  @override
  Stream<List<SettlementRecord>> watchAll() {
    return _db.settlementsDao.watchAll().map(
      (rows) =>
          List<SettlementRecord>.unmodifiable(rows.map(mapSettlementRecordRow)),
    );
  }

  @override
  Stream<List<SettlementRecord>> watchFiltered({
    SettlementStatus? status,
    SettlementKind? kind,
  }) {
    return _db.settlementsDao
        .watchFiltered(status: status, kind: kind)
        .map(
          (rows) => List<SettlementRecord>.unmodifiable(
            rows.map(mapSettlementRecordRow),
          ),
        );
  }

  @override
  Future<List<SettlementRecord>> getAll() async {
    final rows = await _db.settlementsDao.getAll();
    return List<SettlementRecord>.unmodifiable(
      rows.map(mapSettlementRecordRow),
    );
  }

  @override
  Future<SettlementRecord?> getById(String id) async {
    final row = await _db.settlementsDao.getById(id);
    return row == null ? null : mapSettlementRecordRow(row);
  }

  @override
  Stream<SettlementRecord?> watchById(String id) {
    return _db.settlementsDao
        .watchById(id)
        .map((row) => row == null ? null : mapSettlementRecordRow(row));
  }

  @override
  Stream<List<SettlementPayment>> watchPayments(String settlementId) {
    return _db.settlementsDao.watchPayments(settlementId).asyncMap((rows) async {
      if (rows.isEmpty) {
        return const <SettlementPayment>[];
      }
      final parent = await _db.settlementsDao.getById(settlementId);
      final currencyCode = parent?.currency ?? 'CNY';
      return List<SettlementPayment>.unmodifiable(
        rows.map(
          (row) => mapSettlementPaymentRow(row, currencyCode: currencyCode),
        ),
      );
    });
  }

  @override
  Future<List<SettlementPayment>> getPayments(String settlementId) async {
    final parent = await _db.settlementsDao.getById(settlementId);
    final rows = await _db.settlementsDao.getPayments(settlementId);
    if (rows.isEmpty) {
      return const <SettlementPayment>[];
    }
    final currencyCode = parent?.currency ?? 'CNY';
    return List<SettlementPayment>.unmodifiable(
      rows.map(
        (row) => mapSettlementPaymentRow(row, currencyCode: currencyCode),
      ),
    );
  }

  @override
  Future<SettlementRecord> add(
    SettlementDraft draft, {
    String? id,
    DateTime? nowUtc,
  }) async {
    final validated = _validateFields(
      title: draft.title,
      counterparty: draft.counterparty,
      amount: draft.amount,
      notes: draft.notes,
    );

    final recordId = (id ?? _uuid.v4()).toLowerCase();
    final nowMs = (nowUtc ?? _clockUtc()).toUtc().millisecondsSinceEpoch;
    final occurredMs = toUtcCalendarDate(
      draft.occurredAtUtc,
    ).millisecondsSinceEpoch;
    final dueMs = draft.dueAtUtc == null
        ? null
        : toUtcCalendarDate(draft.dueAtUtc!).millisecondsSinceEpoch;

    await _db.settlementsDao.insertRecord(
      SettlementRecordsCompanion.insert(
        id: recordId,
        kind: draft.kind,
        status: const Value(SettlementStatus.open),
        title: validated.title,
        counterparty: Value(validated.counterparty),
        amountMinor: draft.amount.amountMinor,
        settledAmountMinor: const Value(0),
        currency: CurrencyRegistry.of(draft.amount.currencyCode).code,
        occurredAt: occurredMs,
        dueAt: Value(dueMs),
        settledAt: const Value(null),
        notes: Value(draft.notes),
        linkedProjectId: Value(draft.linkedProjectId),
        createdAt: nowMs,
        updatedAt: nowMs,
      ),
    );

    final saved = await _db.settlementsDao.getById(recordId);
    return mapSettlementRecordRow(saved!);
  }

  @override
  Future<SettlementRecord> update(
    SettlementRecord record, {
    DateTime? nowUtc,
  }) async {
    return _db.transaction(() async {
      final existing = await _db.settlementsDao.getById(record.id);
      if (existing == null) {
        throw EntityNotFoundException('SettlementRecord', record.id);
      }

      final validated = _validateFields(
        title: record.title,
        counterparty: record.counterparty,
        amount: record.amount,
        notes: record.notes,
      );

      final nowMs = (nowUtc ?? _clockUtc()).toUtc().millisecondsSinceEpoch;
      final occurredMs = toUtcCalendarDate(
        record.occurredAtUtc,
      ).millisecondsSinceEpoch;
      final dueMs = record.dueAtUtc == null
          ? null
          : toUtcCalendarDate(record.dueAtUtc!).millisecondsSinceEpoch;
      final newAmountMinor = record.amount.amountMinor;
      final clampedSettledMinor = existing.settledAmountMinor >= newAmountMinor
          ? newAmountMinor
          : (existing.settledAmountMinor < 0 ? 0 : existing.settledAmountMinor);
      final newStatus = clampedSettledMinor >= newAmountMinor
          ? SettlementStatus.settled
          : SettlementStatus.open;
      final settledMs = newStatus == SettlementStatus.settled
          ? (existing.settledAt ??
                record.settledAtUtc?.toUtc().millisecondsSinceEpoch ??
                nowMs)
          : null;

      await _db.settlementsDao.updateRecordById(
        record.id,
        SettlementRecordsCompanion(
          kind: Value(record.kind),
          status: Value(newStatus),
          title: Value(validated.title),
          counterparty: Value(validated.counterparty),
          amountMinor: Value(newAmountMinor),
          settledAmountMinor: Value(clampedSettledMinor),
          currency: Value(CurrencyRegistry.of(record.amount.currencyCode).code),
          occurredAt: Value(occurredMs),
          dueAt: Value(dueMs),
          settledAt: Value(settledMs),
          notes: Value(record.notes),
          linkedProjectId: Value(record.linkedProjectId),
          updatedAt: Value(nowMs),
        ),
      );

      final updated = await _db.settlementsDao.getById(record.id);
      return mapSettlementRecordRow(updated!);
    });
  }

  @override
  Future<SettlementRecord> recordPayment({
    required String settlementId,
    required Money amount,
    DateTime? occurredAtUtc,
    String notes = '',
    DateTime? nowUtc,
  }) async {
    return _db.transaction(() async {
      final existing = await _db.settlementsDao.getById(settlementId);
      if (existing == null) {
        throw EntityNotFoundException('SettlementRecord', settlementId);
      }

      final amountCurrency = CurrencyRegistry.of(amount.currencyCode).code;
      if (amountCurrency != existing.currency) {
        throw CurrencyMismatchException(
          expectedCurrency: existing.currency,
          actualCurrency: amountCurrency,
        );
      }
      if (!amount.isPositive) {
        throw ArgumentError.value(
          amount.amountMinor,
          'amount',
          'Payment amountMinor must be strictly positive (> 0).',
        );
      }
      if (notes.length > _maxPaymentNotesLength) {
        throw ArgumentError.value(
          notes,
          'notes',
          'Payment notes must be <= $_maxPaymentNotesLength characters.',
        );
      }

      final remainingMinor = existing.amountMinor - existing.settledAmountMinor;
      if (amount.amountMinor > remainingMinor) {
        throw ArgumentError.value(
          amount.amountMinor,
          'amount',
          'Payment amount (${amount.amountMinor}) exceeds remaining balance ($remainingMinor).',
        );
      }

      final now = (nowUtc ?? _clockUtc()).toUtc();
      final nowMs = now.millisecondsSinceEpoch;
      final occurredMs = toUtcCalendarDate(
        occurredAtUtc ?? now,
      ).millisecondsSinceEpoch;

      await _db.settlementsDao.insertPayment(
        SettlementPaymentsCompanion.insert(
          id: _uuid.v4().toLowerCase(),
          settlementId: settlementId,
          amountMinor: amount.amountMinor,
          occurredAt: occurredMs,
          notes: Value(notes.trim()),
          createdAt: nowMs,
        ),
      );

      final newSettledMinor = existing.settledAmountMinor + amount.amountMinor;
      final isFullySettled = newSettledMinor >= existing.amountMinor;
      await _db.settlementsDao.updateSettlementProgress(
        id: settlementId,
        settledAmountMinor: newSettledMinor,
        status: isFullySettled
            ? SettlementStatus.settled
            : SettlementStatus.open,
        settledAtMs: isFullySettled ? nowMs : null,
        updatedAtMs: nowMs,
      );

      final saved = await _db.settlementsDao.getById(settlementId);
      return mapSettlementRecordRow(saved!);
    });
  }

  @override
  Future<SettlementRecord> deletePayment(
    String paymentId, {
    DateTime? nowUtc,
  }) async {
    return _db.transaction(() async {
      final payment = await _db.settlementsDao.getPaymentById(paymentId);
      if (payment == null) {
        throw EntityNotFoundException('SettlementPayment', paymentId);
      }
      final existing = await _db.settlementsDao.getById(payment.settlementId);
      if (existing == null) {
        throw EntityNotFoundException('SettlementRecord', payment.settlementId);
      }

      await _db.settlementsDao.deletePaymentById(paymentId);

      final nowMs = (nowUtc ?? _clockUtc()).toUtc().millisecondsSinceEpoch;
      final rawSettled = existing.settledAmountMinor - payment.amountMinor;
      final newSettledMinor = rawSettled < 0 ? 0 : rawSettled;
      final isFullySettled = newSettledMinor >= existing.amountMinor;

      await _db.settlementsDao.updateSettlementProgress(
        id: existing.id,
        settledAmountMinor: newSettledMinor,
        status: isFullySettled
            ? SettlementStatus.settled
            : SettlementStatus.open,
        settledAtMs: isFullySettled ? (existing.settledAt ?? nowMs) : null,
        updatedAtMs: nowMs,
      );

      final saved = await _db.settlementsDao.getById(existing.id);
      return mapSettlementRecordRow(saved!);
    });
  }

  @override
  Future<SettlementRecord> setSettledAmount({
    required String settlementId,
    required Money settledAmount,
    String notes = '',
    DateTime? nowUtc,
  }) async {
    return _db.transaction(() async {
      final existing = await _db.settlementsDao.getById(settlementId);
      if (existing == null) {
        throw EntityNotFoundException('SettlementRecord', settlementId);
      }

      final amountCurrency = CurrencyRegistry.of(
        settledAmount.currencyCode,
      ).code;
      if (amountCurrency != existing.currency) {
        throw CurrencyMismatchException(
          expectedCurrency: existing.currency,
          actualCurrency: amountCurrency,
        );
      }
      if (settledAmount.amountMinor < 0 ||
          settledAmount.amountMinor > existing.amountMinor) {
        throw ArgumentError.value(
          settledAmount.amountMinor,
          'settledAmount',
          'settledAmount must be within 0..${existing.amountMinor}.',
        );
      }
      if (notes.length > _maxPaymentNotesLength) {
        throw ArgumentError.value(
          notes,
          'notes',
          'Payment notes must be <= $_maxPaymentNotesLength characters.',
        );
      }

      final now = (nowUtc ?? _clockUtc()).toUtc();
      final nowMs = now.millisecondsSinceEpoch;
      final targetMinor = settledAmount.amountMinor;
      final delta = targetMinor - existing.settledAmountMinor;

      if (delta > 0) {
        await _db.settlementsDao.insertPayment(
          SettlementPaymentsCompanion.insert(
            id: _uuid.v4().toLowerCase(),
            settlementId: settlementId,
            amountMinor: delta,
            occurredAt: toUtcCalendarDate(now).millisecondsSinceEpoch,
            notes: Value(notes.trim()),
            createdAt: nowMs,
          ),
        );
      } else if (delta < 0) {
        var toReduce = -delta;
        final payments = await _db.settlementsDao.getPayments(settlementId);
        for (final payment in payments) {
          if (toReduce <= 0) {
            break;
          }
          if (payment.amountMinor <= toReduce) {
            await _db.settlementsDao.deletePaymentById(payment.id);
            toReduce -= payment.amountMinor;
          } else {
            await _db.settlementsDao.updatePaymentAmount(
              payment.id,
              payment.amountMinor - toReduce,
            );
            toReduce = 0;
          }
        }
      }

      final isFullySettled = targetMinor >= existing.amountMinor;
      await _db.settlementsDao.updateSettlementProgress(
        id: settlementId,
        settledAmountMinor: targetMinor,
        status: isFullySettled
            ? SettlementStatus.settled
            : SettlementStatus.open,
        settledAtMs: isFullySettled ? (existing.settledAt ?? nowMs) : null,
        updatedAtMs: nowMs,
      );

      final saved = await _db.settlementsDao.getById(settlementId);
      return mapSettlementRecordRow(saved!);
    });
  }

  @override
  Future<SettlementRecord> markSettled(
    String id, {
    DateTime? settledAtUtc,
    DateTime? nowUtc,
  }) async {
    return _db.transaction(() async {
      final existing = await _db.settlementsDao.getById(id);
      if (existing == null) {
        throw EntityNotFoundException('SettlementRecord', id);
      }
      final now = (nowUtc ?? _clockUtc()).toUtc();
      final settled = (settledAtUtc ?? now).toUtc();
      final remainingMinor = existing.amountMinor - existing.settledAmountMinor;
      if (remainingMinor > 0) {
        await _db.settlementsDao.insertPayment(
          SettlementPaymentsCompanion.insert(
            id: _uuid.v4().toLowerCase(),
            settlementId: id,
            amountMinor: remainingMinor,
            occurredAt: toUtcCalendarDate(settled).millisecondsSinceEpoch,
            notes: const Value(''),
            createdAt: now.millisecondsSinceEpoch,
          ),
        );
      }
      await _db.settlementsDao.updateSettlementProgress(
        id: id,
        settledAmountMinor: existing.amountMinor,
        status: SettlementStatus.settled,
        settledAtMs: settled.millisecondsSinceEpoch,
        updatedAtMs: now.millisecondsSinceEpoch,
      );
      final saved = await _db.settlementsDao.getById(id);
      return mapSettlementRecordRow(saved!);
    });
  }

  @override
  Future<SettlementRecord> reopen(
    String id, {
    DateTime? nowUtc,
  }) async {
    return _db.transaction(() async {
      final existing = await _db.settlementsDao.getById(id);
      if (existing == null) {
        throw EntityNotFoundException('SettlementRecord', id);
      }
      final nowMs = (nowUtc ?? _clockUtc()).toUtc().millisecondsSinceEpoch;
      var newSettledMinor = existing.settledAmountMinor;
      if (existing.status == SettlementStatus.settled ||
          existing.settledAmountMinor >= existing.amountMinor) {
        final payments = await _db.settlementsDao.getPayments(id);
        if (payments.isEmpty) {
          newSettledMinor = 0;
        } else {
          final latest = payments.first;
          await _db.settlementsDao.deletePaymentById(latest.id);
          final candidate = existing.settledAmountMinor - latest.amountMinor;
          if (candidate >= existing.amountMinor || candidate < 0) {
            await _db.settlementsDao.deletePaymentsBySettlementId(id);
            newSettledMinor = 0;
          } else {
            newSettledMinor = candidate;
          }
        }
      }
      await _db.settlementsDao.updateSettlementProgress(
        id: id,
        settledAmountMinor: newSettledMinor,
        status: SettlementStatus.open,
        settledAtMs: null,
        updatedAtMs: nowMs,
      );
      final saved = await _db.settlementsDao.getById(id);
      return mapSettlementRecordRow(saved!);
    });
  }

  @override
  Future<void> delete(String id) async {
    final deletedCount = await _db.settlementsDao.deleteRecordById(id);
    if (deletedCount == 0) {
      throw EntityNotFoundException('SettlementRecord', id);
    }
  }

  ({String title, String counterparty}) _validateFields({
    required String title,
    required String counterparty,
    required Money amount,
    required String notes,
  }) {
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty || trimmedTitle.length > _maxTitleLength) {
      throw ArgumentError.value(
        title,
        'title',
        'Settlement title must be 1..$_maxTitleLength characters.',
      );
    }
    final trimmedCounterparty = counterparty.trim();
    if (trimmedCounterparty.length > _maxCounterpartyLength) {
      throw ArgumentError.value(
        counterparty,
        'counterparty',
        'Settlement counterparty must be <= $_maxCounterpartyLength characters.',
      );
    }
    if (!amount.isPositive) {
      throw ArgumentError.value(
        amount.amountMinor,
        'amount',
        'Settlement amountMinor must be strictly positive (> 0).',
      );
    }
    if (notes.length > _maxNotesLength) {
      throw ArgumentError.value(
        notes,
        'notes',
        'Settlement notes must be <= $_maxNotesLength characters.',
      );
    }
    return (title: trimmedTitle, counterparty: trimmedCounterparty);
  }
}
