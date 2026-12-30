import 'package:drift/drift.dart';

import '../../domain/enums.dart';
import '../app_database.dart';
import '../tables/custom_sub_categories_table.dart';
import '../tables/import_batches_table.dart';
import '../tables/ledger_transactions_table.dart';
import '../tables/monthly_budgets_table.dart';

part 'ledger_dao.g.dart';

@DriftAccessor(
  tables: [
    LedgerTransactions,
    MonthlyBudgets,
    ImportBatches,
    CustomSubCategories,
  ],
)
class LedgerDao extends DatabaseAccessor<AppDatabase> with _$LedgerDaoMixin {
  LedgerDao(super.db);

  // ---------------------------------------------------------------------------
  // LedgerTransactions
  // ---------------------------------------------------------------------------

  Stream<List<LedgerTransactionRow>> watchTransactionsInRange(
    int startUtcMsInclusive,
    int endUtcMsExclusive,
  ) {
    return (select(ledgerTransactions)
          ..where(
            (t) =>
                t.occurredAt.isBiggerOrEqualValue(startUtcMsInclusive) &
                t.occurredAt.isSmallerThanValue(endUtcMsExclusive),
          )
          ..orderBy([
            (t) => OrderingTerm.desc(t.occurredAt),
            (t) => OrderingTerm.desc(t.createdAt),
          ]))
        .watch();
  }

  Stream<List<LedgerTransactionRow>> watchTransactionsForMonth(
    int year,
    int month,
  ) {
    final startUtcMs = DateTime.utc(year, month, 1).millisecondsSinceEpoch;
    final endUtcMs = DateTime.utc(year, month + 1, 1).millisecondsSinceEpoch;
    return watchTransactionsInRange(startUtcMs, endUtcMs);
  }

  Stream<List<LedgerTransactionRow>> watchAllTransactions() {
    return (select(ledgerTransactions)..orderBy([
          (t) => OrderingTerm.desc(t.occurredAt),
          (t) => OrderingTerm.desc(t.createdAt),
        ]))
        .watch();
  }

  Future<List<LedgerTransactionRow>> getTransactionsInRange(
    int startUtcMsInclusive,
    int endUtcMsExclusive,
  ) {
    return (select(ledgerTransactions)
          ..where(
            (t) =>
                t.occurredAt.isBiggerOrEqualValue(startUtcMsInclusive) &
                t.occurredAt.isSmallerThanValue(endUtcMsExclusive),
          )
          ..orderBy([
            (t) => OrderingTerm.desc(t.occurredAt),
            (t) => OrderingTerm.desc(t.createdAt),
          ]))
        .get();
  }

  Future<List<LedgerTransactionRow>> getTransactionsForMonth(
    int year,
    int month,
  ) {
    final startUtcMs = DateTime.utc(year, month, 1).millisecondsSinceEpoch;
    final endUtcMs = DateTime.utc(year, month + 1, 1).millisecondsSinceEpoch;
    return getTransactionsInRange(startUtcMs, endUtcMs);
  }

  Future<List<LedgerTransactionRow>> getAllTransactions() {
    return (select(ledgerTransactions)..orderBy([
          (t) => OrderingTerm.desc(t.occurredAt),
          (t) => OrderingTerm.desc(t.createdAt),
        ]))
        .get();
  }

  Stream<LedgerTransactionRow?> watchTransactionById(String id) {
    return (select(ledgerTransactions)..where((t) => t.id.equals(id))).watchSingleOrNull();
  }

  Future<LedgerTransactionRow?> getTransactionById(String id) {
    return (select(ledgerTransactions)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  /// Indexed reactive billing history hitting `idx_ledger_linked_sub`.
  Stream<List<LedgerTransactionRow>> watchBySubscriptionId(String subscriptionId) {
    return (select(ledgerTransactions)
          ..where(
            (t) => t.linkedSubscriptionId.equals(subscriptionId) & t.linkedSubscriptionId.isNotNull(),
          )
          ..orderBy([
            (t) => OrderingTerm.desc(t.occurredAt),
            (t) => OrderingTerm.desc(t.createdAt),
          ]))
        .watch();
  }

  /// Indexed cycle lookup hitting `ux_ledger_sub_cycle`.
  Future<LedgerTransactionRow?> findBySubscriptionCycle(
    String subscriptionId,
    int cycleDateUtcMs,
  ) {
    return (select(ledgerTransactions)..where(
          (t) =>
              t.linkedSubscriptionId.equals(subscriptionId) &
              t.linkedSubscriptionId.isNotNull() &
              t.subscriptionCycleDateUtc.equals(cycleDateUtcMs) &
              t.subscriptionCycleDateUtc.isNotNull(),
        ))
        .getSingleOrNull();
  }

  /// Convenience alias for [findBySubscriptionCycle].
  Future<LedgerTransactionRow?> findBySubCycle(
    String subscriptionId,
    int cycleDateUtcMs,
  ) => findBySubscriptionCycle(subscriptionId, cycleDateUtcMs);

  /// Indexed reverse lookup hitting `ux_ledger_linked_expense`.
  Future<LedgerTransactionRow?> findByLinkedExpenseId(String expenseId) {
    return (select(ledgerTransactions)..where(
          (t) => t.linkedExpenseId.equals(expenseId) & t.linkedExpenseId.isNotNull(),
        ))
        .getSingleOrNull();
  }

  /// Batch-loads `(subscriptionId, subscriptionCycleDateUtc)` keys already
  /// logged in `ledger_transactions` for O(1) due-subscription filtering.
  Future<Set<(String, int)>> getLoggedSubscriptionCycleKeys(
    Iterable<String> subscriptionIds,
  ) async {
    final ids = subscriptionIds.toSet().toList(growable: false);
    if (ids.isEmpty) {
      return <(String, int)>{};
    }

    final query = selectOnly(ledgerTransactions)
      ..addColumns([
        ledgerTransactions.linkedSubscriptionId,
        ledgerTransactions.subscriptionCycleDateUtc,
      ])
      ..where(
        ledgerTransactions.linkedSubscriptionId.isIn(ids) &
            ledgerTransactions.linkedSubscriptionId.isNotNull() &
            ledgerTransactions.subscriptionCycleDateUtc.isNotNull(),
      );

    final rows = await query.get();
    final keys = <(String, int)>{};
    for (final row in rows) {
      final subId = row.read(ledgerTransactions.linkedSubscriptionId);
      final cycleMs = row.read(ledgerTransactions.subscriptionCycleDateUtc);
      if (subId != null && cycleMs != null) {
        keys.add((subId, cycleMs));
      }
    }
    return keys;
  }

  Future<void> insertTransaction(LedgerTransactionsCompanion entry) =>
      into(ledgerTransactions).insert(entry);

  Future<int> updateTransactionById(
    String id,
    LedgerTransactionsCompanion companion,
  ) {
    return (update(ledgerTransactions)..where((t) => t.id.equals(id))).write(companion);
  }

  Future<int> deleteTransactionById(String id) =>
      (delete(ledgerTransactions)..where((t) => t.id.equals(id))).go();

  // ---------------------------------------------------------------------------
  // MonthlyBudgets
  // ---------------------------------------------------------------------------

  Stream<List<MonthlyBudgetRow>> watchBudgetsForMonth(String yearMonth) {
    return (select(monthlyBudgets)
          ..where((t) => t.yearMonth.equals(yearMonth))
          ..orderBy([(t) => OrderingTerm.asc(t.category)]))
        .watch();
  }

  Future<List<MonthlyBudgetRow>> getBudgetsForMonth(String yearMonth) {
    return (select(monthlyBudgets)
          ..where((t) => t.yearMonth.equals(yearMonth))
          ..orderBy([(t) => OrderingTerm.asc(t.category)]))
        .get();
  }

  Future<MonthlyBudgetRow?> getBudget(String yearMonth, String categoryKey) {
    return (select(monthlyBudgets)..where(
          (t) => t.yearMonth.equals(yearMonth) & t.category.equals(categoryKey),
        ))
        .getSingleOrNull();
  }

  Future<void> upsertBudget(MonthlyBudgetsCompanion entry) =>
      into(monthlyBudgets).insertOnConflictUpdate(entry);

  /// Convenience alias for [upsertBudget].
  Future<void> upsertMonthlyBudget(MonthlyBudgetsCompanion entry) => upsertBudget(entry);

  Future<int> deleteBudget(String yearMonth, String categoryKey) {
    return (delete(monthlyBudgets)..where(
          (t) => t.yearMonth.equals(yearMonth) & t.category.equals(categoryKey),
        ))
        .go();
  }

  // ---------------------------------------------------------------------------
  // ImportBatches & Bill Import Deduplication / Batch Undo
  // ---------------------------------------------------------------------------

  /// Watches all committed import batches ordered newest first (`createdAt DESC`).
  Stream<List<ImportBatchRow>> watchAllImportBatches() {
    return (select(importBatches)..orderBy([
          (t) => OrderingTerm.desc(t.createdAt),
          (t) => OrderingTerm.desc(t.id),
        ]))
        .watch();
  }

  /// Convenience alias for [watchAllImportBatches].
  Stream<List<ImportBatchRow>> watchImportBatches() => watchAllImportBatches();

  /// Fetches all committed import batches ordered newest first (`createdAt DESC`).
  Future<List<ImportBatchRow>> getAllImportBatches() {
    return (select(importBatches)..orderBy([
          (t) => OrderingTerm.desc(t.createdAt),
          (t) => OrderingTerm.desc(t.id),
        ]))
        .get();
  }

  /// Convenience alias for [getAllImportBatches].
  Future<List<ImportBatchRow>> getImportBatches() => getAllImportBatches();

  Future<ImportBatchRow?> getImportBatchById(String batchId) {
    return (select(importBatches)..where((t) => t.id.equals(batchId))).getSingleOrNull();
  }

  Future<void> insertImportBatch(ImportBatchesCompanion entry) =>
      into(importBatches).insert(entry);

  Future<int> deleteImportBatchById(String batchId) =>
      (delete(importBatches)..where((t) => t.id.equals(batchId))).go();

  /// Counts ledger transactions linked to [batchId] hitting `idx_ledger_import_batch`.
  Future<int> countTransactionsByBatchId(String batchId) async {
    final countExp = ledgerTransactions.id.count();
    final query = selectOnly(ledgerTransactions)
      ..addColumns([countExp])
      ..where(
        ledgerTransactions.importBatchId.isNotNull() &
            ledgerTransactions.importBatchId.equals(batchId),
      );
    final row = await query.getSingle();
    return row.read(countExp) ?? 0;
  }

  /// Deletes all ledger transactions belonging to [batchId] hitting `idx_ledger_import_batch`.
  Future<int> deleteTransactionsByBatchId(String batchId) {
    return (delete(ledgerTransactions)..where(
          (t) => t.importBatchId.isNotNull() & t.importBatchId.equals(batchId),
        ))
        .go();
  }

  /// Source-scoped batch lookup hitting `ux_ledger_ext_tx` (chunked in <= 500 IDs
  /// to stay well below SQLite's bind parameter limit).
  Future<Set<String>> findExistingExternalTxIds(
    LedgerImportSource source,
    Iterable<String> externalTxIds,
  ) async {
    final uniqueIds = externalTxIds.where((id) => id.isNotEmpty).toSet().toList(growable: false);
    if (uniqueIds.isEmpty) {
      return <String>{};
    }

    const chunkSize = 500;
    final found = <String>{};
    for (var start = 0; start < uniqueIds.length; start += chunkSize) {
      final end = (start + chunkSize < uniqueIds.length) ? start + chunkSize : uniqueIds.length;
      final chunk = uniqueIds.sublist(start, end);
      final query = selectOnly(ledgerTransactions)
        ..addColumns([ledgerTransactions.externalTxId])
        ..where(
          ledgerTransactions.importSource.equalsValue(source) &
              ledgerTransactions.externalTxId.isNotNull() &
              ledgerTransactions.externalTxId.isIn(chunk),
        );
      final rows = await query.get();
      for (final row in rows) {
        final extId = row.read(ledgerTransactions.externalTxId);
        if (extId != null) {
          found.add(extId);
        }
      }
    }
    return found;
  }

  /// Batch fingerprint lookup hitting `idx_ledger_import_fp` (chunked in <= 500 items).
  Future<Set<String>> findExistingImportFingerprints(
    Iterable<String> fingerprints,
  ) async {
    final uniqueFps = fingerprints.where((fp) => fp.isNotEmpty).toSet().toList(growable: false);
    if (uniqueFps.isEmpty) {
      return <String>{};
    }

    const chunkSize = 500;
    final found = <String>{};
    for (var start = 0; start < uniqueFps.length; start += chunkSize) {
      final end = (start + chunkSize < uniqueFps.length) ? start + chunkSize : uniqueFps.length;
      final chunk = uniqueFps.sublist(start, end);
      final query = selectOnly(ledgerTransactions)
        ..addColumns([ledgerTransactions.importFingerprint])
        ..where(
          ledgerTransactions.importFingerprint.isNotNull() &
              ledgerTransactions.importFingerprint.isIn(chunk),
        );
      final rows = await query.get();
      for (final row in rows) {
        final fp = row.read(ledgerTransactions.importFingerprint);
        if (fp != null) {
          found.add(fp);
        }
      }
    }
    return found;
  }

  /// Convenience alias for [findExistingImportFingerprints].
  Future<Set<String>> findExistingFingerprints(
    Iterable<String> fingerprints,
  ) => findExistingImportFingerprints(fingerprints);

  /// Fetches all ledger transactions whose UTC midnight `occurredAt` falls
  /// within `[startUtcMsInclusive, endUtcMsInclusive]` (inclusive on both ends),
  /// ordered `occurredAt DESC, createdAt DESC`.
  Future<List<LedgerTransactionRow>> getTransactionsInDateWindow(
    int startUtcMsInclusive,
    int endUtcMsInclusive,
  ) {
    return (select(ledgerTransactions)
          ..where(
            (t) =>
                t.occurredAt.isBiggerOrEqualValue(startUtcMsInclusive) &
                t.occurredAt.isSmallerOrEqualValue(endUtcMsInclusive),
          )
          ..orderBy([
            (t) => OrderingTerm.desc(t.occurredAt),
            (t) => OrderingTerm.desc(t.createdAt),
          ]))
        .get();
  }

  /// Bulk atomic insert (defaulting to [InsertMode.insertOrIgnore] so
  /// `ux_ledger_ext_tx` conflicts are skipped safely) returning the exact count
  /// of newly inserted rows.
  Future<int> insertTransactionsBatch(
    List<LedgerTransactionsCompanion> entries, {
    InsertMode mode = InsertMode.insertOrIgnore,
  }) async {
    if (entries.isEmpty) {
      return 0;
    }
    return transaction(() async {
      final beforeRow = await customSelect('SELECT total_changes() AS total;').getSingle();
      final before = beforeRow.read<int>('total');
      await batch((b) {
        b.insertAll(ledgerTransactions, entries, mode: mode);
      });
      final afterRow = await customSelect('SELECT total_changes() AS total;').getSingle();
      final after = afterRow.read<int>('total');
      return after - before;
    });
  }

  // ---------------------------------------------------------------------------
  // CustomSubCategories
  // ---------------------------------------------------------------------------

  /// Watches user-defined custom sub-categories, optionally scoped to [category],
  /// ordered by `sortOrder ASC, createdAt ASC`.
  Stream<List<CustomSubCategoryRow>> watchCustomSubCategories({
    LedgerCategory? category,
  }) {
    final query = select(customSubCategories)
      ..orderBy([
        (t) => OrderingTerm.asc(t.sortOrder),
        (t) => OrderingTerm.asc(t.createdAt),
      ]);
    if (category != null) {
      query.where((t) => t.category.equalsValue(category));
    }
    return query.watch();
  }

  Future<List<CustomSubCategoryRow>> getCustomSubCategories({
    LedgerCategory? category,
  }) {
    final query = select(customSubCategories)
      ..orderBy([
        (t) => OrderingTerm.asc(t.sortOrder),
        (t) => OrderingTerm.asc(t.createdAt),
      ]);
    if (category != null) {
      query.where((t) => t.category.equalsValue(category));
    }
    return query.get();
  }

  Future<CustomSubCategoryRow?> getCustomSubCategoryById(String id) {
    return (select(customSubCategories)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Future<void> insertCustomSubCategory(CustomSubCategoriesCompanion entry) =>
      into(customSubCategories).insert(entry);

  Future<int> deleteCustomSubCategory(String id) =>
      (delete(customSubCategories)..where((t) => t.id.equals(id))).go();
}
