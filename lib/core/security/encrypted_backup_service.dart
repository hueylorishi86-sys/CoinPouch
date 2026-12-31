import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart' as crypto_pkg;
import 'package:drift/drift.dart' show Value;
import 'package:path/path.dart' as p;

import '../database/app_database.dart';
import '../domain/enums.dart';
import '../domain/exceptions.dart';
import '../domain/ports.dart';
import 'attachment_vault.dart';
import 'pbkdf2.dart';

/// Pure-Dart passphrase-encrypted local backup exporter & restorer implementing
/// [BackupPort].
///
/// Container format (`LGBK` v2, default export):
/// - `[0..3]`   Magic ASCII `'LGBK'`
/// - `[4]`      Format version (`0x02`)
/// - `[5..8]`   PBKDF2-HMAC-SHA256 iteration count (uint32 big-endian)
/// - `[9..24]`  128-bit random salt
/// - `[25..36]` 96-bit random AES-GCM nonce
/// - `[37..N-17]` AES-256-GCM ciphertext of gzip-compressed JSON (AAD = `[0..36]`)
/// - `[N-16..N-1]` 128-bit AES-GCM authentication tag
///
/// Legacy container format (`LGBK` v1, decrypt-only compatibility):
/// - `[0..3]`   Magic ASCII `'LGBK'`
/// - `[4]`      Format version (`0x01`)
/// - `[5..8]`   PBKDF2-HMAC-SHA256 iteration count (uint32 big-endian)
/// - `[9..24]`  128-bit random salt
/// - `[25..40]` 128-bit random nonce
/// - `[41..N-33]` CTR-mode HMAC-SHA256 stream ciphertext of gzip-compressed JSON
/// - `[N-32..N-1]` Encrypt-then-MAC HMAC-SHA256 authentication tag over `[0..N-33]`
///
/// Zero plaintext is ever written to disk; exports write atomically via `.tmp`.
class EncryptedBackupService implements BackupPort {
  EncryptedBackupService({
    required this._database,
    required this._attachmentVault,
    DateTime Function()? clockUtc,
    int pbkdf2Iterations = defaultPbkdf2Iterations,
  }) : _clockUtc = clockUtc ?? (() => DateTime.now().toUtc()),
       _pbkdf2Iterations = pbkdf2Iterations {
    if (pbkdf2Iterations < minPbkdf2Iterations || pbkdf2Iterations > maxPbkdf2Iterations) {
      throw ArgumentError.value(
        pbkdf2Iterations,
        'pbkdf2Iterations',
        'Must be between $minPbkdf2Iterations and $maxPbkdf2Iterations.',
      );
    }
  }

  static const int defaultPbkdf2Iterations = 600000;
  static const int minPbkdf2Iterations = 1000;
  static const int maxPbkdf2Iterations = 2000000;

  static const Set<String> _supportedBackupFormats = <String>{
    'coinpouch_backup_v2',
    'coinpouch_backup_v1',
    'leakguard_backup_v1',
  };

  static const List<int> _magic = <int>[0x4C, 0x47, 0x42, 0x4B]; // 'LGBK'
  static const int _formatVersionV1 = 1;
  static const int _formatVersionV2 = 2;
  static const int _saltLength = 16;

  // v2 AES-256-GCM constants
  static const int _v2NonceLength = 12;
  static const int _v2TagLength = 16;
  static const int _v2HeaderLength = 4 + 1 + 4 + _saltLength + _v2NonceLength; // 37 bytes
  static const int _v2MinArchiveLength = _v2HeaderLength + _v2TagLength; // 53 bytes

  // v1 legacy CTR+HMAC constants
  static const int _v1NonceLength = 16;
  static const int _v1MacLength = 32;
  static const int _v1HeaderLength = 4 + 1 + 4 + _saltLength + _v1NonceLength; // 41 bytes
  static const int _v1MinArchiveLength = _v1HeaderLength + _v1MacLength; // 73 bytes

  static final crypto_pkg.AesGcm _aesGcm = crypto_pkg.AesGcm.with256bits();

  final AppDatabase _database;
  final AttachmentVaultPort _attachmentVault;
  final DateTime Function() _clockUtc;
  final int _pbkdf2Iterations;

  @override
  Future<BackupExportResult> exportEncryptedBackup(
    String passphrase,
    String outputPath,
  ) async {
    _validatePassphrase(passphrase);
    if (outputPath.trim().isEmpty) {
      throw const BackupException('Backup output path must not be empty.');
    }

    final nowUtc = _clockUtc().toUtc();
    final payload = await _buildBackupPayload(nowUtc);
    final plaintextJson = utf8.encode(jsonEncode(payload.json));
    final compressedBytes = Uint8List.fromList(gzip.encode(plaintextJson));
    final encryptedArchive = await _encryptContainerV2(passphrase, compressedBytes);

    final targetFile = File(outputPath);
    final tempFile = File('$outputPath.tmp');
    try {
      if (!targetFile.parent.existsSync()) {
        await targetFile.parent.create(recursive: true);
      }
      await tempFile.writeAsBytes(encryptedArchive, flush: true);
      await tempFile.rename(targetFile.path);
    } on FileSystemException catch (error) {
      await _safeDeleteFile(tempFile);
      throw BackupException('Failed to write encrypted backup file.', cause: error);
    }

    return BackupExportResult(
      outputPath: outputPath,
      fileSizeBytes: encryptedArchive.length,
      attachmentCount: payload.attachmentCount,
      exportedAtUtc: nowUtc,
    );
  }

  @override
  Future<BackupRestoreResult> restoreEncryptedBackup(
    String passphrase,
    String backupFilePath, {
    String? preRestoreSnapshotPath,
  }) async {
    _validatePassphrase(passphrase);
    if (backupFilePath.trim().isEmpty) {
      throw const BackupException('Backup file path must not be empty.');
    }

    final backupFile = File(backupFilePath);
    if (!backupFile.existsSync()) {
      throw BackupException('Backup file does not exist: "$backupFilePath".');
    }

    final Uint8List archiveBytes;
    try {
      archiveBytes = await backupFile.readAsBytes();
    } on FileSystemException catch (error) {
      throw BackupException('Failed to read backup file.', cause: error);
    }

    // Verify header & authentication tag BEFORE modifying DB or vault.
    final compressedPayload = await _decryptAndAuthenticateContainer(passphrase, archiveBytes);

    final Map<String, Object?> root;
    try {
      final jsonBytes = gzip.decode(compressedPayload);
      final decoded = jsonDecode(utf8.decode(jsonBytes));
      if (decoded is! Map<String, Object?>) {
        throw const BackupException('Backup payload root must be a JSON object.');
      }
      root = decoded;
    } on BackupException {
      rethrow;
    } catch (error) {
      throw BackupException('Backup payload is corrupted or unreadable.', cause: error);
    }

    final format = _optionalString(root, 'format');
    if (format != null && !_supportedBackupFormats.contains(format)) {
      throw BackupException('Unsupported backup format identifier: "$format".');
    }

    final schemaVersion = _requireInt(root, 'schemaVersion');
    if (schemaVersion < 1 || schemaVersion > _database.schemaVersion) {
      throw BackupException(
        'Unsupported backup schema version $schemaVersion (app supports <= ${_database.schemaVersion}).',
      );
    }

    final tables = _requireMap(root, 'tables');
    final parsedProjects = _parseProjects(_requireList(tables, 'reimbursement_projects'));
    final parsedExpenses = _parseExpenses(_requireList(tables, 'expense_items'));
    final parsedAttachments = _parseAttachments(_requireList(tables, 'attachment_files'));
    final parsedSubscriptions = _parseSubscriptions(_requireList(tables, 'subscriptions'));
    final parsedReminders = _parseReminders(_requireList(tables, 'reminder_logs'));
    final parsedRates = _parseExchangeRates(_requireList(tables, 'exchange_rates'));
    final parsedLedgerTransactions = _parseLedgerTransactions(
      schemaVersion >= 2
          ? _requireList(tables, 'ledger_transactions')
          : _optionalList(tables, 'ledger_transactions'),
    );
    final parsedMonthlyBudgets = _parseMonthlyBudgets(
      schemaVersion >= 2
          ? _requireList(tables, 'monthly_budgets')
          : _optionalList(tables, 'monthly_budgets'),
    );
    final parsedImportBatches = _parseImportBatches(
      schemaVersion >= 3
          ? _requireList(tables, 'import_batches')
          : _optionalList(tables, 'import_batches'),
    );
    final parsedSavingsJars = _parseSavingsJars(
      schemaVersion >= 4
          ? _requireList(tables, 'savings_jars')
          : _optionalList(tables, 'savings_jars'),
    );
    final parsedSavingsJarEntries = _parseSavingsJarEntries(
      schemaVersion >= 4
          ? _requireList(tables, 'savings_jar_entries')
          : _optionalList(tables, 'savings_jar_entries'),
    );
    final parsedCustomSubCategories = _parseCustomSubCategories(
      schemaVersion >= 5
          ? _requireList(tables, 'custom_sub_categories')
          : _optionalList(tables, 'custom_sub_categories'),
    );
    final parsedSettlementRecords = _parseSettlementRecords(
      schemaVersion >= 5
          ? _requireList(tables, 'settlement_records')
          : _optionalList(tables, 'settlement_records'),
    );
    final parsedSettlementPayments = _parseSettlementPayments(
      schemaVersion >= 6
          ? _requireList(tables, 'settlement_payments')
          : _optionalList(tables, 'settlement_payments'),
    );
    final parsedBlobs = await _parseAndValidateAttachmentBlobs(_requireList(root, 'attachments'));

    // Best-effort pre-restore safety snapshot before mutating DB or vault.
    await _writePreRestoreSnapshotIfNeeded(passphrase, preRestoreSnapshotPath);

    final vault = _attachmentVault;
    Directory? baseDir;
    Directory? stagingDir;
    Directory? liveVaultDir;
    Directory? backupVaultDir;
    if (vault is AttachmentVaultImpl) {
      baseDir = await vault.getVaultBaseDirectory();
      final ts = _clockUtc().toUtc().microsecondsSinceEpoch;
      stagingDir = Directory(p.join(baseDir.path, 'vault_staging_$ts'));
      liveVaultDir = Directory(p.join(baseDir.path, AttachmentVaultImpl.vaultDirName));
      backupVaultDir = Directory(p.join(baseDir.path, 'vault_backup_$ts'));
      try {
        await stagingDir.create(recursive: true);
        for (final blob in parsedBlobs) {
          final normalizedRel = vault.normalizeAndValidateRelativePath(blob.localRelPath);
          final segments = normalizedRel.split('/');
          final stagedPath = p.joinAll([stagingDir.path, ...segments.sublist(1)]);
          final stagedFile = File(stagedPath);
          if (!stagedFile.parent.existsSync()) {
            await stagedFile.parent.create(recursive: true);
          }
          final encryptedBytes = await vault.encryptBytesForRelativePath(normalizedRel, blob.bytes);
          await stagedFile.writeAsBytes(encryptedBytes, flush: true);
        }
      } catch (error) {
        await _safeDeleteDirectory(stagingDir);
        if (error is BackupException) {
          rethrow;
        }
        throw BackupException('Failed to stage restored attachment files.', cause: error);
      }
    }

    // Replace all 14 tables atomically within a single SQLite transaction.
    try {
      await _database.transaction(() async {
        // Delete child tables before parent tables to satisfy FK constraints.
        await _database.delete(_database.settlementPayments).go();
        await _database.delete(_database.settlementRecords).go();
        await _database.delete(_database.customSubCategories).go();
        await _database.delete(_database.savingsJarEntries).go();
        await _database.delete(_database.savingsJars).go();
        await _database.delete(_database.ledgerTransactions).go();
        await _database.delete(_database.importBatches).go();
        await _database.delete(_database.monthlyBudgets).go();
        await _database.delete(_database.reminderLogs).go();
        await _database.delete(_database.attachmentFiles).go();
        await _database.delete(_database.expenseItems).go();
        await _database.delete(_database.reimbursementProjects).go();
        await _database.delete(_database.subscriptions).go();
        await _database.delete(_database.exchangeRates).go();

        // Insert parent tables before child tables.
        for (final row in parsedProjects) {
          await _database.into(_database.reimbursementProjects).insert(row);
        }
        for (final row in parsedExpenses) {
          await _database.into(_database.expenseItems).insert(row);
        }
        for (final row in parsedAttachments) {
          await _database.into(_database.attachmentFiles).insert(row);
        }
        for (final row in parsedSubscriptions) {
          await _database.into(_database.subscriptions).insert(row);
        }
        for (final row in parsedReminders) {
          await _database.into(_database.reminderLogs).insert(row);
        }
        for (final row in parsedRates) {
          await _database.into(_database.exchangeRates).insert(row);
        }
        for (final row in parsedImportBatches) {
          await _database.into(_database.importBatches).insert(row);
        }
        for (final row in parsedLedgerTransactions) {
          await _database.into(_database.ledgerTransactions).insert(row);
        }
        for (final row in parsedMonthlyBudgets) {
          await _database.into(_database.monthlyBudgets).insert(row);
        }
        for (final row in parsedSavingsJars) {
          await _database.into(_database.savingsJars).insert(row);
        }
        for (final row in parsedSavingsJarEntries) {
          await _database.into(_database.savingsJarEntries).insert(row);
        }
        for (final row in parsedCustomSubCategories) {
          await _database.into(_database.customSubCategories).insert(row);
        }
        for (final row in parsedSettlementRecords) {
          await _database.into(_database.settlementRecords).insert(row);
        }
        for (final row in parsedSettlementPayments) {
          await _database.into(_database.settlementPayments).insert(row);
        }

        final fkErrors = await _database.customSelect('PRAGMA foreign_key_check;').get();
        if (fkErrors.isNotEmpty) {
          throw BackupException(
            'Restored database failed foreign key integrity check (${fkErrors.length} errors).',
          );
        }
      });

      final integrityRow = await _database.customSelect('PRAGMA integrity_check;').getSingle();
      if (integrityRow.data.values.first != 'ok') {
        throw BackupException(
          'Restored database failed integrity check: ${integrityRow.data.values.first}.',
        );
      }
    } on BackupException {
      if (stagingDir != null) {
        await _safeDeleteDirectory(stagingDir);
      }
      rethrow;
    } catch (error) {
      if (stagingDir != null) {
        await _safeDeleteDirectory(stagingDir);
      }
      throw BackupException('Failed to restore database tables from backup.', cause: error);
    }

    // Atomically swap staged vault directory into place (or write directly for custom ports).
    if (stagingDir != null && liveVaultDir != null && backupVaultDir != null) {
      var movedLive = false;
      try {
        if (liveVaultDir.existsSync()) {
          await liveVaultDir.rename(backupVaultDir.path);
          movedLive = true;
        }
        await stagingDir.rename(liveVaultDir.path);
      } on FileSystemException catch (error) {
        if (movedLive && !liveVaultDir.existsSync() && backupVaultDir.existsSync()) {
          try {
            await backupVaultDir.rename(liveVaultDir.path);
          } on FileSystemException {
            // Best-effort rollback.
          }
        }
        await _safeDeleteDirectory(stagingDir);
        throw BackupException('Failed to swap restored attachment vault directory.', cause: error);
      }
      if (movedLive) {
        await _safeDeleteDirectory(backupVaultDir);
      }
    } else {
      for (final blob in parsedBlobs) {
        await _writeVaultBlob(blob.localRelPath, blob.bytes);
      }
    }

    return BackupRestoreResult(
      restoredAttachmentCount: parsedBlobs.length,
      schemaVersion: schemaVersion,
      restoredAtUtc: _clockUtc().toUtc(),
    );
  }

  Future<bool> _hasAnyDatabaseRows() async {
    const tables = <String>[
      'reimbursement_projects',
      'expense_items',
      'ledger_transactions',
      'subscriptions',
      'savings_jars',
      'settlement_records',
      'monthly_budgets',
      'custom_sub_categories',
      'exchange_rates',
    ];
    for (final table in tables) {
      final rows = await _database.customSelect('SELECT 1 FROM $table LIMIT 1;').get();
      if (rows.isNotEmpty) {
        return true;
      }
    }
    return false;
  }

  Future<void> _writePreRestoreSnapshotIfNeeded(
    String passphrase,
    String? preRestoreSnapshotPath,
  ) async {
    if (!await _hasAnyDatabaseRows()) {
      return;
    }

    String? targetPath =
        (preRestoreSnapshotPath != null && preRestoreSnapshotPath.trim().isNotEmpty)
            ? preRestoreSnapshotPath.trim()
            : null;
    final isImplicitPath = targetPath == null;
    if (targetPath == null) {
      final vault = _attachmentVault;
      if (vault is AttachmentVaultImpl) {
        try {
          final baseDir = await vault.getVaultBaseDirectory();
          targetPath = p.join(baseDir.path, 'backups', 'pre-restore.lgbk');
        } catch (_) {
          return;
        }
      } else {
        return;
      }
    }

    try {
      await exportEncryptedBackup(passphrase, targetPath);
    } catch (_) {
      if (!isImplicitPath) {
        rethrow;
      }
    }
  }

  void _validatePassphrase(String passphrase) {
    if (passphrase.trim().isEmpty) {
      throw const BackupException('Backup passphrase must not be empty.');
    }
  }

  Future<Uint8List> _encryptContainerV2(String passphrase, Uint8List plaintext) async {
    final salt = generateSecureRandomBytes(_saltLength);
    final nonce = generateSecureRandomBytes(_v2NonceLength);
    final pbkdf2 = crypto_pkg.Pbkdf2(
      macAlgorithm: crypto_pkg.Hmac.sha256(),
      iterations: _pbkdf2Iterations,
      bits: 256,
    );
    final secretKey = await pbkdf2.deriveKeyFromPassword(
      password: passphrase,
      nonce: salt,
    );

    final header = Uint8List(_v2HeaderLength);
    header.setRange(0, 4, _magic);
    header[4] = _formatVersionV2;
    ByteData.sublistView(header, 5, 9).setUint32(0, _pbkdf2Iterations, Endian.big);
    header.setRange(9, 9 + _saltLength, salt);
    header.setRange(9 + _saltLength, _v2HeaderLength, nonce);

    final secretBox = await _aesGcm.encrypt(
      plaintext,
      secretKey: secretKey,
      nonce: nonce,
      aad: header,
    );

    final output = Uint8List(_v2HeaderLength + secretBox.cipherText.length + _v2TagLength);
    output.setRange(0, _v2HeaderLength, header);
    output.setRange(
      _v2HeaderLength,
      _v2HeaderLength + secretBox.cipherText.length,
      secretBox.cipherText,
    );
    output.setRange(
      _v2HeaderLength + secretBox.cipherText.length,
      output.length,
      secretBox.mac.bytes,
    );
    return output;
  }

  Future<Uint8List> _decryptAndAuthenticateContainer(
    String passphrase,
    Uint8List archiveBytes,
  ) async {
    if (archiveBytes.length < _v2MinArchiveLength) {
      throw const BackupException('Backup archive is truncated or invalid.');
    }

    for (var i = 0; i < _magic.length; i++) {
      if (archiveBytes[i] != _magic[i]) {
        throw const BackupException('Invalid backup archive magic header.');
      }
    }

    final version = archiveBytes[4];
    if (version == _formatVersionV2) {
      return _decryptContainerV2(passphrase, archiveBytes);
    }
    if (version == _formatVersionV1) {
      return _decryptContainerV1(passphrase, archiveBytes);
    }
    throw BackupException('Unsupported encrypted backup format version: $version.');
  }

  Future<Uint8List> _decryptContainerV2(String passphrase, Uint8List archiveBytes) async {
    if (archiveBytes.length < _v2MinArchiveLength) {
      throw const BackupException('Backup archive is truncated or invalid.');
    }

    final iterations = ByteData.sublistView(archiveBytes, 5, 9).getUint32(0, Endian.big);
    if (iterations < minPbkdf2Iterations || iterations > maxPbkdf2Iterations) {
      throw BackupException('Unsupported PBKDF2 iteration count in backup header: $iterations.');
    }

    final header = Uint8List.sublistView(archiveBytes, 0, _v2HeaderLength);
    final salt = Uint8List.sublistView(archiveBytes, 9, 9 + _saltLength);
    final nonce = Uint8List.sublistView(archiveBytes, 9 + _saltLength, _v2HeaderLength);
    final tagStart = archiveBytes.length - _v2TagLength;
    final cipherText = Uint8List.sublistView(archiveBytes, _v2HeaderLength, tagStart);
    final macBytes = Uint8List.sublistView(archiveBytes, tagStart, archiveBytes.length);

    final pbkdf2 = crypto_pkg.Pbkdf2(
      macAlgorithm: crypto_pkg.Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    );
    final secretKey = await pbkdf2.deriveKeyFromPassword(
      password: passphrase,
      nonce: salt,
    );

    try {
      final plaintext = await _aesGcm.decrypt(
        crypto_pkg.SecretBox(
          cipherText,
          nonce: nonce,
          mac: crypto_pkg.Mac(macBytes),
        ),
        secretKey: secretKey,
        aad: header,
      );
      return Uint8List.fromList(plaintext);
    } on crypto_pkg.SecretBoxAuthenticationError {
      throw const BackupException('Invalid backup passphrase or tampered backup archive.');
    } catch (error) {
      throw BackupException('Invalid backup passphrase or tampered backup archive.', cause: error);
    }
  }

  Uint8List _decryptContainerV1(String passphrase, Uint8List archiveBytes) {
    if (archiveBytes.length < _v1MinArchiveLength) {
      throw const BackupException('Backup archive is truncated or invalid.');
    }

    final iterations = ByteData.sublistView(archiveBytes, 5, 9).getUint32(0, Endian.big);
    if (iterations < minPbkdf2Iterations || iterations > maxPbkdf2Iterations) {
      throw BackupException('Unsupported PBKDF2 iteration count in backup header: $iterations.');
    }

    final salt = archiveBytes.sublist(9, 9 + _saltLength);
    final nonce = archiveBytes.sublist(9 + _saltLength, _v1HeaderLength);
    final authenticatedLen = archiveBytes.length - _v1MacLength;
    final storedTag = archiveBytes.sublist(authenticatedLen);

    final derived = pbkdf2HmacSha256(
      password: utf8.encode(passphrase),
      salt: salt,
      iterations: iterations,
      keyLength: 64,
    );
    final encKey = derived.sublist(0, 32);
    final macKey = derived.sublist(32, 64);

    final expectedTag = Hmac(
      sha256,
      macKey,
    ).convert(Uint8List.sublistView(archiveBytes, 0, authenticatedLen)).bytes;

    if (!constantTimeEquals(expectedTag, storedTag)) {
      throw const BackupException('Invalid backup passphrase or tampered backup archive.');
    }

    final ciphertext = Uint8List.sublistView(archiveBytes, _v1HeaderLength, authenticatedLen);
    return ctrHmacSha256Transform(
      encKey: encKey,
      nonce: nonce,
      input: ciphertext,
    );
  }

  Future<({Map<String, Object?> json, int attachmentCount})> _buildBackupPayload(
    DateTime exportedAtUtc,
  ) async {
    final projects = await _database.select(_database.reimbursementProjects).get();
    final expenses = await _database.select(_database.expenseItems).get();
    final attachments = await _database.select(_database.attachmentFiles).get();
    final subscriptions = await _database.select(_database.subscriptions).get();
    final reminders = await _database.select(_database.reminderLogs).get();
    final exchangeRates = await _database.select(_database.exchangeRates).get();
    final importBatches = await _database.select(_database.importBatches).get();
    final ledgerTransactions = await _database.select(_database.ledgerTransactions).get();
    final monthlyBudgets = await _database.select(_database.monthlyBudgets).get();
    final savingsJars = await _database.select(_database.savingsJars).get();
    final savingsJarEntries = await _database.select(_database.savingsJarEntries).get();
    final customSubCategories = await _database.select(_database.customSubCategories).get();
    final settlementRecords = await _database.select(_database.settlementRecords).get();
    final settlementPayments = await _database.select(_database.settlementPayments).get();

    final relPaths = <String>{
      for (final row in attachments) row.localRelPath,
    };
    final vault = _attachmentVault;
    if (vault is AttachmentVaultImpl) {
      relPaths.addAll(await vault.listRelativePaths());
    }

    final sortedRelPaths = relPaths.toList()..sort();
    final exportedBlobs = <Map<String, Object?>>[];
    for (final relPath in sortedRelPaths) {
      final Uint8List bytes;
      try {
        bytes = await _attachmentVault.readDecryptedBytes(relPath);
      } on VaultStorageException {
        continue;
      }
      exportedBlobs.add(<String, Object?>{
        'localRelPath': relPath,
        'sha256': sha256.convert(bytes).toString(),
        'dataBase64': base64Encode(bytes),
      });
    }

    final payload = <String, Object?>{
      'format': 'coinpouch_backup_v2',
      'schemaVersion': _database.schemaVersion,
      'exportedAtUtcMs': exportedAtUtc.millisecondsSinceEpoch,
      'tables': <String, Object?>{
        'reimbursement_projects': projects
            .map(
              (r) => <String, Object?>{
                'id': r.id,
                'title': r.title,
                'status': r.status.dbValue,
                'baseCurrency': r.baseCurrency,
                'budgetMinor': r.budgetMinor,
                'deadlineAt': r.deadlineAt,
                'submittedAt': r.submittedAt,
                'reimbursedAt': r.reimbursedAt,
                'deadlineRemindDays': r.deadlineRemindDays,
                'unpaidFollowUpDays': r.unpaidFollowUpDays,
                'notes': r.notes,
                'createdAt': r.createdAt,
                'updatedAt': r.updatedAt,
              },
            )
            .toList(growable: false),
        'expense_items': expenses
            .map(
              (r) => <String, Object?>{
                'id': r.id,
                'projectId': r.projectId,
                'amountMinor': r.amountMinor,
                'currency': r.currency,
                'exchangeRateMicros': r.exchangeRateMicros,
                'convertedAmountMinor': r.convertedAmountMinor,
                'incurredAt': r.incurredAt,
                'merchant': r.merchant,
                'merchantNormalized': r.merchantNormalized,
                'category': r.category.dbValue,
                'invoiceNumber': r.invoiceNumber,
                'invoiceCode': r.invoiceCode,
                'invoiceNumberNormalized': r.invoiceNumberNormalized,
                'ocrRawText': r.ocrRawText,
                'ocrVerified': r.ocrVerified,
                'duplicateWarningDismissed': r.duplicateWarningDismissed,
                'notes': r.notes,
                'createdAt': r.createdAt,
                'updatedAt': r.updatedAt,
              },
            )
            .toList(growable: false),
        'attachment_files': attachments
            .map(
              (r) => <String, Object?>{
                'id': r.id,
                'expenseId': r.expenseId,
                'fileType': r.fileType.dbValue,
                'mimeType': r.mimeType,
                'localRelPath': r.localRelPath,
                'originalFilename': r.originalFilename,
                'sha256Hash': r.sha256Hash,
                'fileSizeBytes': r.fileSizeBytes,
                'pageCount': r.pageCount,
                'sortOrder': r.sortOrder,
                'createdAt': r.createdAt,
              },
            )
            .toList(growable: false),
        'subscriptions': subscriptions
            .map(
              (r) => <String, Object?>{
                'id': r.id,
                'name': r.name,
                'templateKey': r.templateKey,
                'providerChannel': r.providerChannel.dbValue,
                'category': r.category.dbValue,
                'amountMinor': r.amountMinor,
                'currency': r.currency,
                'billingCycle': r.billingCycle.dbValue,
                'customCycleDays': r.customCycleDays,
                'anchorDayOfMonth': r.anchorDayOfMonth,
                'nextBillingAt': r.nextBillingAt,
                'isTrial': r.isTrial,
                'trialEndsAt': r.trialEndsAt,
                'status': r.status.dbValue,
                'remindDays': r.remindDaysJson,
                'reminderHour': r.reminderHour,
                'reminderMinute': r.reminderMinute,
                'cancelGuideNote': r.cancelGuideNote,
                'notes': r.notes,
                'createdAt': r.createdAt,
                'updatedAt': r.updatedAt,
              },
            )
            .toList(growable: false),
        'reminder_logs': reminders
            .map(
              (r) => <String, Object?>{
                'id': r.id,
                'notificationId': r.notificationId,
                'targetType': r.targetType.dbValue,
                'targetId': r.targetId,
                'reminderKind': r.reminderKind.dbValue,
                'offsetDays': r.offsetDays,
                'cycleAnchorAt': r.cycleAnchorAt,
                'scheduledAt': r.scheduledAt,
                'triggeredAt': r.triggeredAt,
                'status': r.status.dbValue,
                'createdAt': r.createdAt,
              },
            )
            .toList(growable: false),
        'exchange_rates': exchangeRates
            .map(
              (r) => <String, Object?>{
                'fromCurrency': r.fromCurrency,
                'toCurrency': r.toCurrency,
                'rateMicros': r.rateMicros,
                'isUserOverride': r.isUserOverride,
                'updatedAt': r.updatedAt,
              },
            )
            .toList(growable: false),
        'import_batches': importBatches
            .map(
              (r) => <String, Object?>{
                'id': r.id,
                'source': r.source.dbValue,
                'filename': r.filename,
                'importedCount': r.importedCount,
                'skippedCount': r.skippedCount,
                'duplicateCount': r.duplicateCount,
                'createdAt': r.createdAt,
              },
            )
            .toList(growable: false),
        'ledger_transactions': ledgerTransactions
            .map(
              (r) => <String, Object?>{
                'id': r.id,
                'type': r.type.dbValue,
                'category': r.category.dbValue,
                'subCategory': r.subCategory,
                'amountMinor': r.amountMinor,
                'currency': r.currency,
                'baseCurrency': r.baseCurrency,
                'exchangeRateMicros': r.exchangeRateMicros,
                'convertedAmountMinor': r.convertedAmountMinor,
                'account': r.account.dbValue,
                'occurredAt': r.occurredAt,
                'merchant': r.merchant,
                'notes': r.notes,
                'isReimbursable': r.isReimbursable,
                'linkedExpenseId': r.linkedExpenseId,
                'linkedSubscriptionId': r.linkedSubscriptionId,
                'subscriptionCycleDateUtc': r.subscriptionCycleDateUtc,
                'importSource': r.importSource?.dbValue,
                'externalTxId': r.externalTxId,
                'importBatchId': r.importBatchId,
                'importFingerprint': r.importFingerprint,
                'createdAt': r.createdAt,
                'updatedAt': r.updatedAt,
              },
            )
            .toList(growable: false),
        'monthly_budgets': monthlyBudgets
            .map(
              (r) => <String, Object?>{
                'yearMonth': r.yearMonth,
                'category': r.category,
                'currency': r.currency,
                'budgetMinor': r.budgetMinor,
                'excludeReimbursable': r.excludeReimbursable,
                'createdAt': r.createdAt,
                'updatedAt': r.updatedAt,
              },
            )
            .toList(growable: false),
        'savings_jars': savingsJars
            .map(
              (r) => <String, Object?>{
                'id': r.id,
                'name': r.name,
                'iconKey': r.iconKey,
                'colorKey': r.colorKey,
                'targetAmountMinor': r.targetAmountMinor,
                'currency': r.currency,
                'archived': r.archived,
                'sortOrder': r.sortOrder,
                'createdAt': r.createdAt,
                'updatedAt': r.updatedAt,
              },
            )
            .toList(growable: false),
        'savings_jar_entries': savingsJarEntries
            .map(
              (r) => <String, Object?>{
                'id': r.id,
                'jarId': r.jarId,
                'kind': r.kind,
                'amountMinor': r.amountMinor,
                'currency': r.currency,
                'occurredAt': r.occurredAt,
                'title': r.title,
                'notes': r.notes,
                'linkedLedgerTxId': r.linkedLedgerTxId,
                'importBatchId': r.importBatchId,
                'externalTxId': r.externalTxId,
                'importFingerprint': r.importFingerprint,
                'createdAt': r.createdAt,
              },
            )
            .toList(growable: false),
        'custom_sub_categories': customSubCategories
            .map(
              (r) => <String, Object?>{
                'id': r.id,
                'category': r.category.dbValue,
                'name': r.name,
                'sortOrder': r.sortOrder,
                'createdAt': r.createdAt,
              },
            )
            .toList(growable: false),
        'settlement_records': settlementRecords
            .map(
              (r) => <String, Object?>{
                'id': r.id,
                'kind': r.kind.dbValue,
                'status': r.status.dbValue,
                'title': r.title,
                'counterparty': r.counterparty,
                'amountMinor': r.amountMinor,
                'settledAmountMinor': r.settledAmountMinor,
                'currency': r.currency,
                'occurredAt': r.occurredAt,
                'dueAt': r.dueAt,
                'settledAt': r.settledAt,
                'notes': r.notes,
                'linkedProjectId': r.linkedProjectId,
                'createdAt': r.createdAt,
                'updatedAt': r.updatedAt,
              },
            )
            .toList(growable: false),
        'settlement_payments': settlementPayments
            .map(
              (r) => <String, Object?>{
                'id': r.id,
                'settlementId': r.settlementId,
                'amountMinor': r.amountMinor,
                'occurredAt': r.occurredAt,
                'notes': r.notes,
                'createdAt': r.createdAt,
              },
            )
            .toList(growable: false),
      },
      'attachments': exportedBlobs,
    };

    return (json: payload, attachmentCount: exportedBlobs.length);
  }

  List<ReimbursementProjectsCompanion> _parseProjects(List<Object?> rawRows) {
    return rawRows
        .map((entry) {
          final m = _asMap(entry, 'reimbursement_projects[]');
          return ReimbursementProjectsCompanion.insert(
            id: _requireString(m, 'id'),
            title: _requireString(m, 'title'),
            status: Value(ProjectStatus.fromDbValue(_requireString(m, 'status'))),
            baseCurrency: _requireString(m, 'baseCurrency'),
            budgetMinor: Value(_optionalInt(m, 'budgetMinor')),
            deadlineAt: Value(_optionalInt(m, 'deadlineAt')),
            submittedAt: Value(_optionalInt(m, 'submittedAt')),
            reimbursedAt: Value(_optionalInt(m, 'reimbursedAt')),
            deadlineRemindDays: Value(_requireInt(m, 'deadlineRemindDays')),
            unpaidFollowUpDays: Value(_requireInt(m, 'unpaidFollowUpDays')),
            notes: Value(_requireString(m, 'notes')),
            createdAt: _requireInt(m, 'createdAt'),
            updatedAt: _requireInt(m, 'updatedAt'),
          );
        })
        .toList(growable: false);
  }

  List<ExpenseItemsCompanion> _parseExpenses(List<Object?> rawRows) {
    return rawRows
        .map((entry) {
          final m = _asMap(entry, 'expense_items[]');
          return ExpenseItemsCompanion.insert(
            id: _requireString(m, 'id'),
            projectId: _requireString(m, 'projectId'),
            amountMinor: _requireInt(m, 'amountMinor'),
            currency: _requireString(m, 'currency'),
            exchangeRateMicros: Value(_requireInt(m, 'exchangeRateMicros')),
            convertedAmountMinor: _requireInt(m, 'convertedAmountMinor'),
            incurredAt: _requireInt(m, 'incurredAt'),
            merchant: Value(_requireString(m, 'merchant')),
            merchantNormalized: Value(_requireString(m, 'merchantNormalized')),
            category: Value(ExpenseCategory.fromDbValue(_requireString(m, 'category'))),
            invoiceNumber: Value(_optionalString(m, 'invoiceNumber')),
            invoiceCode: Value(_optionalString(m, 'invoiceCode')),
            invoiceNumberNormalized: Value(_optionalString(m, 'invoiceNumberNormalized')),
            ocrRawText: Value(_optionalString(m, 'ocrRawText')),
            ocrVerified: Value(_requireBool(m, 'ocrVerified')),
            duplicateWarningDismissed: Value(_requireBool(m, 'duplicateWarningDismissed')),
            notes: Value(_requireString(m, 'notes')),
            createdAt: _requireInt(m, 'createdAt'),
            updatedAt: _requireInt(m, 'updatedAt'),
          );
        })
        .toList(growable: false);
  }

  List<AttachmentFilesCompanion> _parseAttachments(List<Object?> rawRows) {
    return rawRows
        .map((entry) {
          final m = _asMap(entry, 'attachment_files[]');
          return AttachmentFilesCompanion.insert(
            id: _requireString(m, 'id'),
            expenseId: _requireString(m, 'expenseId'),
            fileType: AttachmentFileType.fromDbValue(_requireString(m, 'fileType')),
            mimeType: _requireString(m, 'mimeType'),
            localRelPath: _requireString(m, 'localRelPath'),
            originalFilename: Value(_requireString(m, 'originalFilename')),
            sha256Hash: _requireString(m, 'sha256Hash'),
            fileSizeBytes: _requireInt(m, 'fileSizeBytes'),
            pageCount: Value(_requireInt(m, 'pageCount')),
            sortOrder: Value(_requireInt(m, 'sortOrder')),
            createdAt: _requireInt(m, 'createdAt'),
          );
        })
        .toList(growable: false);
  }

  List<SubscriptionsCompanion> _parseSubscriptions(List<Object?> rawRows) {
    return rawRows
        .map((entry) {
          final m = _asMap(entry, 'subscriptions[]');
          final remindDaysRaw = _requireList(m, 'remindDays');
          final remindDays = remindDaysRaw
              .map((item) {
                if (item is! int) {
                  throw const BackupException(
                    'Expected integer element in subscriptions.remindDays.',
                  );
                }
                return item;
              })
              .toList(growable: false);

          return SubscriptionsCompanion.insert(
            id: _requireString(m, 'id'),
            name: _requireString(m, 'name'),
            templateKey: Value(_optionalString(m, 'templateKey')),
            providerChannel: Value(
              BillingChannel.fromDbValue(_requireString(m, 'providerChannel')),
            ),
            category: Value(SubscriptionCategory.fromDbValue(_requireString(m, 'category'))),
            amountMinor: _requireInt(m, 'amountMinor'),
            currency: _requireString(m, 'currency'),
            billingCycle: BillingCycle.fromDbValue(_requireString(m, 'billingCycle')),
            customCycleDays: Value(_optionalInt(m, 'customCycleDays')),
            anchorDayOfMonth: _requireInt(m, 'anchorDayOfMonth'),
            nextBillingAt: _requireInt(m, 'nextBillingAt'),
            isTrial: Value(_requireBool(m, 'isTrial')),
            trialEndsAt: Value(_optionalInt(m, 'trialEndsAt')),
            status: Value(SubscriptionStatus.fromDbValue(_requireString(m, 'status'))),
            remindDaysJson: Value(remindDays),
            reminderHour: Value(_requireInt(m, 'reminderHour')),
            reminderMinute: Value(_requireInt(m, 'reminderMinute')),
            cancelGuideNote: Value(_requireString(m, 'cancelGuideNote')),
            notes: Value(_requireString(m, 'notes')),
            createdAt: _requireInt(m, 'createdAt'),
            updatedAt: _requireInt(m, 'updatedAt'),
          );
        })
        .toList(growable: false);
  }

  List<ReminderLogsCompanion> _parseReminders(List<Object?> rawRows) {
    return rawRows
        .map((entry) {
          final m = _asMap(entry, 'reminder_logs[]');
          return ReminderLogsCompanion.insert(
            id: _requireString(m, 'id'),
            notificationId: _requireInt(m, 'notificationId'),
            targetType: ReminderTargetType.fromDbValue(_requireString(m, 'targetType')),
            targetId: _requireString(m, 'targetId'),
            reminderKind: ReminderKind.fromDbValue(_requireString(m, 'reminderKind')),
            offsetDays: _requireInt(m, 'offsetDays'),
            cycleAnchorAt: _requireInt(m, 'cycleAnchorAt'),
            scheduledAt: _requireInt(m, 'scheduledAt'),
            triggeredAt: Value(_optionalInt(m, 'triggeredAt')),
            status: Value(ReminderLogStatus.fromDbValue(_requireString(m, 'status'))),
            createdAt: _requireInt(m, 'createdAt'),
          );
        })
        .toList(growable: false);
  }

  List<ExchangeRatesCompanion> _parseExchangeRates(List<Object?> rawRows) {
    return rawRows
        .map((entry) {
          final m = _asMap(entry, 'exchange_rates[]');
          return ExchangeRatesCompanion.insert(
            fromCurrency: _requireString(m, 'fromCurrency'),
            toCurrency: _requireString(m, 'toCurrency'),
            rateMicros: _requireInt(m, 'rateMicros'),
            isUserOverride: Value(_requireBool(m, 'isUserOverride')),
            updatedAt: _requireInt(m, 'updatedAt'),
          );
        })
        .toList(growable: false);
  }

  List<ImportBatchesCompanion> _parseImportBatches(List<Object?> rawRows) {
    return rawRows
        .map((entry) {
          final m = _asMap(entry, 'import_batches[]');
          try {
            return ImportBatchesCompanion.insert(
              id: _requireString(m, 'id'),
              source: LedgerImportSource.fromDbValue(_requireString(m, 'source')),
              filename: _requireString(m, 'filename'),
              importedCount: _requireInt(m, 'importedCount'),
              skippedCount: Value(_requireInt(m, 'skippedCount')),
              duplicateCount: Value(_requireInt(m, 'duplicateCount')),
              createdAt: _requireInt(m, 'createdAt'),
            );
          } on ArgumentError catch (error) {
            throw BackupException('Invalid enum value in import_batches[].', cause: error);
          }
        })
        .toList(growable: false);
  }

  List<LedgerTransactionsCompanion> _parseLedgerTransactions(List<Object?> rawRows) {
    return rawRows
        .map((entry) {
          final m = _asMap(entry, 'ledger_transactions[]');
          try {
            final rawImportSource = _optionalString(m, 'importSource');
            final parsedImportSource = rawImportSource == null
                ? null
                : LedgerImportSource.fromDbValue(rawImportSource);
            return LedgerTransactionsCompanion.insert(
              id: _requireString(m, 'id'),
              type: LedgerTransactionType.fromDbValue(_requireString(m, 'type')),
              category: LedgerCategory.fromDbValue(_requireString(m, 'category')),
              subCategory: Value(_optionalString(m, 'subCategory') ?? ''),
              amountMinor: _requireInt(m, 'amountMinor'),
              currency: _requireString(m, 'currency'),
              baseCurrency: _requireString(m, 'baseCurrency'),
              exchangeRateMicros: Value(_requireInt(m, 'exchangeRateMicros')),
              convertedAmountMinor: _requireInt(m, 'convertedAmountMinor'),
              account: Value(PaymentAccount.fromDbValue(_requireString(m, 'account'))),
              occurredAt: _requireInt(m, 'occurredAt'),
              merchant: Value(_requireString(m, 'merchant')),
              notes: Value(_requireString(m, 'notes')),
              isReimbursable: Value(_requireBool(m, 'isReimbursable')),
              linkedExpenseId: Value(_optionalString(m, 'linkedExpenseId')),
              linkedSubscriptionId: Value(_optionalString(m, 'linkedSubscriptionId')),
              subscriptionCycleDateUtc: Value(_optionalInt(m, 'subscriptionCycleDateUtc')),
              importSource: Value(parsedImportSource),
              externalTxId: Value(_optionalString(m, 'externalTxId')),
              importBatchId: Value(_optionalString(m, 'importBatchId')),
              importFingerprint: Value(_optionalString(m, 'importFingerprint')),
              createdAt: _requireInt(m, 'createdAt'),
              updatedAt: _requireInt(m, 'updatedAt'),
            );
          } on ArgumentError catch (error) {
            throw BackupException('Invalid enum value in ledger_transactions[].', cause: error);
          }
        })
        .toList(growable: false);
  }

  List<MonthlyBudgetsCompanion> _parseMonthlyBudgets(List<Object?> rawRows) {
    return rawRows
        .map((entry) {
          final m = _asMap(entry, 'monthly_budgets[]');
          return MonthlyBudgetsCompanion.insert(
            yearMonth: _requireString(m, 'yearMonth'),
            category: Value(_requireString(m, 'category')),
            currency: _requireString(m, 'currency'),
            budgetMinor: _requireInt(m, 'budgetMinor'),
            excludeReimbursable: Value(_requireBool(m, 'excludeReimbursable')),
            createdAt: _requireInt(m, 'createdAt'),
            updatedAt: _requireInt(m, 'updatedAt'),
          );
        })
        .toList(growable: false);
  }

  List<SavingsJarsCompanion> _parseSavingsJars(List<Object?> rawRows) {
    return rawRows
        .map((entry) {
          final m = _asMap(entry, 'savings_jars[]');
          return SavingsJarsCompanion.insert(
            id: _requireString(m, 'id'),
            name: _requireString(m, 'name'),
            iconKey: Value(_requireString(m, 'iconKey')),
            colorKey: Value(_requireString(m, 'colorKey')),
            targetAmountMinor: Value(_optionalInt(m, 'targetAmountMinor')),
            currency: Value(_requireString(m, 'currency')),
            archived: Value(_requireBool(m, 'archived')),
            sortOrder: Value(_requireInt(m, 'sortOrder')),
            createdAt: _requireInt(m, 'createdAt'),
            updatedAt: _requireInt(m, 'updatedAt'),
          );
        })
        .toList(growable: false);
  }

  List<SavingsJarEntriesCompanion> _parseSavingsJarEntries(List<Object?> rawRows) {
    return rawRows
        .map((entry) {
          final m = _asMap(entry, 'savings_jar_entries[]');
          final kind = _requireString(m, 'kind');
          if (kind != 'deposit' && kind != 'withdraw' && kind != 'spend') {
            throw BackupException('Invalid kind "$kind" in savings_jar_entries[].');
          }
          return SavingsJarEntriesCompanion.insert(
            id: _requireString(m, 'id'),
            jarId: _requireString(m, 'jarId'),
            kind: kind,
            amountMinor: _requireInt(m, 'amountMinor'),
            currency: _requireString(m, 'currency'),
            occurredAt: _requireInt(m, 'occurredAt'),
            title: Value(_requireString(m, 'title')),
            notes: Value(_requireString(m, 'notes')),
            linkedLedgerTxId: Value(_optionalString(m, 'linkedLedgerTxId')),
            importBatchId: Value(_optionalString(m, 'importBatchId')),
            externalTxId: Value(_optionalString(m, 'externalTxId')),
            importFingerprint: Value(_optionalString(m, 'importFingerprint')),
            createdAt: _requireInt(m, 'createdAt'),
          );
        })
        .toList(growable: false);
  }

  List<CustomSubCategoriesCompanion> _parseCustomSubCategories(List<Object?> rawRows) {
    return rawRows
        .map((entry) {
          final m = _asMap(entry, 'custom_sub_categories[]');
          try {
            return CustomSubCategoriesCompanion.insert(
              id: _requireString(m, 'id'),
              category: LedgerCategory.fromDbValue(_requireString(m, 'category')),
              name: _requireString(m, 'name'),
              sortOrder: Value(_requireInt(m, 'sortOrder')),
              createdAt: _requireInt(m, 'createdAt'),
            );
          } on ArgumentError catch (error) {
            throw BackupException('Invalid enum value in custom_sub_categories[].', cause: error);
          }
        })
        .toList(growable: false);
  }

  List<SettlementRecordsCompanion> _parseSettlementRecords(List<Object?> rawRows) {
    return rawRows
        .map((entry) {
          final m = _asMap(entry, 'settlement_records[]');
          try {
            final status = SettlementStatus.fromDbValue(_requireString(m, 'status'));
            final amountMinor = _requireInt(m, 'amountMinor');
            final settledAmountMinor = _optionalInt(m, 'settledAmountMinor') ??
                (status == SettlementStatus.settled ? amountMinor : 0);
            return SettlementRecordsCompanion.insert(
              id: _requireString(m, 'id'),
              kind: SettlementKind.fromDbValue(_requireString(m, 'kind')),
              status: Value(status),
              title: _requireString(m, 'title'),
              counterparty: Value(_requireString(m, 'counterparty')),
              amountMinor: amountMinor,
              settledAmountMinor: Value(settledAmountMinor),
              currency: _requireString(m, 'currency'),
              occurredAt: _requireInt(m, 'occurredAt'),
              dueAt: Value(_optionalInt(m, 'dueAt')),
              settledAt: Value(_optionalInt(m, 'settledAt')),
              notes: Value(_requireString(m, 'notes')),
              linkedProjectId: Value(_optionalString(m, 'linkedProjectId')),
              createdAt: _requireInt(m, 'createdAt'),
              updatedAt: _requireInt(m, 'updatedAt'),
            );
          } on ArgumentError catch (error) {
            throw BackupException('Invalid enum value in settlement_records[].', cause: error);
          }
        })
        .toList(growable: false);
  }

  List<SettlementPaymentsCompanion> _parseSettlementPayments(List<Object?> rawRows) {
    return rawRows
        .map((entry) {
          final m = _asMap(entry, 'settlement_payments[]');
          return SettlementPaymentsCompanion.insert(
            id: _requireString(m, 'id'),
            settlementId: _requireString(m, 'settlementId'),
            amountMinor: _requireInt(m, 'amountMinor'),
            occurredAt: _requireInt(m, 'occurredAt'),
            notes: Value(_requireString(m, 'notes')),
            createdAt: _requireInt(m, 'createdAt'),
          );
        })
        .toList(growable: false);
  }

  Future<List<({String localRelPath, Uint8List bytes})>> _parseAndValidateAttachmentBlobs(
    List<Object?> rawBlobs,
  ) async {
    final result = <({String localRelPath, Uint8List bytes})>[];
    for (final entry in rawBlobs) {
      final m = _asMap(entry, 'attachments[]');
      final relPath = _requireString(m, 'localRelPath');
      final expectedHash = _optionalString(m, 'sha256');
      final dataBase64 = _requireString(m, 'dataBase64');

      // Validate path strictly against vault traversal rules before mutating state.
      try {
        await _attachmentVault.resolveAbsolutePath(relPath);
      } on VaultStorageException catch (error) {
        throw BackupException('Backup contains unsafe attachment path: "$relPath".', cause: error);
      }

      final Uint8List bytes;
      try {
        bytes = Uint8List.fromList(base64Decode(dataBase64));
      } on FormatException catch (error) {
        throw BackupException('Backup attachment base64 data is malformed.', cause: error);
      }

      if (expectedHash != null && sha256.convert(bytes).toString() != expectedHash) {
        throw BackupException('Attachment checksum mismatch during restore for "$relPath".');
      }

      result.add((localRelPath: relPath, bytes: bytes));
    }
    return result;
  }

  Future<void> _writeVaultBlob(String localRelPath, Uint8List bytes) async {
    final vault = _attachmentVault;
    if (vault is AttachmentVaultImpl) {
      await vault.writeBytesAtRelativePath(localRelPath, bytes);
      return;
    }
    final absPath = await vault.resolveAbsolutePath(localRelPath);
    final target = File(absPath);
    final temp = File('$absPath.tmp');
    try {
      if (!target.parent.existsSync()) {
        await target.parent.create(recursive: true);
      }
      await temp.writeAsBytes(bytes, flush: true);
      await temp.rename(target.path);
    } on FileSystemException catch (error) {
      await _safeDeleteFile(temp);
      throw BackupException('Failed to write restored attachment "$localRelPath".', cause: error);
    }
  }

  Future<void> _safeDeleteFile(File file) async {
    if (!file.existsSync()) {
      return;
    }
    try {
      await file.delete();
    } on FileSystemException {
      // Best-effort cleanup.
    }
  }

  Future<void> _safeDeleteDirectory(Directory dir) async {
    if (!dir.existsSync()) {
      return;
    }
    try {
      await dir.delete(recursive: true);
    } on FileSystemException {
      // Best-effort cleanup.
    }
  }

  static Map<String, Object?> _asMap(Object? value, String field) {
    if (value is! Map<String, Object?>) {
      throw BackupException('Expected JSON object for "$field".');
    }
    return value;
  }

  static Map<String, Object?> _requireMap(Map<String, Object?> map, String key) {
    final value = map[key];
    if (value is! Map<String, Object?>) {
      throw BackupException('Missing or invalid JSON object "$key".');
    }
    return value;
  }

  static List<Object?> _requireList(Map<String, Object?> map, String key) {
    final value = map[key];
    if (value is! List<Object?>) {
      throw BackupException('Missing or invalid JSON array "$key".');
    }
    return value;
  }

  static List<Object?> _optionalList(Map<String, Object?> map, String key) {
    final value = map[key];
    if (value == null) {
      return const <Object?>[];
    }
    if (value is! List<Object?>) {
      throw BackupException('Invalid optional JSON array "$key".');
    }
    return value;
  }

  static String _requireString(Map<String, Object?> map, String key) {
    final value = map[key];
    if (value is! String) {
      throw BackupException('Missing or invalid string field "$key".');
    }
    return value;
  }

  static String? _optionalString(Map<String, Object?> map, String key) {
    final value = map[key];
    if (value == null) {
      return null;
    }
    if (value is! String) {
      throw BackupException('Invalid optional string field "$key".');
    }
    return value;
  }

  static int _requireInt(Map<String, Object?> map, String key) {
    final value = map[key];
    if (value is! int) {
      throw BackupException('Missing or invalid integer field "$key".');
    }
    return value;
  }

  static int? _optionalInt(Map<String, Object?> map, String key) {
    final value = map[key];
    if (value == null) {
      return null;
    }
    if (value is! int) {
      throw BackupException('Invalid optional integer field "$key".');
    }
    return value;
  }

  static bool _requireBool(Map<String, Object?> map, String key) {
    final value = map[key];
    if (value is! bool) {
      throw BackupException('Missing or invalid boolean field "$key".');
    }
    return value;
  }
}
