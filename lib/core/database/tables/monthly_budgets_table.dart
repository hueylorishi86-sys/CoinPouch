import 'package:drift/drift.dart';

/// Persists overall (`category = '__total__'`) and optional per-category monthly
/// spending caps strictly in integer minor units.
@DataClassName('MonthlyBudgetRow')
@TableIndex(name: 'idx_budgets_year_month', columns: {#yearMonth})
class MonthlyBudgets extends Table {
  @override
  String get tableName => 'monthly_budgets';

  /// Strict `'YYYY-MM'` calendar month identifier, e.g. `'2026-12'`.
  TextColumn get yearMonth => text().withLength(min: 7, max: 7)();

  /// `'__total__'` for overall monthly budget, or one of the 12 expense
  /// `LedgerCategory.dbValue` strings for category-level caps.
  TextColumn get category => text().withDefault(const Constant('__total__'))();

  /// ISO 4217 uppercase 3-letter code.
  TextColumn get currency => text().withLength(min: 3, max: 3)();

  /// Strictly integer minor units (`>= 0`). NEVER double.
  IntColumn get budgetMinor => integer()();

  /// When true (default), company-reimbursable ledger expenses do not consume
  /// this personal budget or reduce Daily Safe-Spend allowance.
  BoolColumn get excludeReimbursable => boolean().withDefault(const Constant(true))();

  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {yearMonth, category};

  @override
  List<String> get customConstraints => const [
    "CHECK (length(year_month) = 7 AND substr(year_month, 5, 1) = '-')",
    "CHECK (category IN ('__total__', 'food', 'transport', 'shopping', 'housing', 'utilities', 'entertainment', 'health', 'education', 'travel', 'subscription', 'social', 'other_expense'))",
    'CHECK (length(currency) = 3)',
    'CHECK (budget_minor >= 0)',
  ];
}
