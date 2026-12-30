/// Byte-level file format sniffing and deterministic character encoding
/// detection/decoding for Chinese and international bill statements
/// (`docs/BILL_IMPORT_SPEC.md` §1.1–1.2).
///
/// All third-party charset dependencies (`package:charset`) are isolated inside
/// this file so downstream parsers operate purely on normalized [String] tables.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:charset/charset.dart';

import 'bill_import_models.dart';

/// Supported tabular container formats after magic-byte sniffing.
enum BillFileFormat {
  csv,
  xlsx,
}

/// Pure Dart byte sniffer and encoding decoder supporting UTF-8 BOM, UTF-8,
/// UTF-16 LE/BE BOM, and GBK/GB18030 while guarding against unextracted `.zip`
/// archives and legacy OLE2 `.xls` spreadsheets.
final class BillEncodingDecoder {
  const BillEncodingDecoder({
    this.maxFileSizeBytes = defaultMaxFileSizeBytes,
  });

  /// 20 MB upper bound to prevent mobile OOM on malformed uploads.
  static const int defaultMaxFileSizeBytes = 20 * 1024 * 1024;

  /// 50,000 rows upper bound per single bill statement file.
  static const int defaultMaxRowCount = 50000;

  final int maxFileSizeBytes;

  static const GbkCodec _gbkPermissive = GbkCodec(allowMalformed: true);
  static const List<int> _ooxmlWorkbookMarker = <int>[
    0x78, 0x6C, 0x2F, 0x77, 0x6F, 0x72, 0x6B, 0x62, 0x6F, 0x6F, 0x6B, 0x2E, 0x78, 0x6D, 0x6C,
  ]; // 'xl/workbook.xml'
  static const List<int> _ooxmlContentTypesMarker = <int>[
    0x5B, 0x43, 0x6F, 0x6E, 0x74, 0x65, 0x6E, 0x74, 0x5F, 0x54, 0x79, 0x70, 0x65, 0x73, 0x5D, 0x2E, 0x78, 0x6D, 0x6C,
  ]; // '[Content_Types].xml'
  static const List<int> _ooxmlXlDirMarker = <int>[0x78, 0x6C, 0x2F]; // 'xl/'

  /// Sniffs [bytes] magic headers and [filename] extension to determine whether
  /// the payload is a CSV/text statement or an OOXML `.xlsx` workbook.
  ///
  /// Throws [BillImportException] with:
  /// - [BillImportErrorCode.emptyFile] when [bytes] is empty
  /// - [BillImportErrorCode.fileTooLarge] when [bytes] exceeds [maxFileSizeBytes]
  /// - [BillImportErrorCode.legacyXlsOrEncrypted] on OLE2 magic (`D0 CF 11 E0`)
  /// - [BillImportErrorCode.zipArchiveNeedsExtraction] on non-XLSX ZIP (`PK\x03\x04`)
  BillFileFormat sniffFormat(
    Uint8List bytes, {
    required String filename,
  }) {
    _guardSizeAndEmpty(bytes);
    final lowerName = filename.trim().toLowerCase();

    if (_hasOle2Magic(bytes)) {
      throw const BillImportException(
        BillImportErrorCode.legacyXlsOrEncrypted,
        message: 'Legacy binary .xls or encrypted Office files are unsupported.',
      );
    }

    if (_hasZipMagic(bytes)) {
      if (lowerName.endsWith('.zip')) {
        throw const BillImportException(
          BillImportErrorCode.zipArchiveNeedsExtraction,
          message: 'ZIP archive must be extracted before importing.',
        );
      }

      final hasOoxmlStructure = _containsByteSequence(bytes, _ooxmlWorkbookMarker) ||
          (_containsByteSequence(bytes, _ooxmlContentTypesMarker) &&
              _containsByteSequence(bytes, _ooxmlXlDirMarker));

      if (hasOoxmlStructure) {
        return BillFileFormat.xlsx;
      }

      throw const BillImportException(
        BillImportErrorCode.zipArchiveNeedsExtraction,
        message: 'Archive does not contain an OOXML Excel workbook.',
      );
    }

    if (lowerName.endsWith('.xlsx')) {
      return BillFileFormat.xlsx;
    }

    if (lowerName.endsWith('.zip')) {
      throw const BillImportException(
        BillImportErrorCode.zipArchiveNeedsExtraction,
        message: 'ZIP archive must be extracted before importing.',
      );
    }

    return BillFileFormat.csv;
  }

  /// Decodes raw text bytes using deterministic priority:
  /// 1. UTF-8 BOM (`EF BB BF`)
  /// 2. UTF-16 LE BOM (`FF FE`) / UTF-16 BE BOM (`FE FF`)
  /// 3. Strict UTF-8 (no malformed bytes allowed)
  /// 4. GBK / GB2312 / CP936 fallback via `package:charset`
  ///
  /// Normalizes `\r\n` and standalone `\r` line breaks to `\n` and strips any
  /// leading `\uFEFF` character.
  DecodedBillText decode(
    Uint8List bytes, {
    String filename = '',
  }) {
    _guardSizeAndEmpty(bytes);
    final lowerName = filename.trim().toLowerCase();

    if (_hasOle2Magic(bytes)) {
      throw const BillImportException(
        BillImportErrorCode.legacyXlsOrEncrypted,
        message: 'Legacy binary .xls or encrypted Office files are unsupported.',
      );
    }

    if (_hasZipMagic(bytes)) {
      final hasOoxmlStructure = _containsByteSequence(bytes, _ooxmlWorkbookMarker) ||
          (_containsByteSequence(bytes, _ooxmlContentTypesMarker) &&
              _containsByteSequence(bytes, _ooxmlXlDirMarker));
      if (lowerName.endsWith('.zip') || !hasOoxmlStructure) {
        throw const BillImportException(
          BillImportErrorCode.zipArchiveNeedsExtraction,
          message: 'ZIP archive must be extracted before importing.',
        );
      }
      throw const BillImportException(
        BillImportErrorCode.unsupportedFormat,
        message: 'XLSX binary payload must be decoded by XlsxTableReader.',
      );
    }

    // 1. UTF-8 BOM (EF BB BF)
    if (bytes.length >= 3 && bytes[0] == 0xEF && bytes[1] == 0xBB && bytes[2] == 0xBF) {
      final payload = Uint8List.sublistView(bytes, 3);
      String decoded;
      try {
        decoded = utf8.decode(payload, allowMalformed: false);
      } on FormatException {
        decoded = utf8.decode(payload, allowMalformed: true);
      }
      return DecodedBillText(
        text: _normalizeLineEndings(decoded),
        encoding: BillTextEncoding.utf8Bom,
      );
    }

    // 2. UTF-16 LE BOM (FF FE) or UTF-16 BE BOM (FE FF)
    if (bytes.length >= 2 &&
        ((bytes[0] == 0xFF && bytes[1] == 0xFE) ||
            (bytes[0] == 0xFE && bytes[1] == 0xFF))) {
      final decoded = utf16.decode(bytes);
      return DecodedBillText(
        text: _normalizeLineEndings(decoded),
        encoding: BillTextEncoding.utf16,
      );
    }

    // 3. Strict UTF-8 probe
    try {
      final decoded = utf8.decode(bytes, allowMalformed: false);
      return DecodedBillText(
        text: _normalizeLineEndings(decoded),
        encoding: BillTextEncoding.utf8,
      );
    } on FormatException {
      // Valid GBK byte sequences fail strict UTF-8 validation and fall through.
    }

    // 4. GBK / GB2312 / CP936 decode
    final decoded = _gbkPermissive.decode(bytes);
    return DecodedBillText(
      text: _normalizeLineEndings(decoded),
      encoding: BillTextEncoding.gbk,
    );
  }

  void _guardSizeAndEmpty(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw const BillImportException(
        BillImportErrorCode.emptyFile,
        message: 'Bill file is empty.',
      );
    }
    if (bytes.length > maxFileSizeBytes) {
      throw BillImportException(
        BillImportErrorCode.fileTooLarge,
        message: 'Bill file exceeds $maxFileSizeBytes bytes limit.',
      );
    }
  }

  static bool _hasOle2Magic(Uint8List bytes) =>
      bytes.length >= 4 &&
      bytes[0] == 0xD0 &&
      bytes[1] == 0xCF &&
      bytes[2] == 0x11 &&
      bytes[3] == 0xE0;

  static bool _hasZipMagic(Uint8List bytes) =>
      bytes.length >= 4 &&
      bytes[0] == 0x50 &&
      bytes[1] == 0x4B &&
      ((bytes[2] == 0x03 && bytes[3] == 0x04) ||
          (bytes[2] == 0x05 && bytes[3] == 0x06) ||
          (bytes[2] == 0x07 && bytes[3] == 0x08));

  static bool _containsByteSequence(Uint8List haystack, List<int> needle) {
    final needleLen = needle.length;
    if (needleLen == 0 || haystack.length < needleLen) {
      return false;
    }
    final firstByte = needle[0];
    final maxStart = haystack.length - needleLen;
    for (var i = 0; i <= maxStart; i++) {
      if (haystack[i] != firstByte) {
        continue;
      }
      var matched = true;
      for (var j = 1; j < needleLen; j++) {
        if (haystack[i + j] != needle[j]) {
          matched = false;
          break;
        }
      }
      if (matched) {
        return true;
      }
    }
    return false;
  }

  static String _normalizeLineEndings(String text) {
    var normalized = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    if (normalized.startsWith('\uFEFF')) {
      normalized = normalized.substring(1);
    }
    return normalized;
  }
}
