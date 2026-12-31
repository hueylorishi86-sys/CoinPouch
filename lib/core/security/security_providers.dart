import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../database/app_database.dart';
import '../domain/ports.dart';
import 'attachment_vault.dart';
import 'encrypted_backup_service.dart';

export 'app_lock_service.dart';
export 'attachment_vault.dart';
export 'encrypted_backup_service.dart';

const String defaultVaultKeyStorageName = 'coinpouch_vault_key_v1';
final RegExp _vaultHexKey256Pattern = RegExp(r'^[0-9a-fA-F]{64}$');

/// Reads or creates the 256-bit AES-GCM attachment vault key in platform
/// secure storage (Android Keystore / iOS Keychain).
Future<String> defaultVaultHexKeyProvider({
  FlutterSecureStorage? storage,
}) async {
  final secureStorage = storage ?? const FlutterSecureStorage();
  final existing = await secureStorage.read(key: defaultVaultKeyStorageName);
  if (existing != null && _vaultHexKey256Pattern.hasMatch(existing)) {
    return existing;
  }
  final generated = generateRandomHexKey256();
  await secureStorage.write(
    key: defaultVaultKeyStorageName,
    value: generated,
  );
  return generated;
}

/// Concrete provider for [AttachmentVaultImpl].
final attachmentVaultImplProvider = Provider<AttachmentVaultImpl>(
  (ref) => AttachmentVaultImpl(
    keyProvider: defaultVaultHexKeyProvider,
  ),
);

/// Concrete provider for [EncryptedBackupService].
final encryptedBackupServiceProvider = Provider<EncryptedBackupService>(
  (ref) => EncryptedBackupService(
    database: ref.watch(appDatabaseProvider),
    attachmentVault: ref.watch(attachmentVaultProvider),
  ),
);

/// Riverpod composition-root overrides wiring [attachmentVaultProvider] and
/// [backupPortProvider] to their concrete `lib/core/security/` implementations.
List<Override> securityProviderOverrides() => <Override>[
  attachmentVaultProvider.overrideWith(
    (ref) => ref.watch(attachmentVaultImplProvider),
  ),
  backupPortProvider.overrideWith(
    (ref) => ref.watch(encryptedBackupServiceProvider),
  ),
];
