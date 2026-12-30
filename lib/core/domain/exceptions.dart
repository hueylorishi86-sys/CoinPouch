import 'enums.dart';

/// Base marker for LeakGuard domain exceptions.
abstract class DomainException implements Exception {
  const DomainException(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// Thrown when attempting an illegal [ProjectStatus] state machine transition
/// (e.g. `draft -> reimbursed`).
final class InvalidProjectTransitionException extends DomainException {
  const InvalidProjectTransitionException(this.from, this.to)
    : super('Invalid reimbursement project status transition.');

  final ProjectStatus from;
  final ProjectStatus to;

  @override
  String get message =>
      'Cannot transition reimbursement project from ${from.dbValue} to ${to.dbValue}.';
}

/// Thrown when deleting a reimbursement project that still contains expenses
/// without explicitly opting into `forceDeleteExpenses: true`.
final class ProjectHasExpensesException extends DomainException {
  const ProjectHasExpensesException(this.projectId, {this.expenseCount})
    : super(
        'Reimbursement project "$projectId" still contains expense items.',
      );

  final String projectId;
  final int? expenseCount;
}

/// Thrown when a requested entity ID does not exist in persistence.
final class EntityNotFoundException extends DomainException {
  const EntityNotFoundException(this.entityType, this.id)
    : super('$entityType with id "$id" was not found.');

  final String entityType;
  final String id;
}

/// Thrown when the encrypted private attachment vault encounters an I/O or
/// path-traversal security failure.
final class VaultStorageException extends DomainException {
  const VaultStorageException(super.message, {this.cause});

  final Object? cause;
}

/// Thrown when encrypted local backup export or restore fails (e.g. wrong
/// passphrase, corrupted archive, or incompatible schema).
final class BackupException extends DomainException {
  const BackupException(super.message, {this.cause});

  final Object? cause;
}

/// Thrown when syncing a subscription billing cycle to Ledger is invalid
/// (e.g. subscription is already `cancelled` or zero-priced).
final class InvalidSubscriptionSyncException extends DomainException {
  const InvalidSubscriptionSyncException(super.message);
}

/// Thrown when promoting a ledger transaction to a claim expense is invalid
/// (e.g. transaction is `income` rather than `expense`).
final class InvalidLedgerPromotionException extends DomainException {
  const InvalidLedgerPromotionException(super.message);
}

/// Stable error codes for bill statement decoding, parsing, and batch undo.
enum BillImportErrorCode {
  emptyFile,
  fileTooLarge,
  zipArchiveNeedsExtraction,
  legacyXlsOrEncrypted,
  corruptedSpreadsheet,
  unsupportedFormat,
  unrecognizedHeaders,
  batchNotFound,
}

/// Thrown when reading, decoding, parsing, committing, or undoing a bill
/// statement import fails.
final class BillImportException extends DomainException {
  const BillImportException(
    this.code, {
    String? message,
    this.cause,
  }) : _customMessage = message,
       super('');

  final BillImportErrorCode code;
  final String? _customMessage;
  final Object? cause;

  @override
  String get message => _customMessage ?? 'Bill import failed (${code.name}).';

  @override
  String toString() => 'BillImportException(${code.name}): $message';
}
