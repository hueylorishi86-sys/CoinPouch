import 'package:drift/drift.dart';

import 'savings_jars_table.dart';

@DataClassName('SavingsJarEntryRow')
class SavingsJarEntries extends Table {
  @override
  String get tableName => 'savings_jar_entries';

  /// Lowercase 36-char UUID v4.
  TextColumn get id => text().withLength(min: 36, max: 36)();

  /// Foreign key to `savings_jars.id` (`ON DELETE CASCADE`).
  TextColumn get jarId => text()
      .withLength(min: 36, max: 36)
      .references(
        SavingsJars,
        #id,
        onDelete: KeyAction.cascade,
        onUpdate: KeyAction.cascade,
      )();

  /// `'deposit'` | `'withdraw'` | `'spend'`.
  TextColumn get kind => text()();

  /// Strictly positive integer minor units in [currency]. NEVER double.
  IntColumn get amountMinor => integer()();

  /// ISO 4217 uppercase 3-letter currency code.
  TextColumn get currency => text().withLength(min: 3, max: 3)();

  /// UTC midnight epoch_ms of the transaction calendar date.
  IntColumn get occurredAt => integer()();

  /// Short entry title / merchant label (default `''`).
  TextColumn get title =>
      text().withLength(min: 0, max: 200).withDefault(const Constant(''))();

  /// Optional notes (default `''`).
  TextColumn get notes =>
      text().withLength(min: 0, max: 500).withDefault(const Constant(''))();

  /// Optional linked `ledger_transactions.id` when `kind == 'spend'` also logs
  /// an expense in the main ledger.
  TextColumn get linkedLedgerTxId => text().nullable()();

  /// Optional `import_batches.id` enabling 1-tap full batch undo.
  TextColumn get importBatchId => text().nullable()();

  /// Optional trimmed external transaction ID for exact import deduplication.
  TextColumn get externalTxId =>
      text().nullable().withLength(min: 1, max: 128)();

  /// Optional deterministic SHA-256 fingerprint for ID-less statement dedup.
  TextColumn get importFingerprint =>
      text().nullable().withLength(min: 16, max: 128)();

  /// UTC epoch_ms creation timestamp.
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
    "CHECK (kind IN ('deposit', 'withdraw', 'spend'))",
    'CHECK (amount_minor > 0)',
    'CHECK (length(currency) = 3)',
  ];
}
