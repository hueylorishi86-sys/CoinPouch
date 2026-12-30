// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'claims_dao.dart';

// ignore_for_file: type=lint
mixin _$ClaimsDaoMixin on DatabaseAccessor<AppDatabase> {
  $ReimbursementProjectsTable get reimbursementProjects =>
      attachedDatabase.reimbursementProjects;
  $ExpenseItemsTable get expenseItems => attachedDatabase.expenseItems;
  $AttachmentFilesTable get attachmentFiles => attachedDatabase.attachmentFiles;
  ClaimsDaoManager get managers => ClaimsDaoManager(this);
}

class ClaimsDaoManager {
  final _$ClaimsDaoMixin _db;
  ClaimsDaoManager(this._db);
  $$ReimbursementProjectsTableTableManager get reimbursementProjects =>
      $$ReimbursementProjectsTableTableManager(
        _db.attachedDatabase,
        _db.reimbursementProjects,
      );
  $$ExpenseItemsTableTableManager get expenseItems =>
      $$ExpenseItemsTableTableManager(_db.attachedDatabase, _db.expenseItems);
  $$AttachmentFilesTableTableManager get attachmentFiles =>
      $$AttachmentFilesTableTableManager(
        _db.attachedDatabase,
        _db.attachmentFiles,
      );
}
