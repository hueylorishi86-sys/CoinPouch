import 'dart:async';
import 'dart:io';

import 'package:coinpouch/app/providers/app_preferences_provider.dart';
import 'package:coinpouch/app/providers/visual_preferences_provider.dart';
import 'package:coinpouch/core/domain/enums.dart';
import 'package:coinpouch/core/security/app_lock_service.dart';
import 'package:coinpouch/features/settings/presentation/backup_reminder_provider.dart';
import 'package:coinpouch/features/settings/presentation/settings_providers.dart';
import 'package:coinpouch/features/settings/presentation/work_mode_provider.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

final class _DelayedAppPreferencesStorage implements AppPreferencesStorage {
  _DelayedAppPreferencesStorage({
    required this.readCompleter,
  });

  final Completer<AppPreferencesSnapshot?> readCompleter;
  final List<AppPreferencesSnapshot> writes = <AppPreferencesSnapshot>[];

  @override
  Future<AppPreferencesSnapshot?> read() => readCompleter.future;

  @override
  Future<void> write(AppPreferencesSnapshot snapshot) async {
    writes.add(snapshot);
  }
}

final class _DelayedVisualPreferencesStorage
    implements VisualPreferencesStorage {
  _DelayedVisualPreferencesStorage({
    required this.readCompleter,
  });

  final Completer<VisualPreferencesState?> readCompleter;
  VisualPreferencesState? lastWritten;

  @override
  Future<VisualPreferencesState?> read() => readCompleter.future;

  @override
  Future<void> write(VisualPreferencesState state) async {
    lastWritten = state;
  }
}

final class _SlowMemorySecureStore implements SecureKeyValueStore {
  _SlowMemorySecureStore({this.firstReadGate});

  final Map<String, String> _map = <String, String>{};
  final Completer<void>? firstReadGate;
  bool _gatedOnce = false;

  @override
  Future<String?> read(String key) async {
    if (!_gatedOnce && firstReadGate != null) {
      _gatedOnce = true;
      await firstReadGate!.future;
    }
    return _map[key];
  }

  @override
  Future<void> write(String key, String value) async {
    _map[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _map.remove(key);
  }
}

final class _UnavailableBiometricAdapter implements BiometricAuthAdapter {
  @override
  Future<bool> authenticate({
    required String localizedReason,
    bool biometricOnly = false,
  }) async => false;

  @override
  Future<bool> canCheckBiometrics() async => false;

  @override
  Future<List<BiometricType>> getAvailableBiometrics() async =>
      const <BiometricType>[];

  @override
  Future<bool> isDeviceSupported() async => false;
}

Future<void> _pumpUntil(
  bool Function() predicate, {
  Duration timeout = const Duration(seconds: 2),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!predicate()) {
    if (DateTime.now().isAfter(deadline)) {
      break;
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

void main() {
  group('AppPreferencesSnapshot & FileAppPreferencesStorage', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('coinpouch_app_prefs_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('serializes, deserializes, copies, and normalizes fallbacks', () {
      const original = AppPreferencesSnapshot(
        themeMode: ThemeMode.dark,
        localeCode: 'en',
        defaultBaseCurrency: 'USD',
      );
      final roundTripped = AppPreferencesSnapshot.fromJson(original.toJson());
      expect(roundTripped, equals(original));
      expect(roundTripped.hashCode, equals(original.hashCode));

      final clearedLocale = original.copyWith(localeCode: null);
      expect(clearedLocale.localeCode, isNull);
      expect(clearedLocale.themeMode, ThemeMode.dark);
      expect(clearedLocale.defaultBaseCurrency, 'USD');

      final fallback = AppPreferencesSnapshot.fromJson(const <String, dynamic>{
        'themeMode': 'invalid_mode',
        'localeCode': '   ',
        'defaultBaseCurrency': 'NOT_A_CURRENCY',
      });
      expect(fallback.themeMode, ThemeMode.system);
      expect(fallback.localeCode, isNull);
      expect(fallback.defaultBaseCurrency, 'CNY');
    });

    test('returns defaults on fresh dir and round-trips JSON file', () async {
      final storage = FileAppPreferencesStorage(
        directoryProvider: () async => tempDir,
      );

      expect(await storage.read(), equals(const AppPreferencesSnapshot()));

      const expected = AppPreferencesSnapshot(
        themeMode: ThemeMode.light,
        localeCode: 'zh',
        defaultBaseCurrency: 'JPY',
      );
      await storage.write(expected);

      final loaded = await storage.read();
      expect(loaded, equals(expected));
    });

    test(
      'returns null on MissingPluginException and swallows write errors',
      () async {
        final missingPluginStorage = FileAppPreferencesStorage(
          directoryProvider: () async =>
              throw MissingPluginException('No path_provider in test'),
        );
        expect(await missingPluginStorage.read(), isNull);
        await expectLater(
          missingPluginStorage.write(const AppPreferencesSnapshot()),
          completes,
        );

        final failingWriteStorage = FileAppPreferencesStorage(
          directoryProvider: () async =>
              throw const FileSystemException('Read-only filesystem'),
        );
        expect(await failingWriteStorage.read(), isNull);
        await expectLater(
          failingWriteStorage.write(const AppPreferencesSnapshot()),
          completes,
        );
      },
    );
  });

  group('Revision guards & sibling write coordination', () {
    test(
      'user mutations before slow hydration are never overwritten by stale reads',
      () async {
        final readCompleter = Completer<AppPreferencesSnapshot?>();
        final storage = _DelayedAppPreferencesStorage(
          readCompleter: readCompleter,
        );
        final container = ProviderContainer(
          overrides: [
            appPreferencesStorageProvider.overrideWithValue(storage),
          ],
        );
        addTearDown(container.dispose);

        // Kick off initial hydration on all three notifiers.
        final themeNotifier = container.read(appThemeModeProvider.notifier);
        final localeNotifier = container.read(appLocaleProvider.notifier);
        final currencyNotifier = container.read(
          defaultBaseCurrencyProvider.notifier,
        );

        // Mutate before disk read resolves.
        themeNotifier.setThemeMode(ThemeMode.dark);
        localeNotifier.setLocale(const Locale('en'));
        currencyNotifier.setCurrency('EUR');

        // Stale disk read resolves with different values.
        readCompleter.complete(
          const AppPreferencesSnapshot(
            themeMode: ThemeMode.light,
            localeCode: 'zh',
            defaultBaseCurrency: 'JPY',
          ),
        );

        await Future.wait<void>([
          themeNotifier.ensureLoaded(),
          localeNotifier.ensureLoaded(),
          currencyNotifier.ensureLoaded(),
        ]);
        await container.read(appPreferencesCoordinatorProvider).flush();

        expect(container.read(appThemeModeProvider), ThemeMode.dark);
        expect(container.read(appLocaleProvider), const Locale('en'));
        expect(container.read(defaultBaseCurrencyProvider), 'EUR');
        expect(
          storage.writes.last,
          equals(
            const AppPreferencesSnapshot(
              themeMode: ThemeMode.dark,
              localeCode: 'en',
              defaultBaseCurrency: 'EUR',
            ),
          ),
        );
      },
    );

    test(
      'updating theme alone never wipes persisted locale or base currency',
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'coinpouch_sibling_prefs_',
        );
        addTearDown(() async {
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        });

        final storage = FileAppPreferencesStorage(
          directoryProvider: () async => tempDir,
        );
        await storage.write(
          const AppPreferencesSnapshot(
            themeMode: ThemeMode.dark,
            localeCode: 'en',
            defaultBaseCurrency: 'USD',
          ),
        );

        // Fresh container ONLY touches appThemeModeProvider (never reads
        // appLocaleProvider or defaultBaseCurrencyProvider).
        final container1 = ProviderContainer(
          overrides: [
            appPreferencesStorageProvider.overrideWithValue(
              FileAppPreferencesStorage(directoryProvider: () async => tempDir),
            ),
          ],
        );
        container1
            .read(appThemeModeProvider.notifier)
            .setThemeMode(ThemeMode.light);
        await container1.read(appPreferencesCoordinatorProvider).flush();
        container1.dispose();

        // Brand-new container reads all three preferences and confirms locale
        // and base currency survived intact.
        final container2 = ProviderContainer(
          overrides: [
            appPreferencesStorageProvider.overrideWithValue(
              FileAppPreferencesStorage(directoryProvider: () async => tempDir),
            ),
          ],
        );
        addTearDown(container2.dispose);

        await Future.wait<void>([
          container2.read(appThemeModeProvider.notifier).ensureLoaded(),
          container2.read(appLocaleProvider.notifier).ensureLoaded(),
          container2.read(defaultBaseCurrencyProvider.notifier).ensureLoaded(),
        ]);

        expect(container2.read(appThemeModeProvider), ThemeMode.light);
        expect(container2.read(appLocaleProvider), const Locale('en'));
        expect(container2.read(defaultBaseCurrencyProvider), 'USD');
      },
    );

    test(
      'VisualPreferencesController ignores stale hydration after local toggle',
      () async {
        final readCompleter = Completer<VisualPreferencesState?>();
        final storage = _DelayedVisualPreferencesStorage(
          readCompleter: readCompleter,
        );
        final container = ProviderContainer(
          overrides: [
            visualPreferencesStorageProvider.overrideWithValue(storage),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(visualPreferencesProvider.notifier);
        await notifier.setGlassEffectEnabled(false);

        readCompleter.complete(
          const VisualPreferencesState(
            isLoaded: true,
            glassEffectEnabled: true,
            bookingSuccessFeedbackEnabled: true,
          ),
        );
        await notifier.ensureLoaded();

        final state = container.read(visualPreferencesProvider);
        expect(state.isLoaded, isTrue);
        expect(state.glassEffectEnabled, isFalse);
      },
    );

    test(
      'AppLockController ignores stale initial refresh after setLockEnabled',
      () async {
        final gate = Completer<void>();
        final secureStore = _SlowMemorySecureStore(firstReadGate: gate);
        final service = AppLockService(
          secureStore: secureStore,
          biometricAdapter: _UnavailableBiometricAdapter(),
          pbkdf2Iterations: 1000,
        );
        final container = ProviderContainer(
          overrides: [
            appLockServiceProvider.overrideWithValue(service),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(appLockControllerProvider.notifier);
        // Trigger initial microtask refresh which blocks on `gate`.
        await Future<void>.delayed(Duration.zero);

        await notifier.setLockEnabled(true);
        expect(container.read(appLockControllerProvider).isEnabled, isTrue);

        // Release stale initial read that saw `false`.
        gate.complete();
        await Future<void>.delayed(const Duration(milliseconds: 10));

        expect(container.read(appLockControllerProvider).isEnabled, isTrue);
      },
    );
  });

  group('Full cold-restart settings round-trip persistence', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'coinpouch_settings_roundtrip_',
      );
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    ProviderContainer createContainer({required DateTime nowUtc}) {
      return ProviderContainer(
        overrides: [
          appPreferencesStorageProvider.overrideWithValue(
            FileAppPreferencesStorage(directoryProvider: () async => tempDir),
          ),
          visualPreferencesStorageProvider.overrideWithValue(
            FileVisualPreferencesStorage(
              directoryProvider: () async => tempDir,
            ),
          ),
          backupReminderStorageProvider.overrideWithValue(
            FileBackupReminderStorage(directoryProvider: () async => tempDir),
          ),
          backupReminderClockProvider.overrideWithValue(() => nowUtc),
          workModeStorageProvider.overrideWithValue(
            FileWorkModeStorage(directoryProvider: () async => tempDir),
          ),
        ],
      );
    }

    test(
      'restores theme, locale, currency, visual prefs, backup reminder, and workMode across container restart',
      () async {
        final nowUtc = DateTime.utc(2027, 4, 10, 12, 0);
        final backupAtUtc = DateTime.utc(2027, 3, 1, 8, 30);

        // --- Session 1: mutate every persisted setting ---
        final container1 = createContainer(nowUtc: nowUtc);
        await Future.wait<void>([
          container1.read(appThemeModeProvider.notifier).ensureLoaded(),
          container1.read(appLocaleProvider.notifier).ensureLoaded(),
          container1.read(defaultBaseCurrencyProvider.notifier).ensureLoaded(),
          container1.read(visualPreferencesProvider.notifier).ensureLoaded(),
          container1
              .read(backupReminderControllerProvider.notifier)
              .ensureLoaded(),
        ]);

        container1
            .read(appPreferencesProvider.notifier)
            .setThemeMode(ThemeMode.dark);
        container1
            .read(appPreferencesProvider.notifier)
            .setLocale(const Locale('en'));
        container1.read(appPreferencesProvider.notifier).setBaseCurrency('USD');
        await container1.read(appPreferencesCoordinatorProvider).flush();

        await container1
            .read(visualPreferencesProvider.notifier)
            .setGlassEffectEnabled(false);
        await container1
            .read(visualPreferencesProvider.notifier)
            .setBookingSuccessFeedbackEnabled(false);

        await container1
            .read(backupReminderControllerProvider.notifier)
            .recordSuccessfulBackup(backupAtUtc);
        await container1
            .read(backupReminderControllerProvider.notifier)
            .dismiss();

        await container1
            .read(workModeProvider.notifier)
            .setMode(WorkMode.claims);

        container1.dispose();

        // --- Session 2: brand-new ProviderContainer on same tempDir ---
        final container2 = createContainer(nowUtc: nowUtc);
        addTearDown(container2.dispose);

        await Future.wait<void>([
          container2.read(appThemeModeProvider.notifier).ensureLoaded(),
          container2.read(appLocaleProvider.notifier).ensureLoaded(),
          container2.read(defaultBaseCurrencyProvider.notifier).ensureLoaded(),
          container2.read(visualPreferencesProvider.notifier).ensureLoaded(),
          container2
              .read(backupReminderControllerProvider.notifier)
              .ensureLoaded(),
        ]);
        // Trigger WorkModeController hydration and await disk read.
        container2.read(workModeProvider);
        await _pumpUntil(
          () => container2.read(workModeProvider) == WorkMode.claims,
        );

        final restoredAppPrefs = container2.read(appPreferencesProvider);
        expect(restoredAppPrefs.themeMode, ThemeMode.dark);
        expect(restoredAppPrefs.locale, const Locale('en'));
        expect(restoredAppPrefs.defaultBaseCurrency, 'USD');

        final restoredVisual = container2.read(visualPreferencesProvider);
        expect(restoredVisual.isLoaded, isTrue);
        expect(restoredVisual.glassEffectEnabled, isFalse);
        expect(restoredVisual.bookingSuccessFeedbackEnabled, isFalse);

        final restoredBackup = container2.read(
          backupReminderControllerProvider,
        );
        expect(restoredBackup.isLoaded, isTrue);
        expect(restoredBackup.lastBackupAtUtc, equals(backupAtUtc));
        expect(restoredBackup.dismissedAtUtc, equals(nowUtc));
        expect(restoredBackup.shouldShow, isFalse);

        expect(container2.read(workModeProvider), WorkMode.claims);
      },
    );

    test(
      'persists explicit zh locale and resetting locale back to null (system) across restarts',
      () async {
        final nowUtc = DateTime.utc(2027, 4, 10, 12, 0);

        // Session 1: set explicit 'zh'.
        final container1 = createContainer(nowUtc: nowUtc);
        container1
            .read(appLocaleProvider.notifier)
            .setLocale(const Locale('zh'));
        await container1.read(appPreferencesCoordinatorProvider).flush();
        container1.dispose();

        // Session 2: verify 'zh' restored, then reset to null (follow system).
        final container2 = createContainer(nowUtc: nowUtc);
        await container2.read(appLocaleProvider.notifier).ensureLoaded();
        expect(container2.read(appLocaleProvider), const Locale('zh'));

        container2.read(appLocaleProvider.notifier).setLocale(null);
        await container2.read(appPreferencesCoordinatorProvider).flush();
        container2.dispose();

        // Session 3: verify null (system locale) is restored.
        final container3 = createContainer(nowUtc: nowUtc);
        addTearDown(container3.dispose);
        await container3.read(appLocaleProvider.notifier).ensureLoaded();
        expect(container3.read(appLocaleProvider), isNull);
      },
    );
  });
}
