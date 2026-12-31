import 'dart:typed_data';

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'enums.dart';
import 'reminder_plan.dart';

/// Metadata returned when a receipt image or PDF is imported into the private
/// encrypted attachment vault.
@immutable
final class VaultStoredFile {
  const VaultStoredFile({
    required this.localRelPath,
    required this.sha256Hash,
    required this.fileSizeBytes,
    required this.mimeType,
    this.pageCount = 1,
  });

  final String localRelPath;
  final String sha256Hash;
  final int fileSizeBytes;
  final String mimeType;
  final int pageCount;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VaultStoredFile &&
          other.localRelPath == localRelPath &&
          other.sha256Hash == sha256Hash &&
          other.fileSizeBytes == fileSizeBytes &&
          other.mimeType == mimeType &&
          other.pageCount == pageCount;

  @override
  int get hashCode => Object.hash(localRelPath, sha256Hash, fileSizeBytes, mimeType, pageCount);

  @override
  String toString() =>
      'VaultStoredFile(path: $localRelPath, bytes: $fileSizeBytes, pages: $pageCount)';
}

/// Port interface for private app-sandbox attachment storage (implemented in
/// `lib/core/security/`).
abstract interface class AttachmentVaultPort {
  Future<VaultStoredFile> importFile(
    String sourcePath,
    AttachmentFileType type,
  );

  Future<String> resolveAbsolutePath(String localRelPath);

  Future<Uint8List> readDecryptedBytes(String localRelPath);

  Future<void> deleteFile(String localRelPath);
}

/// Port interface for OS local notification scheduling and reconciliation
/// (implemented in `lib/core/notifications/`).
abstract interface class NotificationSchedulerPort {
  Future<bool> requestPermissions();

  Future<bool> hasExactAlarmPermission();

  Future<void> schedule(
    ScheduledReminderPlan plan,
    String localizedTitle,
    String localizedBody, {
    String? payload,
  });

  Future<void> cancel(int notificationId);

  Future<void> cancelAll();

  Future<void> reconcileAllReminders({
    required LocalWallTime nowLocal,
    required DateTime todayUtc,
  });
}

/// Metadata summary returned by [BackupPort.exportEncryptedBackup].
@immutable
final class BackupExportResult {
  const BackupExportResult({
    required this.outputPath,
    required this.fileSizeBytes,
    required this.attachmentCount,
    required this.exportedAtUtc,
  });

  final String outputPath;
  final int fileSizeBytes;
  final int attachmentCount;
  final DateTime exportedAtUtc;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BackupExportResult &&
          other.outputPath == outputPath &&
          other.fileSizeBytes == fileSizeBytes &&
          other.attachmentCount == attachmentCount &&
          other.exportedAtUtc == exportedAtUtc;

  @override
  int get hashCode => Object.hash(outputPath, fileSizeBytes, attachmentCount, exportedAtUtc);
}

/// Metadata summary returned by [BackupPort.restoreEncryptedBackup].
@immutable
final class BackupRestoreResult {
  const BackupRestoreResult({
    required this.restoredAttachmentCount,
    required this.schemaVersion,
    required this.restoredAtUtc,
  });

  final int restoredAttachmentCount;
  final int schemaVersion;
  final DateTime restoredAtUtc;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BackupRestoreResult &&
          other.restoredAttachmentCount == restoredAttachmentCount &&
          other.schemaVersion == schemaVersion &&
          other.restoredAtUtc == restoredAtUtc;

  @override
  int get hashCode => Object.hash(restoredAttachmentCount, schemaVersion, restoredAtUtc);
}

/// Port interface for passphrase-encrypted local backup export & restore
/// (implemented in `lib/core/security/`).
abstract interface class BackupPort {
  Future<BackupExportResult> exportEncryptedBackup(
    String passphrase,
    String outputPath,
  );

  Future<BackupRestoreResult> restoreEncryptedBackup(
    String passphrase,
    String backupFilePath,
  );
}

/// Riverpod provider for [AttachmentVaultPort]; overridden at app composition
/// root with the concrete `lib/core/security/` implementation.
final attachmentVaultProvider = Provider<AttachmentVaultPort>(
  (ref) => throw UnimplementedError(
    'attachmentVaultProvider must be overridden with a concrete AttachmentVaultPort.',
  ),
);

/// Riverpod provider for [NotificationSchedulerPort]; overridden at app
/// composition root with the concrete `lib/core/notifications/` implementation.
final notificationSchedulerProvider = Provider<NotificationSchedulerPort>(
  (ref) => throw UnimplementedError(
    'notificationSchedulerProvider must be overridden with a concrete NotificationSchedulerPort.',
  ),
);

/// Riverpod provider for [BackupPort]; overridden at app composition root with
/// the concrete `lib/core/security/` implementation.
final backupPortProvider = Provider<BackupPort>(
  (ref) => throw UnimplementedError(
    'backupPortProvider must be overridden with a concrete BackupPort.',
  ),
);
