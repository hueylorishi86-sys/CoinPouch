import 'package:flutter/foundation.dart' show immutable, listEquals;

import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';
import '../../subscriptions/domain/subscription_repository.dart';

/// Type alias matching brief terminology.
typedef LedgerSubscriptionBridge = LedgerSubscriptionBridgeService;

// -----------------------------------------------------------------------------
// Deterministic Cross-Module Enum Mappers (`LEDGER_AND_UI_V2_SPEC.md` §3.3.1)
// -----------------------------------------------------------------------------

/// Maps a subscription [BillingChannel] to the corresponding ledger [PaymentAccount].
PaymentAccount mapBillingChannelToPaymentAccount(BillingChannel channel) => switch (channel) {
  BillingChannel.wechatPay => PaymentAccount.wechat,
  BillingChannel.alipay => PaymentAccount.alipay,
  BillingChannel.creditCard => PaymentAccount.creditCard,
  BillingChannel.bankDebit => PaymentAccount.bankCard,
  BillingChannel.googlePlay ||
  BillingChannel.appleIap ||
  BillingChannel.paypal ||
  BillingChannel.webStripe ||
  BillingChannel.other => PaymentAccount.other,
};

/// Maps a ledger [PaymentAccount] to a subscription [BillingChannel].
BillingChannel mapPaymentAccountToBillingChannel(PaymentAccount account) => switch (account) {
  PaymentAccount.wechat => BillingChannel.wechatPay,
  PaymentAccount.alipay => BillingChannel.alipay,
  PaymentAccount.creditCard => BillingChannel.creditCard,
  PaymentAccount.bankCard => BillingChannel.bankDebit,
  PaymentAccount.cash || PaymentAccount.other => BillingChannel.other,
};

/// Maps a ledger [LedgerCategory] to a claims [ExpenseCategory].
ExpenseCategory mapLedgerCategoryToExpenseCategory(LedgerCategory category) => switch (category) {
  LedgerCategory.food => ExpenseCategory.meal,
  LedgerCategory.transport => ExpenseCategory.transport,
  LedgerCategory.travel => ExpenseCategory.lodging,
  LedgerCategory.utilities => ExpenseCategory.telecom,
  LedgerCategory.education || LedgerCategory.subscription => ExpenseCategory.office,
  _ => ExpenseCategory.other,
};

/// Maps a ledger [LedgerCategory] to a [SubscriptionCategory] for 1-tap promotion.
SubscriptionCategory mapLedgerCategoryToSubscriptionCategory(LedgerCategory category) =>
    switch (category) {
      LedgerCategory.utilities => SubscriptionCategory.telecom,
      LedgerCategory.entertainment => SubscriptionCategory.streaming,
      LedgerCategory.health => SubscriptionCategory.fitness,
      LedgerCategory.education => SubscriptionCategory.reading,
      _ => SubscriptionCategory.other,
    };

/// Default ledger category for synced subscription charges (`LedgerCategory.subscription`).
LedgerCategory mapSubscriptionCategoryToLedgerCategory(SubscriptionCategory category) =>
    LedgerCategory.subscription;

// -----------------------------------------------------------------------------
// Bridge DTOs
// -----------------------------------------------------------------------------

/// A due or overdue non-cancelled subscription whose current billing cycle has
/// NOT yet been logged to `ledger_transactions`.
@immutable
final class PendingSubscriptionCharge {
  const PendingSubscriptionCharge({
    required this.subscription,
    required this.cycleDateUtc,
    required this.daysOverdue,
    required this.isTrialConversion,
    required this.suggestedAccount,
  });

  final Subscription subscription;

  /// UTC midnight (`trialEndsAtUtc` when `isTrial`, else `nextBillingAtUtc`).
  final DateTime cycleDateUtc;

  /// `>= 0` when `cycleDateUtc <= todayUtc`; negative when `lookaheadDays > 0`.
  final int daysOverdue;
  final bool isTrialConversion;
  final PaymentAccount suggestedAccount;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PendingSubscriptionCharge &&
          other.subscription == subscription &&
          other.cycleDateUtc == cycleDateUtc &&
          other.daysOverdue == daysOverdue &&
          other.isTrialConversion == isTrialConversion &&
          other.suggestedAccount == suggestedAccount;

  @override
  int get hashCode => Object.hash(
    subscription,
    cycleDateUtc,
    daysOverdue,
    isTrialConversion,
    suggestedAccount,
  );
}

@immutable
final class AdvanceAndLogResult {
  const AdvanceAndLogResult({
    required this.updatedSubscription,
    required this.ledgerTransaction,
    required this.wasAlreadyLogged,
  });

  final Subscription updatedSubscription;
  final LedgerTransaction ledgerTransaction;
  final bool wasAlreadyLogged;

  /// Convenience aliases matching brief terminology.
  LedgerTransaction get transaction => ledgerTransaction;
  bool get alreadyLogged => wasAlreadyLogged;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AdvanceAndLogResult &&
          other.updatedSubscription == updatedSubscription &&
          other.ledgerTransaction == ledgerTransaction &&
          other.wasAlreadyLogged == wasAlreadyLogged;

  @override
  int get hashCode => Object.hash(
    updatedSubscription,
    ledgerTransaction,
    wasAlreadyLogged,
  );
}

/// Summary returned by [LedgerSubscriptionBridgeService.syncAllDueSubscriptions].
@immutable
final class BatchSubscriptionSyncResult {
  const BatchSubscriptionSyncResult({
    required this.results,
    required this.newlyLoggedCount,
    required this.alreadyLoggedCount,
    required this.totalConvertedLogged,
  });

  final List<AdvanceAndLogResult> results;
  final int newlyLoggedCount;
  final int alreadyLoggedCount;
  final Money totalConvertedLogged;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BatchSubscriptionSyncResult &&
          listEquals(other.results, results) &&
          other.newlyLoggedCount == newlyLoggedCount &&
          other.alreadyLoggedCount == alreadyLoggedCount &&
          other.totalConvertedLogged == totalConvertedLogged;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(results),
    newlyLoggedCount,
    alreadyLoggedCount,
    totalConvertedLogged,
  );
}

/// Reactive billing history + cumulative integer spend total for Subscription Detail.
@immutable
final class SubscriptionLoggedHistory {
  const SubscriptionLoggedHistory({
    required this.subscriptionId,
    required this.baseCurrency,
    required this.transactions,
    required this.cumulativeTotal,
  });

  final String subscriptionId;
  final String baseCurrency;
  final List<LedgerTransaction> transactions;
  final Money cumulativeTotal;

  int get count => transactions.length;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SubscriptionLoggedHistory &&
          other.subscriptionId == subscriptionId &&
          other.baseCurrency == baseCurrency &&
          listEquals(other.transactions, transactions) &&
          other.cumulativeTotal == cumulativeTotal;

  @override
  int get hashCode => Object.hash(
    subscriptionId,
    baseCurrency,
    Object.hashAll(transactions),
    cumulativeTotal,
  );
}

@immutable
final class PromoteToClaimResult {
  const PromoteToClaimResult({
    required this.updatedLedgerTransaction,
    required this.expenseItem,
    required this.wasAlreadyLinked,
  });

  final LedgerTransaction updatedLedgerTransaction;
  final ExpenseItem expenseItem;
  final bool wasAlreadyLinked;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PromoteToClaimResult &&
          other.updatedLedgerTransaction == updatedLedgerTransaction &&
          other.expenseItem == expenseItem &&
          other.wasAlreadyLinked == wasAlreadyLinked;

  @override
  int get hashCode => Object.hash(
    updatedLedgerTransaction,
    expenseItem,
    wasAlreadyLinked,
  );
}

/// Prefill payload passed to `/subscriptions/new` (via GoRouter `extra`) when
/// user taps "设为固定订阅" from a Ledger expense.
@immutable
final class SubscriptionPrefillFromLedger {
  const SubscriptionPrefillFromLedger({
    required this.sourceLedgerTransactionId,
    required this.sourceOccurredAtUtc,
    required this.name,
    required this.amount,
    required this.category,
    required this.providerChannel,
    required this.anchorDayOfMonth,
    required this.nextBillingAtUtc,
    this.notes = '',
  });

  final String sourceLedgerTransactionId;
  final DateTime sourceOccurredAtUtc;
  final String name;
  final Money amount;
  final SubscriptionCategory category;
  final BillingChannel providerChannel;
  final int anchorDayOfMonth;
  final DateTime nextBillingAtUtc;
  final String notes;

  /// Converts this prefill payload into a ready-to-save [SubscriptionDraft].
  SubscriptionDraft toSubscriptionDraft() => SubscriptionDraft(
    name: name,
    providerChannel: providerChannel,
    category: category,
    amount: amount,
    billingCycle: BillingCycle.monthly,
    anchorDayOfMonth: anchorDayOfMonth,
    nextBillingAtUtc: nextBillingAtUtc,
    notes: notes,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SubscriptionPrefillFromLedger &&
          other.sourceLedgerTransactionId == sourceLedgerTransactionId &&
          other.sourceOccurredAtUtc == sourceOccurredAtUtc &&
          other.name == name &&
          other.amount == amount &&
          other.category == category &&
          other.providerChannel == providerChannel &&
          other.anchorDayOfMonth == anchorDayOfMonth &&
          other.nextBillingAtUtc == nextBillingAtUtc &&
          other.notes == notes;

  @override
  int get hashCode => Object.hash(
    sourceLedgerTransactionId,
    sourceOccurredAtUtc,
    name,
    amount,
    category,
    providerChannel,
    anchorDayOfMonth,
    nextBillingAtUtc,
    notes,
  );
}

/// Atomic cross-module bridge between Personal Ledger, Subscriptions, and Claims
/// (`docs/LEDGER_AND_UI_V2_SPEC.md` §3.3).
abstract interface class LedgerSubscriptionBridgeService {
  /// Atomically logs a billing cycle of [subscriptionId] into `ledger_transactions`
  /// AND advances `subscriptions.nextBillingAt` via `RenewalScheduler` (clearing
  /// `isTrial`/`trialEndsAt` on trial conversion) inside a SINGLE SQLite transaction.
  Future<AdvanceAndLogResult> advanceAndLogSubscriptionBilling({
    required String subscriptionId,
    required String baseCurrency,
    DateTime? cycleDateUtc,
    PaymentAccount? accountOverride,
    LedgerCategory? categoryOverride,
    DateTime? occurredAtOverrideUtc,
    DateTime? occurredAtUtc,
    String? notesOverride,
    DateTime? nowUtc,
  });

  /// Batch 1-tap sync of all pending due subscriptions on or before [todayUtc].
  Future<BatchSubscriptionSyncResult> syncAllDueSubscriptions({
    required DateTime todayUtc,
    required String baseCurrency,
    int lookaheadDays = 0,
    DateTime? nowUtc,
  });

  /// Finds all non-cancelled subscriptions (`active` or `pendingCancel`) with
  /// `amountMinor > 0` whose effective cycle date `<= todayUtc + lookaheadDays`
  /// and `(subscription.id, cycleDateUtc)` is absent from `ledger_transactions`.
  /// Sorted deterministically by `cycleDateUtc ASC, name ASC`.
  Future<List<PendingSubscriptionCharge>> findPendingDueSubscriptionsForSync({
    required DateTime todayUtc,
    int lookaheadDays = 0,
  });

  /// Reactive stream equivalent of [findPendingDueSubscriptionsForSync].
  Stream<List<PendingSubscriptionCharge>> watchPendingDueSubscriptionsForSync({
    required DateTime todayUtc,
    int lookaheadDays = 0,
  });

  /// Atomically promotes an expense [ledgerTransactionId] into an [ExpenseItem]
  /// inside [targetProjectId], sets `isReimbursable = true` & `linkedExpenseId`,
  /// and converts currency strictly via `ExchangeRateRepository` + `Money.convertTo()`.
  Future<PromoteToClaimResult> promoteExpenseToClaim({
    required String ledgerTransactionId,
    required String targetProjectId,
    ExpenseCategory? categoryOverride,
    bool rejectIfAlreadyLinked = false,
    DateTime? nowUtc,
  });

  /// Alias for [promoteExpenseToClaim] matching brief naming.
  Future<PromoteToClaimResult> promoteTransactionToClaim({
    required String transactionId,
    required String projectId,
    ExpenseCategory? categoryOverride,
    bool rejectIfAlreadyLinked = false,
    DateTime? nowUtc,
  });

  /// Reactive logged billing timeline for `SubscriptionDetailScreen`.
  Stream<List<LedgerTransaction>> watchLoggedHistoryForSubscription(
    String subscriptionId,
  );

  /// Reactive logged billing timeline + cumulative integer spend in [baseCurrency].
  Stream<SubscriptionLoggedHistory> watchLoggedHistorySummaryForSubscription(
    String subscriptionId, {
    required String baseCurrency,
  });

  /// Pure helper building `/subscriptions/new` prefill from a Ledger expense.
  SubscriptionPrefillFromLedger buildSubscriptionPrefill(LedgerTransaction tx);

  /// Pure helper building a ready-to-save [SubscriptionDraft] from a Ledger expense.
  SubscriptionDraft buildSubscriptionDraftFromTransaction(LedgerTransaction tx);

  /// Back-links a newly created [subscriptionId] onto the originating ledger
  /// transaction's `linkedSubscriptionId` + `subscriptionCycleDateUtc` (no-op if
  /// cycle already linked).
  Future<void> linkExistingTransactionToSubscription({
    required String ledgerTransactionId,
    required String subscriptionId,
    required DateTime cycleDateUtc,
    DateTime? nowUtc,
  });
}
