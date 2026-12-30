import 'package:drift/drift.dart';

import '../converters/enum_converters.dart';
import 'expense_items_table.dart';

@DataClassName('AttachmentFileRow')
@TableIndex(
  name: 'idx_attachments_expense_sort',
  columns: {#expenseId, #sortOrder, #createdAt},
)
@TableIndex(name: 'idx_attachments_sha256', columns: {#sha256Hash})
class AttachmentFiles extends Table {
  @override
  String get tableName => 'attachment_files';

  TextColumn get id => text().withLength(min: 36, max: 36)();

  TextColumn get expenseId => text().references(
    ExpenseItems,
    #id,
    onDelete: KeyAction.cascade,
    onUpdate: KeyAction.cascade,
  )();

  TextColumn get fileType => text().map(const AttachmentFileTypeConverter())();

  TextColumn get mimeType => text().withLength(min: 3, max: 100)();

  /// Relative path under private encrypted vault root.
  TextColumn get localRelPath => text().withLength(min: 1, max: 512)();

  TextColumn get originalFilename => text().withDefault(const Constant(''))();

  /// 64-char lowercase hex SHA-256 digest for exact binary duplicate detection.
  TextColumn get sha256Hash => text().withLength(min: 64, max: 64)();

  IntColumn get fileSizeBytes => integer()();

  /// 1 for image; actual page count for PDF.
  IntColumn get pageCount => integer().withDefault(const Constant(1))();

  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
    "CHECK (file_type IN ('image', 'pdf'))",
    'CHECK (file_size_bytes > 0)',
    'CHECK (page_count >= 1)',
    'CHECK (length(sha256_hash) = 64)',
  ];
}
