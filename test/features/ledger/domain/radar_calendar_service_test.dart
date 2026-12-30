import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leakguard/core/domain/domain.dart';
import 'package:leakguard/core/money/money.dart';
import 'package:leakguard/features/claims/data/claims_providers.dart';
import 'package:leakguard/features/claims/domain/claims_repository.dart';
import 'package:leakguard/features/ledger/data/ledger_providers.dart';
import 'package:leakguard/features/ledger/data/v3_insights_providers.dart';
import 'package:leakguard/features/subscriptions/data/subscription_providers.dart';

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
  String merchant = '',
  String notes = '',
  bool isReimbursable = false,
  String? linkedExpenseId,
  String? linkedSubscriptionId,
  DateTime? subscriptionCycleDateUtc,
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
    account: PaymentAccount.wechat,
    occurredAtUtc: toUtcCalendarDate(occurredAtUtc),
    merchant: merchant,
    notes: notes,
    isReimbursable: isReimbursable,
    linkedExpenseId: linkedExpenseId,
    linkedSubscriptionId: linkedSubscriptionId,
    subscriptionCycleDateUtc: subscriptionCycleDateUtc,
    createdAtUtc: now,
    updatedAtUtc: now,
  );
}

Subscription _sub({
  required String id,
  required String name,
  required int amountMinor,
  String currency = 'CNY',
  BillingCycle cycle = BillingCycle.monthly,
  int? customCycleDays,
  int anchorDayOfMonth = 15,
  required DateTime nextBillingAtUtc,
  bool isTrial = false,
  DateTime? trialEndsAtUtc,
  SubscriptionStatus status = SubscriptionStatus.active,
}) {
  final now = DateTime.utc(2026, 11, 1);
  return Subscription(
    id: id,
    name: name,
    providerChannel: BillingChannel.alipay,
    category: SubscriptionCategory.ai,
    amount: Money(amountMinor: amountMinor, currencyCode: currency),
    billingCycle: cycle,
    customCycleDays: customCycleDays,
    anchorDayOfMonth: anchorDayOfMonth,
    nextBillingAtUtc: toUtcCalendarDate(nextBillingAtUtc),
    isTrial: isTrial,
    trialEndsAtUtc: trialEndsAtUtc == null ? null : toUtcCalendarDate(trialEndsAtUtc),
    status: status,
    createdAtUtc: now,
    updatedAtUtc: now,
  );
}

ReimbursementProject _project({
  required String id,
  required String title,
  required ProjectStatus status,
  String baseCurrency = 'CNY',
  DateTime? deadlineAtUtc,
  DateTime? submittedAtUtc,
  DateTime? reimbursedAtUtc,
}) {
  final now = DateTime.utc(2026, 11, 1);
  return ReimbursementProject(
    id: id,
    title: title,
    status: status,
    baseCurrency: baseCurrency,
    deadlineAtUtc: deadlineAtUtc == null ? null : toUtcCalendarDate(deadlineAtUtc),
    submittedAtUtc: submittedAtUtc,
    reimbursedAtUtc: reimbursedAtUtc,
    createdAtUtc: now,
    updatedAtUtc: now,
  );
}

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
    return ExchangeRate(
      fromCurrency: 'JPY',
      toCurrency: 'CNY',
      rateMicros: 48333,
    );
  }
  return null;
}

void main() {
  const service = RadarCalendarService();

  group('RadarCalendarService — grid geometry & leap years', () {
    test('handles leap year Feb (29 days), common Feb (28 days), and Monday-first padding', () {
      // 2024-02-01 is Thursday -> leadingEmptySlots = 3
      final feb2024 = service.buildMonth(
        year: 2024,
        month: 2,
        transactions: const [],
        subscriptions: const [],
        projects: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2024, 2, 15),
      );
      expect(feb2024.days, hasLength(29));
      expect(feb2024.days.first.dayOfMonth, equals(1));
      expect(feb2024.days.last.dayOfMonth, equals(29));
      expect(feb2024.days.last.dateUtc, equals(DateTime.utc(2024, 2, 29)));
      expect(feb2024.leadingEmptySlots, equals(3));
      expect(feb2024.leadingPadDays, equals(3));

      // 2026-02-01 is Sunday -> leadingEmptySlots = 6
      final feb2026 = service.buildMonth(
        year: 2026,
        month: 2,
        transactions: const [],
        subscriptions: const [],
        projects: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 2, 15),
      );
      expect(feb2026.days, hasLength(28));
      expect(feb2026.days.last.dateUtc, equals(DateTime.utc(2026, 2, 28)));
      expect(feb2026.leadingEmptySlots, equals(6));

      // 2026-06-01 is Monday -> leadingEmptySlots = 0
      final jun2026 = service.buildMonth(
        year: 2026,
        month: 6,
        transactions: const [],
        subscriptions: const [],
        projects: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 6, 15),
      );
      expect(jun2026.days, hasLength(30));
      expect(jun2026.leadingEmptySlots, equals(0));
    });

    test('rejects invalid month outside 1..12', () {
      expect(
        () => service.buildMonth(
          year: 2026,
          month: 0,
          transactions: const [],
          subscriptions: const [],
          projects: const [],
          displayCurrency: 'CNY',
          rateLookup: _fixedRates,
          todayUtc: DateTime.utc(2026, 12, 10),
        ),
        throwsRangeError,
      );
      expect(
        () => service.buildMonth(
          year: 2026,
          month: 13,
          transactions: const [],
          subscriptions: const [],
          projects: const [],
          displayCurrency: 'CNY',
          rateLookup: _fixedRates,
          todayUtc: DateTime.utc(2026, 12, 10),
        ),
        throwsRangeError,
      );
    });
  });

  group('RadarCalendarService — heat thresholds & reimbursable exclusion', () {
    test('classifies future, noSpend, safe, caution, and overPace using exact integer math', () {
      // Budget ¥3,100.30 across 31 days -> integer floor baseline = 310030 ~/ 31 == 10000 (¥100.00)
      final budget = _budget(yearMonth: '2026-12', amountMinor: 310030);
      final txs = [
        // Day 1: 0 personal spend, ¥500 income -> noSpend
        _tx(
          id: 'inc-1',
          type: LedgerTransactionType.income,
          category: LedgerCategory.salary,
          amountMinor: 50000,
          occurredAtUtc: DateTime.utc(2026, 12, 1),
        ),
        // Day 2: exactly 1.0x baseline (10000) -> safe
        _tx(
          id: 'safe-exact',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amountMinor: 10000,
          occurredAtUtc: DateTime.utc(2026, 12, 2),
        ),
        // Day 3: 10001 (just over 1.0x) -> caution
        _tx(
          id: 'caution-low',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amountMinor: 10001,
          occurredAtUtc: DateTime.utc(2026, 12, 3),
        ),
        // Day 4: exactly 1.5x baseline (15000) -> caution
        _tx(
          id: 'caution-exact',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.shopping,
          amountMinor: 15000,
          occurredAtUtc: DateTime.utc(2026, 12, 4),
        ),
        // Day 5: 15001 (just over 1.5x) -> overPace
        _tx(
          id: 'over-low',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.shopping,
          amountMinor: 15001,
          occurredAtUtc: DateTime.utc(2026, 12, 5),
        ),
        // Day 8 (future relative to today=Dec 6): pre-entered spend still marked future
        _tx(
          id: 'future-tx',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.travel,
          amountMinor: 99999,
          occurredAtUtc: DateTime.utc(2026, 12, 8),
        ),
        // Out-of-month transaction ignored
        _tx(
          id: 'prev-month',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amountMinor: 50000,
          occurredAtUtc: DateTime.utc(2026, 11, 30),
        ),
      ];

      final month = service.buildMonth(
        year: 2026,
        month: 12,
        transactions: txs,
        subscriptions: const [],
        projects: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 6),
        totalMonthlyBudget: budget,
      );

      expect(month.hasBudgetBaseline, isTrue);
      expect(month.dailyBaseline, equals(Money(amountMinor: 10000, currencyCode: 'CNY')));
      expect(month.dailySafeTargetMinor, equals(10000));
      expect(month.elapsedDaysCount, equals(6));
      expect(month.noSpendDaysCount, equals(2)); // Day 1 & Day 6 (today)
      expect(month.safeDaysCount, equals(3)); // Day 1 (noSpend), Day 2 (safe), Day 6 (noSpend)
      expect(month.overPaceDaysCount, equals(1)); // Day 5
      expect(month.maxExpenseMinor, equals(99999));

      expect(month.days[0].heatLevel, equals(CalendarHeatLevel.noSpend));
      expect(month.days[0].income, equals(Money(amountMinor: 50000, currencyCode: 'CNY')));
      expect(month.days[1].heatLevel, equals(CalendarHeatLevel.safe));
      expect(month.days[2].heatLevel, equals(CalendarHeatLevel.caution));
      expect(month.days[3].heatLevel, equals(CalendarHeatLevel.caution));
      expect(month.days[4].heatLevel, equals(CalendarHeatLevel.overPace));
      expect(month.days[5].isToday, isTrue);
      expect(month.days[5].isFuture, isFalse);
      expect(month.days[5].heatLevel, equals(CalendarHeatLevel.noSpend));
      expect(month.days[7].isFuture, isTrue);
      expect(month.days[7].heatLevel, equals(CalendarHeatLevel.future));
      expect(month.days[7].personalNetExpense, equals(Money(amountMinor: 99999, currencyCode: 'CNY')));
    });

    test('excludes reimbursable expenses from personal heat level while preserving grossExpense', () {
      final budget = _budget(yearMonth: '2026-12', amountMinor: 310000); // 10000/day
      final txs = [
        // Day 1: ONLY reimbursable ¥500 -> personalNet == 0 -> noSpend
        _tx(
          id: 'reimb-only',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.travel,
          amountMinor: 50000,
          occurredAtUtc: DateTime.utc(2026, 12, 1),
          isReimbursable: true,
        ),
        // Day 2: ¥80 personal + ¥500 reimbursable -> personalNet == 8000 <= 10000 -> safe
        _tx(
          id: 'personal-2',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amountMinor: 8000,
          occurredAtUtc: DateTime.utc(2026, 12, 2),
        ),
        _tx(
          id: 'reimb-2',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.travel,
          amountMinor: 50000,
          occurredAtUtc: DateTime.utc(2026, 12, 2),
          isReimbursable: true,
        ),
      ];

      final month = service.buildMonth(
        year: 2026,
        month: 12,
        transactions: txs,
        subscriptions: const [],
        projects: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 3),
        totalMonthlyBudget: budget,
      );

      final day1 = month.days[0];
      expect(day1.grossExpense, equals(Money(amountMinor: 50000, currencyCode: 'CNY')));
      expect(day1.personalNetExpense, equals(Money.zero('CNY')));
      expect(day1.reimbursableExpense, equals(Money(amountMinor: 50000, currencyCode: 'CNY')));
      expect(day1.heatLevel, equals(CalendarHeatLevel.noSpend));

      final day2 = month.days[1];
      expect(day2.grossExpense, equals(Money(amountMinor: 58000, currencyCode: 'CNY')));
      expect(day2.personalNetExpense, equals(Money(amountMinor: 8000, currencyCode: 'CNY')));
      expect(day2.reimbursableExpense, equals(Money(amountMinor: 50000, currencyCode: 'CNY')));
      expect(day2.heatLevel, equals(CalendarHeatLevel.safe));
    });

    test('falls back to elapsed daily average when no monthly budget exists, and handles zero baseline', () {
      // 10 elapsed days, total personal net = 100000 -> dailyBaseline = 10000
      final txs = [
        _tx(
          id: 'd1',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amountMinor: 10000,
          occurredAtUtc: DateTime.utc(2026, 12, 1),
        ),
        _tx(
          id: 'd2',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amountMinor: 14000, // 1.4x -> caution
          occurredAtUtc: DateTime.utc(2026, 12, 2),
        ),
        _tx(
          id: 'd3',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.shopping,
          amountMinor: 76000, // 7.6x -> overPace
          occurredAtUtc: DateTime.utc(2026, 12, 3),
        ),
      ];

      final month = service.buildMonth(
        year: 2026,
        month: 12,
        transactions: txs,
        subscriptions: const [],
        projects: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 10),
      );

      expect(month.hasBudgetBaseline, isFalse);
      expect(month.dailyBaseline, equals(Money(amountMinor: 10000, currencyCode: 'CNY')));
      expect(month.days[0].heatLevel, equals(CalendarHeatLevel.safe));
      expect(month.days[1].heatLevel, equals(CalendarHeatLevel.caution));
      expect(month.days[2].heatLevel, equals(CalendarHeatLevel.overPace));
      expect(month.days[3].heatLevel, equals(CalendarHeatLevel.noSpend));

      // Tiny spend (5 minor over 10 days -> integer floor baseline == 0) -> safe, not overPace
      final tinyMonth = service.buildMonth(
        year: 2026,
        month: 12,
        transactions: [
          _tx(
            id: 'tiny',
            type: LedgerTransactionType.expense,
            category: LedgerCategory.food,
            amountMinor: 5,
            occurredAtUtc: DateTime.utc(2026, 12, 1),
          ),
        ],
        subscriptions: const [],
        projects: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 10),
      );
      expect(tinyMonth.dailyBaseline, equals(Money.zero('CNY')));
      expect(tinyMonth.days[0].heatLevel, equals(CalendarHeatLevel.safe));
    });

    test('handles BigInt heat comparison safely near maxSafeMinor without overflow', () {
      // Budget 3,100,000,000,000 minor across 31 days -> dailyBaseline = 100,000,000,000
      final budget = _budget(yearMonth: '2026-12', amountMinor: 3100000000000);
      final month = service.buildMonth(
        year: 2026,
        month: 12,
        transactions: [
          _tx(
            id: 'big-caution',
            type: LedgerTransactionType.expense,
            category: LedgerCategory.housing,
            amountMinor: 150000000000, // exactly 1.5x -> caution
            occurredAtUtc: DateTime.utc(2026, 12, 1),
          ),
          _tx(
            id: 'big-over',
            type: LedgerTransactionType.expense,
            category: LedgerCategory.housing,
            amountMinor: 150000000001, // 1 minor over 1.5x -> overPace
            occurredAtUtc: DateTime.utc(2026, 12, 2),
          ),
        ],
        subscriptions: const [],
        projects: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 5),
        totalMonthlyBudget: budget,
      );

      expect(month.days[0].heatLevel, equals(CalendarHeatLevel.caution));
      expect(month.days[1].heatLevel, equals(CalendarHeatLevel.overPace));
    });
  });

  group('RadarCalendarService — safe-day streaks across current, past, and future months', () {
    test('calculates currentSafeStreakDays and longestSafeStreakDays excluding future days', () {
      final budget = _budget(yearMonth: '2026-12', amountMinor: 310000); // 10000/day
      // today = Dec 10 (10 elapsed days):
      // Days 1..4: noSpend/safe (streak = 4)
      // Day 5: caution (breaks streak)
      // Days 6..7: noSpend (streak = 2)
      // Day 8: overPace (breaks streak)
      // Days 9..10: safe/noSpend (current streak = 2)
      // Days 11..31: future (must NOT extend streak!)
      final txs = [
        _tx(
          id: 'd2-safe',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amountMinor: 9000,
          occurredAtUtc: DateTime.utc(2026, 12, 2),
        ),
        _tx(
          id: 'd5-caution',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amountMinor: 12000,
          occurredAtUtc: DateTime.utc(2026, 12, 5),
        ),
        _tx(
          id: 'd8-over',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.shopping,
          amountMinor: 25000,
          occurredAtUtc: DateTime.utc(2026, 12, 8),
        ),
        _tx(
          id: 'd9-safe',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amountMinor: 5000,
          occurredAtUtc: DateTime.utc(2026, 12, 9),
        ),
      ];

      final current = service.buildMonth(
        year: 2026,
        month: 12,
        transactions: txs,
        subscriptions: const [],
        projects: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 10),
        totalMonthlyBudget: budget,
      );

      expect(current.elapsedDaysCount, equals(10));
      expect(current.safeDaysCount, equals(8)); // Days 1,2,3,4,6,7,9,10
      expect(current.overPaceDaysCount, equals(1)); // Day 8
      expect(current.currentSafeStreakDays, equals(2)); // Days 9..10
      expect(current.longestSafeStreakDays, equals(4)); // Days 1..4

      // Past month: Nov 2026 when today is Dec 10 -> all 30 days elapsed, streak counts from Nov 30
      final past = service.buildMonth(
        year: 2026,
        month: 11,
        transactions: [
          _tx(
            id: 'nov-27-over',
            type: LedgerTransactionType.expense,
            category: LedgerCategory.shopping,
            amountMinor: 30000,
            occurredAtUtc: DateTime.utc(2026, 11, 27),
          ),
        ],
        subscriptions: const [],
        projects: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 10),
        totalMonthlyBudget: _budget(yearMonth: '2026-11', amountMinor: 300000), // 10000/day
      );
      expect(past.elapsedDaysCount, equals(30));
      expect(past.currentSafeStreakDays, equals(3)); // Nov 28, 29, 30
      expect(past.longestSafeStreakDays, equals(26)); // Nov 1..26

      // Future month: Jan 2027 -> 0 elapsed, 0 streaks
      final future = service.buildMonth(
        year: 2027,
        month: 1,
        transactions: const [],
        subscriptions: const [],
        projects: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 10),
      );
      expect(future.elapsedDaysCount, equals(0));
      expect(future.noSpendDaysCount, equals(0));
      expect(future.safeDaysCount, equals(0));
      expect(future.currentSafeStreakDays, equals(0));
      expect(future.longestSafeStreakDays, equals(0));
      expect(future.days.every((d) => d.isFuture && d.heatLevel == CalendarHeatLevel.future), isTrue);
    });
  });

  group('RadarCalendarService — subscription & claim event markers', () {
    test('merges logged, trialEnd, and scheduled subscription events with dedup & FX conversion', () {
      final subs = [
        // Active monthly sub logged on Dec 5 (scheduled on Dec 5 must be deduplicated!)
        _sub(
          id: 'sub-logged',
          name: 'iCloud+',
          amountMinor: 2100,
          anchorDayOfMonth: 5,
          nextBillingAtUtc: DateTime.utc(2026, 12, 5),
        ),
        // Active trial ending Dec 12 (USD -> CNY converted via 7.25)
        _sub(
          id: 'sub-trial',
          name: 'Cursor Pro',
          amountMinor: 2000, // $20.00 -> ¥145.00
          currency: 'USD',
          anchorDayOfMonth: 12,
          nextBillingAtUtc: DateTime.utc(2026, 12, 12),
          isTrial: true,
          trialEndsAtUtc: DateTime.utc(2026, 12, 12),
        ),
        // Pending-cancel weekly sub starting Dec 3 (projects Dec 3, 10, 17, 24, 31)
        _sub(
          id: 'sub-weekly',
          name: 'Weekly Pass',
          amountMinor: 1000,
          cycle: BillingCycle.weekly,
          anchorDayOfMonth: 3,
          nextBillingAtUtc: DateTime.utc(2026, 12, 3),
          status: SubscriptionStatus.pendingCancel,
        ),
        // Cancelled sub must NOT emit scheduled or trial markers
        _sub(
          id: 'sub-cancelled',
          name: 'Old VPN',
          amountMinor: 3000,
          anchorDayOfMonth: 20,
          nextBillingAtUtc: DateTime.utc(2026, 12, 20),
          status: SubscriptionStatus.cancelled,
        ),
      ];

      final txs = [
        _tx(
          id: 'tx-sub-logged',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.subscription,
          amountMinor: 2100,
          occurredAtUtc: DateTime.utc(2026, 12, 5),
          merchant: 'iCloud+',
          linkedSubscriptionId: 'sub-logged',
          subscriptionCycleDateUtc: DateTime.utc(2026, 12, 5),
        ),
      ];

      final month = service.buildMonth(
        year: 2026,
        month: 12,
        transactions: txs,
        subscriptions: subs,
        projects: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 10),
      );

      // Dec 5: exactly 1 logged event (scheduled deduplicated)
      final day5 = month.days[4];
      expect(day5.hasSubscriptionMarker, isTrue);
      expect(day5.subEvents, hasLength(1));
      expect(day5.subEvents.first.kind, equals(CalendarSubMarkerKind.logged));
      expect(day5.subEvents.first.name, equals('iCloud+'));
      expect(day5.subEvents.first.convertedAmount, equals(Money(amountMinor: 2100, currencyCode: 'CNY')));

      // Dec 12: exactly 1 trialEnd event converted USD -> CNY (¥145.00)
      final day12 = month.days[11];
      expect(day12.subEvents, hasLength(1));
      expect(day12.subEvents.first.kind, equals(CalendarSubMarkerKind.trialEnd));
      expect(day12.subEvents.first.originalAmount, equals(Money(amountMinor: 2000, currencyCode: 'USD')));
      expect(day12.subEvents.first.convertedAmount, equals(Money(amountMinor: 14500, currencyCode: 'CNY')));

      // Weekly pendingCancel on Dec 3, 10, 17, 24, 31
      for (final dayNum in [3, 10, 17, 24, 31]) {
        final cell = month.days[dayNum - 1];
        expect(cell.subEvents, hasLength(1));
        expect(cell.subEvents.first.kind, equals(CalendarSubMarkerKind.scheduled));
        expect(cell.subEvents.first.isPendingCancel, isTrue);
      }

      // Cancelled sub on Dec 20 has zero markers
      expect(month.days[19].subEvents, isEmpty);

      // Total: 1 logged + 1 trialEnd + 5 weekly scheduled = 7
      expect(month.subscriptionEventCount, equals(7));
    });

    test('handles trial without trialEndsAtUtc and logged tx for deleted subscription gracefully', () {
      final month = service.buildMonth(
        year: 2026,
        month: 12,
        transactions: [
          _tx(
            id: 'orphan-sub-tx',
            type: LedgerTransactionType.expense,
            category: LedgerCategory.subscription,
            amountMinor: 1800,
            occurredAtUtc: DateTime.utc(2026, 12, 4),
            merchant: 'Legacy Stream',
            linkedSubscriptionId: 'deleted-sub-id',
          ),
        ],
        subscriptions: [
          _sub(
            id: 'trial-no-end',
            name: 'Trial Fallback',
            amountMinor: 2900,
            anchorDayOfMonth: 14,
            nextBillingAtUtc: DateTime.utc(2026, 12, 14),
            isTrial: true,
            trialEndsAtUtc: null,
          ),
        ],
        projects: const [],
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 10),
      );

      expect(month.days[3].subEvents.single.kind, equals(CalendarSubMarkerKind.logged));
      expect(month.days[3].subEvents.single.name, equals('Legacy Stream'));
      expect(month.days[13].subEvents.single.kind, equals(CalendarSubMarkerKind.trialEnd));
      expect(month.days[13].subEvents.single.name, equals('Trial Fallback'));
    });

    test('places claim deadline (draft/pending) and reimbursed milestones with converted totals', () {
      final projects = [
        _project(
          id: 'p-draft',
          title: 'Beijing Summit',
          status: ProjectStatus.draft,
          deadlineAtUtc: DateTime.utc(2026, 12, 15),
        ),
        _project(
          id: 'p-pending',
          title: 'Tokyo Client Trip',
          status: ProjectStatus.pending,
          baseCurrency: 'USD',
          deadlineAtUtc: DateTime.utc(2026, 12, 15),
        ),
        _project(
          id: 'p-submitted',
          title: 'Already Submitted',
          status: ProjectStatus.submitted,
          deadlineAtUtc: DateTime.utc(2026, 12, 18),
          submittedAtUtc: DateTime.utc(2026, 12, 10),
        ),
        _project(
          id: 'p-reimbursed',
          title: 'Q4 Offsite',
          status: ProjectStatus.reimbursed,
          deadlineAtUtc: DateTime.utc(2026, 12, 5), // should NOT emit deadline
          reimbursedAtUtc: DateTime.utc(2026, 12, 22, 14, 30),
        ),
      ];

      final month = service.buildMonth(
        year: 2026,
        month: 12,
        transactions: const [],
        subscriptions: const [],
        projects: projects,
        displayCurrency: 'CNY',
        rateLookup: _fixedRates,
        todayUtc: DateTime.utc(2026, 12, 20),
        projectTotalsById: {
          'p-draft': Money(amountMinor: 42000, currencyCode: 'CNY'),
          'p-pending': Money(amountMinor: 10000, currencyCode: 'USD'), // -> ¥725.00
          'p-reimbursed': Money(amountMinor: 88000, currencyCode: 'CNY'),
        },
      );

      final day15 = month.days[14];
      expect(day15.hasClaimMarker, isTrue);
      expect(day15.claimEvents, hasLength(2));
      expect(day15.claimEvents.every((e) => e.kind == CalendarClaimMarkerKind.deadline), isTrue);
      final usdEvent = day15.claimEvents.firstWhere((e) => e.projectId == 'p-pending');
      expect(usdEvent.amount, equals(Money(amountMinor: 72500, currencyCode: 'CNY')));

      // Submitted project emits no deadline/reimbursed marker
      expect(month.days[17].claimEvents, isEmpty);

      // Reimbursed project emits ONLY reimbursed on Dec 22, not deadline on Dec 5
      expect(month.days[4].claimEvents, isEmpty);
      final day22 = month.days[21];
      expect(day22.claimEvents, hasLength(1));
      expect(day22.claimEvents.first.kind, equals(CalendarClaimMarkerKind.reimbursed));
      expect(day22.claimEvents.first.amount, equals(Money(amountMinor: 88000, currencyCode: 'CNY')));

      expect(month.claimEventCount, equals(3));
    });
  });

  group('v3_insights_providers — radarCalendarMonthProvider reactivity', () {
    test('combines transactions, budgets, subscriptions, and claim totals reactively', () async {
      final project = _project(
        id: 'proj-1',
        title: 'Shanghai Visit',
        status: ProjectStatus.pending,
        deadlineAtUtc: DateTime.utc(2026, 12, 18),
      );
      final expense = ExpenseItem(
        id: 'exp-1',
        projectId: 'proj-1',
        amount: Money(amountMinor: 35000, currencyCode: 'CNY'),
        exchangeRate: ExchangeRate.identity('CNY'),
        convertedAmount: Money(amountMinor: 35000, currencyCode: 'CNY'),
        incurredAtUtc: DateTime.utc(2026, 12, 10),
        merchant: 'CRH',
        merchantNormalized: 'crh',
        category: ExpenseCategory.transport,
        createdAtUtc: DateTime.utc(2026, 12, 10),
        updatedAtUtc: DateTime.utc(2026, 12, 10),
      );

      final container = ProviderContainer(
        overrides: [
          ledgerClockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 20, 8, 0)),
          ledgerBaseCurrencyProvider.overrideWithValue('CNY'),
          ledgerMonthTransactionsProvider((year: 2026, month: 12)).overrideWith(
            (ref) => Stream.value([
              _tx(
                id: 'tx-1',
                type: LedgerTransactionType.expense,
                category: LedgerCategory.food,
                amountMinor: 4500,
                occurredAtUtc: DateTime.utc(2026, 12, 12),
              ),
            ]),
          ),
          ledgerMonthBudgetsProvider('2026-12').overrideWith(
            (ref) => Stream.value([_budget(yearMonth: '2026-12', amountMinor: 310000)]),
          ),
          ledgerExchangeRatesProvider('CNY').overrideWith(
            (ref) => Stream.value({'CNY': ExchangeRate.identity('CNY')}),
          ),
          subscriptionsStreamProvider.overrideWith(
            (ref) => Stream.value([
              _sub(
                id: 'sub-1',
                name: 'Cloud Drive',
                amountMinor: 1500,
                anchorDayOfMonth: 25,
                nextBillingAtUtc: DateTime.utc(2026, 12, 25),
              ),
            ]),
          ),
          projectsStreamProvider.overrideWith((ref) => Stream.value([project])),
          projectDetailStreamProvider('proj-1').overrideWith(
            (ref) => Stream.value(
              ProjectDetail(
                project: project,
                expenses: [ExpenseWithAttachments(expense: expense, attachments: const [])],
              ),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      // Keep listeners active until streams emit first events.
      final ready = Completer<void>();
      final sub = container.listen(
        selectedMonthRadarCalendarProvider,
        (_, next) {
          if (next.hasValue && !ready.isCompleted) {
            ready.complete();
          }
        },
        fireImmediately: true,
      );
      addTearDown(sub.close);

      await ready.future.timeout(const Duration(seconds: 5));
      final result = container.read(selectedMonthRadarCalendarProvider);
      expect(result.hasValue, isTrue);

      final calendar = result.requireValue;
      expect(calendar.year, equals(2026));
      expect(calendar.month, equals(12));
      expect(calendar.dailyBaseline, equals(Money(amountMinor: 10000, currencyCode: 'CNY')));
      expect(calendar.days[11].personalNetExpense, equals(Money(amountMinor: 4500, currencyCode: 'CNY')));
      expect(calendar.days[17].claimEvents.single.amount, equals(Money(amountMinor: 35000, currencyCode: 'CNY')));
      expect(calendar.days[24].subEvents.single.name, equals('Cloud Drive'));
    });

    test('propagates upstream stream errors cleanly', () async {
      final container = ProviderContainer(
        overrides: [
          ledgerClockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 20)),
          ledgerBaseCurrencyProvider.overrideWithValue('CNY'),
          ledgerMonthTransactionsProvider((year: 2026, month: 12)).overrideWith(
            (ref) => Stream<List<LedgerTransaction>>.error(StateError('db error')),
          ),
          ledgerMonthBudgetsProvider('2026-12').overrideWith((ref) => Stream.value(const [])),
          ledgerExchangeRatesProvider('CNY').overrideWith(
            (ref) => Stream.value({'CNY': ExchangeRate.identity('CNY')}),
          ),
          subscriptionsStreamProvider.overrideWith((ref) => Stream.value(const [])),
          projectsStreamProvider.overrideWith((ref) => Stream.value(const [])),
        ],
      );
      addTearDown(container.dispose);

      final errored = Completer<void>();
      final sub = container.listen(
        radarCalendarMonthProvider((year: 2026, month: 12)),
        (_, next) {
          if (next.hasError && !errored.isCompleted) {
            errored.complete();
          }
        },
        fireImmediately: true,
      );
      addTearDown(sub.close);

      await errored.future.timeout(const Duration(seconds: 5));
      final state = container.read(radarCalendarMonthProvider((year: 2026, month: 12)));
      expect(state.hasError, isTrue);
      expect(state.error, isA<StateError>());
    });
  });
}
