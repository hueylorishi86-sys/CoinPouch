import '../../core/domain/enums.dart';
import '../../core/money/money.dart';
import 'settlement_models.dart';

/// Offline-first repository contract for personal reimbursements and IOUs.
abstract interface class SettlementRepository {
  Stream<List<SettlementRecord>> watchAll();

  Stream<List<SettlementRecord>> watchFiltered({
    SettlementStatus? status,
    SettlementKind? kind,
  });

  Future<List<SettlementRecord>> getAll();

  Future<SettlementRecord?> getById(String id);

  Stream<SettlementRecord?> watchById(String id);

  Stream<List<SettlementPayment>> watchPayments(String settlementId);

  Future<List<SettlementPayment>> getPayments(String settlementId);

  Future<SettlementRecord> add(
    SettlementDraft draft, {
    String? id,
    DateTime? nowUtc,
  });

  Future<SettlementRecord> update(
    SettlementRecord record, {
    DateTime? nowUtc,
  });

  Future<SettlementRecord> recordPayment({
    required String settlementId,
    required Money amount,
    DateTime? occurredAtUtc,
    String notes = '',
    DateTime? nowUtc,
  });

  Future<SettlementRecord> deletePayment(
    String paymentId, {
    DateTime? nowUtc,
  });

  Future<SettlementRecord> setSettledAmount({
    required String settlementId,
    required Money settledAmount,
    String notes = '',
    DateTime? nowUtc,
  });

  Future<SettlementRecord> markSettled(
    String id, {
    DateTime? settledAtUtc,
    DateTime? nowUtc,
  });

  Future<SettlementRecord> reopen(
    String id, {
    DateTime? nowUtc,
  });

  Future<void> delete(String id);
}
