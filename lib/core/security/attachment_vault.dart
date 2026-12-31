import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../domain/enums.dart';
import '../domain/exceptions.dart';
import '../domain/ports.dart';
import 'pbkdf2.dart';

/// Resolves the app-private base directory under which `vault/` is stored.
typedef VaultBaseDirectoryProvider = Future<Directory> Function();

/// Async callback returning a 64-char hex-encoded 256-bit AES-GCM vault key.
typedef VaultHexKeyProvider = Future<String> Function();

/// Concrete app-sandbox attachment vault implementing [AttachmentVaultPort].
///
/// Stores receipt images and PDFs under `<baseDir>/vault/YYYY/MM/<uuid>.<ext>`,
/// enforces strict relative path normalization and path-traversal rejection,
/// computes SHA-256 binary hashes for deduplication, and performs lightweight
/// MIME & PDF page-count detection without crashing on malformed inputs.
///
/// When [keyProvider] is provided, files are encrypted at rest using the `CPVF`
/// v1 container format:
/// `4B 'CPVF' + 1B version (0x01) + 12B random nonce + AES-256-GCM ciphertext + 16B tag`
/// with AAD = `[5-byte header] + utf8(normalizedRelPath)`.
class AttachmentVaultImpl implements AttachmentVaultPort {
  AttachmentVaultImpl({
    VaultBaseDirectoryProvider? baseDirectoryProvider,
    this._keyProvider,
    DateTime Function()? clockUtc,
    String Function()? idGenerator,
  }) : _baseDirectoryProvider = baseDirectoryProvider ?? getApplicationDocumentsDirectory,
       _clockUtc = clockUtc ?? (() => DateTime.now().toUtc()),
       _idGenerator = idGenerator ?? const Uuid().v4;

  static const String vaultDirName = 'vault';

  static const List<int> _cpvfMagic = <int>[0x43, 0x50, 0x56, 0x46]; // 'CPVF'
  static const int _cpvfVersion = 0x01;
  static const int _cpvfHeaderLength = 5;
  static const int _cpvfNonceLength = 12;
  static const int _cpvfTagLength = 16;
  static const int _cpvfMinLength = _cpvfHeaderLength + _cpvfNonceLength + _cpvfTagLength;

  static final RegExp _hexKey256Pattern = RegExp(r'^[0-9a-fA-F]{64}$');
  static final RegExp _windowsDrivePrefix = RegExp(r'^[A-Za-z]:');
  static final RegExp _pdfPageDictPattern = RegExp(r'/Type\s*/Page(?![sA-Za-z0-9_])');
  static final RegExp _pdfPagesCountPattern = RegExp(
    r'/Type\s*/Pages\b[^>]*?/Count\s+(\d+)|/Count\s+(\d+)[^>]*?/Type\s*/Pages\b',
    dotAll: true,
  );
  static final AesGcm _aesGcm = AesGcm.with256bits();

  final VaultBaseDirectoryProvider _baseDirectoryProvider;
  final VaultHexKeyProvider? _keyProvider;
  final DateTime Function() _clockUtc;
  final String Function() _idGenerator;
  SecretKey? _cachedSecretKey;

  /// Exposes the resolved app-private base directory (parent of `vault/`).
  Future<Directory> getVaultBaseDirectory() => _baseDirectoryProvider();

  Future<SecretKey?> _getSecretKey() async {
    final provider = _keyProvider;
    if (provider == null) {
      return null;
    }
    final cached = _cachedSecretKey;
    if (cached != null) {
      return cached;
    }
    final hex = await provider();
    if (!_hexKey256Pattern.hasMatch(hex)) {
      throw const VaultStorageException('Vault key must be a 64-character hex string (256 bits).');
    }
    final keyBytes = tryHexToBytes(hex);
    if (keyBytes == null || keyBytes.length != 32) {
      throw const VaultStorageException('Failed to decode 256-bit vault encryption key.');
    }
    final secretKey = SecretKey(keyBytes);
    _cachedSecretKey = secretKey;
    return secretKey;
  }

  static bool _hasCpvfHeader(Uint8List bytes) {
    if (bytes.length < _cpvfMagic.length) {
      return false;
    }
    for (var i = 0; i < _cpvfMagic.length; i++) {
      if (bytes[i] != _cpvfMagic[i]) {
        return false;
      }
    }
    return true;
  }

  static List<int> _buildAad(String normalizedRelPath) {
    final pathBytes = utf8.encode(normalizedRelPath);
    return <int>[
      ..._cpvfMagic,
      _cpvfVersion,
      ...pathBytes,
    ];
  }

  /// Normalizes separators and strictly validates that [localRelPath] is a safe
  /// file path strictly nested beneath `vault/`.
  ///
  /// Throws [VaultStorageException] on empty paths, absolute paths, Windows
  /// drive prefixes, null bytes, `.`/`..` traversal segments, or paths outside
  /// the `vault/` root.
  String normalizeAndValidateRelativePath(String localRelPath) {
    if (localRelPath.isEmpty || localRelPath.trim().isEmpty) {
      throw const VaultStorageException('Attachment relative path must not be empty.');
    }
    if (localRelPath.contains('\x00')) {
      throw const VaultStorageException('Attachment relative path contains illegal null byte.');
    }
    if (localRelPath.startsWith('/') ||
        localRelPath.startsWith(r'\') ||
        _windowsDrivePrefix.hasMatch(localRelPath)) {
      throw VaultStorageException('Absolute path is not allowed in vault: "$localRelPath".');
    }

    final posixPath = localRelPath.replaceAll(r'\', '/');
    final segments = posixPath.split('/');
    if (segments.length < 2 || segments.first != vaultDirName) {
      throw VaultStorageException(
        'Vault relative path must be strictly inside "$vaultDirName/": "$localRelPath".',
      );
    }

    for (final segment in segments) {
      if (segment.isEmpty || segment == '.' || segment == '..') {
        throw VaultStorageException(
          'Illegal path segment in vault relative path: "$localRelPath".',
        );
      }
    }

    return segments.join('/');
  }

  Future<File> _resolveValidatedFile(String localRelPath) async {
    final normalizedRel = normalizeAndValidateRelativePath(localRelPath);
    final baseDir = await _baseDirectoryProvider();
    final vaultRoot = p.canonicalize(p.join(baseDir.path, vaultDirName));
    final segments = normalizedRel.split('/');
    final resolvedPath = p.canonicalize(p.joinAll([baseDir.path, ...segments]));

    if (!p.isWithin(vaultRoot, resolvedPath)) {
      throw VaultStorageException(
        'Resolved path escapes private vault boundary: "$localRelPath".',
      );
    }

    return File(resolvedPath);
  }

  /// Encrypts [plaintext] into a `CPVF` v1 AES-256-GCM container bound to
  /// [localRelPath]. Returns [plaintext] unmodified when no [keyProvider] is
  /// configured (legacy unit-test mode).
  Future<Uint8List> encryptBytesForRelativePath(
    String localRelPath,
    Uint8List plaintext,
  ) async {
    final normalizedRel = normalizeAndValidateRelativePath(localRelPath);
    final secretKey = await _getSecretKey();
    if (secretKey == null) {
      return plaintext;
    }

    final nonce = generateSecureRandomBytes(_cpvfNonceLength);
    final aad = _buildAad(normalizedRel);
    final secretBox = await _aesGcm.encrypt(
      plaintext,
      secretKey: secretKey,
      nonce: nonce,
      aad: aad,
    );

    final out = Uint8List(
      _cpvfHeaderLength + _cpvfNonceLength + secretBox.cipherText.length + _cpvfTagLength,
    );
    out.setRange(0, _cpvfMagic.length, _cpvfMagic);
    out[4] = _cpvfVersion;
    out.setRange(_cpvfHeaderLength, _cpvfHeaderLength + _cpvfNonceLength, nonce);
    const cipherOffset = _cpvfHeaderLength + _cpvfNonceLength;
    out.setRange(cipherOffset, cipherOffset + secretBox.cipherText.length, secretBox.cipherText);
    out.setRange(cipherOffset + secretBox.cipherText.length, out.length, secretBox.mac.bytes);
    return out;
  }

  @override
  Future<Uint8List> readDecryptedBytes(String localRelPath) async {
    final normalizedRel = normalizeAndValidateRelativePath(localRelPath);
    final file = await _resolveValidatedFile(normalizedRel);
    if (!file.existsSync()) {
      throw VaultStorageException('Vault file does not exist: "$localRelPath".');
    }

    final Uint8List rawBytes;
    try {
      rawBytes = await file.readAsBytes();
    } on FileSystemException catch (error) {
      throw VaultStorageException('Failed to read vault file "$localRelPath".', cause: error);
    }

    if (!_hasCpvfHeader(rawBytes)) {
      // Transparent legacy plaintext read compatibility.
      return rawBytes;
    }

    if (rawBytes.length < _cpvfMinLength) {
      throw VaultStorageException('Encrypted vault file is truncated: "$localRelPath".');
    }
    final version = rawBytes[4];
    if (version != _cpvfVersion) {
      throw VaultStorageException(
        'Unsupported vault container version $version for "$localRelPath".',
      );
    }

    final secretKey = await _getSecretKey();
    if (secretKey == null) {
      throw VaultStorageException(
        'Vault encryption key is required to read encrypted file "$localRelPath".',
      );
    }

    final nonce = Uint8List.sublistView(rawBytes, _cpvfHeaderLength, _cpvfHeaderLength + _cpvfNonceLength);
    const cipherStart = _cpvfHeaderLength + _cpvfNonceLength;
    final tagStart = rawBytes.length - _cpvfTagLength;
    final cipherText = Uint8List.sublistView(rawBytes, cipherStart, tagStart);
    final macBytes = Uint8List.sublistView(rawBytes, tagStart, rawBytes.length);

    try {
      final plaintext = await _aesGcm.decrypt(
        SecretBox(cipherText, nonce: nonce, mac: Mac(macBytes)),
        secretKey: secretKey,
        aad: _buildAad(normalizedRel),
      );
      return Uint8List.fromList(plaintext);
    } catch (error) {
      throw VaultStorageException(
        'Failed to decrypt vault file (tampered data or wrong key): "$localRelPath".',
        cause: error,
      );
    }
  }

  /// Writes decrypted plaintext bytes for [localRelPath] to a temporary file
  /// for native callers (such as PDF packaging or OCR) that require a file path.
  Future<File> materializeDecryptedTempFile(
    String localRelPath, {
    Directory? tempDir,
  }) async {
    final normalizedRel = normalizeAndValidateRelativePath(localRelPath);
    final decrypted = await readDecryptedBytes(normalizedRel);
    final ext = p.extension(normalizedRel);
    final targetDir = tempDir ?? Directory.systemTemp;
    try {
      if (!targetDir.existsSync()) {
        await targetDir.create(recursive: true);
      }
      final tempFile = File(p.join(targetDir.path, 'coinpouch_dec_${_idGenerator()}$ext'));
      await tempFile.writeAsBytes(decrypted, flush: true);
      return tempFile;
    } on FileSystemException catch (error) {
      throw VaultStorageException(
        'Failed to materialize decrypted temp file for "$localRelPath".',
        cause: error,
      );
    }
  }

  @override
  Future<VaultStoredFile> importFile(
    String sourcePath,
    AttachmentFileType type,
  ) async {
    if (sourcePath.trim().isEmpty) {
      throw const VaultStorageException('Source file path must not be empty.');
    }

    final sourceFile = File(sourcePath);
    if (!sourceFile.existsSync()) {
      throw VaultStorageException('Source file does not exist: "$sourcePath".');
    }

    final Uint8List bytes;
    try {
      bytes = await sourceFile.readAsBytes();
    } on FileSystemException catch (error) {
      throw VaultStorageException('Failed to read source file: "$sourcePath".', cause: error);
    }

    if (bytes.isEmpty) {
      throw VaultStorageException('Source file is empty (0 bytes): "$sourcePath".');
    }

    final hash = sha256.convert(bytes).toString();
    final detected = _detectMimeAndExtension(bytes, sourcePath, type);
    final pageCount = type == AttachmentFileType.pdf ? _detectPdfPageCountSafe(bytes) : 1;

    final nowUtc = _clockUtc().toUtc();
    final year = nowUtc.year.toString().padLeft(4, '0');
    final month = nowUtc.month.toString().padLeft(2, '0');
    final fileId = _idGenerator();
    final localRelPath = '$vaultDirName/$year/$month/$fileId${detected.extension}';

    await writeBytesAtRelativePath(localRelPath, bytes);

    return VaultStoredFile(
      localRelPath: localRelPath,
      sha256Hash: hash,
      fileSizeBytes: bytes.length,
      mimeType: detected.mimeType,
      pageCount: pageCount,
    );
  }

  @override
  Future<String> resolveAbsolutePath(String localRelPath) async {
    final file = await _resolveValidatedFile(localRelPath);
    return file.path;
  }

  @override
  Future<void> deleteFile(String localRelPath) async {
    final file = await _resolveValidatedFile(localRelPath);
    try {
      if (file.existsSync()) {
        await file.delete();
      }
    } on FileSystemException catch (error) {
      throw VaultStorageException(
        'Failed to delete vault file "$localRelPath".',
        cause: error,
      );
    }
  }

  /// Atomically writes [bytes] (encrypted when [keyProvider] is configured) to a
  /// validated [localRelPath] via a `.tmp` file.
  Future<void> writeBytesAtRelativePath(String localRelPath, Uint8List bytes) async {
    final targetFile = await _resolveValidatedFile(localRelPath);
    final payload = await encryptBytesForRelativePath(localRelPath, bytes);
    final tempFile = File('${targetFile.path}.tmp');
    try {
      if (!targetFile.parent.existsSync()) {
        await targetFile.parent.create(recursive: true);
      }
      await tempFile.writeAsBytes(payload, flush: true);
      await tempFile.rename(targetFile.path);
    } on FileSystemException catch (error) {
      if (tempFile.existsSync()) {
        try {
          await tempFile.delete();
        } on FileSystemException {
          // Best-effort temp cleanup.
        }
      }
      throw VaultStorageException(
        'Failed to store attachment at "$localRelPath".',
        cause: error,
      );
    }
  }

  /// Returns normalized POSIX relative paths for all files currently stored
  /// beneath the `vault/` directory (excluding temporary `.tmp` files).
  Future<List<String>> listRelativePaths() async {
    final baseDir = await _baseDirectoryProvider();
    final vaultDir = Directory(p.join(baseDir.path, vaultDirName));
    if (!vaultDir.existsSync()) {
      return const <String>[];
    }

    final result = <String>[];
    final baseCanonical = p.canonicalize(baseDir.path);
    await for (final entity in vaultDir.list(recursive: true, followLinks: false)) {
      if (entity is! File) {
        continue;
      }
      if (entity.path.endsWith('.tmp')) {
        continue;
      }
      final relNative = p.relative(p.canonicalize(entity.path), from: baseCanonical);
      final relPosix = relNative.replaceAll(r'\', '/');
      result.add(normalizeAndValidateRelativePath(relPosix));
    }
    result.sort();
    return result;
  }

  static ({String mimeType, String extension}) _detectMimeAndExtension(
    Uint8List bytes,
    String sourcePath,
    AttachmentFileType declaredType,
  ) {
    if (declaredType == AttachmentFileType.pdf) {
      return (mimeType: 'application/pdf', extension: '.pdf');
    }

    // Magic-byte sniffing for common receipt image formats.
    if (_startsWith(bytes, const [0xFF, 0xD8, 0xFF])) {
      return (mimeType: 'image/jpeg', extension: '.jpg');
    }
    if (_startsWith(bytes, const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
      return (mimeType: 'image/png', extension: '.png');
    }
    if (bytes.length >= 12 &&
        _startsWith(bytes, const [0x52, 0x49, 0x46, 0x46]) &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return (mimeType: 'image/webp', extension: '.webp');
    }
    if (_startsWith(bytes, const [0x47, 0x49, 0x46, 0x38, 0x37, 0x61]) ||
        _startsWith(bytes, const [0x47, 0x49, 0x46, 0x38, 0x39, 0x61])) {
      return (mimeType: 'image/gif', extension: '.gif');
    }
    if (bytes.length >= 12 &&
        bytes[4] == 0x66 &&
        bytes[5] == 0x74 &&
        bytes[6] == 0x79 &&
        bytes[7] == 0x70) {
      final brand = ascii.decode(bytes.sublist(8, 12), allowInvalid: true).toLowerCase();
      if (brand == 'heic' || brand == 'heix' || brand == 'mif1' || brand == 'msf1') {
        return (mimeType: 'image/heic', extension: '.heic');
      }
    }
    if (_startsWith(bytes, const [0x42, 0x4D])) {
      return (mimeType: 'image/bmp', extension: '.bmp');
    }
    if (_startsWith(bytes, const [0x25, 0x50, 0x44, 0x46, 0x2D])) {
      return (mimeType: 'application/pdf', extension: '.pdf');
    }

    // Fallback to source file extension.
    final ext = p.extension(sourcePath).toLowerCase();
    return switch (ext) {
      '.png' => (mimeType: 'image/png', extension: '.png'),
      '.webp' => (mimeType: 'image/webp', extension: '.webp'),
      '.gif' => (mimeType: 'image/gif', extension: '.gif'),
      '.heic' || '.heif' => (mimeType: 'image/heic', extension: '.heic'),
      '.bmp' => (mimeType: 'image/bmp', extension: '.bmp'),
      _ => (mimeType: 'image/jpeg', extension: '.jpg'),
    };
  }

  static bool _startsWith(Uint8List bytes, List<int> prefix) {
    if (bytes.length < prefix.length) {
      return false;
    }
    for (var i = 0; i < prefix.length; i++) {
      if (bytes[i] != prefix[i]) {
        return false;
      }
    }
    return true;
  }

  /// Lightweight, crash-proof PDF page count heuristic.
  ///
  /// Always returns `>= 1` even on truncated, encrypted, or corrupt binary data.
  static int _detectPdfPageCountSafe(Uint8List bytes) {
    try {
      final latin1Text = latin1.decode(bytes, allowInvalid: true);
      final directPageMatches = _pdfPageDictPattern.allMatches(latin1Text).length;
      if (directPageMatches >= 1) {
        return directPageMatches;
      }

      var maxPagesCount = 0;
      for (final match in _pdfPagesCountPattern.allMatches(latin1Text)) {
        final raw = match.group(1) ?? match.group(2);
        if (raw == null) {
          continue;
        }
        final parsed = int.tryParse(raw);
        if (parsed != null && parsed > maxPagesCount) {
          maxPagesCount = parsed;
        }
      }
      return maxPagesCount >= 1 ? maxPagesCount : 1;
    } catch (_) {
      return 1;
    }
  }
}
