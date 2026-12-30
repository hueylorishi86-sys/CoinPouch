import 'package:flutter/foundation.dart' show immutable;

import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';

const Object _unset = Object();

/// Immutable filter specification for [LedgerRepository] reactive streams.
@immutable
final class LedgerFilter {
  const LedgerFilter({
    this.type,
    this.category,
    this.account,
    this.isReimbursableOnly = false,
    this.unlinkedReimbursableOnly = false,
    this.subscriptionOnly = false,
    this.searchQuery,
  });

  static const LedgerFilter all = LedgerFilter();

  final LedgerTransactionType? type;
  final LedgerCategory? category;
  final PaymentAccount? account;
  final bool isReimbursableOnly;
  final bool unlinkedReimbursableOnly;
  final bool subscriptionOnly;
  final String? searchQuery;

  /// Pure domain predicate matching [tx] against this filter.
  bool matches(LedgerTransaction tx) {
    if (type != null && tx.type != type) {
      return false;
    }
    if (category != null && tx.category != category) {
      return false;
    }
    if (account != null && tx.account != account) {
      return false;
    }
    if (isReimbursableOnly && !tx.isReimbursable) {
      return false;
    }
    if (unlinkedReimbursableOnly && (!tx.isReimbursable || tx.linkedExpenseId != null)) {
      return false;
    }
    if (subscriptionOnly && !tx.isFixedSubscriptionSpend) {
      return false;
    }

    final trimmed = searchQuery?.trim();
    if (trimmed != null && trimmed.isNotEmpty) {
      final q = trimmed.toLowerCase();
      final matchesText =
          tx.merchant.toLowerCase().contains(q) ||
          tx.notes.toLowerCase().contains(q) ||
          tx.subCategory.toLowerCase().contains(q);
      if (!matchesText) {
        return false;
      }
    }

    return true;
  }

  LedgerFilter copyWith({
    Object? type = _unset,
    Object? category = _unset,
    Object? account = _unset,
    bool? isReimbursableOnly,
    bool? unlinkedReimbursableOnly,
    bool? subscriptionOnly,
    Object? searchQuery = _unset,
  }) {
    return LedgerFilter(
      type: identical(type, _unset) ? this.type : type as LedgerTransactionType?,
      category: identical(category, _unset) ? this.category : category as LedgerCategory?,
      account: identical(account, _unset) ? this.account : account as PaymentAccount?,
      isReimbursableOnly: isReimbursableOnly ?? this.isReimbursableOnly,
      unlinkedReimbursableOnly: unlinkedReimbursableOnly ?? this.unlinkedReimbursableOnly,
      subscriptionOnly: subscriptionOnly ?? this.subscriptionOnly,
      searchQuery: identical(searchQuery, _unset) ? this.searchQuery : searchQuery as String?,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LedgerFilter &&
          other.type == type &&
          other.category == category &&
          other.account == account &&
          other.isReimbursableOnly == isReimbursableOnly &&
          other.unlinkedReimbursableOnly == unlinkedReimbursableOnly &&
          other.subscriptionOnly == subscriptionOnly &&
          other.searchQuery == searchQuery;

  @override
  int get hashCode => Object.hash(
    type,
    category,
    account,
    isReimbursableOnly,
    unlinkedReimbursableOnly,
    subscriptionOnly,
    searchQuery,
  );

  @override
  String toString() =>
      'LedgerFilter(type: $type, category: $category, account: $account, reimbOnly: $isReimbursableOnly, unlinkedReimb: $unlinkedReimbursableOnly, subOnly: $subscriptionOnly, search: $searchQuery)';
}

/// Input payload for creating a new [LedgerTransaction] via [LedgerRepository].
@immutable
final class LedgerTransactionDraft {
  const LedgerTransactionDraft({
    required this.type,
    required this.category,
    this.subCategory = '',
    required this.amount,
    this.account = PaymentAccount.other,
    required this.occurredAtUtc,
    this.merchant = '',
    this.notes = '',
    this.isReimbursable = false,
    this.baseCurrency,
    this.exchangeRate,
    this.linkedExpenseId,
    this.linkedSubscriptionId,
    this.subscriptionCycleDateUtc,
  });

  final LedgerTransactionType type;
  final LedgerCategory category;
  final String subCategory;
  final Money amount;
  final PaymentAccount account;
  final DateTime occurredAtUtc; // normalized to UTC midnight on persist
  final String merchant;
  final String notes;
  final bool isReimbursable;
  final String? baseCurrency; // defaults to user's base currency (e.g. 'CNY')
  final ExchangeRate? exchangeRate; // resolved via ExchangeRateRepository if null
  final String? linkedExpenseId;
  final String? linkedSubscriptionId;
  final DateTime? subscriptionCycleDateUtc;

  LedgerTransactionDraft copyWith({
    LedgerTransactionType? type,
    LedgerCategory? category,
    String? subCategory,
    Money? amount,
    PaymentAccount? account,
    DateTime? occurredAtUtc,
    String? merchant,
    String? notes,
    bool? isReimbursable,
    Object? baseCurrency = _unset,
    Object? exchangeRate = _unset,
    Object? linkedExpenseId = _unset,
    Object? linkedSubscriptionId = _unset,
    Object? subscriptionCycleDateUtc = _unset,
  }) {
    return LedgerTransactionDraft(
      type: type ?? this.type,
      category: category ?? this.category,
      subCategory: subCategory ?? this.subCategory,
      amount: amount ?? this.amount,
      account: account ?? this.account,
      occurredAtUtc: occurredAtUtc ?? this.occurredAtUtc,
      merchant: merchant ?? this.merchant,
      notes: notes ?? this.notes,
      isReimbursable: isReimbursable ?? this.isReimbursable,
      baseCurrency: identical(baseCurrency, _unset) ? this.baseCurrency : baseCurrency as String?,
      exchangeRate: identical(exchangeRate, _unset)
          ? this.exchangeRate
          : exchangeRate as ExchangeRate?,
      linkedExpenseId: identical(linkedExpenseId, _unset)
          ? this.linkedExpenseId
          : linkedExpenseId as String?,
      linkedSubscriptionId: identical(linkedSubscriptionId, _unset)
          ? this.linkedSubscriptionId
          : linkedSubscriptionId as String?,
      subscriptionCycleDateUtc: identical(subscriptionCycleDateUtc, _unset)
          ? this.subscriptionCycleDateUtc
          : subscriptionCycleDateUtc as DateTime?,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LedgerTransactionDraft &&
          other.type == type &&
          other.category == category &&
          other.subCategory == subCategory &&
          other.amount == amount &&
          other.account == account &&
          other.occurredAtUtc == occurredAtUtc &&
          other.merchant == merchant &&
          other.notes == notes &&
          other.isReimbursable == isReimbursable &&
          other.baseCurrency == baseCurrency &&
          other.exchangeRate == exchangeRate &&
          other.linkedExpenseId == linkedExpenseId &&
          other.linkedSubscriptionId == linkedSubscriptionId &&
          other.subscriptionCycleDateUtc == subscriptionCycleDateUtc;

  @override
  int get hashCode => Object.hash(
    type,
    category,
    subCategory,
    amount,
    account,
    occurredAtUtc,
    merchant,
    notes,
    isReimbursable,
    baseCurrency,
    exchangeRate,
    linkedExpenseId,
    linkedSubscriptionId,
    subscriptionCycleDateUtc,
  );
}

/// Offline-first repository contract for personal ledger transactions and
/// monthly spending budgets (`docs/LEDGER_AND_UI_V2_SPEC.md` §3.2).
abstract interface class LedgerRepository {
  /// Watches all transactions matching [filter], ordered `occurredAt DESC, createdAt DESC`.
  Stream<List<LedgerTransaction>> watchTransactions({
    LedgerFilter filter = LedgerFilter.all,
  });

  /// Watches all transactions in UTC calendar month `[year]-[month]`
  /// (`[DateTime.utc(year, month, 1), DateTime.utc(year, month + 1, 1))`).
  Stream<List<LedgerTransaction>> watchTransactionsForMonth(
    int year,
    int month, {
    LedgerFilter filter = LedgerFilter.all,
  });

  Future<List<LedgerTransaction>> getTransactionsForMonth(int year, int month);

  Stream<LedgerTransaction?> watchTransactionById(String id);

  Future<LedgerTransaction?> getTransactionById(String id);

  /// Validates category/type match, positive `amountMinor`, normalizes dates to UTC
  /// midnight, resolves fixed-point FX rate & `convertedAmountMinor` via [BigInt],
  /// and inserts into `ledger_transactions`.
  Future<LedgerTransaction> addTransaction(
    LedgerTransactionDraft draft, {
    String? id,
    DateTime? nowUtc,
  });

  /// Updates an existing transaction; throws [EntityNotFoundException] if missing.
  Future<LedgerTransaction> updateTransaction(
    LedgerTransaction transaction, {
    DateTime? nowUtc,
  });

  /// Deletes a transaction; throws [EntityNotFoundException] if missing.
  Future<void> deleteTransaction(String id);

  /// Reactive billing history for a single subscription (`idx_ledger_linked_sub`).
  Stream<List<LedgerTransaction>> watchLoggedHistoryForSubscription(
    String subscriptionId,
  );

  /// Alias for [watchLoggedHistoryForSubscription].
  Stream<List<LedgerTransaction>> watchBySubscriptionId(String subscriptionId);

  /// Exact cycle lookup hitting unique partial index `ux_ledger_sub_cycle`.
  Future<LedgerTransaction?> findBySubscriptionCycle(
    String subscriptionId,
    DateTime cycleDateUtc,
  );

  /// Exact claim-expense reverse lookup hitting `ux_ledger_linked_expense`.
  Future<LedgerTransaction?> findByLinkedExpenseId(String expenseId);

  // ---- Monthly Budgets ----

  Stream<List<MonthlyBudget>> watchBudgetsForMonth(String yearMonth);

  Future<List<MonthlyBudget>> getBudgetsForMonth(String yearMonth);

  Future<MonthlyBudget?> getMonthlyBudget(
    String yearMonth, {
    String categoryKey = MonthlyBudget.totalCategoryKey,
  });

  Future<MonthlyBudget> upsertMonthlyBudget({
    required String yearMonth,
    String categoryKey = MonthlyBudget.totalCategoryKey,
    required Money budget,
    bool excludeReimbursable = true,
    DateTime? nowUtc,
  });

  Future<void> deleteMonthlyBudget(
    String yearMonth, {
    String categoryKey = MonthlyBudget.totalCategoryKey,
  });

  // ---- Custom Sub-categories ----

  Stream<List<CustomSubCategory>> watchCustomSubCategories({
    LedgerCategory? category,
  });

  Future<CustomSubCategory> addCustomSubCategory({
    required LedgerCategory category,
    required String name,
    int sortOrder = 0,
    String? id,
    DateTime? nowUtc,
  });

  Future<void> deleteCustomSubCategory(String id);
}
