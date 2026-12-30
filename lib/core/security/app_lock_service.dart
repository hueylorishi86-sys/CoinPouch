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
  failed,
}

@immutable
final class AppLockAuthResult {
  const AppLockAuthResult({
    required this.status,
    this.errorCode,
  });

  final AppLockAuthStatus status;
  final String? errorCode;

  bool get isAuthenticated =>
      status == AppLockAuthStatus.authenticatedBiometric ||
      status == AppLockAuthStatus.authenticatedPin;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppLockAuthResult && other.status == status && other.errorCode == errorCode;

  @override
  int get hashCode => Object.hash(status, errorCode);

  @override
  String toString() => 'AppLockAuthResult(status: $status, errorCode: $errorCode)';
}

/// Application privacy lock service supporting biometric unlock via `local_auth`
/// with graceful fallback on unsupported platforms plus an optional 6-digit PIN
/// stored exclusively as a salted PBKDF2-HMAC-SHA256 digest in secure storage.
class AppLockService {
  AppLockService({
    SecureKeyValueStore? secureStore,
    BiometricAuthAdapter? biometricAdapter,
    int pbkdf2Iterations = defaultPbkdf2Iterations,
  }) : _secureStore = secureStore ?? const FlutterSecureKeyValueStore(),
       _biometricAdapter = biometricAdapter ?? LocalAuthBiometricAdapter(),
       _pbkdf2Iterations = pbkdf2Iterations {
    if (pbkdf2Iterations < 1000) {
      throw ArgumentError.value(
        pbkdf2Iterations,
        'pbkdf2Iterations',
        'Must be at least 1000 iterations.',
      );
    }
  }

  static const int defaultPbkdf2Iterations = 50000;
  static const int _saltBytes = 16;
  static const int _derivedKeyBytes = 32;
  static const String _digestVersion = 'v1';

  static const String _lockEnabledKey = 'leakguard_app_lock_enabled_v1';
  static const String _pinDigestKey = 'leakguard_app_lock_pin_digest_v1';
  static final RegExp _sixDigitPinPattern = RegExp(r'^\d{6}$');

  final SecureKeyValueStore _secureStore;
  final BiometricAuthAdapter _biometricAdapter;
  final int _pbkdf2Iterations;

  /// Whether the user has enabled app lock in settings.
  Future<bool> isLockEnabled() async {
    final raw = await _secureStore.read(_lockEnabledKey);
    return raw == 'true';
  }

  /// Persists the app lock preference flag in secure storage.
  Future<void> setLockEnabled(bool enabled) async {
    await _secureStore.write(_lockEnabledKey, enabled ? 'true' : 'false');
  }

  /// Whether a 6-digit fallback PIN is currently configured.
  Future<bool> hasPin() async {
    final stored = await _secureStore.read(_pinDigestKey);
    return stored != null && stored.isNotEmpty;
  }

  /// Validates and stores a 6-digit PIN as a salted PBKDF2-HMAC-SHA256 digest.
  ///
  /// Throws [ArgumentError] if [pin] is not exactly 6 ASCII digits (`0-9`).
  Future<void> setPin(String pin) async {
    if (!_sixDigitPinPattern.hasMatch(pin)) {
      throw ArgumentError.value(
        '<redacted>',
        'pin',
        'PIN must consist of exactly 6 ASCII digits.',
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
  }

  /// Verifies a candidate 6-digit PIN in constant time against the stored digest.
  Future<bool> verifyPin(String pin) async {
    if (!_sixDigitPinPattern.hasMatch(pin)) {
      return false;
    }
    final stored = await _secureStore.read(_pinDigestKey);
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
    return constantTimeEquals(actualHash, expectedHash);
  }

  /// Removes the configured 6-digit PIN digest from secure storage.
  Future<void> clearPin() => _secureStore.delete(_pinDigestKey);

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
      final pinValid = await verifyPin(pin);
      return AppLockAuthResult(
        status: pinValid ? AppLockAuthStatus.authenticatedPin : AppLockAuthStatus.failed,
      );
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
