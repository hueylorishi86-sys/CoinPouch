import 'package:drift/drift.dart';

import '../converters/enum_converters.dart';

@DataClassName('ImportBatchRow')
@TableIndex(
  name: 'idx_import_batches_created',
  columns: {#createdAt},
)
class ImportBatches extends Table {
  @override
  String get tableName => 'import_batches';

  /// Lowercase 36-char UUID v4.
  TextColumn get id => text().withLength(min: 36, max: 36)();

  /// `'wechat'` | `'alipay'` | `'bank'` (never `'manual'`).
  TextColumn get source => text().map(const LedgerImportSourceConverter())();

  /// Original uploaded filename sanitized to <= 255 chars.
  TextColumn get filename => text().withLength(min: 1, max: 255)();

  /// Number of ledger transactions inserted by this batch (>= 0).
  IntColumn get importedCount => integer()();

  /// Number of neutral/refund/closed/invalid rows skipped (>= 0).
  IntColumn get skippedCount => integer().withDefault(const Constant(0))();

  /// Number of exact or cross-source duplicate rows excluded (>= 0).
  IntColumn get duplicateCount => integer().withDefault(const Constant(0))();

  /// UTC epoch_ms when this batch was committed.
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
    "CHECK (source IN ('wechat', 'alipay', 'bank'))",
    'CHECK (imported_count >= 0)',
    'CHECK (skipped_count >= 0)',
    'CHECK (duplicate_count >= 0)',
  ];
}
