import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leakguard/core/database/app_database.dart';
import 'package:leakguard/core/domain/domain.dart';
import 'package:leakguard/core/money/money.dart';
import 'package:leakguard/features/subscriptions/data/drift_subscription_repository.dart';
import 'package:leakguard/features/subscriptions/data/subscription_providers.dart';
import 'package:leakguard/features/subscriptions/domain/renewal_scheduler.dart';
import 'package:leakguard/features/subscriptions/domain/subscription_repository.dart';
import 'package:leakguard/features/subscriptions/domain/subscription_templates.dart';

void main() {
  group('DriftSubscriptionRepository (in-memory Schema v1 DB)', () {
    late AppDatabase db;
    late DateTime fakeNowUtc;
    late DriftSubscriptionRepository repo;

    setUp(() {
      db = AppDatabase.inMemory();
      fakeNowUtc = DateTime.utc(2026, 12, 28, 10, 0);
      repo = DriftSubscriptionRepository(
        db,
        scheduler: const DefaultRenewalScheduler(),
        clockUtc: () => fakeNowUtc,
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('createSubscription persists UUID v4, normalizes UTC midnight & remindDays, and streams reactively', () async {
      final created = await repo.createSubscription(
        SubscriptionDraft(
          name: 'ChatGPT Plus',
          templateKey: 'chatgpt_plus',
          providerChannel: BillingChannel.webStripe,
          category: SubscriptionCategory.ai,
          amount: Money(amountMinor: 2000, currencyCode: 'USD'),
          billingCycle: BillingCycle.monthly,
          nextBillingAtUtc: DateTime.utc(2027, 1, 31, 15, 45),
          remindDays: const [1, 7, 1, 3],
          cancelGuideNote: 'chatgpt.com -> Settings -> Subscription',
        ),
      );

      expect(created.id, hasLength(36));
      expect(created.nextBillingAtUtc, equals(DateTime.utc(2027, 1, 31)));
      expect(created.anchorDayOfMonth, equals(31));
      expect(created.remindDays, equals([7, 3, 1]));
      expect(created.amount, equals(Money(amountMinor: 2000, currencyCode: 'USD')));
      expect(created.createdAtUtc, equals(fakeNowUtc));
      expect(created.updatedAtUtc, equals(fakeNowUtc));

      final fetched = await repo.getSubscription(created.id);
      expect(fetched, equals(created));

      final allOnce = await repo.getAllSubscriptions();
      expect(allOnce, equals([created]));

      final streamedList = await repo.watchSubscriptions().first;
      expect(streamedList, equals([created]));

      final streamedSingle = await repo.watchSubscription(created.id).first;
      expect(streamedSingle, equals(created));

      final missingSingle = await repo
          .watchSubscription('00000000-0000-4000-8000-000000000000')
          .first;
      expect(missingSingle, isNull);
    });

    test(
      'createSubscription applies default remindDays for trials and rejects invalid inputs',
      () async {
        final trial = await repo.createSubscription(
          SubscriptionDraft(
            name: 'Claude Pro',
            amount: Money(amountMinor: 2000, currencyCode: 'USD'),
            billingCycle: BillingCycle.monthly,
            nextBillingAtUtc: DateTime.utc(2027, 1, 5),
            isTrial: true,
            trialEndsAtUtc: DateTime.utc(2027, 1, 5, 22, 0),
          ),
        );
        expect(trial.remindDays, equals([3, 1, 0]));
        expect(trial.trialEndsAtUtc, equals(DateTime.utc(2027, 1, 5)));

        // Trial without trialEndsAtUtc must throw ArgumentError
        await expectLater(
          () => repo.createSubscription(
            SubscriptionDraft(
              name: 'Invalid Trial',
              amount: Money(amountMinor: 1000, currencyCode: 'CNY'),
              billingCycle: BillingCycle.monthly,
              nextBillingAtUtc: DateTime.utc(2027, 1, 5),
              isTrial: true,
            ),
          ),
          throwsArgumentError,
        );

        // customDays without valid customCycleDays must throw ArgumentError
        await expectLater(
          () => repo.createSubscription(
            SubscriptionDraft(
              name: 'Invalid Custom',
              amount: Money(amountMinor: 1000, currencyCode: 'CNY'),
              billingCycle: BillingCycle.customDays,
              nextBillingAtUtc: DateTime.utc(2027, 1, 5),
            ),
          ),
          throwsArgumentError,
        );

        // Negative amount must throw ArgumentError
        await expectLater(
          () => repo.createSubscription(
            SubscriptionDraft(
              name: 'Negative',
              amount: Money(amountMinor: -100, currencyCode: 'CNY'),
              billingCycle: BillingCycle.monthly,
              nextBillingAtUtc: DateTime.utc(2027, 1, 5),
            ),
          ),
          throwsArgumentError,
        );
      },
    );

    test(
      'watchSubscriptions supports status, trial, dueWithinDays, category, and search filters',
      () async {
        final dueSoonTrial = await repo.createSubscription(
          SubscriptionDraft(
            name: 'Bilibili VIP',
            category: SubscriptionCategory.streaming,
            providerChannel: BillingChannel.alipay,
            amount: Money(amountMinor: 2500, currencyCode: 'CNY'),
            billingCycle: BillingCycle.monthly,
            nextBillingAtUtc: DateTime.utc(2026, 12, 31),
            isTrial: true,
            trialEndsAtUtc: DateTime.utc(2026, 12, 31),
          ),
        );

        final pendingCancelSub = await repo.createSubscription(
          SubscriptionDraft(
            name: 'Netflix',
            category: SubscriptionCategory.streaming,
            providerChannel: BillingChannel.creditCard,
            amount: Money(amountMinor: 1549, currencyCode: 'USD'),
            billingCycle: BillingCycle.monthly,
            nextBillingAtUtc: DateTime.utc(2027, 1, 2),
            status: SubscriptionStatus.pendingCancel,
            cancelGuideNote: 'Account -> Cancel Membership',
          ),
        );

        final farActive = await repo.createSubscription(
          SubscriptionDraft(
            name: 'iCloud+',
            category: SubscriptionCategory.cloud,
            providerChannel: BillingChannel.appleIap,
            amount: Money(amountMinor: 299, currencyCode: 'USD'),
            billingCycle: BillingCycle.monthly,
            nextBillingAtUtc: DateTime.utc(2027, 1, 20),
          ),
        );

        final cancelledSub = await repo.createSubscription(
          SubscriptionDraft(
            name: 'Old Music',
            category: SubscriptionCategory.music,
            amount: Money(amountMinor: 1500, currencyCode: 'CNY'),
            billingCycle: BillingCycle.monthly,
            nextBillingAtUtc: DateTime.utc(2026, 12, 29),
            status: SubscriptionStatus.cancelled,
          ),
        );

        final all = await repo.watchSubscriptions().first;
        expect(
          all.map((s) => s.id).toList(),
          equals([
            cancelledSub.id,
            dueSoonTrial.id,
            pendingCancelSub.id,
            farActive.id,
          ]),
        );

        final trials = await repo.watchSubscriptions(filter: SubscriptionFilter.trials).first;
        expect(trials.map((s) => s.id).toList(), equals([dueSoonTrial.id]));

        final dueWithin7 = await repo
            .watchSubscriptions(
              filter: SubscriptionFilter(
                dueWithinDays: 7,
                referenceDateUtc: DateTime.utc(2026, 12, 28),
                includeCancelled: false,
              ),
            )
            .first;
        expect(
          dueWithin7.map((s) => s.id).toList(),
          equals([dueSoonTrial.id, pendingCancelSub.id]),
        );

        final pendingCancel = await repo
            .watchSubscriptions(filter: SubscriptionFilter.pendingCancel)
            .first;
        expect(pendingCancel.map((s) => s.id).toList(), equals([pendingCancelSub.id]));

        final cancelled = await repo.watchSubscriptions(filter: SubscriptionFilter.cancelled).first;
        expect(cancelled.map((s) => s.id).toList(), equals([cancelledSub.id]));

        final cloudOnly = await repo
            .watchSubscriptions(
              filter: const SubscriptionFilter(category: SubscriptionCategory.cloud),
            )
            .first;
        expect(cloudOnly.map((s) => s.id).toList(), equals([farActive.id]));

        final searchMatches = await repo
            .watchSubscriptions(
              filter: const SubscriptionFilter(searchQuery: 'membership'),
            )
            .first;
        expect(searchMatches.map((s) => s.id).toList(), equals([pendingCancelSub.id]));
      },
    );

    test(
      'updateSubscription updates fields and throws EntityNotFoundException for unknown ID',
      () async {
        final created = await repo.createSubscription(
          SubscriptionDraft(
            name: 'WeRead',
            amount: Money(amountMinor: 1900, currencyCode: 'CNY'),
            billingCycle: BillingCycle.monthly,
            nextBillingAtUtc: DateTime.utc(2027, 1, 10),
          ),
        );

        fakeNowUtc = DateTime.utc(2026, 12, 29, 12, 30);
        final updated = await repo.updateSubscription(
          created.copyWith(
            name: 'WeRead Annual',
            amount: Money(amountMinor: 16800, currencyCode: 'CNY'),
            billingCycle: BillingCycle.yearly,
            remindDays: const [0, 7, 3, 7],
          ),
        );

        expect(updated.name, equals('WeRead Annual'));
        expect(updated.amount, equals(Money(amountMinor: 16800, currencyCode: 'CNY')));
        expect(updated.billingCycle, equals(BillingCycle.yearly));
        expect(updated.remindDays, equals([7, 3, 0]));
        expect(updated.updatedAtUtc, equals(fakeNowUtc));

        final fromDb = await repo.getSubscription(created.id);
        expect(fromDb, equals(updated));

        await expectLater(
          () => repo.updateSubscription(
            created.copyWith(id: '99999999-9999-4999-8999-999999999999'),
          ),
          throwsA(isA<EntityNotFoundException>()),
        );
      },
    );

    test(
      'markStatus transitions lifecycle and cancels scheduled reminder_logs on cancelled',
      () async {
        final sub = await repo.createSubscription(
          SubscriptionDraft(
            name: 'Spotify',
            amount: Money(amountMinor: 1199, currencyCode: 'USD'),
            billingCycle: BillingCycle.monthly,
            nextBillingAtUtc: DateTime.utc(2027, 1, 15),
          ),
        );

        // Seed a scheduled reminder log for this subscription
        await db.remindersDao.upsertReminderLog(
          ReminderLogsCompanion.insert(
            id: 'aaaaaaaa-1111-4111-8111-111111111111',
            notificationId: 123456,
            targetType: ReminderTargetType.subscription,
            targetId: sub.id,
            reminderKind: ReminderKind.subscriptionRenewal,
            offsetDays: 3,
            cycleAnchorAt: DateTime.utc(2027, 1, 15).millisecondsSinceEpoch,
            scheduledAt: DateTime.utc(2027, 1, 12, 9, 0).millisecondsSinceEpoch,
            status: const Value(ReminderLogStatus.scheduled),
            createdAt: fakeNowUtc.millisecondsSinceEpoch,
          ),
        );

        // pendingCancel keeps scheduled reminders active
        final pending = await repo.markStatus(sub.id, SubscriptionStatus.pendingCancel);
        expect(pending.status, equals(SubscriptionStatus.pendingCancel));
        var logs = await db.remindersDao.getRemindersForTarget(
          ReminderTargetType.subscription,
          sub.id,
        );
        expect(logs.single.status, equals(ReminderLogStatus.scheduled));

        // cancelled marks scheduled reminder_logs as cancelled
        final cancelled = await repo.markStatus(sub.id, SubscriptionStatus.cancelled);
        expect(cancelled.status, equals(SubscriptionStatus.cancelled));
        logs = await db.remindersDao.getRemindersForTarget(
          ReminderTargetType.subscription,
          sub.id,
        );
        expect(logs.single.status, equals(ReminderLogStatus.cancelled));

        await expectLater(
          () => repo.markStatus(
            '99999999-9999-4999-8999-999999999999',
            SubscriptionStatus.cancelled,
          ),
          throwsA(isA<EntityNotFoundException>()),
        );
      },
    );

    test('advanceBillingCycle clamps month-end with anchorDayOfMonth, supports rollForwardToUtc, and converts trials', () async {
      final monthEnd = await repo.createSubscription(
        SubscriptionDraft(
          name: 'Cursor Pro',
          amount: Money(amountMinor: 2000, currencyCode: 'USD'),
          billingCycle: BillingCycle.monthly,
          anchorDayOfMonth: 31,
          nextBillingAtUtc: DateTime.utc(2026, 1, 31),
        ),
      );

      final feb = await repo.advanceBillingCycle(monthEnd.id);
      expect(feb.nextBillingAtUtc, equals(DateTime.utc(2026, 2, 28)));
      expect(feb.anchorDayOfMonth, equals(31));

      final mar = await repo.advanceBillingCycle(monthEnd.id);
      expect(mar.nextBillingAtUtc, equals(DateTime.utc(2026, 3, 31)));

      // rollForwardToUtc catches up multiple missed months without anchor drift
      final rolled = await repo.advanceBillingCycle(
        monthEnd.id,
        rollForwardToUtc: DateTime.utc(2026, 6, 10),
      );
      expect(rolled.nextBillingAtUtc, equals(DateTime.utc(2026, 6, 30)));
      expect(rolled.anchorDayOfMonth, equals(31));

      // Advancing a free trial converts it to paid next billing cycle and clears isTrial
      final trial = await repo.createSubscription(
        SubscriptionDraft(
          name: 'Notion Trial',
          amount: Money(amountMinor: 1000, currencyCode: 'USD'),
          billingCycle: BillingCycle.monthly,
          nextBillingAtUtc: DateTime.utc(2027, 1, 31),
          isTrial: true,
          trialEndsAtUtc: DateTime.utc(2027, 1, 31),
        ),
      );
      final converted = await repo.advanceBillingCycle(trial.id);
      expect(converted.isTrial, isFalse);
      expect(converted.trialEndsAtUtc, isNull);
      expect(converted.nextBillingAtUtc, equals(DateTime.utc(2027, 2, 28)));

      await expectLater(
        () => repo.advanceBillingCycle('99999999-9999-4999-8999-999999999999'),
        throwsA(isA<EntityNotFoundException>()),
      );
    });

    test('deleteSubscription removes row and triggers orphan reminder_logs cleanup', () async {
      final sub = await repo.createSubscription(
        SubscriptionDraft(
          name: 'Baidu Netdisk',
          amount: Money(amountMinor: 2500, currencyCode: 'CNY'),
          billingCycle: BillingCycle.monthly,
          nextBillingAtUtc: DateTime.utc(2027, 1, 12),
        ),
      );

      await db.remindersDao.upsertReminderLog(
        ReminderLogsCompanion.insert(
          id: 'bbbbbbbb-2222-4222-8222-222222222222',
          notificationId: 654321,
          targetType: ReminderTargetType.subscription,
          targetId: sub.id,
          reminderKind: ReminderKind.subscriptionRenewal,
          offsetDays: 1,
          cycleAnchorAt: DateTime.utc(2027, 1, 12).millisecondsSinceEpoch,
          scheduledAt: DateTime.utc(2027, 1, 11, 9, 0).millisecondsSinceEpoch,
          createdAt: fakeNowUtc.millisecondsSinceEpoch,
        ),
      );

      await repo.deleteSubscription(sub.id);

      expect(await repo.getSubscription(sub.id), isNull);
      final logs = await db.remindersDao.getRemindersForTarget(
        ReminderTargetType.subscription,
        sub.id,
      );
      expect(logs, isEmpty);

      await expectLater(
        () => repo.deleteSubscription(sub.id),
        throwsA(isA<EntityNotFoundException>()),
      );
    });
  });

  group('Subscription Riverpod providers', () {
    late AppDatabase db;
    late ProviderContainer container;

    setUp(() {
      db = AppDatabase.inMemory();
      container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
        ],
      );
    });

    tearDown(() async {
      container.dispose();
      await db.close();
    });

    test('exposes renewalSchedulerProvider, subscriptionRepositoryProvider, subscriptionsStreamProvider, and subscriptionTemplatesProvider', () async {
      final scheduler = container.read(renewalSchedulerProvider);
      expect(scheduler, isA<DefaultRenewalScheduler>());

      final templates = container.read(subscriptionTemplatesProvider);
      expect(templates, hasLength(18));

      final repo = container.read(subscriptionRepositoryProvider);
      final draft = SubscriptionDraft.fromTemplate(
        SubscriptionTemplates.byKey('chatgpt_plus')!,
        nextBillingAtUtc: DateTime.utc(2027, 1, 15),
        localeCode: 'en_US',
      );
      final created = await repo.createSubscription(draft);

      // Riverpod 3 pauses unlistened StreamProviders; attach active listeners
      // just like UI `ref.watch(...)` consumers do.
      final allSub = container.listen(subscriptionsStreamProvider, (_, _) {});
      addTearDown(allSub.close);
      final all = await container.read(subscriptionsStreamProvider.future);
      expect(all, equals([created]));

      final byIdProvider = subscriptionByIdStreamProvider(created.id);
      final byIdSub = container.listen(byIdProvider, (_, _) {});
      addTearDown(byIdSub.close);
      final byId = await container.read(byIdProvider.future);
      expect(byId, equals(created));

      final filteredProvider = filteredSubscriptionsStreamProvider(
        const SubscriptionFilter(category: SubscriptionCategory.ai),
      );
      final filteredSub = container.listen(filteredProvider, (_, _) {});
      addTearDown(filteredSub.close);
      final filtered = await container.read(filteredProvider.future);
      expect(filtered, equals([created]));
    });
  });
}
