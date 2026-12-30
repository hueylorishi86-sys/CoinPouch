import 'package:flutter/foundation.dart' show immutable, listEquals;

import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';
import 'subscription_templates.dart';

const Object _unset = Object();

/// Immutable filter specification for [SubscriptionRepository.watchSubscriptions].
@immutable
final class SubscriptionFilter {
  const SubscriptionFilter({
    this.status,
    this.category,
    this.isTrialOnly = false,
    this.dueWithinDays,
    this.referenceDateUtc,
    this.includeCancelled = true,
    this.searchQuery,
  });

  static const SubscriptionFilter all = SubscriptionFilter();

  static const SubscriptionFilter activeOnly = SubscriptionFilter(
    includeCancelled: false,
  );

  static const SubscriptionFilter trials = SubscriptionFilter(
    isTrialOnly: true,
    includeCancelled: false,
  );

  static const SubscriptionFilter pendingCancel = SubscriptionFilter(
    status: SubscriptionStatus.pendingCancel,
  );

  static const SubscriptionFilter cancelled = SubscriptionFilter(
    status: SubscriptionStatus.cancelled,
  );

  final SubscriptionStatus? status;
  final SubscriptionCategory? category;
  final bool isTrialOnly;

  /// When non-null, matches only non-cancelled subscriptions whose effective
  /// next charge date (`trialEndsAtUtc` when `isTrial`, else `nextBillingAtUtc`)
  /// is on or before `referenceDateUtc + dueWithinDays` calendar days.
  final int? dueWithinDays;

  /// Optional UTC calendar anchor used with [dueWithinDays]; falls back to
  /// `nowUtc` (or current UTC date) when null.
  final DateTime? referenceDateUtc;

  /// Whether `cancelled` items are included when [status] is null.
  final bool includeCancelled;

  /// Case-insensitive substring match against name, notes, and cancelGuideNote.
  final String? searchQuery;

  /// Pure domain predicate matching [subscription] against this filter.
  bool matches(Subscription subscription, {DateTime? nowUtc}) {
    if (status != null) {
      if (subscription.status != status) {
        return false;
      }
    } else if (!includeCancelled && subscription.status == SubscriptionStatus.cancelled) {
      return false;
    }

    if (category != null && subscription.category != category) {
      return false;
    }

    if (isTrialOnly && !subscription.isTrial) {
      return false;
    }

    if (dueWithinDays != null) {
      if (subscription.status == SubscriptionStatus.cancelled) {
        return false;
      }
      final refDate = toUtcCalendarDate(
        referenceDateUtc ?? nowUtc ?? DateTime.now().toUtc(),
      );
      final cutoff = DateTime.utc(
        refDate.year,
        refDate.month,
        refDate.day + dueWithinDays!,
      );
      final effectiveDate = subscription.isTrial && subscription.trialEndsAtUtc != null
          ? toUtcCalendarDate(subscription.trialEndsAtUtc!)
          : toUtcCalendarDate(subscription.nextBillingAtUtc);
      if (effectiveDate.isAfter(cutoff)) {
        return false;
      }
    }

    final trimmedQuery = searchQuery?.trim();
    if (trimmedQuery != null && trimmedQuery.isNotEmpty) {
      final q = trimmedQuery.toLowerCase();
      final matchesText =
          subscription.name.toLowerCase().contains(q) ||
          subscription.notes.toLowerCase().contains(q) ||
          subscription.cancelGuideNote.toLowerCase().contains(q);
      if (!matchesText) {
        return false;
      }
    }

    return true;
  }

  SubscriptionFilter copyWith({
    Object? status = _unset,
    Object? category = _unset,
    bool? isTrialOnly,
    Object? dueWithinDays = _unset,
    Object? referenceDateUtc = _unset,
    bool? includeCancelled,
    Object? searchQuery = _unset,
  }) {
    return SubscriptionFilter(
      status: identical(status, _unset) ? this.status : status as SubscriptionStatus?,
      category: identical(category, _unset) ? this.category : category as SubscriptionCategory?,
      isTrialOnly: isTrialOnly ?? this.isTrialOnly,
      dueWithinDays: identical(dueWithinDays, _unset) ? this.dueWithinDays : dueWithinDays as int?,
      referenceDateUtc: identical(referenceDateUtc, _unset)
          ? this.referenceDateUtc
          : referenceDateUtc as DateTime?,
      includeCancelled: includeCancelled ?? this.includeCancelled,
      searchQuery: identical(searchQuery, _unset) ? this.searchQuery : searchQuery as String?,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SubscriptionFilter &&
          other.status == status &&
          other.category == category &&
          other.isTrialOnly == isTrialOnly &&
          other.dueWithinDays == dueWithinDays &&
          other.referenceDateUtc == referenceDateUtc &&
          other.includeCancelled == includeCancelled &&
          other.searchQuery == searchQuery;

  @override
  int get hashCode => Object.hash(
    status,
    category,
    isTrialOnly,
    dueWithinDays,
    referenceDateUtc,
    includeCancelled,
    searchQuery,
  );

  @override
  String toString() =>
      'SubscriptionFilter(status: $status, category: $category, isTrialOnly: $isTrialOnly, dueWithinDays: $dueWithinDays, includeCancelled: $includeCancelled, searchQuery: $searchQuery)';
}

/// Input payload for creating a new [Subscription] via [SubscriptionRepository].
@immutable
final class SubscriptionDraft {
  const SubscriptionDraft({
    required this.name,
    this.templateKey,
    this.providerChannel = BillingChannel.other,
    this.category = SubscriptionCategory.other,
    required this.amount,
    required this.billingCycle,
    this.customCycleDays,
    this.anchorDayOfMonth,
    required this.nextBillingAtUtc,
    this.isTrial = false,
    this.trialEndsAtUtc,
    this.status = SubscriptionStatus.active,
    this.remindDays,
    this.reminderHour = 9,
    this.reminderMinute = 0,
    this.cancelGuideNote = '',
    this.notes = '',
  });

  /// Pre-fills a draft from a curated [SubscriptionTemplate].
  factory SubscriptionDraft.fromTemplate(
    SubscriptionTemplate template, {
    required DateTime nextBillingAtUtc,
    String localeCode = 'zh_CN',
    bool isTrial = false,
    DateTime? trialEndsAtUtc,
    Money? amountOverride,
    BillingCycle? cycleOverride,
    int? customCycleDays,
    BillingChannel? channelOverride,
    List<int>? remindDays,
    int reminderHour = 9,
    int reminderMinute = 0,
    String notes = '',
  }) {
    final normalizedNext = toUtcCalendarDate(nextBillingAtUtc);
    final effectiveTrialEnd = isTrial ? toUtcCalendarDate(trialEndsAtUtc ?? normalizedNext) : null;
    return SubscriptionDraft(
      name: template.localizedName(localeCode),
      templateKey: template.key,
      providerChannel: channelOverride ?? template.defaultChannel,
      category: template.category,
      amount: amountOverride ?? template.suggestedAmount,
      billingCycle: cycleOverride ?? template.defaultBillingCycle,
      customCycleDays: customCycleDays,
      anchorDayOfMonth: normalizedNext.day,
      nextBillingAtUtc: normalizedNext,
      isTrial: isTrial,
      trialEndsAtUtc: effectiveTrialEnd,
      remindDays: remindDays,
      reminderHour: reminderHour,
      reminderMinute: reminderMinute,
      cancelGuideNote: template.localizedCancelGuide(localeCode),
      notes: notes,
    );
  }

  final String name;
  final String? templateKey;
  final BillingChannel providerChannel;
  final SubscriptionCategory category;
  final Money amount;
  final BillingCycle billingCycle;
  final int? customCycleDays;
  final int? anchorDayOfMonth;
  final DateTime nextBillingAtUtc;
  final bool isTrial;
  final DateTime? trialEndsAtUtc;
  final SubscriptionStatus status;
  final List<int>? remindDays;
  final int reminderHour;
  final int reminderMinute;
  final String cancelGuideNote;
  final String notes;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SubscriptionDraft &&
          other.name == name &&
          other.templateKey == templateKey &&
          other.providerChannel == providerChannel &&
          other.category == category &&
          other.amount == amount &&
          other.billingCycle == billingCycle &&
          other.customCycleDays == customCycleDays &&
          other.anchorDayOfMonth == anchorDayOfMonth &&
          other.nextBillingAtUtc == nextBillingAtUtc &&
          other.isTrial == isTrial &&
          other.trialEndsAtUtc == trialEndsAtUtc &&
          other.status == status &&
          listEquals(other.remindDays, remindDays) &&
          other.reminderHour == reminderHour &&
          other.reminderMinute == reminderMinute &&
          other.cancelGuideNote == cancelGuideNote &&
          other.notes == notes;

  @override
  int get hashCode => Object.hashAll([
    name,
    templateKey,
    providerChannel,
    category,
    amount,
    billingCycle,
    customCycleDays,
    anchorDayOfMonth,
    nextBillingAtUtc,
    isTrial,
    trialEndsAtUtc,
    status,
    remindDays == null ? null : Object.hashAll(remindDays!),
    reminderHour,
    reminderMinute,
    cancelGuideNote,
    notes,
  ]);
}

/// Repository contract for recurring subscriptions (`docs/DOMAIN_CONTRACTS.md` §3.7).
abstract interface class SubscriptionRepository {
  /// Reactively watches subscriptions matching [filter], ordered by
  /// `nextBillingAt ASC, name ASC`.
  Stream<List<Subscription>> watchSubscriptions({
    SubscriptionFilter filter = SubscriptionFilter.all,
  });

  /// Reactively watches a single subscription by [id], emitting `null` if absent.
  Stream<Subscription?> watchSubscription(String id);

  /// Fetches a single subscription by [id], or `null` if not found.
  Future<Subscription?> getSubscription(String id);

  /// Fetches all subscriptions ordered by `nextBillingAt ASC, name ASC`.
  Future<List<Subscription>> getAllSubscriptions();

  /// Creates and persists a new subscription with a generated UUID v4.
  Future<Subscription> createSubscription(SubscriptionDraft draft);

  /// Updates an existing subscription; throws [EntityNotFoundException] if missing.
  Future<Subscription> updateSubscription(Subscription subscription);

  /// Transitions subscription lifecycle status (`active` / `pendingCancel` /
  /// `cancelled`), cancelling scheduled reminder logs when transitioning to
  /// `cancelled`. Throws [EntityNotFoundException] if missing.
  Future<Subscription> markStatus(String id, SubscriptionStatus status);

  /// Advances `nextBillingAtUtc` by one cycle (or rolls forward to on-or-after
  /// [rollForwardToUtc]) using `RenewalScheduler` while preserving
  /// `anchorDayOfMonth`. Converts active trials to paid cycles once rolled past
  /// `trialEndsAtUtc`. Throws [EntityNotFoundException] if missing.
  Future<Subscription> advanceBillingCycle(
    String id, {
    DateTime? rollForwardToUtc,
  });

  /// Deletes a subscription by [id]; throws [EntityNotFoundException] if missing.
  Future<void> deleteSubscription(String id);
}
