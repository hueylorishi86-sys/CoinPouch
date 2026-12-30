import 'package:drift/drift.dart';

import '../converters/enum_converters.dart';
import 'reimbursement_projects_table.dart';

@DataClassName('ExpenseItemRow')
@TableIndex(
  name: 'idx_expenses_project_date',
  columns: {#projectId, #incurredAt, #createdAt},
)
@TableIndex(
  name: 'idx_expenses_dup_fingerprint',
  columns: {#incurredAt, #amountMinor, #currency},
)
class ExpenseItems extends Table {
  @override
  String get tableName => 'expense_items';

  TextColumn get id => text().withLength(min: 36, max: 36)();

  TextColumn get projectId => text().references(
    ReimbursementProjects,
    #id,
    onDelete: KeyAction.restrict,
    onUpdate: KeyAction.cascade,
  )();

  /// Strictly integer minor units (> 0) in [currency]. NEVER double.
  IntColumn get amountMinor => integer()();

  /// ISO 4217 uppercase 3-letter code.
  TextColumn get currency => text().withLength(min: 3, max: 3)();

  /// Fixed-point exchange rate scaled by 1_000_000 (1_000_000 == 1.000000).
  /// Converts 1 unit of [currency] -> project.baseCurrency.
  IntColumn get exchangeRateMicros => integer().withDefault(const Constant(1000000))();

  /// Exact pre-computed integer minor units in parent project.baseCurrency.
  IntColumn get convertedAmountMinor => integer()();

  /// UTC midnight epoch_ms of the receipt/expense calendar date.
  IntColumn get incurredAt => integer()();

  TextColumn get merchant => text().withLength(min: 0, max: 200).withDefault(const Constant(''))();

  /// Normalized merchant name for fast probable-duplicate matching.
  TextColumn get merchantNormalized => text().withDefault(const Constant(''))();

  TextColumn get category =>
      text().withDefault(const Constant('other')).map(const ExpenseCategoryConverter())();

  /// Raw trimmed invoice number (e.g. 20-digit CN e-invoice or 8-digit VAT no.).
  TextColumn get invoiceNumber => text().nullable()();

  /// Optional 10- or 12-digit legacy Chinese VAT invoice code.
  TextColumn get invoiceCode => text().nullable()();

  /// Uppercase alphanumeric-only invoice number for partial index lookup.
  TextColumn get invoiceNumberNormalized => text().nullable()();

  TextColumn get ocrRawText => text().nullable()();

  BoolColumn get ocrVerified => boolean().withDefault(const Constant(false))();

  /// True if user explicitly acknowledged and kept a suspected duplicate.
  BoolColumn get duplicateWarningDismissed => boolean().withDefault(const Constant(false))();

  TextColumn get notes => text().withDefault(const Constant(''))();

  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
    'CHECK (amount_minor > 0)',
    'CHECK (exchange_rate_micros > 0)',
    'CHECK (converted_amount_minor >= 0)',
    'CHECK (length(currency) = 3)',
    "CHECK (category IN ('transport', 'meal', 'lodging', 'office', 'telecom', 'other'))",
  ];
}
