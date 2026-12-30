import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import 'app/app.dart';
import 'core/database/app_database.dart';
import 'core/notifications/notification_providers.dart';
import 'core/security/security_providers.dart';
import 'core/widgets/liquid_glass_shader.dart';
import 'features/dashboard/presentation/dashboard_providers.dart';
import 'features/ledger/data/ledger_providers.dart';
import 'features/settings/presentation/settings_providers.dart';
import 'features/subscriptions/presentation/subscription_ui_helpers.dart';

/// Production Riverpod composition-root overrides wiring SQLCipher DB,
/// encrypted vault & backup, local notification scheduler, and unified base
/// currency preferences across Dashboard, Ledger & Subscriptions.
List<Override> buildLeakGuardProviderOverrides({
  required AppDatabase database,
}) {
  return <Override>[
    appDatabaseProvider.overrideWithValue(database),
    ...securityProviderOverrides(),
    ...notificationProviderOverrides(),
    dashboardBaseCurrencyProvider.overrideWith(
      (ref) => ref.watch(defaultBaseCurrencyProvider),
    ),
    ledgerBaseCurrencyProvider.overrideWith(
      (ref) => ref.watch(defaultBaseCurrencyProvider),
    ),
    subscriptionsBaseCurrencyProvider.overrideWith(
      (ref) => ref.watch(defaultBaseCurrencyProvider),
    ),
  ];
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  unawaited(LiquidGlassShaderCache.instance.preload().catchError((_) {}));
  tz_data.initializeTimeZones();

  final database = AppDatabase.openEncrypted();

  runApp(
    ProviderScope(
      overrides: buildLeakGuardProviderOverrides(database: database),
      child: const LeakGuardApp(),
    ),
  );
}
