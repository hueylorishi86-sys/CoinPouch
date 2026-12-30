import 'package:flutter/foundation.dart' show immutable, listEquals;
import 'package:leakguard/core/domain/domain.dart';
import 'package:leakguard/core/money/money.dart';

import 'duplicate_detector.dart';

/// Read model pairing an [ExpenseItem] with its ordered [AttachmentFile] list.
@immutable
final class ExpenseWithAttachments {
  const ExpenseWithAttachments({
    required this.expense,
    required this.attachments,
  });

  final ExpenseItem expense;
  final List<AttachmentFile> attachments;

  bool get isMissingReceipt => attachments.isEmpty;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ExpenseWithAttachments &&
          other.expense == expense &&
          listEquals(other.attachments, attachments);

  @override
  int get hashCode => Object.hash(expense, Object.hashAll(attachments));
}

/// Complete reactive read model for a reimbursement project and its expenses.
@immutable
final class ProjectDetail {
  const ProjectDetail({
    required this.project,
    required this.expenses,
  });

  final ReimbursementProject project;
  final List<ExpenseWithAttachments> expenses;

  /// Exact integer sum of converted amounts in `project.baseCurrency`.
  Money get totalConverted => Money.sum(
    expenses.map((e) => e.expense.convertedAmount),
    currencyCode: project.baseCurrency,
  );

  /// Exact integer subtotals grouped by original expense currency code.
  Map<String, Money> get totalsByOriginalCurrency =>
      Money.sumByCurrency(expenses.map((e) => e.expense.amount));

  /// Exact integer subtotals grouped by [ExpenseCategory] in `project.baseCurrency`.
  Map<ExpenseCategory, Money> get totalsByCategory {
    final grouped = <ExpenseCategory, List<Money>>{};
    for (final entry in expenses) {
      grouped
          .putIfAbsent(entry.expense.category, () => <Money>[])
          .add(
            entry.expense.convertedAmount,
          );
    }
    return Map<ExpenseCategory, Money>.unmodifiable({
      for (final entry in grouped.entries)
        entry.key: Money.sum(entry.value, currencyCode: project.baseCurrency),
    });
  }

  int get expenseCount => expenses.length;

  int get missingReceiptCount => expenses.where((e) => e.isMissingReceipt).length;

  int get totalAttachmentCount =>
      expenses.fold<int>(0, (sum, entry) => sum + entry.attachments.length);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProjectDetail && other.project == project && listEquals(other.expenses, expenses);

  @override
  int get hashCode => Object.hash(project, Object.hashAll(expenses));
}

/// Offline-first persistence repository for reimbursement projects, expenses,
/// attachments, and indexed duplicate checks (`docs/DOMAIN_CONTRACTS.md` §3.7).
abstract interface class ClaimsRepository {
  Stream<List<ReimbursementProject>> watchProjects({ProjectStatus? status});

  Future<List<ReimbursementProject>> getProjects({ProjectStatus? status});

  Future<ReimbursementProject?> getProjectById(String projectId);

  Stream<ProjectDetail?> watchProjectDetail(String projectId);

  Future<ReimbursementProject> createProject({
    required String title,
    String baseCurrency = 'CNY',
    Money? budget,
    DateTime? deadlineAtUtc,
    int deadlineRemindDays = 3,
    int unpaidFollowUpDays = 15,
    String notes = '',
    String? id,
    DateTime? nowUtc,
  });

  Future<ReimbursementProject> updateProject(
    ReimbursementProject project, {
    DateTime? nowUtc,
  });

  /// Executes a strict state machine transition per `docs/DOMAIN_CONTRACTS.md` §2.6
  /// with exact `submittedAtUtc` / `reimbursedAtUtc` timestamp side effects.
  ///
  /// Throws [InvalidProjectTransitionException] on illegal transitions.
  Future<ReimbursementProject> transitionProjectStatus(
    String projectId,
    ProjectStatus targetStatus, {
    DateTime? nowUtc,
  });

  /// Deletes a project. Respects `ON DELETE RESTRICT` when expenses exist unless
  /// [forceDeleteExpenses] is `true`, in which case expenses, attachments, vault
  /// files, and reminders are cleaned up safely.
  Future<void> deleteProject(
    String projectId, {
    bool forceDeleteExpenses = false,
  });

  Future<ExpenseItem> addExpense({
    required String projectId,
    required Money amount,
    ExchangeRate? exchangeRate,
    required DateTime incurredAtUtc,
    String merchant = '',
    ExpenseCategory category = ExpenseCategory.other,
    String? invoiceNumber,
    String? invoiceCode,
    String? ocrRawText,
    bool ocrVerified = false,
    bool duplicateWarningDismissed = false,
    String notes = '',
    String? id,
    DateTime? nowUtc,
  });

  Future<ExpenseItem> updateExpense(
    ExpenseItem item, {
    DateTime? nowUtc,
  });

  Future<void> deleteExpense(String expenseId);

  Future<AttachmentFile> attachFile({
    required String expenseId,
    required AttachmentFileType fileType,
    required VaultStoredFile storedFile,
    String originalFilename = '',
    int? sortOrder,
    String? id,
    DateTime? nowUtc,
  });

  Future<AttachmentFile> importAndAttachFile({
    required String expenseId,
    required String sourcePath,
    required AttachmentFileType fileType,
    String? originalFilename,
    int? sortOrder,
    String? id,
    DateTime? nowUtc,
  });

  Future<void> deleteAttachment(String attachmentId);

  Future<List<DuplicateMatch>> findDuplicates({
    required DateTime incurredAtUtc,
    required Money amount,
    required String merchant,
    String? invoiceCode,
    String? invoiceNumber,
    List<String> incomingSha256Hashes = const [],
    String? excludeExpenseId,
  });
}
