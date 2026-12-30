import 'package:drift/drift.dart';

import '../../domain/enums.dart';
import '../app_database.dart';
import '../tables/settlement_payments_table.dart';
import '../tables/settlement_records_table.dart';

part 'settlements_dao.g.dart';

@DriftAccessor(
  tables: [
    SettlementRecords,
    SettlementPayments,
  ],
)
class SettlementsDao extends DatabaseAccessor<AppDatabase>
    with _$SettlementsDaoMixin {
  SettlementsDao(super.db);

  /// Watches all settlement records ordered newest first (`occurredAt DESC, createdAt DESC`).
  Stream<List<SettlementRecordRow>> watchAll() {
    return (select(settlementRecords)..orderBy([
          (t) => OrderingTerm.desc(t.occurredAt),
          (t) => OrderingTerm.desc(t.createdAt),
        ]))
        .watch();
  }

  /// Watches settlement records optionally filtered by [status] and/or [kind],
  /// hitting `idx_settlements_status_kind_date`.
  Stream<List<SettlementRecordRow>> watchFiltered({
    SettlementStatus? status,
    SettlementKind? kind,
  }) {
    final query = select(settlementRecords)
      ..orderBy([
        (t) => OrderingTerm.desc(t.occurredAt),
        (t) => OrderingTerm.desc(t.createdAt),
      ]);
    if (status != null && kind != null) {
      query.where(
        (t) => t.status.equalsValue(status) & t.kind.equalsValue(kind),
      );
    } else if (status != null) {
      query.where((t) => t.status.equalsValue(status));
    } else if (kind != null) {
      query.where((t) => t.kind.equalsValue(kind));
    }
    return query.watch();
  }

  Future<List<SettlementRecordRow>> getAll() {
    return (select(settlementRecords)..orderBy([
          (t) => OrderingTerm.desc(t.occurredAt),
          (t) => OrderingTerm.desc(t.createdAt),
        ]))
        .get();
  }

  Stream<SettlementRecordRow?> watchById(String id) {
    return (select(settlementRecords)..where((t) => t.id.equals(id)))
        .watchSingleOrNull();
  }

  Future<SettlementRecordRow?> getById(String id) {
    return (select(settlementRecords)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Future<void> insertRecord(SettlementRecordsCompanion entry) =>
      into(settlementRecords).insert(entry);

  Future<int> updateRecordById(
    String id,
    SettlementRecordsCompanion companion,
  ) {
    return (update(settlementRecords)..where((t) => t.id.equals(id)))
        .write(companion);
  }

  Future<int> markSettled(
    String id, {
    required int settledAtMs,
    required int updatedAtMs,
  }) {
    return (update(settlementRecords)..where((t) => t.id.equals(id))).write(
      SettlementRecordsCompanion(
        status: const Value(SettlementStatus.settled),
        settledAt: Value(settledAtMs),
        updatedAt: Value(updatedAtMs),
      ),
    );
  }

  Future<int> reopen(
    String id, {
    required int updatedAtMs,
  }) {
    return (update(settlementRecords)..where((t) => t.id.equals(id))).write(
      SettlementRecordsCompanion(
        status: const Value(SettlementStatus.open),
        settledAt: const Value(null),
        updatedAt: Value(updatedAtMs),
      ),
    );
  }

  Future<int> deleteRecordById(String id) =>
      (delete(settlementRecords)..where((t) => t.id.equals(id))).go();

  Future<int> updateSettlementProgress({
    required String id,
    required int settledAmountMinor,
    required SettlementStatus status,
    required int? settledAtMs,
    required int updatedAtMs,
  }) {
    return (update(settlementRecords)..where((t) => t.id.equals(id))).write(
      SettlementRecordsCompanion(
        settledAmountMinor: Value(settledAmountMinor),
        status: Value(status),
        settledAt: Value(settledAtMs),
        updatedAt: Value(updatedAtMs),
      ),
    );
  }

  /// Watches repayment entries for [settlementId] ordered newest first.
  Stream<List<SettlementPaymentRow>> watchPayments(String settlementId) {
    return (select(settlementPayments)
          ..where((t) => t.settlementId.equals(settlementId))
          ..orderBy([
            (t) => OrderingTerm.desc(t.occurredAt),
            (t) => OrderingTerm.desc(t.createdAt),
          ]))
        .watch();
  }

  /// Returns repayment entries for [settlementId] ordered newest first.
  Future<List<SettlementPaymentRow>> getPayments(String settlementId) {
    return (select(settlementPayments)
          ..where((t) => t.settlementId.equals(settlementId))
          ..orderBy([
            (t) => OrderingTerm.desc(t.occurredAt),
            (t) => OrderingTerm.desc(t.createdAt),
          ]))
        .get();
  }

  Future<SettlementPaymentRow?> getPaymentById(String paymentId) {
    return (select(settlementPayments)..where((t) => t.id.equals(paymentId)))
        .getSingleOrNull();
  }

  Future<void> insertPayment(SettlementPaymentsCompanion entry) =>
      into(settlementPayments).insert(entry);

  Future<int> updatePaymentAmount(String paymentId, int amountMinor) {
    return (update(settlementPayments)..where((t) => t.id.equals(paymentId)))
        .write(
          SettlementPaymentsCompanion(
            amountMinor: Value(amountMinor),
          ),
        );
  }

  Future<int> deletePaymentById(String paymentId) =>
      (delete(settlementPayments)..where((t) => t.id.equals(paymentId))).go();

  Future<int> deletePaymentsBySettlementId(String settlementId) =>
      (delete(settlementPayments)
            ..where((t) => t.settlementId.equals(settlementId)))
          .go();

  Future<List<SettlementPaymentRow>> getAllPayments() {
    return (select(settlementPayments)..orderBy([
          (t) => OrderingTerm.desc(t.occurredAt),
          (t) => OrderingTerm.desc(t.createdAt),
        ]))
        .get();
  }
}
