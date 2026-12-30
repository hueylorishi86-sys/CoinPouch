import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/domain/domain.dart';
import '../domain/renewal_scheduler.dart';
import '../domain/subscription_repository.dart';
import '../domain/subscription_templates.dart';
import 'drift_subscription_repository.dart';

/// Pure Dart [RenewalScheduler] provider.
final renewalSchedulerProvider = Provider<RenewalScheduler>(
  (ref) => const DefaultRenewalScheduler(),
);

/// Drift-backed [SubscriptionRepository] provider (`docs/DOMAIN_CONTRACTS.md` §3.7).
final subscriptionRepositoryProvider = Provider<SubscriptionRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final scheduler = ref.watch(renewalSchedulerProvider);
  return DriftSubscriptionRepository(db, scheduler: scheduler);
});

/// Reactive stream of all persisted subscriptions ordered by `nextBillingAt ASC, name ASC`.
final subscriptionsStreamProvider = StreamProvider<List<Subscription>>((ref) {
  final repository = ref.watch(subscriptionRepositoryProvider);
  return repository.watchSubscriptions();
});

/// Reactive filtered subscription stream keyed by immutable [SubscriptionFilter].
final filteredSubscriptionsStreamProvider =
    StreamProvider.family<List<Subscription>, SubscriptionFilter>((ref, filter) {
      final repository = ref.watch(subscriptionRepositoryProvider);
      return repository.watchSubscriptions(filter: filter);
    });

/// Reactive single-subscription stream keyed by subscription UUID.
final subscriptionByIdStreamProvider = StreamProvider.family<Subscription?, String>((ref, id) {
  final repository = ref.watch(subscriptionRepositoryProvider);
  return repository.watchSubscription(id);
});

/// Built-in curated catalog of overseas & China subscription templates.
final subscriptionTemplatesProvider = Provider<List<SubscriptionTemplate>>(
  (ref) => SubscriptionTemplates.all,
);
