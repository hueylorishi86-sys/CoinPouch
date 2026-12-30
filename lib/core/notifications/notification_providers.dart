import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import '../database/app_database.dart';
import '../domain/ports.dart';
import 'local_notification_scheduler.dart';

export 'local_notification_scheduler.dart';

/// Concrete provider for [NotificationPluginAdapter] wrapping
/// `flutter_local_notifications`.
final notificationPluginAdapterProvider = Provider<NotificationPluginAdapter>(
  (ref) => FlutterLocalNotificationsAdapter(),
);

/// Concrete provider for [LocalNotificationScheduler].
final localNotificationSchedulerProvider = Provider<LocalNotificationScheduler>(
  (ref) => LocalNotificationScheduler(
    database: ref.watch(appDatabaseProvider),
    pluginAdapter: ref.watch(notificationPluginAdapterProvider),
  ),
);

/// Riverpod composition-root overrides wiring [notificationSchedulerProvider]
/// to [LocalNotificationScheduler].
List<Override> notificationProviderOverrides() => <Override>[
  notificationSchedulerProvider.overrideWith(
    (ref) => ref.watch(localNotificationSchedulerProvider),
  ),
];
