import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../domain/enums.dart';
import '../domain/exceptions.dart';
import '../domain/ports.dart';

/// Resolves the app-private base directory under which `vault/` is stored.
typedef VaultBaseDirectoryProvider = Future<Directory> Function();

/// Concrete app-sandbox attachment vault implementing [AttachmentVaultPort].
///
/// Stores receipt images and PDFs under `<baseDir>/vault/YYYY/MM/<uuid>.<ext>`,
/// enforces strict relative path normalization and path-traversal rejection,
/// computes SHA-256 binary hashes for deduplication, and performs lightweight
/// MIME & PDF page-count detection without crashing on malformed inputs.
class AttachmentVaultImpl implements AttachmentVaultPort {
  AttachmentVaultImpl({
    VaultBaseDirectoryProvider? baseDirectoryProvider,
    DateTime Function()? clockUtc,
    String Function()? idGenerator,
  }) : _baseDirectoryProvider = baseDirectoryProvider ?? getApplicationDocumentsDirectory,
       _clockUtc = clockUtc ?? (() => DateTime.now().toUtc()),
       _idGenerator = idGenerator ?? const Uuid().v4;

  static const String vaultDirName = 'vault';

  static final RegExp _windowsDrivePrefix = RegExp(r'^[A-Za-z]:');
  static final RegExp _pdfPageDictPattern = RegExp(r'/Type\s*/Page(?![sA-Za-z0-9_])');
  static final RegExp _pdfPagesCountPattern = RegExp(
    r'/Type\s*/Pages\b[^>]*?/Count\s+(\d+)|/Count\s+(\d+)[^>]*?/Type\s*/Pages\b',
    dotAll: true,
  );

  final VaultBaseDirectoryProvider _baseDirectoryProvider;
  final DateTime Function() _clockUtc;
  final String Function() _idGenerator;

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

  /// Atomically writes [bytes] to a validated [localRelPath] via a `.tmp` file.
  Future<void> writeBytesAtRelativePath(String localRelPath, Uint8List bytes) async {
    final targetFile = await _resolveValidatedFile(localRelPath);
    final tempFile = File('${targetFile.path}.tmp');
    try {
      if (!targetFile.parent.existsSync()) {
        await targetFile.parent.create(recursive: true);
      }
      await tempFile.writeAsBytes(bytes, flush: true);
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
