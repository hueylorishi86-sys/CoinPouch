import 'package:drift/drift.dart';

import '../../domain/enums.dart';
import '../app_database.dart';
import '../tables/attachment_files_table.dart';
import '../tables/expense_items_table.dart';
import '../tables/reimbursement_projects_table.dart';

part 'claims_dao.g.dart';

@DriftAccessor(
  tables: [
    ReimbursementProjects,
    ExpenseItems,
    AttachmentFiles,
  ],
)
class ClaimsDao extends DatabaseAccessor<AppDatabase> with _$ClaimsDaoMixin {
  ClaimsDao(super.db);

  // ---------------------------------------------------------------------------
  // ReimbursementProjects
  // ---------------------------------------------------------------------------

  Stream<List<ReimbursementProjectRow>> watchProjects({ProjectStatus? status}) {
    final query = select(reimbursementProjects)..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]);
    if (status != null) {
      query.where((t) => t.status.equalsValue(status));
    }
    return query.watch();
  }

  Future<List<ReimbursementProjectRow>> getAllProjects({ProjectStatus? status}) {
    final query = select(reimbursementProjects)..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]);
    if (status != null) {
      query.where((t) => t.status.equalsValue(status));
    }
    return query.get();
  }

  Stream<ReimbursementProjectRow?> watchProjectById(String id) {
    return (select(reimbursementProjects)..where((t) => t.id.equals(id))).watchSingleOrNull();
  }

  Future<ReimbursementProjectRow?> getProjectById(String id) {
    return (select(reimbursementProjects)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<void> insertProject(ReimbursementProjectsCompanion entry) =>
      into(reimbursementProjects).insert(entry);

  Future<int> updateProjectById(
    String id,
    ReimbursementProjectsCompanion companion,
  ) {
    return (update(reimbursementProjects)..where((t) => t.id.equals(id))).write(companion);
  }

  Future<int> deleteProjectById(String id) =>
      (delete(reimbursementProjects)..where((t) => t.id.equals(id))).go();

  // ---------------------------------------------------------------------------
  // ExpenseItems
  // ---------------------------------------------------------------------------

  Stream<List<ExpenseItemRow>> watchExpensesForProject(String projectId) {
    return (select(expenseItems)
          ..where((t) => t.projectId.equals(projectId))
          ..orderBy([
            (t) => OrderingTerm.asc(t.incurredAt),
            (t) => OrderingTerm.asc(t.createdAt),
          ]))
        .watch();
  }

  Future<List<ExpenseItemRow>> getExpensesForProject(String projectId) {
    return (select(expenseItems)
          ..where((t) => t.projectId.equals(projectId))
          ..orderBy([
            (t) => OrderingTerm.asc(t.incurredAt),
            (t) => OrderingTerm.asc(t.createdAt),
          ]))
        .get();
  }

  Future<ExpenseItemRow?> getExpenseById(String id) {
    return (select(expenseItems)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<int> countExpensesForProject(String projectId) async {
    final countExp = expenseItems.id.count();
    final query = selectOnly(expenseItems)
      ..addColumns([countExp])
      ..where(expenseItems.projectId.equals(projectId));
    final row = await query.getSingle();
    return row.read(countExp) ?? 0;
  }

  Future<void> insertExpense(ExpenseItemsCompanion entry) => into(expenseItems).insert(entry);

  Future<int> updateExpenseById(String id, ExpenseItemsCompanion companion) {
    return (update(expenseItems)..where((t) => t.id.equals(id))).write(companion);
  }

  Future<int> deleteExpenseById(String id) =>
      (delete(expenseItems)..where((t) => t.id.equals(id))).go();

  Future<int> deleteExpensesForProject(String projectId) =>
      (delete(expenseItems)..where((t) => t.projectId.equals(projectId))).go();

  /// Indexed O(log N) lookup hitting partial index `idx_expenses_invoice_norm`.
  Future<List<ExpenseItemRow>> findExpensesByInvoiceNumberNormalized(
    String invoiceNumberNormalized,
  ) {
    return (select(expenseItems)..where(
          (t) =>
              t.invoiceNumberNormalized.equals(invoiceNumberNormalized) &
              t.invoiceNumberNormalized.isNotNull(),
        ))
        .get();
  }

  /// Indexed O(log N) lookup hitting `idx_expenses_dup_fingerprint`.
  Future<List<ExpenseItemRow>> findExpensesByFingerprint({
    required int incurredAtUtcMs,
    required int amountMinor,
    required String currency,
  }) {
    return (select(expenseItems)..where(
          (t) =>
              t.incurredAt.equals(incurredAtUtcMs) &
              t.amountMinor.equals(amountMinor) &
              t.currency.equals(currency),
        ))
        .get();
  }

  // ---------------------------------------------------------------------------
  // AttachmentFiles
  // ---------------------------------------------------------------------------

  Stream<List<AttachmentFileRow>> watchAttachmentsForExpense(String expenseId) {
    return (select(attachmentFiles)
          ..where((t) => t.expenseId.equals(expenseId))
          ..orderBy([
            (t) => OrderingTerm.asc(t.sortOrder),
            (t) => OrderingTerm.asc(t.createdAt),
          ]))
        .watch();
  }

  Future<List<AttachmentFileRow>> getAttachmentsForExpense(String expenseId) {
    return (select(attachmentFiles)
          ..where((t) => t.expenseId.equals(expenseId))
          ..orderBy([
            (t) => OrderingTerm.asc(t.sortOrder),
            (t) => OrderingTerm.asc(t.createdAt),
          ]))
        .get();
  }

  Future<List<AttachmentFileRow>> getAttachmentsForProject(
    String projectId,
  ) async {
    final query =
        select(attachmentFiles).join([
            innerJoin(
              expenseItems,
              expenseItems.id.equalsExp(attachmentFiles.expenseId),
            ),
          ])
          ..where(expenseItems.projectId.equals(projectId))
          ..orderBy([
            OrderingTerm.asc(expenseItems.incurredAt),
            OrderingTerm.asc(expenseItems.createdAt),
            OrderingTerm.asc(attachmentFiles.sortOrder),
            OrderingTerm.asc(attachmentFiles.createdAt),
          ]);
    final rows = await query.get();
    return rows.map((r) => r.readTable(attachmentFiles)).toList(growable: false);
  }

  Future<AttachmentFileRow?> getAttachmentById(String id) {
    return (select(attachmentFiles)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  /// Indexed O(log N) lookup hitting `idx_attachments_sha256`.
  Future<List<AttachmentFileRow>> findAttachmentsBySha256(String sha256Hash) {
    return (select(attachmentFiles)..where((t) => t.sha256Hash.equals(sha256Hash))).get();
  }

  Future<void> insertAttachment(AttachmentFilesCompanion entry) =>
      into(attachmentFiles).insert(entry);

  Future<int> deleteAttachmentById(String id) =>
      (delete(attachmentFiles)..where((t) => t.id.equals(id))).go();
}
