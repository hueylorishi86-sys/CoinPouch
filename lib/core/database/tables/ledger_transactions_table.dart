import 'package:drift/drift.dart';

import '../converters/enum_converters.dart';
import 'expense_items_table.dart';
import 'import_batches_table.dart';
import 'subscriptions_table.dart';

@DataClassName('LedgerTransactionRow')
@TableIndex(
  name: 'idx_ledger_occurred_type',
  columns: {#occurredAt, #type, #createdAt},
)
@TableIndex(
  name: 'idx_ledger_category_date',
  columns: {#category, #occurredAt},
)
@TableIndex(
  name: 'idx_ledger_account_date',
  columns: {#account, #occurredAt},
)
@TableIndex(
  name: 'idx_ledger_reimbursable',
  columns: {#isReimbursable, #linkedExpenseId, #occurredAt},
)
class LedgerTransactions extends Table {
  @override
  String get tableName => 'ledger_transactions';

  /// Lowercase 36-char UUID v4.
  TextColumn get id => text().withLength(min: 36, max: 36)();

  /// `'expense'` | `'income'`.
  TextColumn get type => text().map(const LedgerTransactionTypeConverter())();

  /// One of 29 stable `snake_case` [LedgerCategory] values.
  TextColumn get category => text().map(const LedgerCategoryConverter())();

  /// Optional user/catalog sub-category tag (0..60 chars, default empty).
  TextColumn get subCategory =>
      text().withLength(min: 0, max: 60).withDefault(const Constant(''))();

  /// Strictly positive integer minor units in [currency]. NEVER double.
  IntColumn get amountMinor => integer()();

  /// ISO 4217 uppercase 3-letter code of original transaction currency.
  TextColumn get currency => text().withLength(min: 3, max: 3)();

  /// ISO 4217 uppercase 3-letter code of [convertedAmountMinor] snapshot.
  TextColumn get baseCurrency => text().withLength(min: 3, max: 3)();

  /// Fixed-point FX rate scaled by 1_000_000 (1_000_000 == 1.000000).
  /// Converts 1 unit of [currency] -> [baseCurrency].
  IntColumn get exchangeRateMicros => integer().withDefault(const Constant(1000000))();

  /// Exact integer minor units in [baseCurrency] computed via `Money.convertTo()`.
  IntColumn get convertedAmountMinor => integer()();

  /// Payment account tag (`'wechat'`|`'alipay'`|`'bank_card'`|`'credit_card'`|`'cash'`|`'other'`).
  TextColumn get account =>
      text().withDefault(const Constant('other')).map(const PaymentAccountConverter())();

  /// UTC midnight epoch_ms of the transaction calendar date.
  IntColumn get occurredAt => integer()();

  TextColumn get merchant => text().withLength(min: 0, max: 200).withDefault(const Constant(''))();

  TextColumn get notes => text().withLength(min: 0, max: 500).withDefault(const Constant(''))();

  /// True if user flagged this expense as company-reimbursable advance.
  BoolColumn get isReimbursable => boolean().withDefault(const Constant(false))();

  /// Nullable 1:1 link to claims `expense_items.id` (`ON DELETE SET NULL`).
  TextColumn get linkedExpenseId => text()
      .nullable()
      .references(
        ExpenseItems,
        #id,
        onDelete: KeyAction.setNull,
        onUpdate: KeyAction.cascade,
      )();

  /// Nullable link to `subscriptions.id` (`ON DELETE SET NULL`).
  TextColumn get linkedSubscriptionId => text()
      .nullable()
      .references(
        Subscriptions,
        #id,
        onDelete: KeyAction.setNull,
        onUpdate: KeyAction.cascade,
      )();

  /// UTC midnight epoch_ms of the exact subscription billing/trial cycle date
  /// logged by this entry. Paired with [linkedSubscriptionId] in `ux_ledger_sub_cycle`.
  IntColumn get subscriptionCycleDateUtc => integer().nullable()();

  /// Origin source (`'manual'`|`'wechat'`|`'alipay'`|`'bank'`).
  /// Nullable so v2->v3 `ALTER TABLE ADD COLUMN` leaves existing v2 rows valid
  /// (`NULL` semantically equals `LedgerImportSource.manual`).
  TextColumn get importSource => text().nullable().map(const LedgerImportSourceConverter())();

  /// Trimmed external transaction ID from WeChat (`交易单号`), Alipay (`交易订单号`),
  /// or Bank statement (`交易流水号`/`业务参考号`). Max 128 chars.
  TextColumn get externalTxId => text().nullable().withLength(min: 1, max: 128)();

  /// Nullable FK to `import_batches.id` enabling 1-tap full batch undo (`ON DELETE SET NULL`).
  TextColumn get importBatchId => text()
      .nullable()
      .references(
        ImportBatches,
        #id,
        onDelete: KeyAction.setNull,
        onUpdate: KeyAction.cascade,
      )();

  /// Deterministic lowercase 64-char SHA-256 fingerprint for idempotent dedup
  /// of bank statements lacking an external transaction ID.
  TextColumn get importFingerprint => text().nullable().withLength(min: 16, max: 128)();

  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
    "CHECK (type IN ('expense', 'income'))",
    "CHECK ((type = 'expense' AND category IN ('food', 'transport', 'shopping', 'housing', 'utilities', 'entertainment', 'health', 'education', 'travel', 'subscription', 'social', 'transfer', 'daily', 'service', 'consumption', 'telecom', 'red_packet', 'invest_expense', 'repayment', 'beauty', 'parenting', 'pets', 'other_expense')) OR (type = 'income' AND category IN ('salary', 'bonus', 'reimbursement_in', 'investment', 'side_income', 'other_income')))",
    'CHECK (amount_minor > 0)',
    'CHECK (length(currency) = 3)',
    'CHECK (length(base_currency) = 3)',
    'CHECK (exchange_rate_micros > 0)',
    'CHECK (converted_amount_minor >= 0)',
    "CHECK (account IN ('wechat', 'alipay', 'bank_card', 'credit_card', 'cash', 'other'))",
    "CHECK (is_reimbursable = 0 OR type = 'expense')",
    "CHECK (linked_expense_id IS NULL OR type = 'expense')",
    "CHECK (linked_subscription_id IS NULL OR type = 'expense')",
    'CHECK (linked_subscription_id IS NULL OR subscription_cycle_date_utc IS NOT NULL)',
    "CHECK (import_source IS NULL OR import_source IN ('manual', 'wechat', 'alipay', 'bank'))",
    'CHECK (external_tx_id IS NULL OR import_source IS NOT NULL)',
  ];
}
