import 'package:flutter/foundation.dart' show immutable, listEquals, mapEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/domain.dart';
import '../../../core/money/exchange_rate_repository.dart';
import '../../../core/money/money.dart';
import '../../claims/data/claims_providers.dart';
import '../../claims/domain/claims_repository.dart';
import '../../ledger/data/ledger_providers.dart';
import '../../ledger/domain/ledger_analytics_service.dart';
import '../../ledger/domain/ledger_subscription_bridge.dart';
import '../../settlements/settlements.dart';
import '../../subscriptions/data/subscription_providers.dart';
import '../../subscriptions/domain/renewal_scheduler.dart';

/// Injectable local clock for deterministic Dashboard calculations & widget tests.
///
/// Defaults to local wall clock so UTC+8 `00:00–07:59` never rolls back to
/// yesterday's calendar date; write paths still normalize instants via `.toUtc()`.
final dashboardClockProvider = Provider<DateTime Function()>(
  (ref) => () => DateTime.now(),
);

/// Default display base currency for Dashboard KPI aggregation (overridable by
/// app preferences or in widget tests).
final dashboardBaseCurrencyProvider = Provider<String>((ref) => 'CNY');

/// Tracks the calendar month `(year, month)` shown in the Dashboard V2
/// cashflow hero card and analytics strip.
class DashboardSelectedMonthNotifier extends Notifier<({int year, int month})> {
  @override
  ({int year, int month}) build() {
    final now = ref.watch(dashboardClockProvider)();
    return (year: now.year, month: now.month);
  }

  void setMonth(int year, int month) {
    RangeError.checkValueInInterval(month, 1, 12, 'month');
    state = (year: year, month: month);
  }

  void previousMonth() {
    final prev = DateTime.utc(state.year, state.month - 1, 1);
    state = (year: prev.year, month: prev.month);
  }

  void nextMonth() {
    final next = DateTime.utc(state.year, state.month + 1, 1);
    state = (year: next.year, month: next.month);
  }

  void resetToCurrentMonth() {
    final now = ref.read(dashboardClockProvider)();
    state = (year: now.year, month: now.month);
  }
}

final dashboardSelectedMonthProvider =
    NotifierProvider<DashboardSelectedMonthNotifier, ({int year, int month})>(
      DashboardSelectedMonthNotifier.new,
    );

/// Reactive exchange rates map converting supported currencies to [baseCurrency].
final dashboardExchangeRatesProvider =
    StreamProvider.family<Map<String, ExchangeRate>, String>((ref, baseCurrency) {
      final repo = ref.watch(exchangeRateRepositoryProvider);
      return repo.watchRatesForBase(baseCurrency);
    });

/// Checks whether OS exact-alarm permission is available for reminders.
///
/// Degrades gracefully to `true` when [notificationSchedulerProvider] is not
/// wired (e.g., isolated unit/widget tests without platform plugins).
final dashboardExactAlarmPermissionProvider = FutureProvider<bool>(
  (ref) async {
    final NotificationSchedulerPort port;
    try {
      port = ref.watch(notificationSchedulerProvider);
    } on UnimplementedError {
      return true;
    } catch (error) {
      if (error.toString().contains('UnimplementedError')) {
        return true;
      }
      rethrow;
    }
    return port.hasExactAlarmPermission();
  },
  retry: (retryCount, error) => null,
);

/// Semantic classification of an actionable item in the Dashboard urgent feed.
enum DashboardUrgentKind {
  subscriptionDueTodayOrOverdue,
  subscriptionTrialEnding,
  claimOverdue,
  claimPayoutDelayed,
  subscriptionDueSoon,
  claimDeadlineSoon,
}

/// Actionable item shown in the Dashboard Urgent Action Feed, sorted
/// deterministically by urgency (`docs/UI_SPECS.md` §7.1 & `UI_V2_UPGRADE_SPEC.md` §2.2).
@immutable
final class DashboardUrgentItem {
  const DashboardUrgentItem({
    required this.key,
    required this.kind,
    required this.priority,
    required this.entityId,
    required this.title,
    required this.amount,
    required this.daysMetric,
    required this.isDanger,
    this.billingChannel,
    this.subscriptionCategory,
    this.isTrial = false,
    this.isPendingCancel = false,
    this.expenseCount,
    this.missingReceiptCount,
  });

  final String key;
  final DashboardUrgentKind kind;
  final int priority;
  final String entityId;
  final String title;
  final Money amount;

  /// Days until renewal/deadline (negative = overdue) or days since submission
  /// for [DashboardUrgentKind.claimPayoutDelayed].
  final int daysMetric;
  final bool isDanger;
  final BillingChannel? billingChannel;
  final SubscriptionCategory? subscriptionCategory;
  final bool isTrial;
  final bool isPendingCancel;
  final int? expenseCount;
  final int? missingReceiptCount;

  bool get isSubscription =>
      kind == DashboardUrgentKind.subscriptionDueTodayOrOverdue ||
      kind == DashboardUrgentKind.subscriptionTrialEnding ||
      kind == DashboardUrgentKind.subscriptionDueSoon;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DashboardUrgentItem &&
          other.key == key &&
          other.kind == kind &&
          other.priority == priority &&
          other.entityId == entityId &&
          other.title == title &&
          other.amount == amount &&
          other.daysMetric == daysMetric &&
          other.isDanger == isDanger &&
          other.billingChannel == billingChannel &&
          other.subscriptionCategory == subscriptionCategory &&
          other.isTrial == isTrial &&
          other.isPendingCancel == isPendingCancel &&
          other.expenseCount == expenseCount &&
          other.missingReceiptCount == missingReceiptCount;

  @override
  int get hashCode => Object.hash(
    key,
    kind,
    priority,
    entityId,
    title,
    amount,
    daysMetric,
    isDanger,
    billingChannel,
    subscriptionCategory,
    isTrial,
    isPendingCancel,
    expenseCount,
    missingReceiptCount,
  );
}

/// Source module for a row inside the Dashboard V2 unified Recent Activity card.
enum DashboardRecentActivityKind {
  ledgerTransaction,
  claimProject,
}

/// Unified activity feed row representing either a latest Ledger transaction
/// or an active Reimbursement claim project (strictly integer [Money]).
@immutable
final class DashboardRecentActivityItem {
  const DashboardRecentActivityItem({
    required this.key,
    required this.kind,
    required this.entityId,
    required this.title,
    required this.dateUtc,
    required this.sortTimestampUtc,
    required this.amount,
    this.transactionType,
    this.ledgerCategory,
    this.paymentAccount,
    this.isFromSubscription = false,
    this.isReimbursable = false,
    this.isLinkedToClaim = false,
    this.claimStatus,
    this.claimExpenseCount,
  });

  final String key;
  final DashboardRecentActivityKind kind;
  final String entityId;

  /// Display title (merchant/notes for Ledger — empty falls back to localized
  /// category name in presentation; project title for Claims).
  final String title;
  final DateTime dateUtc;
  final DateTime sortTimestampUtc;
  final Money amount;
  final LedgerTransactionType? transactionType;
  final LedgerCategory? ledgerCategory;
  final PaymentAccount? paymentAccount;
  final bool isFromSubscription;
  final bool isReimbursable;
  final bool isLinkedToClaim;
  final ProjectStatus? claimStatus;
  final int? claimExpenseCount;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DashboardRecentActivityItem &&
          other.key == key &&
          other.kind == kind &&
          other.entityId == entityId &&
          other.title == title &&
          other.dateUtc == dateUtc &&
          other.sortTimestampUtc == sortTimestampUtc &&
          other.amount == amount &&
          other.transactionType == transactionType &&
          other.ledgerCategory == ledgerCategory &&
          other.paymentAccount == paymentAccount &&
          other.isFromSubscription == isFromSubscription &&
          other.isReimbursable == isReimbursable &&
          other.isLinkedToClaim == isLinkedToClaim &&
          other.claimStatus == claimStatus &&
          other.claimExpenseCount == claimExpenseCount;

  @override
  int get hashCode => Object.hash(
    key,
    kind,
    entityId,
    title,
    dateUtc,
    sortTimestampUtc,
    amount,
    transactionType,
    ledgerCategory,
    paymentAccount,
    isFromSubscription,
    isReimbursable,
    isLinkedToClaim,
    claimStatus,
    claimExpenseCount,
  );
}

/// Backward-compatible v1 aggregated Dashboard view model kept cleanly in sync
/// with [DashboardV2Summary] for existing shell/test consumers.
@immutable
final class DashboardSummary {
  const DashboardSummary({
    required this.displayCurrency,
    required this.pendingClaimsTotal,
    required this.activeClaimsCount,
    required this.pendingClaimsByCurrency,
    required this.upcomingSubscriptionsForecast,
    required this.urgentItems,
    required this.hasAnyData,
    required this.hasActiveSubscriptions,
  });

  final String displayCurrency;
  final Money pendingClaimsTotal;
  final int activeClaimsCount;
  final Map<String, Money> pendingClaimsByCurrency;
  final SubscriptionForecast upcomingSubscriptionsForecast;
  final List<DashboardUrgentItem> urgentItems;
  final bool hasAnyData;
  final bool hasActiveSubscriptions;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DashboardSummary &&
          other.displayCurrency == displayCurrency &&
          other.pendingClaimsTotal == pendingClaimsTotal &&
          other.activeClaimsCount == activeClaimsCount &&
          mapEquals(other.pendingClaimsByCurrency, pendingClaimsByCurrency) &&
          other.upcomingSubscriptionsForecast == upcomingSubscriptionsForecast &&
          listEquals(other.urgentItems, urgentItems) &&
          other.hasAnyData == hasAnyData &&
          other.hasActiveSubscriptions == hasActiveSubscriptions;

  @override
  int get hashCode => Object.hash(
    displayCurrency,
    pendingClaimsTotal,
    activeClaimsCount,
    Object.hashAllUnordered(
      pendingClaimsByCurrency.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    upcomingSubscriptionsForecast,
    Object.hashAll(urgentItems),
    hasAnyData,
    hasActiveSubscriptions,
  );
}

/// Unified Dashboard V2 immutable view model aggregating Bookkeeping +
/// Reimbursement Claims + Subscriptions strictly with integer [Money] and
/// integer basis points (ZERO floating-point currency math).
@immutable
final class DashboardV2Summary {
  DashboardV2Summary({
    required this.displayCurrency,
    required this.selectedMonth,
    required this.todayUtc,
    required this.canGoNextMonth,
    required this.ledgerSummary,
    required this.rolling7DayBuckets,
    required this.topCategorySlices,
    required this.recentLedgerTransactions,
    required this.pendingDueSubscriptions,
    required this.pendingDueSubscriptionsTotal,
    required this.pendingClaimsTotal,
    required this.activeClaimsCount,
    required this.pendingClaimsByCurrency,
    this.nearestClaimDeadlineDays,
    required this.upcomingSubscriptionsForecast,
    required this.activeTrialCount,
    required this.fixedSubscriptionShareBps,
    required this.urgentItems,
    required this.recentActivity,
    required this.hasLedgerData,
    required this.hasClaimsData,
    required this.hasSubscriptionsData,
    required this.hasAnyData,
    required this.hasActiveSubscriptions,
    Money? pendingReimburseTotal,
    Money? pendingLendTotal,
    Money? pendingBorrowTotal,
    Money? totalReceivableRemaining,
    Money? netSettlementReceivable,
    this.openReimburseCount = 0,
    this.openLendCount = 0,
    this.openBorrowCount = 0,
    this.openSettlementCount = 0,
    this.hasSettlementsData = false,
  }) : pendingReimburseTotal =
           pendingReimburseTotal ?? Money.zero(displayCurrency),
       pendingLendTotal = pendingLendTotal ?? Money.zero(displayCurrency),
       pendingBorrowTotal = pendingBorrowTotal ?? Money.zero(displayCurrency),
       totalReceivableRemaining =
           totalReceivableRemaining ??
           ((pendingReimburseTotal ?? Money.zero(displayCurrency)) +
               (pendingLendTotal ?? Money.zero(displayCurrency))),
       netSettlementReceivable =
           netSettlementReceivable ??
           ((pendingReimburseTotal ?? Money.zero(displayCurrency)) +
               (pendingLendTotal ?? Money.zero(displayCurrency)) -
               (pendingBorrowTotal ?? Money.zero(displayCurrency)));

  final String displayCurrency;
  final ({int year, int month}) selectedMonth;
  final DateTime todayUtc;
  final bool canGoNextMonth;

  // Bookkeeping module
  final MonthlyLedgerSummary ledgerSummary;
  final List<DailyTrendBucket> rolling7DayBuckets;
  final List<CategorySpendSlice> topCategorySlices;
  final List<LedgerTransaction> recentLedgerTransactions;

  // Subscription -> Ledger due quick-sync bridge
  final List<PendingSubscriptionCharge> pendingDueSubscriptions;
  final Money pendingDueSubscriptionsTotal;

  // Reimbursement claims module
  final Money pendingClaimsTotal;
  final int activeClaimsCount;
  final Map<String, Money> pendingClaimsByCurrency;
  final int? nearestClaimDeadlineDays;

  // Subscriptions radar module
  final SubscriptionForecast upcomingSubscriptionsForecast;
  final int activeTrialCount;
  final int fixedSubscriptionShareBps;

  // Unified feeds & module presence flags
  final List<DashboardUrgentItem> urgentItems;
  final List<DashboardRecentActivityItem> recentActivity;
  final bool hasLedgerData;
  final bool hasClaimsData;
  final bool hasSubscriptionsData;
  final bool hasAnyData;
  final bool hasActiveSubscriptions;

  // Lightweight settlements (reimburse / lend / borrow) strictly excluded from
  // daily personal ledger spend & income. Totals reflect remaining unsettled amounts.
  final Money pendingReimburseTotal;
  final Money pendingLendTotal;
  final Money pendingBorrowTotal;
  final Money totalReceivableRemaining;
  final Money netSettlementReceivable;
  final int openReimburseCount;
  final int openLendCount;
  final int openBorrowCount;
  final int openSettlementCount;
  final bool hasSettlementsData;

  /// Projects this V2 summary onto the backward-compatible [DashboardSummary].
  DashboardSummary toLegacySummary() => DashboardSummary(
    displayCurrency: displayCurrency,
    pendingClaimsTotal: pendingClaimsTotal,
    activeClaimsCount: activeClaimsCount,
    pendingClaimsByCurrency: pendingClaimsByCurrency,
    upcomingSubscriptionsForecast: upcomingSubscriptionsForecast,
    urgentItems: urgentItems,
    hasAnyData: hasAnyData,
    hasActiveSubscriptions: hasActiveSubscriptions,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DashboardV2Summary &&
          other.displayCurrency == displayCurrency &&
          other.selectedMonth == selectedMonth &&
          other.todayUtc == todayUtc &&
          other.canGoNextMonth == canGoNextMonth &&
          other.ledgerSummary == ledgerSummary &&
          listEquals(other.rolling7DayBuckets, rolling7DayBuckets) &&
          listEquals(other.topCategorySlices, topCategorySlices) &&
          listEquals(other.recentLedgerTransactions, recentLedgerTransactions) &&
          listEquals(other.pendingDueSubscriptions, pendingDueSubscriptions) &&
          other.pendingDueSubscriptionsTotal == pendingDueSubscriptionsTotal &&
          other.pendingClaimsTotal == pendingClaimsTotal &&
          other.activeClaimsCount == activeClaimsCount &&
          mapEquals(other.pendingClaimsByCurrency, pendingClaimsByCurrency) &&
          other.nearestClaimDeadlineDays == nearestClaimDeadlineDays &&
          other.upcomingSubscriptionsForecast == upcomingSubscriptionsForecast &&
          other.activeTrialCount == activeTrialCount &&
          other.fixedSubscriptionShareBps == fixedSubscriptionShareBps &&
          listEquals(other.urgentItems, urgentItems) &&
          listEquals(other.recentActivity, recentActivity) &&
          other.hasLedgerData == hasLedgerData &&
          other.hasClaimsData == hasClaimsData &&
          other.hasSubscriptionsData == hasSubscriptionsData &&
          other.hasAnyData == hasAnyData &&
          other.hasActiveSubscriptions == hasActiveSubscriptions &&
          other.pendingReimburseTotal == pendingReimburseTotal &&
          other.pendingLendTotal == pendingLendTotal &&
          other.pendingBorrowTotal == pendingBorrowTotal &&
          other.totalReceivableRemaining == totalReceivableRemaining &&
          other.netSettlementReceivable == netSettlementReceivable &&
          other.openReimburseCount == openReimburseCount &&
          other.openLendCount == openLendCount &&
          other.openBorrowCount == openBorrowCount &&
          other.openSettlementCount == openSettlementCount &&
          other.hasSettlementsData == hasSettlementsData;

  @override
  int get hashCode => Object.hashAll([
    displayCurrency,
    selectedMonth,
    todayUtc,
    canGoNextMonth,
    ledgerSummary,
    Object.hashAll(rolling7DayBuckets),
    Object.hashAll(topCategorySlices),
    Object.hashAll(recentLedgerTransactions),
    Object.hashAll(pendingDueSubscriptions),
    pendingDueSubscriptionsTotal,
    pendingClaimsTotal,
    activeClaimsCount,
    Object.hashAllUnordered(
      pendingClaimsByCurrency.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    nearestClaimDeadlineDays,
    upcomingSubscriptionsForecast,
    activeTrialCount,
    fixedSubscriptionShareBps,
    Object.hashAll(urgentItems),
    Object.hashAll(recentActivity),
    hasLedgerData,
    hasClaimsData,
    hasSubscriptionsData,
    hasAnyData,
    hasActiveSubscriptions,
    pendingReimburseTotal,
    pendingLendTotal,
    pendingBorrowTotal,
    totalReceivableRemaining,
    netSettlementReceivable,
    openReimburseCount,
    openLendCount,
    openBorrowCount,
    openSettlementCount,
    hasSettlementsData,
  ]);
}

/// Reactive unified Dashboard V2 aggregator combining Bookkeeping,
/// Reimbursement Claims, Subscriptions, due-charge sync state, exchange rates,
/// 7-day rolling sparkline buckets, and top category slices strictly via
/// integer [Money].
final dashboardV2SummaryProvider = Provider<AsyncValue<DashboardV2Summary>>((ref) {
  final displayCurrency = CurrencyRegistry.of(
    ref.watch(dashboardBaseCurrencyProvider),
  ).code;
  final now = ref.watch(dashboardClockProvider)();
  final todayUtc = DateTime.utc(now.year, now.month, now.day);
  final selectedMonth = ref.watch(dashboardSelectedMonthProvider);
  final canGoNextMonth =
      selectedMonth.year < todayUtc.year ||
      (selectedMonth.year == todayUtc.year && selectedMonth.month < todayUtc.month);

  final ledgerSummaryAsync = ref.watch(ledgerMonthSummaryProvider(selectedMonth));
  final monthTxsAsync = ref.watch(ledgerMonthTransactionsProvider(selectedMonth));
  final pendingDueSubsAsync = ref.watch(pendingDueSubscriptionsProvider);
  final projectsAsync = ref.watch(projectsStreamProvider);
  final subsAsync = ref.watch(subscriptionsStreamProvider);
  final settlementsAsync = ref.watch(settlementsStreamProvider);
  final ratesAsync = ref.watch(dashboardExchangeRatesProvider(displayCurrency));
  final scheduler = ref.watch(renewalSchedulerProvider);

  if (ledgerSummaryAsync.hasError) {
    return AsyncValue.error(
      ledgerSummaryAsync.error!,
      ledgerSummaryAsync.stackTrace ?? StackTrace.current,
    );
  }
  if (monthTxsAsync.hasError) {
    return AsyncValue.error(
      monthTxsAsync.error!,
      monthTxsAsync.stackTrace ?? StackTrace.current,
    );
  }
  if (pendingDueSubsAsync.hasError) {
    return AsyncValue.error(
      pendingDueSubsAsync.error!,
      pendingDueSubsAsync.stackTrace ?? StackTrace.current,
    );
  }
  if (projectsAsync.hasError) {
    return AsyncValue.error(
      projectsAsync.error!,
      projectsAsync.stackTrace ?? StackTrace.current,
    );
  }
  if (subsAsync.hasError) {
    return AsyncValue.error(
      subsAsync.error!,
      subsAsync.stackTrace ?? StackTrace.current,
    );
  }
  if (ratesAsync.hasError) {
    return AsyncValue.error(
      ratesAsync.error!,
      ratesAsync.stackTrace ?? StackTrace.current,
    );
  }

  final List<SettlementRecord> settlements;
  if (settlementsAsync.hasError) {
    final err = settlementsAsync.error!;
    if (err is UnimplementedError ||
        err.toString().contains('UnimplementedError')) {
      settlements = const <SettlementRecord>[];
    } else {
      return AsyncValue.error(
        err,
        settlementsAsync.stackTrace ?? StackTrace.current,
      );
    }
  } else {
    // Degrade cleanly to empty list if settlements stream has not emitted yet
    // in isolated tests that stub other streams without seeding settlements.
    settlements = settlementsAsync.value ?? const <SettlementRecord>[];
  }

  final ledgerSummary = ledgerSummaryAsync.value;
  final monthTxs = monthTxsAsync.value;
  final pendingDueSubs = pendingDueSubsAsync.value;
  final projects = projectsAsync.value;
  final subs = subsAsync.value;
  final rates = ratesAsync.value;

  if (ledgerSummary == null ||
      monthTxs == null ||
      pendingDueSubs == null ||
      projects == null ||
      subs == null ||
      rates == null) {
    return const AsyncValue.loading();
  }

  final activeProjects = projects
      .where((p) => p.status != ProjectStatus.reimbursed)
      .toList(growable: false);

  // Watch reactive ProjectDetail streams for all non-reimbursed projects.
  final activeDetails = <ProjectDetail>[];
  for (final project in activeProjects) {
    final detailAsync = ref.watch(projectDetailStreamProvider(project.id));
    if (detailAsync.hasError) {
      return AsyncValue.error(
        detailAsync.error!,
        detailAsync.stackTrace ?? StackTrace.current,
      );
    }
    final detail = detailAsync.value;
    if (detail == null) {
      if (detailAsync.isLoading) {
        return const AsyncValue.loading();
      }
      continue;
    }
    activeDetails.add(detail);
  }

  ExchangeRate? rateLookup(String fromCurrency, String toCurrency) {
    final fromCode = CurrencyRegistry.of(fromCurrency).code;
    final toCode = CurrencyRegistry.of(toCurrency).code;
    if (fromCode == toCode) {
      return ExchangeRate.identity(fromCode);
    }
    if (toCode == displayCurrency) {
      return rates[fromCode] ??
          DriftExchangeRateRepository.defaultReferenceRate(fromCode, toCode);
    }
    return DriftExchangeRateRepository.defaultReferenceRate(fromCode, toCode);
  }

  Money? convertToDisplay(Money money) {
    if (money.currencyCode == displayCurrency) {
      return money;
    }
    final rate = rateLookup(money.currencyCode, displayCurrency);
    return rate == null ? null : money.convertTo(displayCurrency, rate);
  }

  // 1. Exact integer sum of unreimbursed projects converted to displayCurrency.
  final convertedProjectTotals = <Money>[];
  final originalProjectTotals = <Money>[];
  int? nearestClaimDeadlineDays;

  for (final detail in activeDetails) {
    final projectTotal = detail.totalConverted;
    if (!projectTotal.isZero) {
      originalProjectTotals.add(projectTotal);
    }
    final converted = convertToDisplay(projectTotal);
    if (converted != null) {
      convertedProjectTotals.add(converted);
    }

    final project = detail.project;
    if ((project.status == ProjectStatus.draft || project.status == ProjectStatus.pending) &&
        project.deadlineAtUtc != null) {
      final daysUntil = toUtcCalendarDate(project.deadlineAtUtc!)
          .difference(todayUtc)
          .inDays;
      if (nearestClaimDeadlineDays == null || daysUntil < nearestClaimDeadlineDays) {
        nearestClaimDeadlineDays = daysUntil;
      }
    }
  }
  final pendingClaimsTotal = Money.sum(
    convertedProjectTotals,
    currencyCode: displayCurrency,
  );
  final pendingClaimsByCurrency = Money.sumByCurrency(originalProjectTotals);

  // 1b. Exact integer settlement totals (reimburse / lend / borrow), summing
  // remaining unsettled amounts and avoiding double-counting when a settlement
  // links to an active claim project.
  final activeProjectIds = activeProjects.map((p) => p.id).toSet();
  final openReimburseSettlements = <Money>[];
  final openLendSettlements = <Money>[];
  final openBorrowSettlements = <Money>[];
  var unlinkedOpenReimburseCount = 0;
  var openLendCount = 0;
  var openBorrowCount = 0;
  var openSettlementCount = 0;

  for (final record in settlements) {
    if (!record.isOpen) {
      continue;
    }
    openSettlementCount++;
    final remaining = record.remainingAmount;
    final converted = remaining.isPositive ? convertToDisplay(remaining) : null;
    switch (record.kind) {
      case SettlementKind.reimburse:
        final isLinkedToActive =
            record.linkedProjectId != null &&
            activeProjectIds.contains(record.linkedProjectId);
        if (!isLinkedToActive) {
          unlinkedOpenReimburseCount++;
          if (converted != null) {
            openReimburseSettlements.add(converted);
          }
        }
      case SettlementKind.lend:
        openLendCount++;
        if (converted != null) {
          openLendSettlements.add(converted);
        }
      case SettlementKind.borrow:
        openBorrowCount++;
        if (converted != null) {
          openBorrowSettlements.add(converted);
        }
    }
  }

  final openReimburseCount = activeProjects.length + unlinkedOpenReimburseCount;
  final pendingReimburseTotal = Money.sum(
    <Money>[pendingClaimsTotal, ...openReimburseSettlements],
    currencyCode: displayCurrency,
  );
  final pendingLendTotal = Money.sum(
    openLendSettlements,
    currencyCode: displayCurrency,
  );
  final pendingBorrowTotal = Money.sum(
    openBorrowSettlements,
    currencyCode: displayCurrency,
  );
  final totalReceivableRemaining = pendingReimburseTotal + pendingLendTotal;
  final netSettlementReceivable = totalReceivableRemaining - pendingBorrowTotal;

  // 2. Exact integer 30-day subscription forecast via RenewalScheduler.
  final forecast = scheduler.forecastWindow(
    subscriptions: subs,
    windowStartUtc: todayUtc,
    days: 30,
    targetCurrency: displayCurrency,
    rateLookup: rateLookup,
  );

  final activeTrialCount = subs
      .where((s) => s.status != SubscriptionStatus.cancelled && s.isTrial)
      .length;

  // 3. Exact integer total of pending due subscriptions ready to log into Ledger.
  final convertedDueSubTotals = <Money>[];
  for (final charge in pendingDueSubs) {
    final converted = convertToDisplay(charge.subscription.amount);
    if (converted != null) {
      convertedDueSubTotals.add(converted);
    }
  }
  final pendingDueSubscriptionsTotal = Money.sum(
    convertedDueSubTotals,
    currencyCode: displayCurrency,
  );

  // 4. Deterministic Urgent Action Feed.
  final urgentItems = _buildUrgentItems(
    activeDetails: activeDetails,
    subscriptions: subs,
    todayUtc: todayUtc,
  );

  // 5. Bookkeeping analytics projections & unified Recent Activity feed.
  final topCategorySlices = List<CategorySpendSlice>.unmodifiable(
    ledgerSummary.categoryBreakdown.take(3),
  );
  final recentLedgerTransactions = List<LedgerTransaction>.unmodifiable(
    monthTxs.take(5),
  );
  final recentActivity = _buildRecentActivity(
    monthTransactions: monthTxs,
    activeDetails: activeDetails,
  );

  final isCurrentMonth =
      selectedMonth.year == todayUtc.year && selectedMonth.month == todayUtc.month;
  final hasActiveSubscriptions = subs.any((s) => s.status != SubscriptionStatus.cancelled);
  final hasLedgerData =
      monthTxs.isNotEmpty ||
      ledgerSummary.transactionCount > 0 ||
      ledgerSummary.budgetHealth != null ||
      !isCurrentMonth;
  final hasClaimsData = projects.isNotEmpty;
  final hasSubscriptionsData = subs.isNotEmpty;
  final hasSettlementsData = settlements.isNotEmpty;
  final hasAnyData =
      hasLedgerData ||
      hasClaimsData ||
      hasSubscriptionsData ||
      hasSettlementsData;

  return AsyncValue.data(
    DashboardV2Summary(
      displayCurrency: displayCurrency,
      selectedMonth: selectedMonth,
      todayUtc: todayUtc,
      canGoNextMonth: canGoNextMonth,
      ledgerSummary: ledgerSummary,
      rolling7DayBuckets: ledgerSummary.rolling7DayBuckets,
      topCategorySlices: topCategorySlices,
      recentLedgerTransactions: recentLedgerTransactions,
      pendingDueSubscriptions: List<PendingSubscriptionCharge>.unmodifiable(pendingDueSubs),
      pendingDueSubscriptionsTotal: pendingDueSubscriptionsTotal,
      pendingClaimsTotal: pendingClaimsTotal,
      activeClaimsCount: activeProjects.length,
      pendingClaimsByCurrency: pendingClaimsByCurrency,
      nearestClaimDeadlineDays: nearestClaimDeadlineDays,
      upcomingSubscriptionsForecast: forecast,
      activeTrialCount: activeTrialCount,
      fixedSubscriptionShareBps: ledgerSummary.fixedSubscriptionShareBps,
      urgentItems: urgentItems,
      recentActivity: recentActivity,
      hasLedgerData: hasLedgerData,
      hasClaimsData: hasClaimsData,
      hasSubscriptionsData: hasSubscriptionsData,
      hasAnyData: hasAnyData,
      hasActiveSubscriptions: hasActiveSubscriptions,
      pendingReimburseTotal: pendingReimburseTotal,
      pendingLendTotal: pendingLendTotal,
      pendingBorrowTotal: pendingBorrowTotal,
      totalReceivableRemaining: totalReceivableRemaining,
      netSettlementReceivable: netSettlementReceivable,
      openReimburseCount: openReimburseCount,
      openLendCount: openLendCount,
      openBorrowCount: openBorrowCount,
      openSettlementCount: openSettlementCount,
      hasSettlementsData: hasSettlementsData,
    ),
  );
});

/// Backward-compatible reactive Dashboard summary provider backed by
/// [dashboardV2SummaryProvider] so shell/existing callers stay in sync.
final dashboardSummaryProvider = Provider<AsyncValue<DashboardSummary>>((ref) {
  return ref
      .watch(dashboardV2SummaryProvider)
      .whenData((summary) => summary.toLegacySummary());
});

List<DashboardUrgentItem> _buildUrgentItems({
  required List<ProjectDetail> activeDetails,
  required List<Subscription> subscriptions,
  required DateTime todayUtc,
}) {
  final items = <DashboardUrgentItem>[];

  for (final sub in subscriptions) {
    if (sub.status == SubscriptionStatus.cancelled) {
      continue;
    }
    final effectiveDate = sub.isTrial && sub.trialEndsAtUtc != null
        ? toUtcCalendarDate(sub.trialEndsAtUtc!)
        : toUtcCalendarDate(sub.nextBillingAtUtc);
    final daysUntil = effectiveDate.difference(todayUtc).inDays;

    if (sub.isTrial && daysUntil <= 1) {
      items.add(
        DashboardUrgentItem(
          key: 'sub_trial_${sub.id}',
          kind: DashboardUrgentKind.subscriptionTrialEnding,
          priority: 0,
          entityId: sub.id,
          title: sub.name,
          amount: sub.amount,
          daysMetric: daysUntil,
          isDanger: true,
          billingChannel: sub.providerChannel,
          subscriptionCategory: sub.category,
          isTrial: true,
          isPendingCancel: sub.status == SubscriptionStatus.pendingCancel,
        ),
      );
    } else if (daysUntil <= 1) {
      items.add(
        DashboardUrgentItem(
          key: 'sub_due_${sub.id}',
          kind: DashboardUrgentKind.subscriptionDueTodayOrOverdue,
          priority: 0,
          entityId: sub.id,
          title: sub.name,
          amount: sub.amount,
          daysMetric: daysUntil,
          isDanger: true,
          billingChannel: sub.providerChannel,
          subscriptionCategory: sub.category,
          isTrial: sub.isTrial,
          isPendingCancel: sub.status == SubscriptionStatus.pendingCancel,
        ),
      );
    } else if (daysUntil <= 7) {
      items.add(
        DashboardUrgentItem(
          key: 'sub_soon_${sub.id}',
          kind: DashboardUrgentKind.subscriptionDueSoon,
          priority: 3,
          entityId: sub.id,
          title: sub.name,
          amount: sub.amount,
          daysMetric: daysUntil,
          isDanger: false,
          billingChannel: sub.providerChannel,
          subscriptionCategory: sub.category,
          isTrial: sub.isTrial,
          isPendingCancel: sub.status == SubscriptionStatus.pendingCancel,
        ),
      );
    }
  }

  for (final detail in activeDetails) {
    final project = detail.project;
    if (project.status == ProjectStatus.draft || project.status == ProjectStatus.pending) {
      final deadline = project.deadlineAtUtc;
      if (deadline == null) {
        continue;
      }
      final daysUntilDeadline = toUtcCalendarDate(deadline).difference(todayUtc).inDays;
      if (daysUntilDeadline < 0) {
        items.add(
          DashboardUrgentItem(
            key: 'claim_overdue_${project.id}',
            kind: DashboardUrgentKind.claimOverdue,
            priority: 1,
            entityId: project.id,
            title: project.title,
            amount: detail.totalConverted,
            daysMetric: daysUntilDeadline,
            isDanger: true,
            expenseCount: detail.expenseCount,
            missingReceiptCount: detail.missingReceiptCount,
          ),
        );
      } else {
        final alertWindow = project.deadlineRemindDays > 5 ? project.deadlineRemindDays : 5;
        if (daysUntilDeadline <= alertWindow) {
          items.add(
            DashboardUrgentItem(
              key: 'claim_deadline_${project.id}',
              kind: DashboardUrgentKind.claimDeadlineSoon,
              priority: 4,
              entityId: project.id,
              title: project.title,
              amount: detail.totalConverted,
              daysMetric: daysUntilDeadline,
              isDanger: daysUntilDeadline <= 1,
              expenseCount: detail.expenseCount,
              missingReceiptCount: detail.missingReceiptCount,
            ),
          );
        }
      }
    } else if (project.status == ProjectStatus.submitted) {
      final submittedAt = project.submittedAtUtc;
      if (submittedAt == null) {
        continue;
      }
      final daysSinceSubmitted = todayUtc.difference(toUtcCalendarDate(submittedAt)).inDays;
      final threshold = project.unpaidFollowUpDays >= 1 ? project.unpaidFollowUpDays : 15;
      if (daysSinceSubmitted >= threshold) {
        items.add(
          DashboardUrgentItem(
            key: 'claim_unpaid_${project.id}',
            kind: DashboardUrgentKind.claimPayoutDelayed,
            priority: 2,
            entityId: project.id,
            title: project.title,
            amount: detail.totalConverted,
            daysMetric: daysSinceSubmitted,
            isDanger: true,
            expenseCount: detail.expenseCount,
            missingReceiptCount: detail.missingReceiptCount,
          ),
        );
      }
    }
  }

  items.sort((a, b) {
    final byPriority = a.priority.compareTo(b.priority);
    if (byPriority != 0) return byPriority;
    final byDays = a.daysMetric.compareTo(b.daysMetric);
    if (byDays != 0) return byDays;
    return a.title.compareTo(b.title);
  });

  return List<DashboardUrgentItem>.unmodifiable(items);
}

List<DashboardRecentActivityItem> _buildRecentActivity({
  required List<LedgerTransaction> monthTransactions,
  required List<ProjectDetail> activeDetails,
}) {
  final combined = <DashboardRecentActivityItem>[];

  for (final tx in monthTransactions.take(5)) {
    final primaryText = tx.merchant.trim().isNotEmpty ? tx.merchant.trim() : tx.notes.trim();
    combined.add(
      DashboardRecentActivityItem(
        key: 'recent_tx_${tx.id}',
        kind: DashboardRecentActivityKind.ledgerTransaction,
        entityId: tx.id,
        title: primaryText,
        dateUtc: toUtcCalendarDate(tx.occurredAtUtc),
        sortTimestampUtc: tx.createdAtUtc,
        amount: tx.amount,
        transactionType: tx.type,
        ledgerCategory: tx.category,
        paymentAccount: tx.account,
        isFromSubscription: tx.isFromSubscription,
        isReimbursable: tx.isReimbursable,
        isLinkedToClaim: tx.isLinkedToClaim,
      ),
    );
  }

  final sortedClaims = [...activeDetails]
    ..sort((a, b) => b.project.updatedAtUtc.compareTo(a.project.updatedAtUtc));

  for (final detail in sortedClaims.take(3)) {
    final project = detail.project;
    combined.add(
      DashboardRecentActivityItem(
        key: 'recent_claim_${project.id}',
        kind: DashboardRecentActivityKind.claimProject,
        entityId: project.id,
        title: project.title,
        dateUtc: toUtcCalendarDate(project.updatedAtUtc),
        sortTimestampUtc: project.updatedAtUtc,
        amount: detail.totalConverted,
        claimStatus: project.status,
        claimExpenseCount: detail.expenseCount,
      ),
    );
  }

  combined.sort((a, b) {
    final byDate = b.dateUtc.compareTo(a.dateUtc);
    if (byDate != 0) return byDate;
    final byTimestamp = b.sortTimestampUtc.compareTo(a.sortTimestampUtc);
    if (byTimestamp != 0) return byTimestamp;
    final byKind = a.kind.index.compareTo(b.kind.index);
    if (byKind != 0) return byKind;
    return a.entityId.compareTo(b.entityId);
  });

  return List<DashboardRecentActivityItem>.unmodifiable(combined.take(5));
}
