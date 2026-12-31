import 'dart:convert';

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

import 'pbkdf2.dart';

/// Injectable secure key-value storage abstraction backed by
/// [FlutterSecureStorage] in production and an in-memory fake in unit tests.
abstract interface class SecureKeyValueStore {
  Future<String?> read(String key);

  Future<void> write(String key, String value);

  Future<void> delete(String key);
}

/// Production [SecureKeyValueStore] backed by Android Keystore / iOS Keychain.
final class FlutterSecureKeyValueStore implements SecureKeyValueStore {
  const FlutterSecureKeyValueStore({
    FlutterSecureStorage? storage,
  }) : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) => _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Injectable biometric authentication adapter wrapping `local_auth 3.0.4`.
abstract interface class BiometricAuthAdapter {
  Future<bool> isDeviceSupported();

  Future<bool> canCheckBiometrics();

  Future<List<BiometricType>> getAvailableBiometrics();

  Future<bool> authenticate({
    required String localizedReason,
    bool biometricOnly = false,
  });
}

/// Production [BiometricAuthAdapter] delegating to [LocalAuthentication].
final class LocalAuthBiometricAdapter implements BiometricAuthAdapter {
  LocalAuthBiometricAdapter({
    LocalAuthentication? localAuth,
  }) : _localAuth = localAuth ?? LocalAuthentication();

  final LocalAuthentication _localAuth;

  @override
  Future<bool> isDeviceSupported() => _localAuth.isDeviceSupported();

  @override
  Future<bool> canCheckBiometrics() => _localAuth.canCheckBiometrics;

  @override
  Future<List<BiometricType>> getAvailableBiometrics() => _localAuth.getAvailableBiometrics();

  @override
  Future<bool> authenticate({
    required String localizedReason,
    bool biometricOnly = false,
  }) {
    return _localAuth.authenticate(
      localizedReason: localizedReason,
      biometricOnly: biometricOnly,
      persistAcrossBackgrounding: true,
    );
  }
}

/// Detailed outcome returned by [AppLockService.authenticateWithDetails].
enum AppLockAuthStatus {
  authenticatedBiometric,
  authenticatedPin,
  requiresPinFallback,
  biometricUnavailable,
  lockedOut,
  failed,
}

@immutable
final class AppLockAuthResult {
  const AppLockAuthResult({
    required this.status,
    this.errorCode,
    this.lockoutRemaining,
  });

  final AppLockAuthStatus status;
  final String? errorCode;
  final Duration? lockoutRemaining;

  bool get isAuthenticated =>
      status == AppLockAuthStatus.authenticatedBiometric ||
      status == AppLockAuthStatus.authenticatedPin;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppLockAuthResult &&
          other.status == status &&
          other.errorCode == errorCode &&
          other.lockoutRemaining == lockoutRemaining;

  @override
  int get hashCode => Object.hash(status, errorCode, lockoutRemaining);

  @override
  String toString() =>
      'AppLockAuthResult(status: $status, errorCode: $errorCode, lockoutRemaining: $lockoutRemaining)';
}

/// Application privacy lock service supporting biometric unlock via `local_auth`
/// with graceful fallback on unsupported platforms plus an optional 6-digit PIN
/// or 8..64-character passcode stored exclusively as a salted PBKDF2-HMAC-SHA256
/// digest in secure storage, with persistent exponential lockout backoff.
class AppLockService {
  AppLockService({
    SecureKeyValueStore? secureStore,
    BiometricAuthAdapter? biometricAdapter,
    DateTime Function()? clockUtc,
    int pbkdf2Iterations = defaultPbkdf2Iterations,
  }) : _secureStore = secureStore ?? const FlutterSecureKeyValueStore(),
       _biometricAdapter = biometricAdapter ?? LocalAuthBiometricAdapter(),
       _clockUtc = clockUtc ?? (() => DateTime.now().toUtc()),
       _pbkdf2Iterations = pbkdf2Iterations {
    if (pbkdf2Iterations < 1000) {
      throw ArgumentError.value(
        pbkdf2Iterations,
        'pbkdf2Iterations',
        'Must be at least 1000 iterations.',
      );
    }
  }

  static const int defaultPbkdf2Iterations = 600000;
  static const int _saltBytes = 16;
  static const int _derivedKeyBytes = 32;
  static const String _digestVersion = 'v1';

  static const String _lockEnabledKey = 'coinpouch_app_lock_enabled_v1';
  static const String _legacyLockEnabledKey = 'leakguard_app_lock_enabled_v1';
  static const String _pinDigestKey = 'coinpouch_app_lock_pin_digest_v1';
  static const String _legacyPinDigestKey = 'leakguard_app_lock_pin_digest_v1';
  static const String _failedAttemptsKey = 'coinpouch_app_lock_failed_attempts_v1';
  static const String _lockedUntilMsKey = 'coinpouch_app_lock_locked_until_ms_v1';
  static final RegExp _sixDigitPinPattern = RegExp(r'^\d{6}$');
  static final RegExp _strongPasscodePattern = RegExp(r'^[\x21-\x7E]{8,64}$');

  final SecureKeyValueStore _secureStore;
  final BiometricAuthAdapter _biometricAdapter;
  final DateTime Function() _clockUtc;
  final int _pbkdf2Iterations;

  /// Returns whether [value] is a valid 6-digit PIN or an 8..64-char printable
  /// non-whitespace ASCII passcode.
  static bool isValidPinOrPasscode(String value) {
    return _sixDigitPinPattern.hasMatch(value) || _strongPasscodePattern.hasMatch(value);
  }

  static Duration? _lockoutDurationForFailures(int failureCount) {
    if (failureCount < 5) {
      return null;
    }
    return switch (failureCount) {
      5 => const Duration(seconds: 30),
      6 => const Duration(seconds: 60),
      7 => const Duration(minutes: 5),
      8 => const Duration(minutes: 15),
      9 => const Duration(minutes: 30),
      _ => const Duration(minutes: 60),
    };
  }

  /// Returns remaining persistent PIN lockout duration, or `null` when unlocked.
  Future<Duration?> getRemainingLockout() async {
    final raw = await _secureStore.read(_lockedUntilMsKey);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    final lockedUntilMs = int.tryParse(raw);
    if (lockedUntilMs == null) {
      return null;
    }
    final nowMs = _clockUtc().toUtc().millisecondsSinceEpoch;
    final remainingMs = lockedUntilMs - nowMs;
    if (remainingMs <= 0) {
      return null;
    }
    return Duration(milliseconds: remainingMs);
  }

  Future<void> _recordFailedAttempt() async {
    final rawCount = await _secureStore.read(_failedAttemptsKey);
    final current = rawCount == null ? 0 : (int.tryParse(rawCount) ?? 0);
    final next = current + 1;
    await _secureStore.write(_failedAttemptsKey, next.toString());

    final backoff = _lockoutDurationForFailures(next);
    if (backoff != null) {
      final lockedUntilMs = _clockUtc().toUtc().millisecondsSinceEpoch + backoff.inMilliseconds;
      await _secureStore.write(_lockedUntilMsKey, lockedUntilMs.toString());
    }
  }

  Future<void> _resetLockoutState() async {
    await _secureStore.delete(_failedAttemptsKey);
    await _secureStore.delete(_lockedUntilMsKey);
  }

  /// Whether the user has enabled app lock in settings.
  Future<bool> isLockEnabled() async {
    final raw = await _secureStore.read(_lockEnabledKey);
    if (raw != null) {
      return raw == 'true';
    }
    final legacy = await _secureStore.read(_legacyLockEnabledKey);
    if (legacy != null) {
      await _secureStore.write(_lockEnabledKey, legacy);
      return legacy == 'true';
    }
    return false;
  }

  /// Persists the app lock preference flag in secure storage.
  Future<void> setLockEnabled(bool enabled) async {
    await _secureStore.write(_lockEnabledKey, enabled ? 'true' : 'false');
  }

  Future<String?> _readPinDigestWithLegacyFallback() async {
    final stored = await _secureStore.read(_pinDigestKey);
    if (stored != null && stored.isNotEmpty) {
      return stored;
    }
    final legacy = await _secureStore.read(_legacyPinDigestKey);
    if (legacy != null && legacy.isNotEmpty) {
      await _secureStore.write(_pinDigestKey, legacy);
      return legacy;
    }
    return null;
  }

  /// Whether a 6-digit fallback PIN is currently configured.
  Future<bool> hasPin() async {
    final stored = await _readPinDigestWithLegacyFallback();
    return stored != null && stored.isNotEmpty;
  }

  /// Validates and stores a 6-digit PIN or 8..64-char passcode as a salted
  /// PBKDF2-HMAC-SHA256 digest.
  ///
  /// Throws [ArgumentError] if [pin] does not satisfy [isValidPinOrPasscode].
  Future<void> setPin(String pin) async {
    if (!isValidPinOrPasscode(pin)) {
      throw ArgumentError.value(
        '<redacted>',
        'pin',
        'PIN must be 6 ASCII digits or an 8..64-character non-whitespace ASCII passcode.',
      );
    }

    final salt = generateSecureRandomBytes(_saltBytes);
    final hash = pbkdf2HmacSha256(
      password: utf8.encode(pin),
      salt: salt,
      iterations: _pbkdf2Iterations,
      keyLength: _derivedKeyBytes,
    );
    final serialized = '$_digestVersion:$_pbkdf2Iterations:${bytesToHex(salt)}:${bytesToHex(hash)}';
    await _secureStore.write(_pinDigestKey, serialized);
    await _resetLockoutState();
  }

  /// Verifies a candidate PIN or passcode in constant time against the stored
  /// digest, respecting persistent lockout backoff BEFORE running PBKDF2.
  Future<bool> verifyPin(String pin) async {
    if (await getRemainingLockout() != null) {
      return false;
    }
    if (!isValidPinOrPasscode(pin)) {
      return false;
    }
    final stored = await _readPinDigestWithLegacyFallback();
    if (stored == null || stored.isEmpty) {
      return false;
    }

    final parts = stored.split(':');
    if (parts.length != 4 || parts[0] != _digestVersion) {
      return false;
    }

    final iterations = int.tryParse(parts[1]);
    final salt = tryHexToBytes(parts[2]);
    final expectedHash = tryHexToBytes(parts[3]);
    if (iterations == null || iterations < 1000 || salt == null || expectedHash == null) {
      return false;
    }

    final actualHash = pbkdf2HmacSha256(
      password: utf8.encode(pin),
      salt: salt,
      iterations: iterations,
      keyLength: expectedHash.length,
    );
    final matches = constantTimeEquals(actualHash, expectedHash);
    if (matches) {
      await _resetLockoutState();
    } else {
      await _recordFailedAttempt();
    }
    return matches;
  }

  /// Removes the configured PIN digest and resets any lockout state.
  Future<void> clearPin() async {
    await _secureStore.delete(_pinDigestKey);
    await _secureStore.delete(_legacyPinDigestKey);
    await _resetLockoutState();
  }

  /// Safely checks whether biometric or device-credential authentication is
  /// supported on the current host, returning `false` on unsupported platforms.
  Future<bool> isBiometricAvailable() async {
    try {
      final supported = await _biometricAdapter.isDeviceSupported();
      if (!supported) {
        return false;
      }
      final canCheck = await _biometricAdapter.canCheckBiometrics();
      if (canCheck) {
        return true;
      }
      final enrolled = await _biometricAdapter.getAvailableBiometrics();
      return enrolled.isNotEmpty;
    } on LocalAuthException {
      return false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Safely returns enrolled biometric modalities, or empty list if unavailable.
  Future<List<BiometricType>> getAvailableBiometrics() async {
    try {
      return await _biometricAdapter.getAvailableBiometrics();
    } on LocalAuthException {
      return const <BiometricType>[];
    } on PlatformException {
      return const <BiometricType>[];
    } on MissingPluginException {
      return const <BiometricType>[];
    }
  }

  /// Whether at least one unlock mechanism (biometrics or PIN) is available.
  Future<bool> canUnlock() async {
    return (await isBiometricAvailable()) || (await hasPin());
  }

  /// Authenticates the user using [pin] when provided, or biometric/device auth
  /// otherwise. Never throws on unsupported devices or platform channel errors.
  Future<bool> authenticate({
    required String localizedReason,
    String? pin,
    bool biometricOnly = false,
  }) async {
    final result = await authenticateWithDetails(
      localizedReason: localizedReason,
      pin: pin,
      biometricOnly: biometricOnly,
    );
    return result.isAuthenticated;
  }

  /// Detailed authentication workflow distinguishing biometric success, PIN
  /// success, fallback availability, and hardware unavailability.
  Future<AppLockAuthResult> authenticateWithDetails({
    required String localizedReason,
    String? pin,
    bool biometricOnly = false,
  }) async {
    if (pin != null) {
      final remainingBefore = await getRemainingLockout();
      if (remainingBefore != null) {
        return AppLockAuthResult(
          status: AppLockAuthStatus.lockedOut,
          lockoutRemaining: remainingBefore,
        );
      }
      final pinValid = await verifyPin(pin);
      if (pinValid) {
        return const AppLockAuthResult(status: AppLockAuthStatus.authenticatedPin);
      }
      final remainingAfter = await getRemainingLockout();
      if (remainingAfter != null) {
        return AppLockAuthResult(
          status: AppLockAuthStatus.lockedOut,
          lockoutRemaining: remainingAfter,
        );
      }
      return const AppLockAuthResult(status: AppLockAuthStatus.failed);
    }

    final biometricAvailable = await isBiometricAvailable();
    if (!biometricAvailable) {
      final pinConfigured = await hasPin();
      return AppLockAuthResult(
        status: pinConfigured
            ? AppLockAuthStatus.requiresPinFallback
            : AppLockAuthStatus.biometricUnavailable,
      );
    }

    try {
      final succeeded = await _biometricAdapter.authenticate(
        localizedReason: localizedReason,
        biometricOnly: biometricOnly,
      );
      if (succeeded) {
        await _resetLockoutState();
        return const AppLockAuthResult(
          status: AppLockAuthStatus.authenticatedBiometric,
        );
      }
      final pinConfigured = await hasPin();
      return AppLockAuthResult(
        status: pinConfigured ? AppLockAuthStatus.requiresPinFallback : AppLockAuthStatus.failed,
      );
    } on LocalAuthException catch (error) {
      final pinConfigured = await hasPin();
      return AppLockAuthResult(
        status: pinConfigured ? AppLockAuthStatus.requiresPinFallback : AppLockAuthStatus.failed,
        errorCode: error.code.name,
      );
    } on PlatformException catch (error) {
      final pinConfigured = await hasPin();
      return AppLockAuthResult(
        status: pinConfigured ? AppLockAuthStatus.requiresPinFallback : AppLockAuthStatus.failed,
        errorCode: error.code,
      );
    } on MissingPluginException {
      final pinConfigured = await hasPin();
      return AppLockAuthResult(
        status: pinConfigured
            ? AppLockAuthStatus.requiresPinFallback
            : AppLockAuthStatus.biometricUnavailable,
      );
    }
  }
}

/// Global Riverpod provider exposing [AppLockService].
final appLockServiceProvider = Provider<AppLockService>(
  (ref) => AppLockService(),
);
