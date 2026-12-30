import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/enums.dart';
import 'converters/enum_converters.dart';
import 'converters/int_list_converter.dart';
import 'daos/claims_dao.dart';
import 'daos/exchange_rates_dao.dart';
import 'daos/ledger_dao.dart';
import 'daos/piggy_bank_dao.dart';
import 'daos/reminders_dao.dart';
import 'daos/settlements_dao.dart';
import 'daos/subscriptions_dao.dart';
import 'database_opener.dart';
import 'tables/attachment_files_table.dart';
import 'tables/custom_sub_categories_table.dart';
import 'tables/exchange_rates_table.dart';
import 'tables/expense_items_table.dart';
import 'tables/import_batches_table.dart';
import 'tables/ledger_transactions_table.dart';
import 'tables/monthly_budgets_table.dart';
import 'tables/reimbursement_projects_table.dart';
import 'tables/reminder_logs_table.dart';
import 'tables/savings_jar_entries_table.dart';
import 'tables/savings_jars_table.dart';
import 'tables/settlement_payments_table.dart';
import 'tables/settlement_records_table.dart';
import 'tables/subscriptions_table.dart';

export 'database_opener.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    ReimbursementProjects,
    ExpenseItems,
    AttachmentFiles,
    Subscriptions,
    ReminderLogs,
    ExchangeRates,
    ImportBatches,
    LedgerTransactions,
    MonthlyBudgets,
    SavingsJars,
    SavingsJarEntries,
    CustomSubCategories,
    SettlementRecords,
    SettlementPayments,
  ],
  daos: [
    ClaimsDao,
    SubscriptionsDao,
    RemindersDao,
    ExchangeRatesDao,
    LedgerDao,
    PiggyBankDao,
    SettlementsDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  /// In-memory database factory sharing the exact Schema v6 `MigrationStrategy`
  /// (foreign keys, CHECK constraints, partial/unique indexes, triggers).
  factory AppDatabase.inMemory() => AppDatabase(openInMemoryQueryExecutor());

  /// Production SQLCipher v4 encrypted database factory.
  factory AppDatabase.openEncrypted({
    DatabaseHexKeyProvider? keyProvider,
    DatabasePathProvider? pathProvider,
  }) {
    return AppDatabase(
      openEncryptedQueryExecutor(
        keyProvider: keyProvider,
        pathProvider: pathProvider,
      ),
    );
  }

  /// Opens a SQLCipher v4 encrypted database at an explicit file path and key.
  factory AppDatabase.openEncryptedAtPath(
    String filePath,
    String hexKey256,
  ) {
    return AppDatabase(
      openEncryptedQueryExecutorAtPath(filePath, hexKey256),
    );
  }

  @override
  int get schemaVersion => 6;

  Future<void> _createV1CustomObjects() async {
    // 1. Partial index for O(log N) invoice-number duplicate lookup
    await customStatement('''
      CREATE INDEX IF NOT EXISTS idx_expenses_invoice_norm
      ON expense_items (invoice_number_normalized)
      WHERE invoice_number_normalized IS NOT NULL;
    ''');

    // 2. Idempotent deduplication unique index for scheduled reminders
    await customStatement('''
      CREATE UNIQUE INDEX IF NOT EXISTS ux_reminder_dedup
      ON reminder_logs (
        target_type, target_id, reminder_kind, cycle_anchor_at, offset_days
      );
    ''');

    // 3. Polymorphic orphan cleanup triggers for reminder_logs
    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trg_delete_project_reminders
      AFTER DELETE ON reimbursement_projects
      BEGIN
        DELETE FROM reminder_logs
        WHERE target_type = 'project' AND target_id = OLD.id;
      END;
    ''');

    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trg_delete_subscription_reminders
      AFTER DELETE ON subscriptions
      BEGIN
        DELETE FROM reminder_logs
        WHERE target_type = 'subscription' AND target_id = OLD.id;
      END;
    ''');
  }

  Future<void> _createV2CustomIndexes() async {
    // 1. Cycle-level idempotency guard preventing duplicate subscription charges
    await customStatement('''
      CREATE UNIQUE INDEX IF NOT EXISTS ux_ledger_sub_cycle
      ON ledger_transactions (linked_subscription_id, subscription_cycle_date_utc)
      WHERE linked_subscription_id IS NOT NULL
        AND subscription_cycle_date_utc IS NOT NULL;
    ''');

    // 2. 1:1 guard & fast reverse lookup for Ledger <-> Claim Expense linking
    await customStatement('''
      CREATE UNIQUE INDEX IF NOT EXISTS ux_ledger_linked_expense
      ON ledger_transactions (linked_expense_id)
      WHERE linked_expense_id IS NOT NULL;
    ''');

    // 3. Fast reactive billing history lookup for SubscriptionDetailScreen
    await customStatement('''
      CREATE INDEX IF NOT EXISTS idx_ledger_linked_sub
      ON ledger_transactions (linked_subscription_id, occurred_at DESC)
      WHERE linked_subscription_id IS NOT NULL;
    ''');
  }

  Future<void> _createV3CustomIndexes() async {
    // 1. Source-scoped exact external transaction ID deduplication guard
    await customStatement('''
      CREATE UNIQUE INDEX IF NOT EXISTS ux_ledger_ext_tx
      ON ledger_transactions (import_source, external_tx_id)
      WHERE external_tx_id IS NOT NULL;
    ''');

    // 2. O(log N) lookup & batch deletion for 1-tap full batch undo
    await customStatement('''
      CREATE INDEX IF NOT EXISTS idx_ledger_import_batch
      ON ledger_transactions (import_batch_id)
      WHERE import_batch_id IS NOT NULL;
    ''');

    // 3. O(log N) canonical SHA-256 fingerprint lookup for ID-less bank CSVs
    await customStatement('''
      CREATE INDEX IF NOT EXISTS idx_ledger_import_fp
      ON ledger_transactions (import_fingerprint)
      WHERE import_fingerprint IS NOT NULL;
    ''');
  }

  Future<void> _createV4CustomIndexes() async {
    // 1. O(log N) jar timeline lookup ordered by calendar date
    await customStatement('''
      CREATE INDEX IF NOT EXISTS idx_jar_entries_jar_date
      ON savings_jar_entries (jar_id, occurred_at);
    ''');

    // 2. O(log N) lookup & batch deletion for 1-tap full batch undo
    await customStatement('''
      CREATE INDEX IF NOT EXISTS idx_jar_entries_batch
      ON savings_jar_entries (import_batch_id)
      WHERE import_batch_id IS NOT NULL;
    ''');

    // 3. Exact external transaction ID deduplication guard for jar entries
    await customStatement('''
      CREATE UNIQUE INDEX IF NOT EXISTS ux_jar_entries_ext_tx
      ON savings_jar_entries (external_tx_id)
      WHERE external_tx_id IS NOT NULL;
    ''');

    // 4. O(log N) canonical SHA-256 fingerprint lookup for ID-less statements
    await customStatement('''
      CREATE INDEX IF NOT EXISTS idx_jar_entries_fp
      ON savings_jar_entries (import_fingerprint)
      WHERE import_fingerprint IS NOT NULL;
    ''');
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
      await _createV1CustomObjects();
      await _createV2CustomIndexes();
      await _createV3CustomIndexes();
      await _createV4CustomIndexes();
    },
    onUpgrade: (Migrator m, int from, int to) async {
      if (from < 2) {
        await m.createTable(ledgerTransactions);
        await m.createTable(monthlyBudgets);
        await m.createIndex(idxLedgerOccurredType);
        await m.createIndex(idxLedgerCategoryDate);
        await m.createIndex(idxLedgerAccountDate);
        await m.createIndex(idxLedgerReimbursable);
        await m.createIndex(idxBudgetsYearMonth);
        await _createV2CustomIndexes();
      }
      if (from < 3) {
        // Parent table MUST exist before adding nullable FK column on ledger_transactions.
        await m.createTable(importBatches);
        await m.createIndex(idxImportBatchesCreated);
        if (from >= 2) {
          // Only alter ledger_transactions if it was created under v2
          // (from < 2 already created the v3+ table definition with all 4 columns).
          await m.addColumn(ledgerTransactions, ledgerTransactions.importSource);
          await m.addColumn(ledgerTransactions, ledgerTransactions.externalTxId);
          await m.addColumn(ledgerTransactions, ledgerTransactions.importBatchId);
          await m.addColumn(ledgerTransactions, ledgerTransactions.importFingerprint);
        }
        await _createV3CustomIndexes();
      }
      if (from < 4) {
        await m.createTable(savingsJars);
        await m.createTable(savingsJarEntries);
        await _createV4CustomIndexes();
      }
      if (from < 5) {
        await m.createTable(customSubCategories);
        await m.createIndex(uxCustomSubCatName);
        await m.createTable(settlementRecords);
        await m.createIndex(idxSettlementsStatusKindDate);
        if (from >= 2) {
          // Rebuild ledger_transactions to add `sub_category` AND widen the
          // category CHECK constraint to include all 11 new v3 expense categories.
          // Disable foreign_keys during table swap so savings_jar_entries FKs
          // remain intact, then restore both Drift @TableIndex and custom indexes.
          await customStatement('PRAGMA foreign_keys = OFF;');
          try {
            await m.alterTable(
              TableMigration(
                ledgerTransactions,
                newColumns: [ledgerTransactions.subCategory],
              ),
            );
            await customStatement('''
              CREATE INDEX IF NOT EXISTS idx_ledger_occurred_type
              ON ledger_transactions (occurred_at, type, created_at);
            ''');
            await customStatement('''
              CREATE INDEX IF NOT EXISTS idx_ledger_category_date
              ON ledger_transactions (category, occurred_at);
            ''');
            await customStatement('''
              CREATE INDEX IF NOT EXISTS idx_ledger_account_date
              ON ledger_transactions (account, occurred_at);
            ''');
            await customStatement('''
              CREATE INDEX IF NOT EXISTS idx_ledger_reimbursable
              ON ledger_transactions (is_reimbursable, linked_expense_id, occurred_at);
            ''');
            await _createV2CustomIndexes();
            await _createV3CustomIndexes();
          } finally {
            await customStatement('PRAGMA foreign_keys = ON;');
          }
        }
      }
      if (from < 6) {
        if (from >= 5) {
          // Only add column when upgrading from v5; from < 5 already created
          // settlement_records using the latest v6 definition in `if (from < 5)`.
          await m.addColumn(
            settlementRecords,
            settlementRecords.settledAmountMinor,
          );
        }
        await customStatement(
          "UPDATE settlement_records SET settled_amount_minor = amount_minor WHERE status = 'settled';",
        );
        await m.createTable(settlementPayments);
        await m.createIndex(idxSettlementPaymentsRecordDate);
      }
    },
    beforeOpen: (OpeningDetails details) async {
      await customStatement('PRAGMA foreign_keys = ON;');
      await customStatement('PRAGMA journal_mode = WAL;');
      await customStatement('PRAGMA busy_timeout = 5000;');
    },
  );
}

/// Global Riverpod provider for the encrypted local [AppDatabase].
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.openEncrypted();
  ref.onDispose(db.close);
  return db;
});
