// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'settlements_dao.dart';

// ignore_for_file: type=lint
mixin _$SettlementsDaoMixin on DatabaseAccessor<AppDatabase> {
  $ReimbursementProjectsTable get reimbursementProjects =>
      attachedDatabase.reimbursementProjects;
  $SettlementRecordsTable get settlementRecords =>
      attachedDatabase.settlementRecords;
  $SettlementPaymentsTable get settlementPayments =>
      attachedDatabase.settlementPayments;
  SettlementsDaoManager get managers => SettlementsDaoManager(this);
}

class SettlementsDaoManager {
  final _$SettlementsDaoMixin _db;
  SettlementsDaoManager(this._db);
  $$ReimbursementProjectsTableTableManager get reimbursementProjects =>
      $$ReimbursementProjectsTableTableManager(
        _db.attachedDatabase,
        _db.reimbursementProjects,
      );
  $$SettlementRecordsTableTableManager get settlementRecords =>
      $$SettlementRecordsTableTableManager(
        _db.attachedDatabase,
        _db.settlementRecords,
      );
  $$SettlementPaymentsTableTableManager get settlementPayments =>
      $$SettlementPaymentsTableTableManager(
        _db.attachedDatabase,
        _db.settlementPayments,
      );
}
