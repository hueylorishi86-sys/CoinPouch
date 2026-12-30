// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'piggy_bank_dao.dart';

// ignore_for_file: type=lint
mixin _$PiggyBankDaoMixin on DatabaseAccessor<AppDatabase> {
  $SavingsJarsTable get savingsJars => attachedDatabase.savingsJars;
  $SavingsJarEntriesTable get savingsJarEntries =>
      attachedDatabase.savingsJarEntries;
  PiggyBankDaoManager get managers => PiggyBankDaoManager(this);
}

class PiggyBankDaoManager {
  final _$PiggyBankDaoMixin _db;
  PiggyBankDaoManager(this._db);
  $$SavingsJarsTableTableManager get savingsJars =>
      $$SavingsJarsTableTableManager(_db.attachedDatabase, _db.savingsJars);
  $$SavingsJarEntriesTableTableManager get savingsJarEntries =>
      $$SavingsJarEntriesTableTableManager(
        _db.attachedDatabase,
        _db.savingsJarEntries,
      );
}
