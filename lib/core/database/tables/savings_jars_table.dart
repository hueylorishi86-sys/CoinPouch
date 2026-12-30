import 'package:drift/drift.dart';

@DataClassName('SavingsJarRow')
class SavingsJars extends Table {
  @override
  String get tableName => 'savings_jars';

  /// Lowercase 36-char UUID v4.
  TextColumn get id => text().withLength(min: 36, max: 36)();

  /// User-facing jar name (1..80 chars).
  TextColumn get name => text().withLength(min: 1, max: 80)();

  /// Semantic icon key (default `'piggy'`).
  TextColumn get iconKey =>
      text().withLength(min: 1, max: 40).withDefault(const Constant('piggy'))();

  /// Semantic color key (default `'emerald'`).
  TextColumn get colorKey =>
      text().withLength(min: 1, max: 40).withDefault(const Constant('emerald'))();

  /// Optional savings goal in integer minor units (>= 0). NEVER double.
  IntColumn get targetAmountMinor => integer().nullable()();

  /// ISO 4217 uppercase 3-letter currency code (default `'CNY'`).
  TextColumn get currency =>
      text().withLength(min: 3, max: 3).withDefault(const Constant('CNY'))();

  /// Whether this jar is archived (default `false`).
  BoolColumn get archived => boolean().withDefault(const Constant(false))();

  /// Ascending display sort order (default `0`).
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  /// UTC epoch_ms creation timestamp.
  IntColumn get createdAt => integer()();

  /// UTC epoch_ms last update timestamp.
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
    'CHECK (length(trim(name)) >= 1 AND length(name) <= 80)',
    'CHECK (target_amount_minor IS NULL OR target_amount_minor >= 0)',
    'CHECK (length(currency) = 3)',
  ];
}
