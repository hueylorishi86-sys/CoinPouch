import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/domain/domain.dart';
import '../../../core/money/exchange_rate_repository.dart';
import '../../../core/money/money.dart';
import '../domain/ledger_repository.dart';

/// Maps a Drift [LedgerTransactionRow] into an immutable domain [LedgerTransaction].
LedgerTransaction mapLedgerTransactionRow(LedgerTransactionRow row) {
  return LedgerTransaction(
    id: row.id,
    type: row.type,
    category: row.category,
    subCategory: row.subCategory,
    amount: Money(
      amountMinor: row.amountMinor,
      currencyCode: row.currency,
    ),
    exchangeRate: ExchangeRate(
      fromCurrency: row.currency,
      toCurrency: row.baseCurrency,
      rateMicros: row.exchangeRateMicros,
    ),
    convertedAmount: Money(
      amountMinor: row.convertedAmountMinor,
      currencyCode: row.baseCurrency,
    ),
    account: row.account,
    occurredAtUtc: DateTime.fromMillisecondsSinceEpoch(
      row.occurredAt,
      isUtc: true,
    ),
    merchant: row.merchant,
    notes: row.notes,
    isReimbursable: row.isReimbursable,
    linkedExpenseId: row.linkedExpenseId,
    linkedSubscriptionId: row.linkedSubscriptionId,
    subscriptionCycleDateUtc: row.subscriptionCycleDateUtc == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(
            row.subscriptionCycleDateUtc!,
            isUtc: true,
          ),
    createdAtUtc: DateTime.fromMillisecondsSinceEpoch(
      row.createdAt,
      isUtc: true,
    ),
    updatedAtUtc: DateTime.fromMillisecondsSinceEpoch(
      row.updatedAt,
      isUtc: true,
    ),
  );
}

/// Maps a Drift [CustomSubCategoryRow] into an immutable domain [CustomSubCategory].
CustomSubCategory mapCustomSubCategoryRow(CustomSubCategoryRow row) {
  return CustomSubCategory(
    id: row.id,
    category: row.category,
    name: row.name,
    sortOrder: row.sortOrder,
    createdAtUtc: DateTime.fromMillisecondsSinceEpoch(
      row.createdAt,
      isUtc: true,
    ),
  );
}

/// Maps a Drift [MonthlyBudgetRow] into an immutable domain [MonthlyBudget].
MonthlyBudget mapMonthlyBudgetRow(MonthlyBudgetRow row) {
  return MonthlyBudget(
    yearMonth: row.yearMonth,
    categoryKey: row.category,
    budget: Money(
      amountMinor: row.budgetMinor,
      currencyCode: row.currency,
    ),
    excludeReimbursable: row.excludeReimbursable,
    createdAtUtc: DateTime.fromMillisecondsSinceEpoch(
      row.createdAt,
      isUtc: true,
    ),
    updatedAtUtc: DateTime.fromMillisecondsSinceEpoch(
      row.updatedAt,
      isUtc: true,
    ),
  );
}

/// Drift/SQLite-backed offline-first implementation of [LedgerRepository].
///
/// Strictly enforces zero-float integer `Money`, BigInt FX conversion, UTC
/// midnight calendar normalization, and SQLite constraint invariants.
final class DriftLedgerRepository implements LedgerRepository {
  DriftLedgerRepository({
    required AppDatabase db,
    required ExchangeRateRepository exchangeRateRepository,
    String defaultBaseCurrency = 'CNY',
    DateTime Function()? clockUtc,
    Uuid? uuid,
  }) : this._(
         db,
         exchangeRateRepository,
         CurrencyRegistry.of(defaultBaseCurrency).code,
         clockUtc ?? _defaultClockUtc,
         uuid ?? const Uuid(),
       );

  DriftLedgerRepository._(
    this._db,
    this._exchangeRateRepository,
    this._defaultBaseCurrency,
    this._clockUtc,
    this._uuid,
  );

  final AppDatabase _db;
  final ExchangeRateRepository _exchangeRateRepository;
  final String _defaultBaseCurrency;
  final DateTime Function() _clockUtc;
  final Uuid _uuid;

  static const int _maxMerchantLength = 200;
  static const int _maxNotesLength = 500;
  static const int _maxSubCategoryLength = 60;
  static const int _maxCustomSubCategoryNameLength = 40;

  static DateTime _defaultClockUtc() => DateTime.now().toUtc();

  @override
  Stream<List<LedgerTransaction>> watchTransactions({
    LedgerFilter filter = LedgerFilter.all,
  }) {
    return _db.ledgerDao.watchAllTransactions().map((rows) {
      final matched = <LedgerTransaction>[];
      for (final row in rows) {
        final tx = mapLedgerTransactionRow(row);
        if (filter.matches(tx)) {
          matched.add(tx);
        }
      }
      return List<LedgerTransaction>.unmodifiable(matched);
    });
  }

  @override
  Stream<List<LedgerTransaction>> watchTransactionsForMonth(
    int year,
    int month, {
    LedgerFilter filter = LedgerFilter.all,
  }) {
    RangeError.checkValueInInterval(month, 1, 12, 'month');
    return _db.ledgerDao.watchTransactionsForMonth(year, month).map((rows) {
      final matched = <LedgerTransaction>[];
      for (final row in rows) {
        final tx = mapLedgerTransactionRow(row);
        if (filter.matches(tx)) {
          matched.add(tx);
        }
      }
      return List<LedgerTransaction>.unmodifiable(matched);
    });
  }

  @override
  Future<List<LedgerTransaction>> getTransactionsForMonth(int year, int month) async {
    RangeError.checkValueInInterval(month, 1, 12, 'month');
    final rows = await _db.ledgerDao.getTransactionsForMonth(year, month);
    return List<LedgerTransaction>.unmodifiable(rows.map(mapLedgerTransactionRow));
  }

  @override
  Stream<LedgerTransaction?> watchTransactionById(String id) {
    return _db.ledgerDao
        .watchTransactionById(id)
        .map((row) => row == null ? null : mapLedgerTransactionRow(row));
  }

  @override
  Future<LedgerTransaction?> getTransactionById(String id) async {
    final row = await _db.ledgerDao.getTransactionById(id);
    return row == null ? null : mapLedgerTransactionRow(row);
  }

  @override
  Future<LedgerTransaction> addTransaction(
    LedgerTransactionDraft draft, {
    String? id,
    DateTime? nowUtc,
  }) async {
    final validated = _validateTransactionFields(
      type: draft.type,
      category: draft.category,
      subCategory: draft.subCategory,
      amount: draft.amount,
      merchant: draft.merchant,
      notes: draft.notes,
      isReimbursable: draft.isReimbursable,
      linkedExpenseId: draft.linkedExpenseId,
      linkedSubscriptionId: draft.linkedSubscriptionId,
      subscriptionCycleDateUtc: draft.subscriptionCycleDateUtc,
    );

    final baseCurrency = CurrencyRegistry.of(
      draft.baseCurrency ?? _defaultBaseCurrency,
    ).code;
    final rate =
        draft.exchangeRate ??
        await _resolveExchangeRate(
          fromCurrency: draft.amount.currencyCode,
          toCurrency: baseCurrency,
        );
    final converted = draft.amount.convertTo(baseCurrency, rate);

    final txId = (id ?? _uuid.v4()).toLowerCase();
    final nowMs = (nowUtc ?? _clockUtc()).toUtc().millisecondsSinceEpoch;
    final occurredMidnightMs = toUtcCalendarDate(draft.occurredAtUtc).millisecondsSinceEpoch;
    final cycleMidnightMs = draft.subscriptionCycleDateUtc == null
        ? null
        : toUtcCalendarDate(draft.subscriptionCycleDateUtc!).millisecondsSinceEpoch;

    await _db.ledgerDao.insertTransaction(
      LedgerTransactionsCompanion.insert(
        id: txId,
        type: draft.type,
        category: draft.category,
        subCategory: Value(validated.subCategory),
        amountMinor: draft.amount.amountMinor,
        currency: draft.amount.currencyCode,
        baseCurrency: baseCurrency,
        exchangeRateMicros: Value(rate.rateMicros),
        convertedAmountMinor: converted.amountMinor,
        account: Value(draft.account),
        occurredAt: occurredMidnightMs,
        merchant: Value(validated.merchant),
        notes: Value(draft.notes),
        isReimbursable: Value(draft.isReimbursable),
        linkedExpenseId: Value(draft.linkedExpenseId),
        linkedSubscriptionId: Value(draft.linkedSubscriptionId),
        subscriptionCycleDateUtc: Value(cycleMidnightMs),
        createdAt: nowMs,
        updatedAt: nowMs,
      ),
    );

    final saved = await _db.ledgerDao.getTransactionById(txId);
    return mapLedgerTransactionRow(saved!);
  }

  @override
  Future<LedgerTransaction> updateTransaction(
    LedgerTransaction transaction, {
    DateTime? nowUtc,
  }) async {
    final existing = await _db.ledgerDao.getTransactionById(transaction.id);
    if (existing == null) {
      throw EntityNotFoundException('LedgerTransaction', transaction.id);
    }

    final validated = _validateTransactionFields(
      type: transaction.type,
      category: transaction.category,
      subCategory: transaction.subCategory,
      amount: transaction.amount,
      merchant: transaction.merchant,
      notes: transaction.notes,
      isReimbursable: transaction.isReimbursable,
      linkedExpenseId: transaction.linkedExpenseId,
      linkedSubscriptionId: transaction.linkedSubscriptionId,
      subscriptionCycleDateUtc: transaction.subscriptionCycleDateUtc,
    );

    final baseCurrency = CurrencyRegistry.of(
      transaction.convertedAmount.currencyCode,
    ).code;
    final ExchangeRate rate;
    if (transaction.exchangeRate.fromCurrency == transaction.amount.currencyCode &&
        transaction.exchangeRate.toCurrency == baseCurrency) {
      rate = transaction.exchangeRate;
    } else {
      rate = await _resolveExchangeRate(
        fromCurrency: transaction.amount.currencyCode,
        toCurrency: baseCurrency,
      );
    }
    final converted = transaction.amount.convertTo(baseCurrency, rate);

    final nowMs = (nowUtc ?? _clockUtc()).toUtc().millisecondsSinceEpoch;
    final occurredMidnightMs = toUtcCalendarDate(transaction.occurredAtUtc).millisecondsSinceEpoch;
    final cycleMidnightMs = transaction.subscriptionCycleDateUtc == null
        ? null
        : toUtcCalendarDate(transaction.subscriptionCycleDateUtc!).millisecondsSinceEpoch;

    await _db.ledgerDao.updateTransactionById(
      transaction.id,
      LedgerTransactionsCompanion(
        type: Value(transaction.type),
        category: Value(transaction.category),
        subCategory: Value(validated.subCategory),
        amountMinor: Value(transaction.amount.amountMinor),
        currency: Value(transaction.amount.currencyCode),
        baseCurrency: Value(baseCurrency),
        exchangeRateMicros: Value(rate.rateMicros),
        convertedAmountMinor: Value(converted.amountMinor),
        account: Value(transaction.account),
        occurredAt: Value(occurredMidnightMs),
        merchant: Value(validated.merchant),
        notes: Value(transaction.notes),
        isReimbursable: Value(transaction.isReimbursable),
        linkedExpenseId: Value(transaction.linkedExpenseId),
        linkedSubscriptionId: Value(transaction.linkedSubscriptionId),
        subscriptionCycleDateUtc: Value(cycleMidnightMs),
        updatedAt: Value(nowMs),
      ),
    );

    final updated = await _db.ledgerDao.getTransactionById(transaction.id);
    return mapLedgerTransactionRow(updated!);
  }

  @override
  Future<void> deleteTransaction(String id) async {
    final deletedCount = await _db.ledgerDao.deleteTransactionById(id);
    if (deletedCount == 0) {
      throw EntityNotFoundException('LedgerTransaction', id);
    }
  }

  @override
  Stream<List<LedgerTransaction>> watchLoggedHistoryForSubscription(
    String subscriptionId,
  ) {
    return _db.ledgerDao
        .watchBySubscriptionId(subscriptionId)
        .map(
          (rows) => List<LedgerTransaction>.unmodifiable(rows.map(mapLedgerTransactionRow)),
        );
  }

  @override
  Stream<List<LedgerTransaction>> watchBySubscriptionId(String subscriptionId) =>
      watchLoggedHistoryForSubscription(subscriptionId);

  @override
  Future<LedgerTransaction?> findBySubscriptionCycle(
    String subscriptionId,
    DateTime cycleDateUtc,
  ) async {
    final cycleMs = toUtcCalendarDate(cycleDateUtc).millisecondsSinceEpoch;
    final row = await _db.ledgerDao.findBySubscriptionCycle(subscriptionId, cycleMs);
    return row == null ? null : mapLedgerTransactionRow(row);
  }

  @override
  Future<LedgerTransaction?> findByLinkedExpenseId(String expenseId) async {
    final row = await _db.ledgerDao.findByLinkedExpenseId(expenseId);
    return row == null ? null : mapLedgerTransactionRow(row);
  }

  // ---------------------------------------------------------------------------
  // Monthly Budgets
  // ---------------------------------------------------------------------------

  @override
  Stream<List<MonthlyBudget>> watchBudgetsForMonth(String yearMonth) {
    _validateYearMonth(yearMonth);
    return _db.ledgerDao
        .watchBudgetsForMonth(yearMonth)
        .map((rows) => List<MonthlyBudget>.unmodifiable(rows.map(mapMonthlyBudgetRow)));
  }

  @override
  Future<List<MonthlyBudget>> getBudgetsForMonth(String yearMonth) async {
    _validateYearMonth(yearMonth);
    final rows = await _db.ledgerDao.getBudgetsForMonth(yearMonth);
    return List<MonthlyBudget>.unmodifiable(rows.map(mapMonthlyBudgetRow));
  }

  @override
  Future<MonthlyBudget?> getMonthlyBudget(
    String yearMonth, {
    String categoryKey = MonthlyBudget.totalCategoryKey,
  }) async {
    _validateYearMonth(yearMonth);
    _validateBudgetCategoryKey(categoryKey);
    final row = await _db.ledgerDao.getBudget(yearMonth, categoryKey);
    return row == null ? null : mapMonthlyBudgetRow(row);
  }

  @override
  Future<MonthlyBudget> upsertMonthlyBudget({
    required String yearMonth,
    String categoryKey = MonthlyBudget.totalCategoryKey,
    required Money budget,
    bool excludeReimbursable = true,
    DateTime? nowUtc,
  }) async {
    _validateYearMonth(yearMonth);
    _validateBudgetCategoryKey(categoryKey);
    if (budget.isNegative) {
      throw ArgumentError.value(
        budget.amountMinor,
        'budget',
        'Monthly budget amountMinor must be >= 0.',
      );
    }

    final nowMs = (nowUtc ?? _clockUtc()).toUtc().millisecondsSinceEpoch;

    return _db.transaction(() async {
      final existing = await _db.ledgerDao.getBudget(yearMonth, categoryKey);
      final createdAtMs = existing?.createdAt ?? nowMs;

      await _db.ledgerDao.upsertBudget(
        MonthlyBudgetsCompanion(
          yearMonth: Value(yearMonth),
          category: Value(categoryKey),
          currency: Value(budget.currencyCode),
          budgetMinor: Value(budget.amountMinor),
          excludeReimbursable: Value(excludeReimbursable),
          createdAt: Value(createdAtMs),
          updatedAt: Value(nowMs),
        ),
      );

      final saved = await _db.ledgerDao.getBudget(yearMonth, categoryKey);
      return mapMonthlyBudgetRow(saved!);
    });
  }

  @override
  Future<void> deleteMonthlyBudget(
    String yearMonth, {
    String categoryKey = MonthlyBudget.totalCategoryKey,
  }) async {
    _validateYearMonth(yearMonth);
    _validateBudgetCategoryKey(categoryKey);
    await _db.ledgerDao.deleteBudget(yearMonth, categoryKey);
  }

  // ---------------------------------------------------------------------------
  // Custom Sub-categories
  // ---------------------------------------------------------------------------

  @override
  Stream<List<CustomSubCategory>> watchCustomSubCategories({
    LedgerCategory? category,
  }) {
    return _db.ledgerDao
        .watchCustomSubCategories(category: category)
        .map(
          (rows) => List<CustomSubCategory>.unmodifiable(
            rows.map(mapCustomSubCategoryRow),
          ),
        );
  }

  @override
  Future<CustomSubCategory> addCustomSubCategory({
    required LedgerCategory category,
    required String name,
    int sortOrder = 0,
    String? id,
    DateTime? nowUtc,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty ||
        trimmedName.length > _maxCustomSubCategoryNameLength) {
      throw ArgumentError.value(
        name,
        'name',
        'Custom sub-category name must be 1..$_maxCustomSubCategoryNameLength characters.',
      );
    }

    final subId = (id ?? _uuid.v4()).toLowerCase();
    final nowMs = (nowUtc ?? _clockUtc()).toUtc().millisecondsSinceEpoch;

    await _db.ledgerDao.insertCustomSubCategory(
      CustomSubCategoriesCompanion.insert(
        id: subId,
        category: category,
        name: trimmedName,
        sortOrder: Value(sortOrder),
        createdAt: nowMs,
      ),
    );

    final saved = await _db.ledgerDao.getCustomSubCategoryById(subId);
    return mapCustomSubCategoryRow(saved!);
  }

  @override
  Future<void> deleteCustomSubCategory(String id) async {
    final deletedCount = await _db.ledgerDao.deleteCustomSubCategory(id);
    if (deletedCount == 0) {
      throw EntityNotFoundException('CustomSubCategory', id);
    }
  }

  // ---------------------------------------------------------------------------
  // Private Validation & FX Helpers
  // ---------------------------------------------------------------------------

  Future<ExchangeRate> _resolveExchangeRate({
    required String fromCurrency,
    required String toCurrency,
  }) async {
    final from = CurrencyRegistry.of(fromCurrency).code;
    final to = CurrencyRegistry.of(toCurrency).code;
    if (from == to) {
      return ExchangeRate.identity(from);
    }
    final rate = await _exchangeRateRepository.getRate(from, to);
    if (rate == null) {
      throw MissingExchangeRateException(
        fromCurrency: from,
        toCurrency: to,
      );
    }
    return rate;
  }

  ({String merchant, String subCategory}) _validateTransactionFields({
    required LedgerTransactionType type,
    required LedgerCategory category,
    required String subCategory,
    required Money amount,
    required String merchant,
    required String notes,
    required bool isReimbursable,
    required String? linkedExpenseId,
    required String? linkedSubscriptionId,
    required DateTime? subscriptionCycleDateUtc,
  }) {
    if (!amount.isPositive) {
      throw ArgumentError.value(
        amount.amountMinor,
        'amount',
        'Ledger transaction amountMinor must be strictly positive (> 0).',
      );
    }
    if (category.transactionType != type) {
      throw ArgumentError.value(
        category,
        'category',
        'Category ${category.dbValue} does not match transaction type ${type.dbValue}.',
      );
    }
    if (isReimbursable && type != LedgerTransactionType.expense) {
      throw ArgumentError.value(
        isReimbursable,
        'isReimbursable',
        'Only expense transactions can be marked reimbursable.',
      );
    }
    if (linkedExpenseId != null && type != LedgerTransactionType.expense) {
      throw ArgumentError.value(
        linkedExpenseId,
        'linkedExpenseId',
        'Only expense transactions can link to a reimbursement expense.',
      );
    }
    if (linkedSubscriptionId != null && type != LedgerTransactionType.expense) {
      throw ArgumentError.value(
        linkedSubscriptionId,
        'linkedSubscriptionId',
        'Only expense transactions can link to a subscription.',
      );
    }
    if (linkedSubscriptionId != null && subscriptionCycleDateUtc == null) {
      throw ArgumentError.value(
        subscriptionCycleDateUtc,
        'subscriptionCycleDateUtc',
        'subscriptionCycleDateUtc is required when linkedSubscriptionId is set.',
      );
    }
    final trimmedMerchant = merchant.trim();
    if (trimmedMerchant.length > _maxMerchantLength) {
      throw ArgumentError.value(
        merchant,
        'merchant',
        'Merchant length must be <= $_maxMerchantLength characters.',
      );
    }
    final trimmedSubCategory = subCategory.trim();
    if (trimmedSubCategory.length > _maxSubCategoryLength) {
      throw ArgumentError.value(
        subCategory,
        'subCategory',
        'subCategory length must be <= $_maxSubCategoryLength characters.',
      );
    }
    if (notes.length > _maxNotesLength) {
      throw ArgumentError.value(
        notes,
        'notes',
        'Notes length must be <= $_maxNotesLength characters.',
      );
    }
    return (merchant: trimmedMerchant, subCategory: trimmedSubCategory);
  }

  void _validateYearMonth(String yearMonth) {
    if (!MonthlyBudget.yearMonthPattern.hasMatch(yearMonth)) {
      throw ArgumentError.value(
        yearMonth,
        'yearMonth',
        'yearMonth must strictly match YYYY-MM (e.g. 2026-12).',
      );
    }
  }

  void _validateBudgetCategoryKey(String categoryKey) {
    if (categoryKey == MonthlyBudget.totalCategoryKey) {
      return;
    }
    final isExpenseCat = LedgerCategory.expenseCategories.any((c) => c.dbValue == categoryKey);
    if (!isExpenseCat) {
      throw ArgumentError.value(
        categoryKey,
        'categoryKey',
        'Budget categoryKey must be "${MonthlyBudget.totalCategoryKey}" or an expense LedgerCategory dbValue.',
      );
    }
  }
}
