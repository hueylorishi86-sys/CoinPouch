import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import '../database/app_database.dart';
import '../domain/ports.dart';
import 'attachment_vault.dart';
import 'encrypted_backup_service.dart';

export 'app_lock_service.dart';
export 'attachment_vault.dart';
export 'encrypted_backup_service.dart';

/// Concrete provider for [AttachmentVaultImpl].
final attachmentVaultImplProvider = Provider<AttachmentVaultImpl>(
  (ref) => AttachmentVaultImpl(),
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
