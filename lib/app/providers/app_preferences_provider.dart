import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:coinpouch/core/money/currency.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

typedef AppSupportDirectoryProvider = Future<Directory> Function();

const Object _unset = Object();

/// Immutable snapshot of user app-level preferences persisted offline in
/// `app_preferences_v1.json`.
@immutable
final class AppPreferencesSnapshot {
  const AppPreferencesSnapshot({
    this.themeMode = ThemeMode.system,
    this.localeCode,
    this.defaultBaseCurrency = 'CNY',
  });

  final ThemeMode themeMode;
  final String? localeCode;
  final String defaultBaseCurrency;

  AppPreferencesSnapshot copyWith({
    ThemeMode? themeMode,
    Object? localeCode = _unset,
    String? defaultBaseCurrency,
  }) {
    return AppPreferencesSnapshot(
      themeMode: themeMode ?? this.themeMode,
      localeCode: identical(localeCode, _unset)
          ? this.localeCode
          : localeCode as String?,
      defaultBaseCurrency: defaultBaseCurrency ?? this.defaultBaseCurrency,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'themeMode': themeMode.name,
    'localeCode': localeCode,
    'defaultBaseCurrency': defaultBaseCurrency,
  };

  factory AppPreferencesSnapshot.fromJson(Map<String, dynamic> json) {
    final rawTheme = json['themeMode'];
    ThemeMode parsedTheme = ThemeMode.system;
    if (rawTheme is String) {
      for (final mode in ThemeMode.values) {
        if (mode.name == rawTheme) {
          parsedTheme = mode;
          break;
        }
      }
    }

    final rawLocale = json['localeCode'];
    String? parsedLocale;
    if (rawLocale is String) {
      final trimmed = rawLocale.trim();
      if (trimmed.isNotEmpty) {
        parsedLocale = trimmed;
      }
    }

    final rawCurrency = json['defaultBaseCurrency'];
    String parsedCurrency = 'CNY';
    if (rawCurrency is String && rawCurrency.trim().isNotEmpty) {
      parsedCurrency = CurrencyRegistry.tryOf(rawCurrency)?.code ?? 'CNY';
    }

    return AppPreferencesSnapshot(
      themeMode: parsedTheme,
      localeCode: parsedLocale,
      defaultBaseCurrency: parsedCurrency,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppPreferencesSnapshot &&
          other.themeMode == themeMode &&
          other.localeCode == localeCode &&
          other.defaultBaseCurrency == defaultBaseCurrency;

  @override
  int get hashCode => Object.hash(themeMode, localeCode, defaultBaseCurrency);
}

/// Offline persistence contract for [AppPreferencesSnapshot].
abstract interface class AppPreferencesStorage {
  Future<AppPreferencesSnapshot?> read();

  Future<void> write(AppPreferencesSnapshot snapshot);
}

/// JSON file-backed [AppPreferencesStorage] saving `app_preferences_v1.json`
/// inside [getApplicationSupportDirectory].
class FileAppPreferencesStorage implements AppPreferencesStorage {
  const FileAppPreferencesStorage({
    AppSupportDirectoryProvider? directoryProvider,
  }) : _directoryProvider = directoryProvider ?? getApplicationSupportDirectory;

  static const String fileName = 'app_preferences_v1.json';

  final AppSupportDirectoryProvider _directoryProvider;

  Future<File?> _resolveFile() async {
    try {
      final dir = await _directoryProvider();
      return File(p.join(dir.path, fileName));
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<AppPreferencesSnapshot?> read() async {
    final file = await _resolveFile();
    if (file == null) {
      return null;
    }
    try {
      if (!await file.exists()) {
        return const AppPreferencesSnapshot();
      }
      final raw = (await file.readAsString()).trim();
      if (raw.isEmpty) {
        return const AppPreferencesSnapshot();
      }
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AppPreferencesSnapshot.fromJson(decoded);
      }
      return const AppPreferencesSnapshot();
    } catch (_) {
      return const AppPreferencesSnapshot();
    }
  }

  @override
  Future<void> write(AppPreferencesSnapshot snapshot) async {
    try {
      final file = await _resolveFile();
      if (file == null) {
        return;
      }
      if (!await file.parent.exists()) {
        await file.parent.create(recursive: true);
      }
      await file.writeAsString(jsonEncode(snapshot.toJson()), flush: true);
    } catch (_) {
      // Never block user interaction if local preference persistence fails.
    }
  }
}

/// Fast deterministic in-memory [AppPreferencesStorage] for unit & widget tests.
class InMemoryAppPreferencesStorage implements AppPreferencesStorage {
  InMemoryAppPreferencesStorage([AppPreferencesSnapshot? initial])
    : _stored = initial;

  AppPreferencesSnapshot? _stored;

  /// Synchronous snapshot helper for deterministic test assertions.
  AppPreferencesSnapshot? get snapshotSync => _stored;

  @override
  Future<AppPreferencesSnapshot?> read() async =>
      _stored ?? const AppPreferencesSnapshot();

  @override
  Future<void> write(AppPreferencesSnapshot snapshot) async {
    _stored = snapshot;
  }
}

/// Injectable offline storage provider for app-level preferences.
final appPreferencesStorageProvider = Provider<AppPreferencesStorage>(
  (ref) => const FileAppPreferencesStorage(),
);

/// Coordinates shared snapshot reads and serialized writes across
/// [AppThemeModeNotifier], [AppLocaleNotifier], and
/// `DefaultBaseCurrencyNotifier` so updating one preference never wipes
/// another persisted preference.
final class AppPreferencesStoreCoordinator {
  AppPreferencesStoreCoordinator(this._storage);

  final AppPreferencesStorage _storage;

  Future<AppPreferencesSnapshot?>? _initialReadFuture;
  AppPreferencesSnapshot? _cachedSnapshot;
  Future<void> _writeQueue = Future<void>.value();

  ThemeMode? _overriddenThemeMode;
  bool _hasOverriddenThemeMode = false;

  String? _overriddenLocaleCode;
  bool _hasOverriddenLocaleCode = false;

  String? _overriddenDefaultBaseCurrency;
  bool _hasOverriddenDefaultBaseCurrency = false;

  /// Loads the initial snapshot once per container and caches it.
  Future<AppPreferencesSnapshot?> loadInitial() {
    return _initialReadFuture ??= _readInitial();
  }

  Future<AppPreferencesSnapshot?> _readInitial() async {
    final loaded = await _storage.read();
    if (loaded != null) {
      _cachedSnapshot ??= loaded;
    }
    return loaded;
  }

  /// Waits for all queued snapshot writes to complete (useful in tests).
  Future<void> flush() => _writeQueue;

  void persistThemeMode(ThemeMode mode) {
    _hasOverriddenThemeMode = true;
    _overriddenThemeMode = mode;
    _enqueueWrite();
  }

  void persistLocaleCode(String? localeCode) {
    _hasOverriddenLocaleCode = true;
    _overriddenLocaleCode = localeCode;
    _enqueueWrite();
  }

  void persistDefaultBaseCurrency(String currencyCode) {
    _hasOverriddenDefaultBaseCurrency = true;
    _overriddenDefaultBaseCurrency = currencyCode;
    _enqueueWrite();
  }

  void _enqueueWrite() {
    _writeQueue = _writeQueue
        .then((_) async {
          final base =
              _cachedSnapshot ??
              (await loadInitial()) ??
              const AppPreferencesSnapshot();
          final merged = AppPreferencesSnapshot(
            themeMode: _hasOverriddenThemeMode
                ? _overriddenThemeMode!
                : base.themeMode,
            localeCode: _hasOverriddenLocaleCode
                ? _overriddenLocaleCode
                : base.localeCode,
            defaultBaseCurrency: _hasOverriddenDefaultBaseCurrency
                ? _overriddenDefaultBaseCurrency!
                : base.defaultBaseCurrency,
          );
          _cachedSnapshot = merged;
          await _storage.write(merged);
        })
        .catchError((Object _) {
          // Swallow storage errors so the write queue stays healthy.
        });
  }
}

/// Container-scoped coordinator backing all notifiers sharing
/// `app_preferences_v1.json`.
final appPreferencesCoordinatorProvider =
    Provider<AppPreferencesStoreCoordinator>(
      (ref) => AppPreferencesStoreCoordinator(
        ref.watch(appPreferencesStorageProvider),
      ),
    );

/// Serializes [Locale] to a compact string (`en`, `zh`, `zh_CN`), or `null`.
String? serializeAppLocaleCode(Locale? locale) {
  if (locale == null) {
    return null;
  }
  final lang = locale.languageCode.trim();
  if (lang.isEmpty) {
    return null;
  }
  final country = locale.countryCode?.trim();
  if (country != null && country.isNotEmpty) {
    return '${lang}_$country';
  }
  return lang;
}

/// Parses a persisted locale code string back into a [Locale], or `null`.
Locale? parseAppLocaleCode(String? localeCode) {
  if (localeCode == null) {
    return null;
  }
  final trimmed = localeCode.trim();
  if (trimmed.isEmpty) {
    return null;
  }
  final parts = trimmed.split(RegExp(r'[_-]'));
  final languageCode = parts.first.trim();
  if (languageCode.isEmpty) {
    return null;
  }
  if (parts.length >= 2 && parts[1].trim().isNotEmpty) {
    return Locale(languageCode, parts[1].trim());
  }
  return Locale(languageCode);
}

/// Controls application light/dark/system [ThemeMode].
class AppThemeModeNotifier extends Notifier<ThemeMode> {
  int _revision = 0;
  Future<void>? _hydrationFuture;

  @override
  ThemeMode build() {
    _revision = 0;
    final coordinator = ref.watch(appPreferencesCoordinatorProvider);
    _hydrationFuture = _hydrate(coordinator, expectedRevision: _revision);
    unawaited(_hydrationFuture);
    return ThemeMode.system;
  }

  /// Waits for initial storage hydration to complete (useful in tests).
  Future<void> ensureLoaded() => _hydrationFuture ?? Future<void>.value();

  Future<void> _hydrate(
    AppPreferencesStoreCoordinator coordinator, {
    required int expectedRevision,
  }) async {
    final snapshot = await coordinator.loadInitial();
    if (!ref.mounted || _revision != expectedRevision || snapshot == null) {
      return;
    }
    if (state != snapshot.themeMode) {
      state = snapshot.themeMode;
    }
  }

  void setThemeMode(ThemeMode mode) {
    _revision++;
    state = mode;
    ref.read(appPreferencesCoordinatorProvider).persistThemeMode(mode);
  }
}

final appThemeModeProvider = NotifierProvider<AppThemeModeNotifier, ThemeMode>(
  AppThemeModeNotifier.new,
);

/// Controls manual [Locale] override (`null` follows the device locale).
class AppLocaleNotifier extends Notifier<Locale?> {
  int _revision = 0;
  Future<void>? _hydrationFuture;

  @override
  Locale? build() {
    _revision = 0;
    final coordinator = ref.watch(appPreferencesCoordinatorProvider);
    _hydrationFuture = _hydrate(coordinator, expectedRevision: _revision);
    unawaited(_hydrationFuture);
    return null;
  }

  /// Waits for initial storage hydration to complete (useful in tests).
  Future<void> ensureLoaded() => _hydrationFuture ?? Future<void>.value();

  Future<void> _hydrate(
    AppPreferencesStoreCoordinator coordinator, {
    required int expectedRevision,
  }) async {
    final snapshot = await coordinator.loadInitial();
    if (!ref.mounted || _revision != expectedRevision || snapshot == null) {
      return;
    }
    final restored = parseAppLocaleCode(snapshot.localeCode);
    if (state != restored) {
      state = restored;
    }
  }

  void setLocale(Locale? locale) {
    _revision++;
    state = locale;
    ref
        .read(appPreferencesCoordinatorProvider)
        .persistLocaleCode(serializeAppLocaleCode(locale));
  }
}

final appLocaleProvider = NotifierProvider<AppLocaleNotifier, Locale?>(
  AppLocaleNotifier.new,
);
