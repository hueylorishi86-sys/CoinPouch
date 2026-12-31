import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/security/security_providers.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tempRoot;
  late Directory sourceDir;
  late AttachmentVaultImpl vault;
  var idCounter = 0;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('coinpouch_vault_test_');
    sourceDir = Directory(p.join(tempRoot.path, 'incoming'));
    await sourceDir.create(recursive: true);
    idCounter = 0;
    vault = AttachmentVaultImpl(
      baseDirectoryProvider: () async => Directory(p.join(tempRoot.path, 'app_docs')),
      clockUtc: () => DateTime.utc(2026, 12, 27, 10, 30),
      idGenerator: () => '00000000-0000-4000-8000-${(++idCounter).toString().padLeft(12, '0')}',
    );
  });

  tearDown(() async {
    if (tempRoot.existsSync()) {
      await tempRoot.delete(recursive: true);
    }
  });

  Future<File> writeSourceBytes(String name, List<int> bytes) async {
    final file = File(p.join(sourceDir.path, name));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  group('AttachmentVaultImpl.importFile', () {
    test('imports JPEG image with normalized path, exact SHA-256, and MIME type', () async {
      final jpegBytes = Uint8List.fromList([
        0xFF,
        0xD8,
        0xFF,
        0xE0,
        0x00,
        0x10,
        0x4A,
        0x46,
        0x49,
        0x46,
        0x00,
        0x01,
        0x01,
        0x00,
        0x00,
        0x01,
        0x00,
        0x01,
        0x00,
        0x00,
        0xFF,
        0xD9,
      ]);
      final sourceFile = await writeSourceBytes('receipt.jpg', jpegBytes);

      final stored = await vault.importFile(sourceFile.path, AttachmentFileType.image);

      expect(stored.localRelPath, 'vault/2026/12/00000000-0000-4000-8000-000000000001.jpg');
      expect(stored.sha256Hash, sha256.convert(jpegBytes).toString());
      expect(stored.sha256Hash.length, 64);
      expect(stored.fileSizeBytes, jpegBytes.length);
      expect(stored.mimeType, 'image/jpeg');
      expect(stored.pageCount, 1);

      final absPath = await vault.resolveAbsolutePath(stored.localRelPath);
      expect(File(absPath).existsSync(), isTrue);
      expect(await File(absPath).readAsBytes(), jpegBytes);
    });

    test('detects PNG and WebP MIME types from magic bytes', () async {
      final pngBytes = Uint8List.fromList([
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
        0x00,
        0x00,
        0x00,
        0x0D,
      ]);
      final webpBytes = Uint8List.fromList([
        0x52,
        0x49,
        0x46,
        0x46,
        0x24,
        0x00,
        0x00,
        0x00,
        0x57,
        0x45,
        0x42,
        0x50,
      ]);
      final pngFile = await writeSourceBytes('photo.unknown', pngBytes);
      final webpFile = await writeSourceBytes('receipt.dat', webpBytes);

      final pngStored = await vault.importFile(pngFile.path, AttachmentFileType.image);
      final webpStored = await vault.importFile(webpFile.path, AttachmentFileType.image);

      expect(pngStored.mimeType, 'image/png');
      expect(pngStored.localRelPath, endsWith('.png'));
      expect(webpStored.mimeType, 'image/webp');
      expect(webpStored.localRelPath, endsWith('.webp'));
    });

    test('imports PDF and detects multi-page count safely', () async {
      const pdfContent = '''
%PDF-1.4
1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj
2 0 obj << /Type /Pages /Kids [3 0 R 4 0 R 5 0 R] /Count 3 >> endobj
3 0 obj << /Type /Page /Parent 2 0 R >> endobj
4 0 obj << /Type /Page /Parent 2 0 R >> endobj
5 0 obj << /Type /Page /Parent 2 0 R >> endobj
%%EOF
''';
      final sourceFile = await writeSourceBytes('invoice.pdf', utf8.encode(pdfContent));

      final stored = await vault.importFile(sourceFile.path, AttachmentFileType.pdf);

      expect(stored.mimeType, 'application/pdf');
      expect(stored.localRelPath, endsWith('.pdf'));
      expect(stored.pageCount, 3);
    });

    test('falls back to /Pages /Count when PDF page dictionaries are compressed', () async {
      const compressedLikePdf = '''
%PDF-1.7
1 0 obj << /Type /Pages /Count 5 >> endobj
%%EOF
''';
      final sourceFile = await writeSourceBytes('compressed.pdf', utf8.encode(compressedLikePdf));

      final stored = await vault.importFile(sourceFile.path, AttachmentFileType.pdf);

      expect(stored.mimeType, 'application/pdf');
      expect(stored.pageCount, 5);
    });

    test('does not crash on corrupt PDF bytes and defaults pageCount to 1', () async {
      final corruptBytes = Uint8List.fromList([0x00, 0xFF, 0xFE, 0x13, 0x37, 0x88, 0x99]);
      final sourceFile = await writeSourceBytes('corrupt.pdf', corruptBytes);

      final stored = await vault.importFile(sourceFile.path, AttachmentFileType.pdf);

      expect(stored.mimeType, 'application/pdf');
      expect(stored.pageCount, 1);
      expect(stored.fileSizeBytes, corruptBytes.length);
    });

    test(
      'produces identical SHA-256 hash for duplicate file contents with distinct vault paths',
      () async {
        final bytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xDB, 0x01, 0x02, 0x03, 0x04]);
        final fileA = await writeSourceBytes('dup_a.jpg', bytes);
        final fileB = await writeSourceBytes('dup_b.jpg', bytes);

        final storedA = await vault.importFile(fileA.path, AttachmentFileType.image);
        final storedB = await vault.importFile(fileB.path, AttachmentFileType.image);

        expect(storedA.sha256Hash, storedB.sha256Hash);
        expect(storedA.localRelPath, isNot(storedB.localRelPath));

        // Deleting copy A must not remove copy B.
        await vault.deleteFile(storedA.localRelPath);
        expect(File(await vault.resolveAbsolutePath(storedA.localRelPath)).existsSync(), isFalse);
        expect(File(await vault.resolveAbsolutePath(storedB.localRelPath)).existsSync(), isTrue);
      },
    );

    test('throws VaultStorageException when source file is missing or empty', () async {
      final missingPath = p.join(sourceDir.path, 'does_not_exist.jpg');
      final emptyFile = await writeSourceBytes('empty.jpg', const []);

      await expectLater(
        () => vault.importFile(missingPath, AttachmentFileType.image),
        throwsA(isA<VaultStorageException>()),
      );
      await expectLater(
        () => vault.importFile(emptyFile.path, AttachmentFileType.image),
        throwsA(isA<VaultStorageException>()),
      );
    });
  });

  group('AttachmentVaultImpl path traversal defense & deleteFile', () {
    test('rejects traversal, absolute, empty, root, and null-byte relative paths', () async {
      final canary = File(p.join(tempRoot.path, 'canary.txt'));
      await canary.writeAsString('do-not-delete');

      const maliciousPaths = <String>[
        '',
        '   ',
        'vault',
        'vault/',
        '../canary.txt',
        'vault/../../canary.txt',
        'vault/2026/../../../canary.txt',
        r'vault\..\..\canary.txt',
        '/etc/passwd',
        r'C:\Windows\win.ini',
        'other/2026/12/file.jpg',
        'vault/2026/12/evil\x00.jpg',
      ];

      for (final badPath in maliciousPaths) {
        await expectLater(
          () => vault.resolveAbsolutePath(badPath),
          throwsA(isA<VaultStorageException>()),
          reason: 'resolveAbsolutePath must reject "$badPath"',
        );
        await expectLater(
          () => vault.deleteFile(badPath),
          throwsA(isA<VaultStorageException>()),
          reason: 'deleteFile must reject "$badPath"',
        );
      }

      expect(canary.existsSync(), isTrue);
    });

    test('deleteFile removes existing file and is idempotent when already deleted', () async {
      final sourceFile = await writeSourceBytes('img.png', [
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
      ]);
      final stored = await vault.importFile(sourceFile.path, AttachmentFileType.image);
      final absPath = await vault.resolveAbsolutePath(stored.localRelPath);

      expect(File(absPath).existsSync(), isTrue);
      await vault.deleteFile(stored.localRelPath);
      expect(File(absPath).existsSync(), isFalse);

      // Second delete on non-existent valid vault path must succeed cleanly.
      await expectLater(vault.deleteFile(stored.localRelPath), completes);
    });
  });

  group('AttachmentVaultImpl CPVF v1 at-rest encryption', () {
    const testKeyHex = '00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff';
    late AttachmentVaultImpl encryptedVault;

    setUp(() {
      var encCounter = 0;
      encryptedVault = AttachmentVaultImpl(
        baseDirectoryProvider: () async => Directory(p.join(tempRoot.path, 'enc_app_docs')),
        keyProvider: () async => testKeyHex,
        clockUtc: () => DateTime.utc(2026, 12, 27, 10, 30),
        idGenerator: () =>
            '11111111-1111-4111-8111-${(++encCounter).toString().padLeft(12, '0')}',
      );
    });

    test('encrypts stored bytes with CPVF v1 header and roundtrips plaintext', () async {
      final secretPayload = Uint8List.fromList([
        0xFF,
        0xD8,
        0xFF,
        0xE0,
        ...utf8.encode('CONFIDENTIAL_RECEIPT_998877'),
        0xFF,
        0xD9,
      ]);
      final sourceFile = await writeSourceBytes('secret.jpg', secretPayload);

      final stored = await encryptedVault.importFile(sourceFile.path, AttachmentFileType.image);
      expect(stored.sha256Hash, sha256.convert(secretPayload).toString());
      expect(stored.fileSizeBytes, secretPayload.length);

      final absPath = await encryptedVault.resolveAbsolutePath(stored.localRelPath);
      final diskBytes = await File(absPath).readAsBytes();
      expect(ascii.decode(diskBytes.sublist(0, 4)), 'CPVF');
      expect(diskBytes[4], 0x01);
      expect(diskBytes, isNot(equals(secretPayload)));
      expect(latin1.decode(diskBytes), isNot(contains('CONFIDENTIAL_RECEIPT_998877')));

      final decrypted = await encryptedVault.readDecryptedBytes(stored.localRelPath);
      expect(decrypted, equals(secretPayload));
    });

    test('reads legacy plaintext files transparently without CPVF header', () async {
      final legacyBytes = Uint8List.fromList([
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
        1,
        2,
        3,
        4,
      ]);
      const relPath = 'vault/2025/01/legacy_receipt.png';
      final absPath = await encryptedVault.resolveAbsolutePath(relPath);
      await File(absPath).parent.create(recursive: true);
      await File(absPath).writeAsBytes(legacyBytes, flush: true);

      final readBytes = await encryptedVault.readDecryptedBytes(relPath);
      expect(readBytes, equals(legacyBytes));
    });

    test('rejects tampered ciphertext/tag and cross-path swapped blobs', () async {
      final payload = Uint8List.fromList(utf8.encode('%PDF-1.4\nSECRET_PDF\n%%EOF'));
      final sourceFile = await writeSourceBytes('doc.pdf', payload);
      final stored = await encryptedVault.importFile(sourceFile.path, AttachmentFileType.pdf);
      final absPath = await encryptedVault.resolveAbsolutePath(stored.localRelPath);
      final originalDisk = await File(absPath).readAsBytes();

      // Flip 1 bit in GCM tag.
      final tampered = Uint8List.fromList(originalDisk);
      tampered[tampered.length - 1] ^= 0x01;
      await File(absPath).writeAsBytes(tampered, flush: true);

      await expectLater(
        () => encryptedVault.readDecryptedBytes(stored.localRelPath),
        throwsA(isA<VaultStorageException>()),
      );

      // Copy valid blob to another relative path (AAD mismatch must reject).
      const swappedRel = 'vault/2026/12/swapped.pdf';
      final swappedAbs = await encryptedVault.resolveAbsolutePath(swappedRel);
      await File(swappedAbs).parent.create(recursive: true);
      await File(swappedAbs).writeAsBytes(originalDisk, flush: true);

      await expectLater(
        () => encryptedVault.readDecryptedBytes(swappedRel),
        throwsA(isA<VaultStorageException>()),
      );
    });

    test('materializeDecryptedTempFile writes plaintext temp copy', () async {
      final payload = Uint8List.fromList(utf8.encode('%PDF-1.4\nTEMP_PDF_OK\n%%EOF'));
      final sourceFile = await writeSourceBytes('temp_doc.pdf', payload);
      final stored = await encryptedVault.importFile(sourceFile.path, AttachmentFileType.pdf);

      final outDir = Directory(p.join(tempRoot.path, 'dec_out'));
      final tempFile = await encryptedVault.materializeDecryptedTempFile(
        stored.localRelPath,
        tempDir: outDir,
      );
      expect(tempFile.existsSync(), isTrue);
      expect(tempFile.path, endsWith('.pdf'));
      expect(await tempFile.readAsBytes(), equals(payload));
    });
  });

  group('securityProviderOverrides', () {
    test('overrides attachmentVaultProvider with AttachmentVaultImpl', () {
      final container = ProviderContainer(
        overrides: securityProviderOverrides(),
      );
      addTearDown(container.dispose);

      expect(container.read(attachmentVaultProvider), isA<AttachmentVaultImpl>());
    });
  });
}
