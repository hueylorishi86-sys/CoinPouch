// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ledger_dao.dart';

// ignore_for_file: type=lint
mixin _$LedgerDaoMixin on DatabaseAccessor<AppDatabase> {
  $ReimbursementProjectsTable get reimbursementProjects =>
      attachedDatabase.reimbursementProjects;
  $ExpenseItemsTable get expenseItems => attachedDatabase.expenseItems;
  $SubscriptionsTable get subscriptions => attachedDatabase.subscriptions;
  $ImportBatchesTable get importBatches => attachedDatabase.importBatches;
  $LedgerTransactionsTable get ledgerTransactions =>
      attachedDatabase.ledgerTransactions;
  $MonthlyBudgetsTable get monthlyBudgets => attachedDatabase.monthlyBudgets;
  $CustomSubCategoriesTable get customSubCategories =>
      attachedDatabase.customSubCategories;
  LedgerDaoManager get managers => LedgerDaoManager(this);
}

class LedgerDaoManager {
  final _$LedgerDaoMixin _db;
  LedgerDaoManager(this._db);
  $$ReimbursementProjectsTableTableManager get reimbursementProjects =>
      $$ReimbursementProjectsTableTableManager(
        _db.attachedDatabase,
        _db.reimbursementProjects,
      );
  $$ExpenseItemsTableTableManager get expenseItems =>
      $$ExpenseItemsTableTableManager(_db.attachedDatabase, _db.expenseItems);
  $$SubscriptionsTableTableManager get subscriptions =>
      $$SubscriptionsTableTableManager(_db.attachedDatabase, _db.subscriptions);
  $$ImportBatchesTableTableManager get importBatches =>
      $$ImportBatchesTableTableManager(_db.attachedDatabase, _db.importBatches);
  $$LedgerTransactionsTableTableManager get ledgerTransactions =>
      $$LedgerTransactionsTableTableManager(
        _db.attachedDatabase,
        _db.ledgerTransactions,
      );
  $$MonthlyBudgetsTableTableManager get monthlyBudgets =>
      $$MonthlyBudgetsTableTableManager(
        _db.attachedDatabase,
        _db.monthlyBudgets,
      );
  $$CustomSubCategoriesTableTableManager get customSubCategories =>
      $$CustomSubCategoriesTableTableManager(
        _db.attachedDatabase,
        _db.customSubCategories,
      );
}
