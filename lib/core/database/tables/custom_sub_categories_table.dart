import 'package:drift/drift.dart';

import '../converters/enum_converters.dart';

/// User-defined sub-categories scoped to a major [LedgerCategory].
@DataClassName('CustomSubCategoryRow')
@TableIndex(
  name: 'ux_custom_sub_cat_name',
  columns: {#category, #name},
  unique: true,
)
class CustomSubCategories extends Table {
  @override
  String get tableName => 'custom_sub_categories';

  /// Lowercase 36-char UUID v4.
  TextColumn get id => text().withLength(min: 36, max: 36)();

  /// Parent [LedgerCategory] persisted as stable `snake_case` dbValue.
  TextColumn get category => text().map(const LedgerCategoryConverter())();

  /// Trimmed custom sub-category display label (1..40 chars).
  TextColumn get name => text().withLength(min: 1, max: 40)();

  /// Ascending display sort order (default `0`).
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  /// UTC epoch_ms creation timestamp.
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
    'CHECK (length(trim(name)) >= 1 AND length(name) <= 40)',
  ];
}
