import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/savings_jar_entries_table.dart';
import '../tables/savings_jars_table.dart';

part 'piggy_bank_dao.g.dart';

/// Exact integer totals computed for a single savings jar (ZERO `double`).
typedef JarBalanceTotals = ({
  int balanceMinor,
  int totalDepositedMinor,
  int totalOutflowMinor,
  int entryCount,
});

@DriftAccessor(
  tables: [
    SavingsJars,
    SavingsJarEntries,
  ],
)
class PiggyBankDao extends DatabaseAccessor<AppDatabase>
    with _$PiggyBankDaoMixin {
  PiggyBankDao(super.db);

  // ---------------------------------------------------------------------------
  // SavingsJars CRUD & Queries
  // ---------------------------------------------------------------------------

  Stream<List<SavingsJarRow>> watchJars({bool includeArchived = false}) {
    final query = select(savingsJars)
      ..orderBy([
        (t) => OrderingTerm.asc(t.archived),
        (t) => OrderingTerm.asc(t.sortOrder),
        (t) => OrderingTerm.asc(t.createdAt),
      ]);
    if (!includeArchived) {
      query.where((t) => t.archived.equals(false));
    }
    return query.watch();
  }

  Future<List<SavingsJarRow>> getJars({bool includeArchived = false}) {
    final query = select(savingsJars)
      ..orderBy([
        (t) => OrderingTerm.asc(t.archived),
        (t) => OrderingTerm.asc(t.sortOrder),
        (t) => OrderingTerm.asc(t.createdAt),
      ]);
    if (!includeArchived) {
      query.where((t) => t.archived.equals(false));
    }
    return query.get();
  }

  Future<List<SavingsJarRow>> getAllJars() => getJars(includeArchived: true);

  Stream<SavingsJarRow?> watchJarById(String id) {
    return (select(savingsJars)..where((t) => t.id.equals(id)))
        .watchSingleOrNull();
  }

  Future<SavingsJarRow?> getJarById(String id) {
    return (select(savingsJars)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  /// Finds a jar matching [name] (trimmed, case-insensitive), preferring
  /// non-archived jars first and then oldest `createdAt`.
  Future<SavingsJarRow?> findJarByNameIgnoreCase(String name) async {
    final normalized = name.trim().toLowerCase();
    if (normalized.isEmpty) {
      return null;
    }
    final all = await getAllJars();
    for (final jar in all) {
      if (jar.name.trim().toLowerCase() == normalized) {
        return jar;
      }
    }
    return null;
  }

  Future<void> insertJar(SavingsJarsCompanion entry) =>
      into(savingsJars).insert(entry);

  Future<int> updateJarById(String id, SavingsJarsCompanion companion) {
    return (update(savingsJars)..where((t) => t.id.equals(id)))
        .write(companion);
  }

  Future<int> deleteJarById(String id) =>
      (delete(savingsJars)..where((t) => t.id.equals(id))).go();

  // ---------------------------------------------------------------------------
  // SavingsJarEntries CRUD, Batch Import & Undo
  // ---------------------------------------------------------------------------

  Stream<List<SavingsJarEntryRow>> watchEntriesForJar(String jarId) {
    return (select(savingsJarEntries)
          ..where((t) => t.jarId.equals(jarId))
          ..orderBy([
            (t) => OrderingTerm.desc(t.occurredAt),
            (t) => OrderingTerm.desc(t.createdAt),
          ]))
        .watch();
  }

  Future<List<SavingsJarEntryRow>> getEntriesForJar(String jarId) {
    return (select(savingsJarEntries)
          ..where((t) => t.jarId.equals(jarId))
          ..orderBy([
            (t) => OrderingTerm.desc(t.occurredAt),
            (t) => OrderingTerm.desc(t.createdAt),
          ]))
        .get();
  }

  Stream<List<SavingsJarEntryRow>> watchAllEntries() {
    return (select(savingsJarEntries)..orderBy([
          (t) => OrderingTerm.desc(t.occurredAt),
          (t) => OrderingTerm.desc(t.createdAt),
        ]))
        .watch();
  }

  Future<List<SavingsJarEntryRow>> getAllEntries() {
    return (select(savingsJarEntries)..orderBy([
          (t) => OrderingTerm.desc(t.occurredAt),
          (t) => OrderingTerm.desc(t.createdAt),
        ]))
        .get();
  }

  Future<List<SavingsJarEntryRow>> getEntriesInDateWindow(
    int startUtcMsInclusive,
    int endUtcMsInclusive,
  ) {
    return (select(savingsJarEntries)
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

  Future<SavingsJarEntryRow?> getEntryById(String id) {
    return (select(savingsJarEntries)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Future<void> insertEntry(SavingsJarEntriesCompanion entry) =>
      into(savingsJarEntries).insert(entry);

  /// Bulk atomic insert (defaulting to [InsertMode.insertOrIgnore] so
  /// `ux_jar_entries_ext_tx` conflicts are skipped safely) returning the exact
  /// count of newly inserted rows.
  Future<int> insertEntriesBatch(
    List<SavingsJarEntriesCompanion> entries, {
    InsertMode mode = InsertMode.insertOrIgnore,
  }) async {
    if (entries.isEmpty) {
      return 0;
    }
    return transaction(() async {
      final beforeRow = await customSelect(
        'SELECT total_changes() AS total;',
      ).getSingle();
      final before = beforeRow.read<int>('total');
      await batch((b) {
        b.insertAll(savingsJarEntries, entries, mode: mode);
      });
      final afterRow = await customSelect(
        'SELECT total_changes() AS total;',
      ).getSingle();
      final after = afterRow.read<int>('total');
      return after - before;
    });
  }

  Future<int> deleteEntryById(String id) =>
      (delete(savingsJarEntries)..where((t) => t.id.equals(id))).go();

  /// Deletes all savings jar entries linked to [batchId] hitting
  /// `idx_jar_entries_batch`.
  Future<int> deleteEntriesByBatchId(String batchId) {
    return (delete(savingsJarEntries)..where(
          (t) => t.importBatchId.isNotNull() & t.importBatchId.equals(batchId),
        ))
        .go();
  }

  /// Counts savings jar entries linked to [batchId] hitting
  /// `idx_jar_entries_batch`.
  Future<int> countEntriesByBatchId(String batchId) async {
    final countExp = savingsJarEntries.id.count();
    final query = selectOnly(savingsJarEntries)
      ..addColumns([countExp])
      ..where(
        savingsJarEntries.importBatchId.isNotNull() &
            savingsJarEntries.importBatchId.equals(batchId),
      );
    final row = await query.getSingle();
    return row.read(countExp) ?? 0;
  }

  /// Batch external transaction ID lookup hitting `ux_jar_entries_ext_tx`
  /// (chunked in <= 500 IDs).
  Future<Set<String>> findExistingExternalTxIds(
    Iterable<String> externalTxIds,
  ) async {
    final uniqueIds =
        externalTxIds.where((id) => id.isNotEmpty).toSet().toList(growable: false);
    if (uniqueIds.isEmpty) {
      return <String>{};
    }

    const chunkSize = 500;
    final found = <String>{};
    for (var start = 0; start < uniqueIds.length; start += chunkSize) {
      final end = (start + chunkSize < uniqueIds.length)
          ? start + chunkSize
          : uniqueIds.length;
      final chunk = uniqueIds.sublist(start, end);
      final query = selectOnly(savingsJarEntries)
        ..addColumns([savingsJarEntries.externalTxId])
        ..where(
          savingsJarEntries.externalTxId.isNotNull() &
              savingsJarEntries.externalTxId.isIn(chunk),
        );
      final rows = await query.get();
      for (final row in rows) {
        final extId = row.read(savingsJarEntries.externalTxId);
        if (extId != null) {
          found.add(extId);
        }
      }
    }
    return found;
  }

  /// Batch SHA-256 fingerprint lookup hitting `idx_jar_entries_fp`
  /// (chunked in <= 500 items).
  Future<Set<String>> findExistingImportFingerprints(
    Iterable<String> fingerprints,
  ) async {
    final uniqueFps =
        fingerprints.where((fp) => fp.isNotEmpty).toSet().toList(growable: false);
    if (uniqueFps.isEmpty) {
      return <String>{};
    }

    const chunkSize = 500;
    final found = <String>{};
    for (var start = 0; start < uniqueFps.length; start += chunkSize) {
      final end = (start + chunkSize < uniqueFps.length)
          ? start + chunkSize
          : uniqueFps.length;
      final chunk = uniqueFps.sublist(start, end);
      final query = selectOnly(savingsJarEntries)
        ..addColumns([savingsJarEntries.importFingerprint])
        ..where(
          savingsJarEntries.importFingerprint.isNotNull() &
              savingsJarEntries.importFingerprint.isIn(chunk),
        );
      final rows = await query.get();
      for (final row in rows) {
        final fp = row.read(savingsJarEntries.importFingerprint);
        if (fp != null) {
          found.add(fp);
        }
      }
    }
    return found;
  }

  // ---------------------------------------------------------------------------
  // Exact Integer Jar Balances (BigInt accumulation, ZERO double)
  // ---------------------------------------------------------------------------

  Future<JarBalanceTotals> computeJarTotals(String jarId) async {
    final entries = await getEntriesForJar(jarId);
    return accumulateEntriesTotals(entries);
  }

  Future<Map<String, JarBalanceTotals>> computeAllJarTotals() async {
    final entries = await getAllEntries();
    final grouped = <String, List<SavingsJarEntryRow>>{};
    for (final entry in entries) {
      grouped.putIfAbsent(entry.jarId, () => <SavingsJarEntryRow>[]).add(entry);
    }
    return <String, JarBalanceTotals>{
      for (final item in grouped.entries)
        item.key: accumulateEntriesTotals(item.value),
    };
  }

  /// Pure integer balance aggregator over [entries].
  static JarBalanceTotals accumulateEntriesTotals(
    Iterable<SavingsJarEntryRow> entries,
  ) {
    var deposited = BigInt.zero;
    var outflow = BigInt.zero;
    var count = 0;
    for (final entry in entries) {
      count++;
      final amt = BigInt.from(entry.amountMinor);
      if (entry.kind == 'deposit') {
        deposited += amt;
      } else {
        outflow += amt;
      }
    }
    final balance = deposited - outflow;
    return (
      balanceMinor: balance.toInt(),
      totalDepositedMinor: deposited.toInt(),
      totalOutflowMinor: outflow.toInt(),
      entryCount: count,
    );
  }
}
