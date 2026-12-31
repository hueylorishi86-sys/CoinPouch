import 'dart:async';

import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/features/bill_import/data/bill_import_providers.dart';
import 'package:coinpouch/features/claims/data/claims_providers.dart';
import 'package:coinpouch/features/claims/domain/claims_repository.dart';
import 'package:coinpouch/features/dashboard/presentation/dashboard_providers.dart';
import 'package:coinpouch/features/ledger/data/ledger_providers.dart';
import 'package:coinpouch/features/ledger/data/v3_insights_providers.dart';
import 'package:coinpouch/features/settlements/settlements.dart';
import 'package:coinpouch/features/subscriptions/data/subscription_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

LedgerTransaction _tx({
  required String id,
  required LedgerTransactionType type,
  required LedgerCategory category,
  required int amountMinor,
  String currency = 'CNY',
  String? baseCurrency,
  int? convertedMinor,
  int rateMicros = 1000000,
  required DateTime occurredAtUtc,
  bool isReimbursable = false,
}) {
  final effectiveBase = baseCurrency ?? currency;
  final effectiveConverted = convertedMinor ?? amountMinor;
  final now = DateTime.utc(2026, 12, 1, 9, 0);
  return LedgerTransaction(
    id: id,
    type: type,
    category: category,
    amount: Money(amountMinor: amountMinor, currencyCode: currency),
    exchangeRate: ExchangeRate(
      fromCurrency: currency,
      toCurrency: effectiveBase,
      rateMicros: rateMicros,
    ),
    convertedAmount: Money(
      amountMinor: effectiveConverted,
      currencyCode: effectiveBase,
    ),
    account: PaymentAccount.alipay,
    occurredAtUtc: toUtcCalendarDate(occurredAtUtc),
    isReimbursable: isReimbursable,
    createdAtUtc: now,
    updatedAtUtc: now,
  );
}

Subscription _sub({
  required String id,
  required String name,
  required int amountMinor,
  String currency = 'CNY',
  required BillingCycle cycle,
  int? customCycleDays,
  bool isTrial = false,
  SubscriptionStatus status = SubscriptionStatus.cancelled,
}) {
  final now = DateTime.utc(2026, 12, 1);
  return Subscription(
    id: id,
    name: name,
    providerChannel: BillingChannel.creditCard,
    category: SubscriptionCategory.productivity,
    amount: Money(amountMinor: amountMinor, currencyCode: currency),
    billingCycle: cycle,
    customCycleDays: customCycleDays,
    anchorDayOfMonth: 10,
    nextBillingAtUtc: DateTime.utc(2026, 12, 10),
    isTrial: isTrial,
    trialEndsAtUtc: isTrial ? DateTime.utc(2026, 12, 10) : null,
    status: status,
    createdAtUtc: now,
    updatedAtUtc: now,
  );
}

ProjectDetail _projectDetail({
  required String id,
  required String title,
  required ProjectStatus status,
  String baseCurrency = 'CNY',
  required List<int> expenseMinors,
  DateTime? reimbursedAtUtc,
  DateTime? updatedAtUtc,
}) {
  final created = DateTime.utc(2026, 11, 1);
  final updated = updatedAtUtc ?? DateTime.utc(2026, 12, 10);
  final project = ReimbursementProject(
    id: id,
    title: title,
    status: status,
    baseCurrency: baseCurrency,
    reimbursedAtUtc: reimbursedAtUtc,
    createdAtUtc: created,
    updatedAtUtc: updated,
  );
  final expenses = [
    for (var i = 0; i < expenseMinors.length; i++)
      ExpenseWithAttachments(
        expense: ExpenseItem(
          id: '$id-exp-$i',
          projectId: id,
          amount: Money(amountMinor: expenseMinors[i], currencyCode: baseCurrency),
          exchangeRate: ExchangeRate.identity(baseCurrency),
          convertedAmount: Money(amountMinor: expenseMinors[i], currencyCode: baseCurrency),
          incurredAtUtc: DateTime.utc(2026, 12, 2),
          merchant: 'Vendor $i',
          merchantNormalized: 'vendor $i',
          category: ExpenseCategory.transport,
          createdAtUtc: created,
          updatedAtUtc: updated,
        ),
        attachments: const [],
      ),
  ];
  return ProjectDetail(project: project, expenses: expenses);
}

ImportBatch _batch(String id) => ImportBatch(
  id: id,
  source: LedgerImportSource.wechat,
  filename: '$id.csv',
  importedCount: 5,
  createdAtUtc: DateTime.utc(2026, 12, 5),
);

MonthlyBudget _budget({
  required String yearMonth,
  required int amountMinor,
  String currency = 'CNY',
  bool excludeReimbursable = true,
}) {
  final now = DateTime.utc(2026, 12, 1);
  return MonthlyBudget(
    yearMonth: yearMonth,
    budget: Money(amountMinor: amountMinor, currencyCode: currency),
    excludeReimbursable: excludeReimbursable,
    createdAtUtc: now,
    updatedAtUtc: now,
  );
}

ExchangeRate? _fixedRates(String from, String to) {
  if (from == to) return ExchangeRate.identity(from);
  if (from == 'USD' && to == 'CNY') {
    return ExchangeRate(
      fromCurrency: 'USD',
      toCurrency: 'CNY',
      rateMicros: 7250000,
    );
  }
  if (from == 'JPY' && to == 'CNY') {
    // 1 JPY = 0.050000 CNY (exact test rate: 10000 JPY -> 500.00 CNY = 50000 minor)
    return ExchangeRate(
      fromCurrency: 'JPY',
      toCurrency: 'CNY',
      rateMicros: 50000,
    );
  }
  return null;
}

void main() {
  const service = CoinPouchShieldService();

  group('CoinPouchShieldService — empty state sanity', () {
    test('returns zeroed totals, starter grade, 6 locked badges, and clean receipt on empty data', () {
      final summary = service.compute(
        receiptYear: 2026,
        receiptMonth: 12,
        allTransactions: const [],
        subscriptions: const [],
        projectDetails: const [],
        importBatches: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 1),
      );

      expect(summary.displayCurrency, equals('CNY'));
      expect(summary.claimsRecoveredTotal, equals(Money.zero('CNY')));
      expect(summary.reimbursedProjectCount, equals(0));
      expect(summary.cancelledSubsAnnualSaved, equals(Money.zero('CNY')));
      expect(summary.cancelledSubCount, equals(0));
      expect(summary.cancelledTrialCount, equals(0));
      expect(summary.currentMonthBudgetRemaining, equals(Money.zero('CNY')));
      expect(summary.totalValueRescued, equals(Money.zero('CNY')));
      expect(summary.unlockedBadgeCount, equals(0));
      expect(summary.grade, equals(GuardRatingGrade.starter));
      expect(summary.badges, hasLength(6));
      expect(
        summary.badges.map((b) => b.id).toList(),
        equals(GuardBadgeId.values),
      );
      expect(summary.badges.every((b) => !b.unlocked), isTrue);

      final receipt = summary.monthlyReceipt;
      expect(receipt.year, equals(2026));
      expect(receipt.month, equals(12));
      expect(receipt.personalNetExpense, equals(Money.zero('CNY')));
      expect(receipt.totalIncome, equals(Money.zero('CNY')));
      expect(receipt.monthClaimsRecovered, equals(Money.zero('CNY')));
      expect(receipt.annualizedSubsSaved, equals(Money.zero('CNY')));
      expect(receipt.topCategory, isNull);
      expect(receipt.topCategoryAmount, isNull);
      expect(receipt.topCategories, isEmpty);
      expect(receipt.transactionCount, equals(0));
      expect(receipt.receiptSerial, matches(RegExp(r'^LG-202612-\d{4}$')));
    });
  });

  group('CoinPouchShieldService — cancelled subscriptions annualization & FX', () {
    test('annualizes all 5 billing cycles strictly in integer minor units and ignores active/pendingCancel', () {
      final subs = [
        // weekly: 1000 * 52 = 52000
        _sub(id: 'w', name: 'Weekly', amountMinor: 1000, cycle: BillingCycle.weekly),
        // monthly: 2000 * 12 = 24000
        _sub(id: 'm', name: 'Monthly', amountMinor: 2000, cycle: BillingCycle.monthly, isTrial: true),
        // quarterly: 5000 * 4 = 20000
        _sub(id: 'q', name: 'Quarterly', amountMinor: 5000, cycle: BillingCycle.quarterly),
        // yearly: 19800 * 1 = 19800
        _sub(id: 'y', name: 'Yearly', amountMinor: 19800, cycle: BillingCycle.yearly),
        // customDays (73 days): 1000 * 365 / 73 = 5000
        _sub(
          id: 'c73',
          name: 'Custom73',
          amountMinor: 1000,
          cycle: BillingCycle.customDays,
          customCycleDays: 73,
        ),
        // customDays (30 days): 1000 * 365 / 30 = 12166.666... -> 12167 (halfUp rational integer)
        _sub(
          id: 'c30',
          name: 'Custom30',
          amountMinor: 1000,
          cycle: BillingCycle.customDays,
          customCycleDays: 30,
        ),
        // Active and pendingCancel MUST be ignored
        _sub(
          id: 'active',
          name: 'Active',
          amountMinor: 9999,
          cycle: BillingCycle.monthly,
          status: SubscriptionStatus.active,
        ),
        _sub(
          id: 'pending',
          name: 'PendingCancel',
          amountMinor: 8888,
          cycle: BillingCycle.monthly,
          status: SubscriptionStatus.pendingCancel,
        ),
      ];

      final summary = service.compute(
        receiptYear: 2026,
        receiptMonth: 12,
        allTransactions: const [],
        subscriptions: subs,
        projectDetails: const [],
        importBatches: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 3),
      );

      // 52000 + 24000 + 20000 + 19800 + 5000 + 12167 = 132967
      expect(
        summary.cancelledSubsAnnualSaved,
        equals(Money(amountMinor: 132967, currencyCode: 'CNY')),
      );
      expect(summary.cancelledSubAnnualizedSavedMinor, equals(132967));
      expect(summary.cancelledSubCount, equals(6));
      expect(summary.cancelledTrialCount, equals(1));
    });

    test('converts multi-currency cancelled subscriptions and reimbursed claims via ExchangeRate', () {
      final subs = [
        // $10.00/mo -> $120.00/yr = 12000 USD minor -> * 7.25 = 87000 CNY minor (¥870.00)
        _sub(
          id: 'usd-sub',
          name: 'OpenAI Plus',
          amountMinor: 1000,
          currency: 'USD',
          cycle: BillingCycle.monthly,
        ),
      ];
      final projects = [
        // Reimbursed USD claim in Dec 2026: $100.00 -> ¥725.00 (72500 minor)
        _projectDetail(
          id: 'p-usd',
          title: 'US Conf',
          status: ProjectStatus.reimbursed,
          baseCurrency: 'USD',
          expenseMinors: [6000, 4000],
          reimbursedAtUtc: DateTime.utc(2026, 12, 12),
        ),
        // Reimbursed JPY claim in Nov 2026 (counts in all-time total, NOT Dec receipt):
        // 10000 JPY (0 minor units) * 0.05 = ¥500.00 (50000 minor)
        _projectDetail(
          id: 'p-jpy',
          title: 'Tokyo Trip',
          status: ProjectStatus.reimbursed,
          baseCurrency: 'JPY',
          expenseMinors: [10000],
          reimbursedAtUtc: DateTime.utc(2026, 11, 20),
        ),
        // Draft/submitted claims excluded
        _projectDetail(
          id: 'p-sub',
          title: 'Pending',
          status: ProjectStatus.submitted,
          expenseMinors: [99900],
        ),
      ];

      final summary = service.compute(
        receiptYear: 2026,
        receiptMonth: 12,
        allTransactions: const [],
        subscriptions: subs,
        projectDetails: projects,
        importBatches: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 15),
      );

      expect(
        summary.cancelledSubsAnnualSaved,
        equals(Money(amountMinor: 87000, currencyCode: 'CNY')),
      );
      // All-time reimbursed: 72500 + 50000 = 122500
      expect(
        summary.claimsRecoveredTotal,
        equals(Money(amountMinor: 122500, currencyCode: 'CNY')),
      );
      expect(summary.reimbursedProjectCount, equals(2));
      // Receipt month (Dec 2026) reimbursed: only US Conf = 72500
      expect(
        summary.monthlyReceipt.monthClaimsRecovered,
        equals(Money(amountMinor: 72500, currencyCode: 'CNY')),
      );
      expect(summary.monthlyReceipt.reimbursedCount, equals(1));
      // Total rescued: 122500 + 87000 + 0 = 209500
      expect(
        summary.totalValueRescued,
        equals(Money(amountMinor: 209500, currencyCode: 'CNY')),
      );
    });
  });

  group('CoinPouchShieldService — budget savings clamp', () {
    test('counts positive remaining budget and clamps over-budget strictly to 0', () {
      final underBudget = service.compute(
        receiptYear: 2026,
        receiptMonth: 12,
        allTransactions: [
          _tx(
            id: 'personal',
            type: LedgerTransactionType.expense,
            category: LedgerCategory.food,
            amountMinor: 40000,
            occurredAtUtc: DateTime.utc(2026, 12, 4),
          ),
          // Reimbursable excluded from budget when excludeReimbursable == true
          _tx(
            id: 'reimb',
            type: LedgerTransactionType.expense,
            category: LedgerCategory.travel,
            amountMinor: 90000,
            occurredAtUtc: DateTime.utc(2026, 12, 5),
            isReimbursable: true,
          ),
        ],
        subscriptions: const [],
        projectDetails: const [],
        importBatches: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 5),
        receiptMonthBudget: _budget(yearMonth: '2026-12', amountMinor: 100000),
      );
      expect(
        underBudget.currentMonthBudgetRemaining,
        equals(Money(amountMinor: 60000, currencyCode: 'CNY')),
      );
      expect(
        underBudget.totalValueRescued,
        equals(Money(amountMinor: 60000, currencyCode: 'CNY')),
      );

      final overBudget = service.compute(
        receiptYear: 2026,
        receiptMonth: 12,
        allTransactions: [
          _tx(
            id: 'huge',
            type: LedgerTransactionType.expense,
            category: LedgerCategory.shopping,
            amountMinor: 150000,
            occurredAtUtc: DateTime.utc(2026, 12, 4),
          ),
        ],
        subscriptions: const [],
        projectDetails: const [],
        importBatches: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 5),
        receiptMonthBudget: _budget(yearMonth: '2026-12', amountMinor: 100000),
      );
      expect(overBudget.currentMonthBudgetRemaining, equals(Money.zero('CNY')));
      expect(overBudget.budgetRemainingSavedMinor, equals(0));
      expect(overBudget.totalValueRescued, equals(Money.zero('CNY')));
    });
  });

  group('CoinPouchShieldService — all 6 badges & guard rating grades', () {
    test('verifies exact unlock boundaries, progress caps, and grade progression', () {
      // 1) Alert grade: 1 income transaction, 0 rescued, 0 badges unlocked (today = Dec 6 -> 6 noSpend days < 7)
      final alertSummary = service.compute(
        receiptYear: 2026,
        receiptMonth: 12,
        allTransactions: [
          _tx(
            id: 't1',
            type: LedgerTransactionType.income,
            category: LedgerCategory.salary,
            amountMinor: 1500,
            occurredAtUtc: DateTime.utc(2026, 12, 1),
          ),
        ],
        subscriptions: const [],
        projectDetails: const [],
        importBatches: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 6),
      );
      expect(alertSummary.longestSafeStreakDays, equals(6));
      expect(alertSummary.unlockedBadgeCount, equals(0));
      expect(alertSummary.grade, equals(GuardRatingGrade.alert));
      final sevenDayLocked = alertSummary.badges.firstWhere(
        (b) => b.id == GuardBadgeId.sevenDayGuardian,
      );
      expect(sevenDayLocked.unlocked, isFalse);
      expect(sevenDayLocked.currentProgress, equals(6));
      expect(sevenDayLocked.targetProgress, equals(7));

      // 1b) Steady via >= 2 unlocked badges even with 0 rescued (billDetective + ledgerStarter)
      final steadyByBadges = service.compute(
        receiptYear: 2026,
        receiptMonth: 12,
        allTransactions: [
          for (var i = 0; i < 10; i++)
            _tx(
              id: 'b-tx-$i',
              type: LedgerTransactionType.income,
              category: LedgerCategory.sideIncome,
              amountMinor: 1000,
              occurredAtUtc: DateTime.utc(2026, 12, 1),
            ),
        ],
        subscriptions: const [],
        projectDetails: const [],
        importBatches: [_batch('b-only')],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 5), // 5 safe days (< 7)
      );
      expect(steadyByBadges.totalValueRescued, equals(Money.zero('CNY')));
      expect(steadyByBadges.unlockedBadgeCount, equals(2));
      expect(steadyByBadges.grade, equals(GuardRatingGrade.steady));

      // 1c) Master via positive rescued + 7-day safe streak (only 2 badges unlocked)
      final masterByStreak = service.compute(
        receiptYear: 2026,
        receiptMonth: 12,
        allTransactions: const [],
        subscriptions: [
          _sub(
            id: 's-cancel-non-trial',
            name: 'Video VIP',
            amountMinor: 2000,
            cycle: BillingCycle.monthly,
            isTrial: false,
          ),
        ],
        projectDetails: const [],
        importBatches: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 7), // exact 7 safe days -> sevenDayGuardian unlocked
      );
      expect(masterByStreak.longestSafeStreakDays, equals(7));
      expect(masterByStreak.unlockedBadgeCount, equals(2));
      expect(masterByStreak.grade, equals(GuardRatingGrade.master));

      // 2) Steady grade: 1 non-trial cancelled sub unlocks ghostHunter (not trialSlayer) + rescued > 0
      final steadySummary = service.compute(
        receiptYear: 2026,
        receiptMonth: 12,
        allTransactions: [
          for (var i = 0; i < 9; i++)
            _tx(
              id: 'tx-$i',
              type: LedgerTransactionType.expense,
              category: LedgerCategory.food,
              amountMinor: 500,
              occurredAtUtc: DateTime.utc(2026, 12, 1),
            ),
        ],
        subscriptions: [
          _sub(
            id: 'paid-cancel',
            name: 'Music VIP',
            amountMinor: 1500,
            cycle: BillingCycle.monthly,
            isTrial: false,
          ),
        ],
        projectDetails: const [],
        importBatches: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 6),
      );
      expect(steadySummary.grade, equals(GuardRatingGrade.steady));
      expect(steadySummary.unlockedBadgeCount, equals(1));
      expect(
        steadySummary.badges.firstWhere((b) => b.id == GuardBadgeId.trialSlayer).unlocked,
        isFalse,
      );
      expect(
        steadySummary.badges.firstWhere((b) => b.id == GuardBadgeId.ghostHunter).unlocked,
        isTrue,
      );
      final ledgerNine = steadySummary.badges.firstWhere(
        (b) => b.id == GuardBadgeId.ledgerStarter,
      );
      expect(ledgerNine.unlocked, isFalse);
      expect(ledgerNine.currentProgress, equals(9));
      expect(ledgerNine.targetProgress, equals(10));

      // 3) Master grade: all 6 badges unlocked + progress capped at target
      final allSixSummary = service.compute(
        receiptYear: 2026,
        receiptMonth: 12,
        allTransactions: [
          for (var i = 0; i < 12; i++)
            _tx(
              id: 'all-$i',
              type: LedgerTransactionType.expense,
              category: LedgerCategory.food,
              amountMinor: 1000,
              // Span Nov & Dec to verify ledgerStarter counts ALL-time transactions
              occurredAtUtc: i < 6 ? DateTime.utc(2026, 11, i + 1) : DateTime.utc(2026, 12, i - 5),
            ),
        ],
        subscriptions: [
          _sub(id: 'tr1', name: 'Trial A', amountMinor: 2000, cycle: BillingCycle.monthly, isTrial: true),
          _sub(id: 'tr2', name: 'Trial B', amountMinor: 3000, cycle: BillingCycle.monthly, isTrial: true),
        ],
        projectDetails: [
          _projectDetail(
            id: 'r1',
            title: 'Trip 1',
            status: ProjectStatus.reimbursed,
            expenseMinors: [25000],
            reimbursedAtUtc: DateTime.utc(2026, 12, 8),
          ),
          _projectDetail(
            id: 'r2',
            title: 'Trip 2',
            status: ProjectStatus.reimbursed,
            expenseMinors: [15000],
            reimbursedAtUtc: DateTime.utc(2026, 12, 9),
          ),
        ],
        importBatches: [_batch('b1'), _batch('b2')],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 10), // 10 safe days -> streak 10 >= 7
        receiptMonthBudget: _budget(yearMonth: '2026-12', amountMinor: 310000),
      );

      expect(allSixSummary.unlockedBadgeCount, equals(6));
      expect(allSixSummary.grade, equals(GuardRatingGrade.master));
      for (final badge in allSixSummary.badges) {
        expect(badge.unlocked, isTrue);
        expect(badge.currentProgress, equals(badge.targetProgress));
        expect(badge.progressCurrent, equals(badge.progressTarget));
      }
    });
  });

  group('CoinPouchShieldService — ThermalReceiptSnapshot top-3 & deterministic serial', () {
    test('populates top-3 personal categories sorted desc and deterministic serial', () {
      final txs = [
        _tx(
          id: 'cat-food',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amountMinor: 50000,
          occurredAtUtc: DateTime.utc(2026, 12, 2),
        ),
        _tx(
          id: 'cat-housing',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.housing,
          amountMinor: 120000,
          occurredAtUtc: DateTime.utc(2026, 12, 3),
        ),
        _tx(
          id: 'cat-shopping',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.shopping,
          amountMinor: 80000,
          occurredAtUtc: DateTime.utc(2026, 12, 4),
        ),
        _tx(
          id: 'cat-transport',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.transport,
          amountMinor: 20000,
          occurredAtUtc: DateTime.utc(2026, 12, 5),
        ),
        // Reimbursable travel expense must NOT appear in personal topCategories
        _tx(
          id: 'cat-reimb',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.travel,
          amountMinor: 300000,
          occurredAtUtc: DateTime.utc(2026, 12, 6),
          isReimbursable: true,
        ),
        _tx(
          id: 'inc-salary',
          type: LedgerTransactionType.income,
          category: LedgerCategory.salary,
          amountMinor: 500000,
          occurredAtUtc: DateTime.utc(2026, 12, 1),
        ),
      ];

      final first = service.compute(
        receiptYear: 2026,
        receiptMonth: 12,
        allTransactions: txs,
        subscriptions: const [],
        projectDetails: const [],
        importBatches: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 10),
      );
      final second = service.compute(
        receiptYear: 2026,
        receiptMonth: 12,
        allTransactions: txs,
        subscriptions: const [],
        projectDetails: const [],
        importBatches: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 10),
      );

      final receipt = first.monthlyReceipt;
      expect(receipt.receiptSerial, equals(second.monthlyReceipt.receiptSerial));
      expect(receipt.receiptSerial, matches(RegExp(r'^LG-202612-\d{4}$')));
      expect(receipt.personalNetExpense, equals(Money(amountMinor: 270000, currencyCode: 'CNY')));
      expect(receipt.totalIncome, equals(Money(amountMinor: 500000, currencyCode: 'CNY')));
      expect(receipt.transactionCount, equals(6));
      expect(receipt.topCategories, hasLength(3));
      expect(
        receipt.topCategories.map((c) => c.category).toList(),
        equals([LedgerCategory.housing, LedgerCategory.shopping, LedgerCategory.food]),
      );
      expect(receipt.topCategory, equals(LedgerCategory.housing));
      expect(receipt.topCategoryAmount, equals(Money(amountMinor: 120000, currencyCode: 'CNY')));

      // Changing receipt figures changes deterministic serial
      final modified = service.compute(
        receiptYear: 2026,
        receiptMonth: 12,
        allTransactions: [
          ...txs,
          _tx(
            id: 'extra-coffee',
            type: LedgerTransactionType.expense,
            category: LedgerCategory.food,
            amountMinor: 3500,
            occurredAtUtc: DateTime.utc(2026, 12, 7),
          ),
        ],
        subscriptions: const [],
        projectDetails: const [],
        importBatches: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 10),
      );
      expect(modified.monthlyReceipt.receiptSerial, isNot(equals(receipt.receiptSerial)));
    });

    test('falls back to updatedAtUtc when reimbursedAtUtc is null and validates receiptMonth', () {
      final detailWithoutReimbursedAt = _projectDetail(
        id: 'p-fallback',
        title: 'Fallback Date Claim',
        status: ProjectStatus.reimbursed,
        expenseMinors: [33000],
        reimbursedAtUtc: null,
        updatedAtUtc: DateTime.utc(2026, 12, 18),
      );

      final summary = service.compute(
        receiptYear: 2026,
        receiptMonth: 12,
        allTransactions: const [],
        subscriptions: const [],
        projectDetails: [detailWithoutReimbursedAt],
        importBatches: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 20),
      );

      expect(
        summary.monthlyReceipt.monthClaimsRecovered,
        equals(Money(amountMinor: 33000, currencyCode: 'CNY')),
      );
      expect(summary.monthlyReceipt.monthReimbursedCount, equals(1));

      expect(
        () => service.compute(
          receiptYear: 2026,
          receiptMonth: 13,
          allTransactions: const [],
          subscriptions: const [],
          projectDetails: const [],
          importBatches: const [],
          displayCurrency: 'CNY',
          rateLookup: _fixedRates,
          todayUtc: DateTime.utc(2026, 12, 20),
        ),
        throwsRangeError,
      );
    });
  });

  group('v3_insights_providers — Shield & Thermal Receipt providers reactivity', () {
    test('exposes reactive shield summary and monthly thermal receipt via Riverpod 3.5.0', () async {
      final detail = _projectDetail(
        id: 'proj-reimb',
        title: 'Q4 Audit Trip',
        status: ProjectStatus.reimbursed,
        expenseMinors: [45000],
        reimbursedAtUtc: DateTime.utc(2026, 12, 14),
      );

      final container = ProviderContainer(
        overrides: [
          ledgerClockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 15, 10, 0)),
          dashboardClockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 15, 10, 0)),
          ledgerBaseCurrencyProvider.overrideWithValue('CNY'),
          allLedgerTransactionsStreamProvider.overrideWith(
            (ref) => Stream.value([
              _tx(
                id: 'tx-1',
                type: LedgerTransactionType.expense,
                category: LedgerCategory.food,
                amountMinor: 12000,
                occurredAtUtc: DateTime.utc(2026, 12, 10),
              ),
            ]),
          ),
          ledgerMonthBudgetsProvider('2026-12').overrideWith(
            (ref) => Stream.value([_budget(yearMonth: '2026-12', amountMinor: 100000)]),
          ),
          ledgerExchangeRatesProvider('CNY').overrideWith(
            (ref) => Stream.value({'CNY': ExchangeRate.identity('CNY')}),
          ),
          subscriptionsStreamProvider.overrideWith(
            (ref) => Stream.value([
              _sub(
                id: 'sub-cancel',
                name: 'Unused Cloud',
                amountMinor: 2500,
                cycle: BillingCycle.monthly,
                isTrial: true,
              ),
            ]),
          ),
          projectsStreamProvider.overrideWith((ref) => Stream.value([detail.project])),
          projectDetailStreamProvider('proj-reimb').overrideWith((ref) => Stream.value(detail)),
          importBatchesStreamProvider.overrideWith((ref) => Stream.value([_batch('batch-1')])),
          settlementsStreamProvider.overrideWith((ref) => Stream.value(const [])),
        ],
      );
      addTearDown(container.dispose);

      final shieldReady = Completer<void>();
      final receiptReady = Completer<void>();
      final shieldSub = container.listen(
        coinPouchShieldProvider,
        (_, next) {
          if (next.hasValue && !shieldReady.isCompleted) {
            shieldReady.complete();
          }
        },
        fireImmediately: true,
      );
      final receiptSub = container.listen(
        monthlyThermalReceiptProvider((year: 2026, month: 12)),
        (_, next) {
          if (next.hasValue && !receiptReady.isCompleted) {
            receiptReady.complete();
          }
        },
        fireImmediately: true,
      );
      addTearDown(shieldSub.close);
      addTearDown(receiptSub.close);

      await Future.wait([
        shieldReady.future,
        receiptReady.future,
      ]).timeout(const Duration(seconds: 5));

      final shieldAsync = container.read(currentMonthShieldSummaryProvider);
      expect(shieldAsync.hasValue, isTrue);
      final shield = shieldAsync.requireValue;
      // Claims 45000 + Cancelled sub (2500 * 12 = 30000) + Budget remaining (100000 - 12000 = 88000) = 163000
      expect(shield.totalValueRescued, equals(Money(amountMinor: 163000, currencyCode: 'CNY')));
      expect(shield.unlockedBadgeCount, equals(5)); // all except ledgerStarter (1/10)
      expect(shield.grade, equals(GuardRatingGrade.master));

      final receiptAsync = container.read(monthlyThermalReceiptProvider((year: 2026, month: 12)));
      expect(receiptAsync.hasValue, isTrue);
      expect(receiptAsync.requireValue, equals(shield.monthlyReceipt));
    });

    test('includes unlinked settled/partially-settled reimburse settlements while avoiding double-counting', () async {
      final linkedProject = _projectDetail(
        id: 'proj-linked',
        title: 'Linked Project',
        status: ProjectStatus.reimbursed,
        expenseMinors: [20000],
        reimbursedAtUtc: DateTime.utc(2026, 12, 5),
      );
      final now = DateTime.utc(2026, 12, 10);
      final settlements = <SettlementRecord>[
        // Unlinked, fully settled USD reimburse in Dec: $10.00 * 7.25 = ¥72.50 (7250 minor)
        SettlementRecord(
          id: 's-full-usd',
          kind: SettlementKind.reimburse,
          status: SettlementStatus.settled,
          title: 'Airport Taxi',
          amount: Money(amountMinor: 1000, currencyCode: 'USD'),
          settledAmount: Money(amountMinor: 1000, currencyCode: 'USD'),
          occurredAtUtc: DateTime.utc(2026, 12, 1),
          settledAtUtc: DateTime.utc(2026, 12, 8),
          createdAtUtc: now,
          updatedAtUtc: now,
        ),
        // Unlinked, partially settled CNY reimburse (settled in Nov via updatedAtUtc fallback)
        // Counts ¥150.00 in all-time total, NOT Dec receipt
        SettlementRecord(
          id: 's-partial-nov',
          kind: SettlementKind.reimburse,
          status: SettlementStatus.open,
          title: 'Hotel Deposit',
          amount: Money(amountMinor: 30000, currencyCode: 'CNY'),
          settledAmount: Money(amountMinor: 15000, currencyCode: 'CNY'),
          occurredAtUtc: DateTime.utc(2026, 11, 10),
          settledAtUtc: null,
          createdAtUtc: DateTime.utc(2026, 11, 10),
          updatedAtUtc: DateTime.utc(2026, 11, 20),
        ),
        // Linked to known project -> MUST be excluded from settlement count/sum
        SettlementRecord(
          id: 's-linked-dup',
          kind: SettlementKind.reimburse,
          status: SettlementStatus.settled,
          title: 'Dup Linked',
          amount: Money(amountMinor: 20000, currencyCode: 'CNY'),
          settledAmount: Money(amountMinor: 20000, currencyCode: 'CNY'),
          linkedProjectId: 'proj-linked',
          occurredAtUtc: DateTime.utc(2026, 12, 5),
          settledAtUtc: DateTime.utc(2026, 12, 5),
          createdAtUtc: now,
          updatedAtUtc: now,
        ),
        // Lend & Borrow settled -> MUST be excluded from claimsRecoveredTotal
        SettlementRecord(
          id: 's-lend',
          kind: SettlementKind.lend,
          status: SettlementStatus.settled,
          title: 'Friend Loan',
          amount: Money(amountMinor: 50000, currencyCode: 'CNY'),
          settledAmount: Money(amountMinor: 50000, currencyCode: 'CNY'),
          occurredAtUtc: DateTime.utc(2026, 12, 2),
          settledAtUtc: DateTime.utc(2026, 12, 9),
          createdAtUtc: now,
          updatedAtUtc: now,
        ),
      ];

      final directSummary = service.compute(
        receiptYear: 2026,
        receiptMonth: 12,
        allTransactions: const [],
        subscriptions: const [],
        projectDetails: [linkedProject],
        importBatches: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 15),
        settlements: settlements,
      );

      // All-time: project 20000 + s-full-usd 7250 + s-partial-nov 15000 = 42250
      expect(
        directSummary.claimsRecoveredTotal,
        equals(Money(amountMinor: 42250, currencyCode: 'CNY')),
      );
      expect(directSummary.reimbursedProjectCount, equals(3));
      // Dec receipt: project 20000 + s-full-usd 7250 = 27250
      expect(
        directSummary.monthlyReceipt.monthClaimsRecovered,
        equals(Money(amountMinor: 27250, currencyCode: 'CNY')),
      );
      expect(directSummary.monthlyReceipt.monthReimbursedCount, equals(2));
      expect(
        directSummary.badges.firstWhere((b) => b.id == GuardBadgeId.onTimeClaimer).unlocked,
        isTrue,
      );

      // Partial reimburse alone unlocks onTimeClaimer even with 0 projects
      final onlySettlement = service.compute(
        receiptYear: 2026,
        receiptMonth: 12,
        allTransactions: const [],
        subscriptions: const [],
        projectDetails: const [],
        importBatches: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 15),
        settlements: [
          SettlementRecord(
            id: 's-only-partial',
            kind: SettlementKind.reimburse,
            status: SettlementStatus.open,
            title: 'Partial Only',
            amount: Money(amountMinor: 40000, currencyCode: 'CNY'),
            settledAmount: Money(amountMinor: 12000, currencyCode: 'CNY'),
            occurredAtUtc: DateTime.utc(2026, 12, 10),
            createdAtUtc: now,
            updatedAtUtc: now,
          ),
        ],
      );
      expect(
        onlySettlement.claimsRecoveredTotal,
        equals(Money(amountMinor: 12000, currencyCode: 'CNY')),
      );
      expect(onlySettlement.reimbursedProjectCount, equals(1));
      expect(
        onlySettlement.badges.firstWhere((b) => b.id == GuardBadgeId.onTimeClaimer).unlocked,
        isTrue,
      );

      // Provider reactivity with overridden settlementsStreamProvider
      final container = ProviderContainer(
        overrides: [
          ledgerClockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 15, 10, 0)),
          dashboardClockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 15, 10, 0)),
          ledgerBaseCurrencyProvider.overrideWithValue('CNY'),
          allLedgerTransactionsStreamProvider.overrideWith((ref) => Stream.value(const [])),
          ledgerMonthBudgetsProvider('2026-12').overrideWith((ref) => Stream.value(const [])),
          ledgerExchangeRatesProvider('CNY').overrideWith(
            (ref) => Stream.value({'CNY': ExchangeRate.identity('CNY')}),
          ),
          subscriptionsStreamProvider.overrideWith((ref) => Stream.value(const [])),
          projectsStreamProvider.overrideWith((ref) => Stream.value([linkedProject.project])),
          projectDetailStreamProvider('proj-linked').overrideWith(
            (ref) => Stream.value(linkedProject),
          ),
          importBatchesStreamProvider.overrideWith((ref) => Stream.value(const [])),
          settlementsStreamProvider.overrideWith((ref) => Stream.value(settlements)),
        ],
      );
      addTearDown(container.dispose);

      final ready = Completer<void>();
      final sub = container.listen(
        currentMonthShieldSummaryProvider,
        (_, next) {
          if (next.hasValue && !ready.isCompleted) ready.complete();
        },
        fireImmediately: true,
      );
      addTearDown(sub.close);
      await ready.future.timeout(const Duration(seconds: 5));

      final providerShield = container.read(currentMonthShieldSummaryProvider).requireValue;
      expect(
        providerShield.claimsRecoveredTotal,
        equals(Money(amountMinor: 42250, currencyCode: 'CNY')),
      );
    });
  });
}
