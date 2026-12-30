import 'package:drift/drift.dart';

import '../../domain/enums.dart';
import '../app_database.dart';
import '../tables/subscriptions_table.dart';

part 'subscriptions_dao.g.dart';

@DriftAccessor(tables: [Subscriptions])
class SubscriptionsDao extends DatabaseAccessor<AppDatabase> with _$SubscriptionsDaoMixin {
  SubscriptionsDao(super.db);

  Stream<List<SubscriptionRow>> watchAllSubscriptions() {
    return (select(subscriptions)..orderBy([
          (t) => OrderingTerm.asc(t.nextBillingAt),
          (t) => OrderingTerm.asc(t.name),
        ]))
        .watch();
  }

  Stream<List<SubscriptionRow>> watchSubscriptionsByStatus(
    SubscriptionStatus status,
  ) {
    return (select(subscriptions)
          ..where((t) => t.status.equalsValue(status))
          ..orderBy([
            (t) => OrderingTerm.asc(t.nextBillingAt),
            (t) => OrderingTerm.asc(t.name),
          ]))
        .watch();
  }

  Stream<SubscriptionRow?> watchSubscriptionById(String id) {
    return (select(subscriptions)..where((t) => t.id.equals(id))).watchSingleOrNull();
  }

  Future<List<SubscriptionRow>> getAllSubscriptions() {
    return (select(subscriptions)..orderBy([
          (t) => OrderingTerm.asc(t.nextBillingAt),
          (t) => OrderingTerm.asc(t.name),
        ]))
        .get();
  }

  Future<SubscriptionRow?> getSubscriptionById(String id) {
    return (select(subscriptions)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<void> insertSubscription(SubscriptionsCompanion entry) =>
      into(subscriptions).insert(entry);

  Future<int> updateSubscriptionById(
    String id,
    SubscriptionsCompanion companion,
  ) {
    return (update(subscriptions)..where((t) => t.id.equals(id))).write(companion);
  }

  Future<int> deleteSubscriptionById(String id) =>
      (delete(subscriptions)..where((t) => t.id.equals(id))).go();
}
