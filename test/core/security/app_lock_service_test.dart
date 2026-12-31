import 'dart:convert';

import 'package:coinpouch/core/security/app_lock_service.dart';
import 'package:coinpouch/core/security/pbkdf2.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';

final class _InMemorySecureStore implements SecureKeyValueStore {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

final class _FakeBiometricAdapter implements BiometricAuthAdapter {
  _FakeBiometricAdapter();

  bool deviceSupported = true;
  bool canCheck = true;
  List<BiometricType> available = const [BiometricType.fingerprint];
  bool authResult = true;
  Object? throwOnCheck;
  Object? throwOnAuthenticate;
  int authenticateCallCount = 0;

  @override
  Future<bool> isDeviceSupported() async {
    if (throwOnCheck != null) throw throwOnCheck!;
    return deviceSupported;
  }

  @override
  Future<bool> canCheckBiometrics() async {
    if (throwOnCheck != null) throw throwOnCheck!;
    return canCheck;
  }

  @override
  Future<List<BiometricType>> getAvailableBiometrics() async {
    if (throwOnCheck != null) throw throwOnCheck!;
    return available;
  }

  @override
  Future<bool> authenticate({
    required String localizedReason,
    bool biometricOnly = false,
  }) async {
    authenticateCallCount++;
    if (throwOnAuthenticate != null) throw throwOnAuthenticate!;
    return authResult;
  }
}

void main() {
  late _InMemorySecureStore store;
  late _FakeBiometricAdapter biometric;
  late AppLockService service;

  setUp(() {
    store = _InMemorySecureStore();
    biometric = _FakeBiometricAdapter();
    service = AppLockService(
      secureStore: store,
      biometricAdapter: biometric,
      pbkdf2Iterations: 1000,
    );
  });

  group('AppLockService lock preference flag', () {
    test('defaults to disabled and persists enabled state in secure storage', () async {
      expect(await service.isLockEnabled(), isFalse);

      await service.setLockEnabled(true);
      expect(await service.isLockEnabled(), isTrue);

      final reloaded = AppLockService(
        secureStore: store,
        biometricAdapter: biometric,
        pbkdf2Iterations: 1000,
      );
      expect(await reloaded.isLockEnabled(), isTrue);

      await reloaded.setLockEnabled(false);
      expect(await service.isLockEnabled(), isFalse);
    });
  });

  group('AppLockService 6-digit PIN', () {
    test('stores salted PBKDF2-HMAC-SHA256 digest (never plaintext) and verifies PIN', () async {
      expect(await service.hasPin(), isFalse);

      await service.setPin('246810');
      expect(await service.hasPin(), isTrue);

      // Verify raw storage never contains plaintext PIN.
      final storedValues = store.values.values.join('|');
      expect(storedValues, isNot(contains('246810')));

      expect(await service.verifyPin('246810'), isTrue);
      expect(await service.verifyPin('246811'), isFalse);
      expect(await service.verifyPin('000000'), isFalse);
      expect(await service.verifyPin('12345'), isFalse);
      expect(await service.verifyPin('abcdef'), isFalse);

      // Re-setting same PIN must generate a fresh salt and distinct digest.
      final firstDigest = Map<String, String>.from(store.values);
      await service.setPin('246810');
      expect(store.values, isNot(equals(firstDigest)));
      expect(await service.verifyPin('246810'), isTrue);
    });

    test('rejects invalid non-6-digit PINs in setPin', () async {
      for (final invalid in const ['', '12345', '1234567', '12a456', ' 12345']) {
        await expectLater(
          () => service.setPin(invalid),
          throwsA(isA<ArgumentError>()),
          reason: 'Expected ArgumentError for "$invalid"',
        );
      }
      expect(await service.hasPin(), isFalse);
    });

    test('clearPin removes stored PIN digest', () async {
      await service.setPin('135790');
      expect(await service.hasPin(), isTrue);

      await service.clearPin();
      expect(await service.hasPin(), isFalse);
      expect(await service.verifyPin('135790'), isFalse);
    });
  });

  group('AppLockService authenticate & biometric fallback', () {
    test('authenticates via biometrics when supported and successful', () async {
      final ok = await service.authenticate(localizedReason: 'Unlock CoinPouch');

      expect(ok, isTrue);
      expect(biometric.authenticateCallCount, 1);

      final detailed = await service.authenticateWithDetails(
        localizedReason: 'Unlock CoinPouch',
      );
      expect(detailed.isAuthenticated, isTrue);
      expect(detailed.status, AppLockAuthStatus.authenticatedBiometric);
    });

    test(
      'falls back gracefully when device does not support biometrics and unlocks via PIN',
      () async {
        biometric
          ..deviceSupported = false
          ..canCheck = false
          ..available = const [];
        await service.setPin('987654');

        expect(await service.isBiometricAvailable(), isFalse);

        // Without PIN supplied, does not throw and signals PIN fallback is available.
        final withoutPin = await service.authenticateWithDetails(
          localizedReason: 'Unlock CoinPouch',
        );
        expect(withoutPin.isAuthenticated, isFalse);
        expect(withoutPin.status, AppLockAuthStatus.requiresPinFallback);
        expect(biometric.authenticateCallCount, 0);

        // Supplying valid PIN unlocks cleanly.
        final withPin = await service.authenticate(
          localizedReason: 'Unlock CoinPouch',
          pin: '987654',
        );
        expect(withPin, isTrue);

        // Supplying wrong PIN fails cleanly.
        final withWrongPin = await service.authenticate(
          localizedReason: 'Unlock CoinPouch',
          pin: '000000',
        );
        expect(withWrongPin, isFalse);
      },
    );

    test('handles LocalAuthException and PlatformException gracefully without crashing', () async {
      biometric.throwOnAuthenticate = PlatformException(code: 'NotAvailable');
      await service.setPin('112233');

      final res = await service.authenticateWithDetails(
        localizedReason: 'Unlock CoinPouch',
      );
      expect(res.isAuthenticated, isFalse);
      expect(res.status, AppLockAuthStatus.requiresPinFallback);

      biometric.throwOnCheck = MissingPluginException();
      expect(await service.isBiometricAvailable(), isFalse);
      expect(await service.getAvailableBiometrics(), isEmpty);
    });

    test('returns biometricUnavailable when neither biometrics nor PIN is available', () async {
      biometric
        ..deviceSupported = false
        ..canCheck = false
        ..available = const [];

      final res = await service.authenticateWithDetails(
        localizedReason: 'Unlock CoinPouch',
      );
      expect(res.isAuthenticated, isFalse);
      expect(res.status, AppLockAuthStatus.biometricUnavailable);
    });
  });

  group('AppLockService hardening & persistent lockout', () {
    test('defaultPbkdf2Iterations matches OWASP 600000 baseline', () {
      expect(AppLockService.defaultPbkdf2Iterations, 600000);
    });

    test('accepts strong 8..64-char mixed passcodes and rejects whitespace/short values', () async {
      const passcode = 'CoinPouch#2027!';
      await service.setPin(passcode);
      expect(await service.hasPin(), isTrue);
      expect(store.values.values.join('|'), isNot(contains(passcode)));
      expect(await service.verifyPin(passcode), isTrue);
      expect(await service.verifyPin('CoinPouch#2027?'), isFalse);

      for (final invalid in const ['1234567', 'bad pass', 'abc\tdefg', '']) {
        await expectLater(
          () => service.setPin(invalid),
          throwsA(isA<ArgumentError>()),
        );
      }
    });

    test('enforces persistent 5-failure lockout, resets on success, keeps biometrics available', () async {
      var nowUtc = DateTime.utc(2026, 12, 30, 10, 0, 0);
      final lockoutService = AppLockService(
        secureStore: store,
        biometricAdapter: biometric,
        clockUtc: () => nowUtc,
        pbkdf2Iterations: 1000,
      );
      await lockoutService.setPin('246810');

      // Failures 1..4: no lockout yet.
      for (var i = 0; i < 4; i++) {
        final r = await lockoutService.authenticateWithDetails(
          localizedReason: 'Unlock',
          pin: '000000',
        );
        expect(r.status, AppLockAuthStatus.failed);
      }
      expect(await lockoutService.getRemainingLockout(), isNull);

      // Failure #5: 30s persistent lockout.
      final fifth = await lockoutService.authenticateWithDetails(
        localizedReason: 'Unlock',
        pin: '000000',
      );
      expect(fifth.status, AppLockAuthStatus.lockedOut);
      expect(fifth.lockoutRemaining, const Duration(seconds: 30));

      // Fresh service instance backed by same store sees lockout immediately.
      final reloaded = AppLockService(
        secureStore: store,
        biometricAdapter: biometric,
        clockUtc: () => nowUtc,
        pbkdf2Iterations: 1000,
      );
      final duringLockout = await reloaded.authenticateWithDetails(
        localizedReason: 'Unlock',
        pin: '246810',
      );
      expect(duringLockout.status, AppLockAuthStatus.lockedOut);
      expect(await reloaded.verifyPin('246810'), isFalse);

      // Biometric unlock still succeeds during PIN lockout and clears lockout!
      final bioResult = await reloaded.authenticateWithDetails(
        localizedReason: 'Unlock',
      );
      expect(bioResult.status, AppLockAuthStatus.authenticatedBiometric);
      expect(await reloaded.getRemainingLockout(), isNull);
      expect(await reloaded.verifyPin('246810'), isTrue);

      // Trigger lockout again and verify exponential backoff (6 -> 60s).
      for (var i = 0; i < 5; i++) {
        await reloaded.verifyPin('111111');
      }
      expect(await reloaded.getRemainingLockout(), const Duration(seconds: 30));

      nowUtc = nowUtc.add(const Duration(seconds: 31));
      final sixth = await reloaded.authenticateWithDetails(
        localizedReason: 'Unlock',
        pin: '111111',
      );
      expect(sixth.status, AppLockAuthStatus.lockedOut);
      expect(sixth.lockoutRemaining, const Duration(seconds: 60));

      // After waiting out 61s, valid PIN unlocks and resets counter.
      nowUtc = nowUtc.add(const Duration(seconds: 61));
      expect(await reloaded.verifyPin('246810'), isTrue);
      expect(await reloaded.getRemainingLockout(), isNull);
    });
  });

  group('appLockServiceProvider', () {
    test('provides an AppLockService instance', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(appLockServiceProvider), isA<AppLockService>());
    });
  });

  group('PBKDF2-HMAC-SHA256 RFC vectors', () {
    test('matches standard RFC PBKDF2-HMAC-SHA256 test vectors', () {
      final dk1 = pbkdf2HmacSha256(
        password: utf8.encode('password'),
        salt: utf8.encode('salt'),
        iterations: 1,
        keyLength: 32,
      );
      expect(
        bytesToHex(dk1),
        '120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b',
      );

      final dk2 = pbkdf2HmacSha256(
        password: utf8.encode('password'),
        salt: utf8.encode('salt'),
        iterations: 2,
        keyLength: 32,
      );
      expect(
        bytesToHex(dk2),
        'ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43',
      );
    });
  });
}
