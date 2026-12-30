import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:printing/printing.dart';

import '../domain/pdf_packager.dart';

/// Page-by-page PDF rasterizer backed by `package:printing` (`Printing.raster`)
/// with a lightweight pure-Dart PDF page-count pre-flight parser.
///
/// Uses `package:printing` (Android native `PdfRenderer` / iOS `CGPDFDocument`)
/// with zero `pdfrx` dependency (`pdfrx` removed in favor of `printing 5.14.3`
/// for Dart 3.14.4 + `excel 4.0.6` compatibility). Keeping the
/// [PdfrxRasterizerImpl] symbol preserves the §3.5/§5.1 file & class contract.
final class PdfrxRasterizerImpl implements PdfPageRasterizer {
  const PdfrxRasterizerImpl();

  static final RegExp _rootRefPattern = RegExp(r'/Root\s+(\d+)\s+\d+\s+R');
  static final RegExp _pagesRefPattern = RegExp(r'/Pages\s+(\d+)\s+\d+\s+R');
  static final RegExp _countPattern = RegExp(r'/Count\s+(\d+)');
  static final RegExp _pagesDictPattern = RegExp(
    r'<<[^>]*?/Type\s*/Pages\b[^>]*?>>',
    dotAll: true,
  );
  static final RegExp _pagesDictCountFirstPattern = RegExp(
    r'<<[^>]*?/Count\s+(\d+)[^>]*?/Type\s*/Pages\b[^>]*?>>',
    dotAll: true,
  );

  @override
  Future<int> getPageCount(String absolutePdfPath) async {
    final bytes = await _readValidatedPdfBytes(absolutePdfPath);

    final parsedCount = _parsePageCountFromBytes(bytes);
    if (parsedCount != null && parsedCount > 0) {
      return parsedCount;
    }

    // Fallback for compressed object-stream PDFs where /Pages lives inside /ObjStm:
    try {
      var count = 0;
      await for (final _ in Printing.raster(bytes, dpi: 18)) {
        count++;
      }
      if (count <= 0) {
        throw PdfExportException(
          PdfExportErrorCode.corruptedAttachment,
          'PDF attachment contains no renderable pages: $absolutePdfPath',
        );
      }
      return count;
    } on PdfExportException {
      rethrow;
    } on Object catch (error) {
      throw PdfExportException(
        PdfExportErrorCode.corruptedAttachment,
        'Failed to inspect PDF page count: $absolutePdfPath',
        cause: error,
      );
    }
  }

  @override
  Future<DownscaledImage> rasterizePageToJpeg({
    required String absolutePdfPath,
    required int pageIndexZeroBased,
    required int dpi,
    required int jpegQuality,
  }) async {
    if (pageIndexZeroBased < 0) {
      throw PdfExportException(
        PdfExportErrorCode.corruptedAttachment,
        'PDF page index $pageIndexZeroBased cannot be negative.',
      );
    }

    final bytes = await _readValidatedPdfBytes(absolutePdfPath);

    try {
      PdfRaster? raster;
      await for (final page in Printing.raster(
        bytes,
        pages: <int>[pageIndexZeroBased],
        dpi: dpi.toDouble(),
      )) {
        raster = page;
        break;
      }

      if (raster == null) {
        throw PdfExportException(
          PdfExportErrorCode.corruptedAttachment,
          'Failed to rasterize page ${pageIndexZeroBased + 1} of $absolutePdfPath',
        );
      }

      final rawPixels = raster.pixels;
      final pixelCount = raster.width * raster.height;
      final rgbBytes = Uint8List(pixelCount * 3);
      final availablePixels = rawPixels.length ~/ 4;
      final limit = pixelCount < availablePixels ? pixelCount : availablePixels;
      for (var i = 0; i < limit; i++) {
        final src = i * 4;
        final dst = i * 3;
        final r = rawPixels[src];
        final g = rawPixels[src + 1];
        final b = rawPixels[src + 2];
        final a = rawPixels[src + 3];
        if (a == 255) {
          rgbBytes[dst] = r;
          rgbBytes[dst + 1] = g;
          rgbBytes[dst + 2] = b;
        } else if (a == 0) {
          rgbBytes[dst] = 255;
          rgbBytes[dst + 1] = 255;
          rgbBytes[dst + 2] = 255;
        } else {
          final invA = 255 - a;
          if (r > a || g > a || b > a) {
            rgbBytes[dst] = (r * a + 255 * invA) ~/ 255;
            rgbBytes[dst + 1] = (g * a + 255 * invA) ~/ 255;
            rgbBytes[dst + 2] = (b * a + 255 * invA) ~/ 255;
          } else {
            rgbBytes[dst] = (r + invA).clamp(0, 255);
            rgbBytes[dst + 1] = (g + invA).clamp(0, 255);
            rgbBytes[dst + 2] = (b + invA).clamp(0, 255);
          }
        }
      }
      final converted = img.Image.fromBytes(
        width: raster.width,
        height: raster.height,
        bytes: rgbBytes.buffer,
        numChannels: 3,
        order: img.ChannelOrder.rgb,
      );
      final quality = jpegQuality.clamp(1, 100);
      final jpegBytes = Uint8List.fromList(img.encodeJpg(converted, quality: quality));
      return DownscaledImage(
        jpegBytes: jpegBytes,
        widthPx: raster.width,
        heightPx: raster.height,
      );
    } on PdfExportException {
      rethrow;
    } on Object catch (error) {
      throw PdfExportException(
        PdfExportErrorCode.corruptedAttachment,
        'Failed to rasterize page ${pageIndexZeroBased + 1} of $absolutePdfPath',
        cause: error,
      );
    }
  }

  static Future<Uint8List> _readValidatedPdfBytes(String absolutePdfPath) async {
    final file = File(absolutePdfPath);
    if (!await file.exists()) {
      throw PdfExportException(
        PdfExportErrorCode.attachmentReadFailed,
        'PDF attachment file does not exist: $absolutePdfPath',
      );
    }

    final Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } on Object catch (error) {
      throw PdfExportException(
        PdfExportErrorCode.attachmentReadFailed,
        'Failed to read PDF file: $absolutePdfPath',
        cause: error,
      );
    }

    if (!_hasPdfHeader(bytes)) {
      throw PdfExportException(
        PdfExportErrorCode.corruptedAttachment,
        'File does not have a valid %PDF- header: $absolutePdfPath',
      );
    }
    return bytes;
  }

  static bool _hasPdfHeader(Uint8List bytes) {
    // Per ISO 32000-1 §7.5.2, `%PDF-` must appear within the first 1024 bytes.
    final scanLen = bytes.length < 1024 ? bytes.length : 1024;
    if (scanLen < 5) {
      return false;
    }
    final prefix = latin1.decode(bytes.sublist(0, scanLen), allowInvalid: true);
    return prefix.contains('%PDF-');
  }

  /// Fast pure-Dart PDF `/Pages` `/Count` parser for pre-flight page-limit
  /// enforcement without decoding page bitmaps.
  static int? _parsePageCountFromBytes(Uint8List bytes) {
    final text = latin1.decode(bytes, allowInvalid: true);

    // 1. Exact Catalog -> Root /Pages object traversal (handles incremental updates)
    final rootMatches = _rootRefPattern.allMatches(text).toList(growable: false);
    for (var i = rootMatches.length - 1; i >= 0; i--) {
      final catalogObjNum = rootMatches[i].group(1);
      if (catalogObjNum == null) {
        continue;
      }
      final catalogBody = _findObjectBody(text, catalogObjNum);
      if (catalogBody == null) {
        continue;
      }
      final pagesRef = _pagesRefPattern.firstMatch(catalogBody)?.group(1);
      if (pagesRef == null) {
        continue;
      }
      final pagesBody = _findObjectBody(text, pagesRef);
      if (pagesBody == null) {
        continue;
      }
      final countMatch = _countPattern.firstMatch(pagesBody);
      if (countMatch != null) {
        final parsed = int.tryParse(countMatch.group(1)!);
        if (parsed != null && parsed > 0) {
          return parsed;
        }
      }
    }

    // 2. Fallback scan across plaintext `/Type /Pages` dictionaries
    var maxCount = 0;
    for (final match in _pagesDictPattern.allMatches(text)) {
      final countMatch = _countPattern.firstMatch(match.group(0)!);
      if (countMatch != null) {
        final parsed = int.tryParse(countMatch.group(1)!);
        if (parsed != null && parsed > maxCount) {
          maxCount = parsed;
        }
      }
    }
    for (final match in _pagesDictCountFirstPattern.allMatches(text)) {
      final parsed = int.tryParse(match.group(1)!);
      if (parsed != null && parsed > maxCount) {
        maxCount = parsed;
      }
    }
    return maxCount > 0 ? maxCount : null;
  }

  static String? _findObjectBody(String pdfLatin1, String objNumber) {
    final pattern = RegExp(
      '(?:^|[\\r\\n])$objNumber\\s+\\d+\\s+obj\\b(.*?)\\bendobj\\b',
      dotAll: true,
    );
    final matches = pattern.allMatches(pdfLatin1).toList(growable: false);
    if (matches.isEmpty) {
      return null;
    }
    // Use the latest object definition in case of incremental PDF updates.
    return matches.last.group(1);
  }
}
