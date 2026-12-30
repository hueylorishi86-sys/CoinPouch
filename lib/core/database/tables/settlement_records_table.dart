import 'package:drift/drift.dart';

import '../converters/enum_converters.dart';
import 'reimbursement_projects_table.dart';

/// Lightweight personal reimbursement, lent-out, and borrowed IOU records
/// tracked separately from daily personal ledger spend.
@DataClassName('SettlementRecordRow')
@TableIndex(
  name: 'idx_settlements_status_kind_date',
  columns: {#status, #kind, #occurredAt},
)
class SettlementRecords extends Table {
  @override
  String get tableName => 'settlement_records';

  /// Lowercase 36-char UUID v4.
  TextColumn get id => text().withLength(min: 36, max: 36)();

  /// `'reimburse'` | `'lend'` | `'borrow'`.
  TextColumn get kind => text().map(const SettlementKindConverter())();

  /// `'open'` | `'settled'`.
  TextColumn get status =>
      text().withDefault(const Constant('open')).map(const SettlementStatusConverter())();

  /// Short purpose/title (1..120 chars).
  TextColumn get title => text().withLength(min: 1, max: 120)();

  /// Optional person or organization name (0..80 chars).
  TextColumn get counterparty =>
      text().withLength(min: 0, max: 80).withDefault(const Constant(''))();

  /// Strictly positive integer minor units in [currency]. NEVER double.
  IntColumn get amountMinor => integer()();

  /// Cumulative integer minor units already settled/repaid (`0..amountMinor`).
  /// NEVER double.
  IntColumn get settledAmountMinor =>
      integer().withDefault(const Constant(0))();

  /// ISO 4217 uppercase 3-letter currency code.
  TextColumn get currency => text().withLength(min: 3, max: 3)();

  /// UTC midnight epoch_ms of the calendar date this record occurred.
  IntColumn get occurredAt => integer()();

  /// Optional UTC midnight epoch_ms due date.
  IntColumn get dueAt => integer().nullable()();

  /// Optional UTC instant epoch_ms when marked settled.
  IntColumn get settledAt => integer().nullable()();

  /// Optional free-form notes (0..500 chars).
  TextColumn get notes =>
      text().withLength(min: 0, max: 500).withDefault(const Constant(''))();

  /// Optional FK to `reimbursement_projects.id` (`ON DELETE SET NULL`).
  TextColumn get linkedProjectId => text()
      .nullable()
      .references(
        ReimbursementProjects,
        #id,
        onDelete: KeyAction.setNull,
        onUpdate: KeyAction.cascade,
      )();

  /// UTC epoch_ms creation timestamp.
  IntColumn get createdAt => integer()();

  /// UTC epoch_ms last update timestamp.
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
    'CHECK (amount_minor > 0)',
    'CHECK (settled_amount_minor >= 0 AND settled_amount_minor <= amount_minor)',
    'CHECK (length(currency) = 3)',
    "CHECK (kind IN ('reimburse', 'lend', 'borrow'))",
    "CHECK (status IN ('open', 'settled'))",
    'CHECK (length(trim(title)) >= 1 AND length(title) <= 120)',
  ];
}
