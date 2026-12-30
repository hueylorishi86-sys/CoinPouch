import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';
import '../domain/renewal_scheduler.dart';
import '../domain/subscription_repository.dart';

/// Drift/SQLite-backed implementation of [SubscriptionRepository].
final class DriftSubscriptionRepository implements SubscriptionRepository {
  DriftSubscriptionRepository(
    this._db, {
    this._scheduler = const DefaultRenewalScheduler(),
    DateTime Function()? clockUtc,
    this._uuid = const Uuid(),
  }) : _clockUtc = clockUtc ?? _defaultClockUtc;

  final AppDatabase _db;
  final RenewalScheduler _scheduler;
  final DateTime Function() _clockUtc;
  final Uuid _uuid;

  static const int _maxCustomCycleDays = 3650;
  static const int _maxNameLength = 100;

  static DateTime _defaultClockUtc() => DateTime.now().toUtc();

  @override
  Stream<List<Subscription>> watchSubscriptions({
    SubscriptionFilter filter = SubscriptionFilter.all,
  }) {
    final Stream<List<SubscriptionRow>> source = filter.status != null
        ? _db.subscriptionsDao.watchSubscriptionsByStatus(filter.status!)
        : _db.subscriptionsDao.watchAllSubscriptions();

    return source.map((rows) {
      final nowUtc = _clockUtc();
      final matched = <Subscription>[];
      for (final row in rows) {
        final entity = _mapRow(row);
        if (filter.matches(entity, nowUtc: nowUtc)) {
          matched.add(entity);
        }
      }
      return List<Subscription>.unmodifiable(matched);
    });
  }

  @override
  Stream<Subscription?> watchSubscription(String id) {
    return _db.subscriptionsDao
        .watchSubscriptionById(id)
        .map((row) => row == null ? null : _mapRow(row));
  }

  @override
  Future<Subscription?> getSubscription(String id) async {
    final row = await _db.subscriptionsDao.getSubscriptionById(id);
    return row == null ? null : _mapRow(row);
  }

  @override
  Future<List<Subscription>> getAllSubscriptions() async {
    final rows = await _db.subscriptionsDao.getAllSubscriptions();
    return List<Subscription>.unmodifiable(rows.map(_mapRow));
  }

  @override
  Future<Subscription> createSubscription(SubscriptionDraft draft) async {
    final normalizedNext = toUtcCalendarDate(draft.nextBillingAtUtc);
    final anchorDay = draft.anchorDayOfMonth ?? normalizedNext.day;
    final effectiveCustomDays = draft.billingCycle == BillingCycle.customDays
        ? draft.customCycleDays
        : null;
    final effectiveTrialEnd = draft.isTrial && draft.trialEndsAtUtc != null
        ? toUtcCalendarDate(draft.trialEndsAtUtc!)
        : null;
    final trimmedName = _validateSubscriptionFields(
      name: draft.name,
      amount: draft.amount,
      billingCycle: draft.billingCycle,
      customCycleDays: effectiveCustomDays,
      anchorDayOfMonth: anchorDay,
      isTrial: draft.isTrial,
      trialEndsAtUtc: effectiveTrialEnd,
      reminderHour: draft.reminderHour,
      reminderMinute: draft.reminderMinute,
    );

    final normalizedRemindDays = _normalizeRemindDays(
      draft.remindDays ?? _scheduler.defaultRemindDays(isTrial: draft.isTrial),
    );
    final nowUtc = _clockUtc().toUtc();
    final nowMs = nowUtc.millisecondsSinceEpoch;
    final id = _uuid.v4().toLowerCase();

    await _db.subscriptionsDao.insertSubscription(
      SubscriptionsCompanion.insert(
        id: id,
        name: trimmedName,
        templateKey: Value(draft.templateKey),
        providerChannel: Value(draft.providerChannel),
        category: Value(draft.category),
        amountMinor: draft.amount.amountMinor,
        currency: draft.amount.currencyCode,
        billingCycle: draft.billingCycle,
        customCycleDays: Value(effectiveCustomDays),
        anchorDayOfMonth: anchorDay,
        nextBillingAt: normalizedNext.millisecondsSinceEpoch,
        isTrial: Value(draft.isTrial),
        trialEndsAt: Value(effectiveTrialEnd?.millisecondsSinceEpoch),
        status: Value(draft.status),
        remindDaysJson: Value(normalizedRemindDays),
        reminderHour: Value(draft.reminderHour),
        reminderMinute: Value(draft.reminderMinute),
        cancelGuideNote: Value(draft.cancelGuideNote),
        notes: Value(draft.notes),
        createdAt: nowMs,
        updatedAt: nowMs,
      ),
    );

    return Subscription(
      id: id,
      name: trimmedName,
      templateKey: draft.templateKey,
      providerChannel: draft.providerChannel,
      category: draft.category,
      amount: draft.amount,
      billingCycle: draft.billingCycle,
      customCycleDays: effectiveCustomDays,
      anchorDayOfMonth: anchorDay,
      nextBillingAtUtc: normalizedNext,
      isTrial: draft.isTrial,
      trialEndsAtUtc: effectiveTrialEnd,
      status: draft.status,
      remindDays: normalizedRemindDays,
      reminderHour: draft.reminderHour,
      reminderMinute: draft.reminderMinute,
      cancelGuideNote: draft.cancelGuideNote,
      notes: draft.notes,
      createdAtUtc: DateTime.fromMillisecondsSinceEpoch(nowMs, isUtc: true),
      updatedAtUtc: DateTime.fromMillisecondsSinceEpoch(nowMs, isUtc: true),
    );
  }

  @override
  Future<Subscription> updateSubscription(Subscription subscription) async {
    final normalizedNext = toUtcCalendarDate(subscription.nextBillingAtUtc);
    final effectiveCustomDays = subscription.billingCycle == BillingCycle.customDays
        ? subscription.customCycleDays
        : null;
    final effectiveTrialEnd = subscription.isTrial && subscription.trialEndsAtUtc != null
        ? toUtcCalendarDate(subscription.trialEndsAtUtc!)
        : null;
    final trimmedName = _validateSubscriptionFields(
      name: subscription.name,
      amount: subscription.amount,
      billingCycle: subscription.billingCycle,
      customCycleDays: effectiveCustomDays,
      anchorDayOfMonth: subscription.anchorDayOfMonth,
      isTrial: subscription.isTrial,
      trialEndsAtUtc: effectiveTrialEnd,
      reminderHour: subscription.reminderHour,
      reminderMinute: subscription.reminderMinute,
    );

    final normalizedRemindDays = _normalizeRemindDays(subscription.remindDays);
    final updatedAtMs = _clockUtc().toUtc().millisecondsSinceEpoch;

    return _db.transaction(() async {
      final existing = await _db.subscriptionsDao.getSubscriptionById(
        subscription.id,
      );
      if (existing == null) {
        throw EntityNotFoundException('Subscription', subscription.id);
      }

      await _db.subscriptionsDao.updateSubscriptionById(
        subscription.id,
        SubscriptionsCompanion(
          name: Value(trimmedName),
          templateKey: Value(subscription.templateKey),
          providerChannel: Value(subscription.providerChannel),
          category: Value(subscription.category),
          amountMinor: Value(subscription.amount.amountMinor),
          currency: Value(subscription.amount.currencyCode),
          billingCycle: Value(subscription.billingCycle),
          customCycleDays: Value(effectiveCustomDays),
          anchorDayOfMonth: Value(subscription.anchorDayOfMonth),
          nextBillingAt: Value(normalizedNext.millisecondsSinceEpoch),
          isTrial: Value(subscription.isTrial),
          trialEndsAt: Value(effectiveTrialEnd?.millisecondsSinceEpoch),
          status: Value(subscription.status),
          remindDaysJson: Value(normalizedRemindDays),
          reminderHour: Value(subscription.reminderHour),
          reminderMinute: Value(subscription.reminderMinute),
          cancelGuideNote: Value(subscription.cancelGuideNote),
          notes: Value(subscription.notes),
          updatedAt: Value(updatedAtMs),
        ),
      );

      if (subscription.status == SubscriptionStatus.cancelled) {
        await _db.remindersDao.cancelRemindersForTarget(
          ReminderTargetType.subscription,
          subscription.id,
        );
      }

      return Subscription(
        id: existing.id,
        name: trimmedName,
        templateKey: subscription.templateKey,
        providerChannel: subscription.providerChannel,
        category: subscription.category,
        amount: subscription.amount,
        billingCycle: subscription.billingCycle,
        customCycleDays: effectiveCustomDays,
        anchorDayOfMonth: subscription.anchorDayOfMonth,
        nextBillingAtUtc: normalizedNext,
        isTrial: subscription.isTrial,
        trialEndsAtUtc: effectiveTrialEnd,
        status: subscription.status,
        remindDays: normalizedRemindDays,
        reminderHour: subscription.reminderHour,
        reminderMinute: subscription.reminderMinute,
        cancelGuideNote: subscription.cancelGuideNote,
        notes: subscription.notes,
        createdAtUtc: DateTime.fromMillisecondsSinceEpoch(
          existing.createdAt,
          isUtc: true,
        ),
        updatedAtUtc: DateTime.fromMillisecondsSinceEpoch(
          updatedAtMs,
          isUtc: true,
        ),
      );
    });
  }

  @override
  Future<Subscription> markStatus(String id, SubscriptionStatus status) {
    final updatedAtMs = _clockUtc().toUtc().millisecondsSinceEpoch;
    return _db.transaction(() async {
      final existingRow = await _db.subscriptionsDao.getSubscriptionById(id);
      if (existingRow == null) {
        throw EntityNotFoundException('Subscription', id);
      }

      await _db.subscriptionsDao.updateSubscriptionById(
        id,
        SubscriptionsCompanion(
          status: Value(status),
          updatedAt: Value(updatedAtMs),
        ),
      );

      if (status == SubscriptionStatus.cancelled) {
        await _db.remindersDao.cancelRemindersForTarget(
          ReminderTargetType.subscription,
          id,
        );
      }

      return _mapRow(existingRow).copyWith(
        status: status,
        updatedAtUtc: DateTime.fromMillisecondsSinceEpoch(
          updatedAtMs,
          isUtc: true,
        ),
      );
    });
  }

  @override
  Future<Subscription> advanceBillingCycle(
    String id, {
    DateTime? rollForwardToUtc,
  }) {
    final updatedAtMs = _clockUtc().toUtc().millisecondsSinceEpoch;
    return _db.transaction(() async {
      final existingRow = await _db.subscriptionsDao.getSubscriptionById(id);
      if (existingRow == null) {
        throw EntityNotFoundException('Subscription', id);
      }

      final existing = _mapRow(existingRow);
      DateTime newNextBilling;
      bool newIsTrial;
      DateTime? newTrialEndsAt;

      if (rollForwardToUtc != null) {
        final target = toUtcCalendarDate(rollForwardToUtc);
        if (existing.isTrial && existing.trialEndsAtUtc != null) {
          final trialDate = toUtcCalendarDate(existing.trialEndsAtUtc!);
          if (!trialDate.isBefore(target)) {
            newNextBilling = existing.nextBillingAtUtc;
            newIsTrial = true;
            newTrialEndsAt = trialDate;
          } else {
            newNextBilling = _scheduler.rollForwardToOnOrAfter(
              nextBillingDateUtc: trialDate,
              todayUtc: target,
              cycle: existing.billingCycle,
              anchorDayOfMonth: existing.anchorDayOfMonth,
              customCycleDays: existing.customCycleDays,
            );
            newIsTrial = false;
            newTrialEndsAt = null;
          }
        } else {
          newNextBilling = _scheduler.rollForwardToOnOrAfter(
            nextBillingDateUtc: existing.nextBillingAtUtc,
            todayUtc: target,
            cycle: existing.billingCycle,
            anchorDayOfMonth: existing.anchorDayOfMonth,
            customCycleDays: existing.customCycleDays,
          );
          newIsTrial = false;
          newTrialEndsAt = null;
        }
      } else {
        final baseDate = existing.isTrial && existing.trialEndsAtUtc != null
            ? existing.trialEndsAtUtc!
            : existing.nextBillingAtUtc;
        newNextBilling = _scheduler.calculateNextBillingDate(
          currentBillingDateUtc: baseDate,
          cycle: existing.billingCycle,
          anchorDayOfMonth: existing.anchorDayOfMonth,
          customCycleDays: existing.customCycleDays,
        );
        newIsTrial = false;
        newTrialEndsAt = null;
      }

      await _db.subscriptionsDao.updateSubscriptionById(
        id,
        SubscriptionsCompanion(
          nextBillingAt: Value(newNextBilling.millisecondsSinceEpoch),
          isTrial: Value(newIsTrial),
          trialEndsAt: Value(newTrialEndsAt?.millisecondsSinceEpoch),
          updatedAt: Value(updatedAtMs),
        ),
      );

      return existing.copyWith(
        nextBillingAtUtc: newNextBilling,
        isTrial: newIsTrial,
        trialEndsAtUtc: newTrialEndsAt,
        updatedAtUtc: DateTime.fromMillisecondsSinceEpoch(
          updatedAtMs,
          isUtc: true,
        ),
      );
    });
  }

  @override
  Future<void> deleteSubscription(String id) async {
    final deletedCount = await _db.subscriptionsDao.deleteSubscriptionById(id);
    if (deletedCount == 0) {
      throw EntityNotFoundException('Subscription', id);
    }
  }

  Subscription _mapRow(SubscriptionRow row) {
    return Subscription(
      id: row.id,
      name: row.name,
      templateKey: row.templateKey,
      providerChannel: row.providerChannel,
      category: row.category,
      amount: Money(
        amountMinor: row.amountMinor,
        currencyCode: row.currency,
      ),
      billingCycle: row.billingCycle,
      customCycleDays: row.customCycleDays,
      anchorDayOfMonth: row.anchorDayOfMonth,
      nextBillingAtUtc: DateTime.fromMillisecondsSinceEpoch(
        row.nextBillingAt,
        isUtc: true,
      ),
      isTrial: row.isTrial,
      trialEndsAtUtc: row.trialEndsAt == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(row.trialEndsAt!, isUtc: true),
      status: row.status,
      remindDays: List<int>.unmodifiable(row.remindDaysJson),
      reminderHour: row.reminderHour,
      reminderMinute: row.reminderMinute,
      cancelGuideNote: row.cancelGuideNote,
      notes: row.notes,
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

  String _validateSubscriptionFields({
    required String name,
    required Money amount,
    required BillingCycle billingCycle,
    required int? customCycleDays,
    required int anchorDayOfMonth,
    required bool isTrial,
    required DateTime? trialEndsAtUtc,
    required int reminderHour,
    required int reminderMinute,
  }) {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty || trimmedName.length > _maxNameLength) {
      throw ArgumentError.value(
        name,
        'name',
        'Subscription name must be between 1 and $_maxNameLength characters.',
      );
    }
    if (amount.amountMinor < 0) {
      throw ArgumentError.value(
        amount.amountMinor,
        'amount',
        'Subscription amountMinor must be >= 0.',
      );
    }
    if (anchorDayOfMonth < 1 || anchorDayOfMonth > 31) {
      throw ArgumentError.value(
        anchorDayOfMonth,
        'anchorDayOfMonth',
        'anchorDayOfMonth must be between 1 and 31.',
      );
    }
    if (billingCycle == BillingCycle.customDays &&
        (customCycleDays == null || customCycleDays < 1 || customCycleDays > _maxCustomCycleDays)) {
      throw ArgumentError.value(
        customCycleDays,
        'customCycleDays',
        'customCycleDays must be between 1 and $_maxCustomCycleDays when billingCycle is customDays.',
      );
    }
    if (isTrial && trialEndsAtUtc == null) {
      throw ArgumentError.value(
        trialEndsAtUtc,
        'trialEndsAtUtc',
        'trialEndsAtUtc is required when isTrial is true.',
      );
    }
    if (reminderHour < 0 || reminderHour > 23) {
      throw ArgumentError.value(
        reminderHour,
        'reminderHour',
        'reminderHour must be between 0 and 23.',
      );
    }
    if (reminderMinute < 0 || reminderMinute > 59) {
      throw ArgumentError.value(
        reminderMinute,
        'reminderMinute',
        'reminderMinute must be between 0 and 59.',
      );
    }
    return trimmedName;
  }

  List<int> _normalizeRemindDays(List<int> remindDays) {
    final normalized = remindDays.where((d) => d >= 0).toSet().toList()
      ..sort((a, b) => b.compareTo(a));
    return List<int>.unmodifiable(normalized);
  }
}
