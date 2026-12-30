import 'package:drift/drift.dart';

import 'settlement_records_table.dart';

/// Individual partial or full repayment/settlement entries linked to a
/// [SettlementRecords] row.
@DataClassName('SettlementPaymentRow')
@TableIndex(
  name: 'idx_settlement_payments_record_date',
  columns: {#settlementId, #occurredAt},
)
class SettlementPayments extends Table {
  @override
  String get tableName => 'settlement_payments';

  /// Lowercase 36-char UUID v4.
  TextColumn get id => text().withLength(min: 36, max: 36)();

  /// Parent `settlement_records.id` (`ON DELETE CASCADE`).
  TextColumn get settlementId => text().references(
    SettlementRecords,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();

  /// Strictly positive integer minor units in the parent record's currency.
  /// NEVER double.
  IntColumn get amountMinor => integer()();

  /// UTC midnight epoch_ms of the calendar date this payment occurred.
  IntColumn get occurredAt => integer()();

  /// Optional free-form notes (0..300 chars).
  TextColumn get notes =>
      text().withLength(min: 0, max: 300).withDefault(const Constant(''))();

  /// UTC epoch_ms creation timestamp.
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
    'CHECK (amount_minor > 0)',
  ];
}
