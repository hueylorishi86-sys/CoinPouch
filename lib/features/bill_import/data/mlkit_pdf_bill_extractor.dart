/// 100% offline multi-page PDF bank statement text & bounding-box extractor
/// backed by `printing` (`Printing.raster` via native `PdfRenderer`), white-canvas
/// RGBA->RGB PNG compositing, and Google ML Kit Chinese OCR.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show PlatformException;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path/path.dart' as p;
import 'package:printing/printing.dart';

import '../../claims/data/mlkit_ocr_engine.dart' show MlKitOcrEngine;
import '../domain/bill_import_models.dart';
import '../domain/pdf_bank_statement_parser.dart';

/// Offline Android/iOS implementation of [PdfBillTextExtractor].
///
/// Rasterizes PDF pages strictly serially (1 page in memory at a time) to keep
/// memory pressure flat even on 13–50 page bank statements.
final class MlKitPdfBillExtractor implements PdfBillTextExtractor {
  const MlKitPdfBillExtractor({
    this.dpi = defaultDpi,
    this.maxPages = defaultMaxPages,
  });

  static const double defaultDpi = 180.0;
  static const int defaultMaxPages = 50;

  final double dpi;
  final int maxPages;

  static final RegExp _pdfPageObjectRegex = RegExp(
    r'/Type\s*/Page(?![a-zA-Z])',
  );

  /// Returns `true` when [bytes] contains a `%PDF-` magic header within the
  /// first 1024 bytes (per PDF 1.7 spec §7.5.2).
  static bool hasPdfMagicHeader(Uint8List bytes) {
    if (bytes.length < 5) {
      return false;
    }
    final limit = bytes.length < 1024 ? bytes.length : 1024;
    for (var i = 0; i <= limit - 5; i++) {
      if (bytes[i] == 0x25 && // %
          bytes[i + 1] == 0x50 && // P
          bytes[i + 2] == 0x44 && // D
          bytes[i + 3] == 0x46 && // F
          bytes[i + 4] == 0x2D) {
        // -
        return true;
      }
    }
    return false;
  }

  /// Fast zero-allocation heuristic counting `/Type /Page` markers in raw PDF
  /// bytes for progress display (`0` when compressed object streams hide them).
  static int estimatePageCount(Uint8List pdfBytes, {int maxPages = defaultMaxPages}) {
    if (pdfBytes.isEmpty) {
      return 0;
    }
    final latin = latin1.decode(pdfBytes, allowInvalid: true);
    final matches = _pdfPageObjectRegex.allMatches(latin).length;
    if (matches <= 0) {
      return 0;
    }
    return matches > maxPages ? maxPages : matches;
  }

  @override
  Future<List<PdfBillPage>> extractPages(
    Uint8List pdfBytes, {
    void Function(int currentPage, int totalPages)? onProgress,
  }) async {
    if (pdfBytes.isEmpty) {
      throw const BillImportException(
        BillImportErrorCode.emptyFile,
        message: 'PDF bill file is empty.',
      );
    }
    if (!hasPdfMagicHeader(pdfBytes)) {
      throw const BillImportException(
        BillImportErrorCode.corruptedSpreadsheet,
        message: 'File does not contain a valid %PDF- header.',
      );
    }

    final estimatedTotal = estimatePageCount(pdfBytes, maxPages: maxPages);
    final recognizer = TextRecognizer(script: TextRecognitionScript.chinese);
    final pages = <PdfBillPage>[];

    try {
      var pageIndex = 0;
      await for (final raster in Printing.raster(pdfBytes, dpi: dpi)) {
        if (pageIndex >= maxPages) {
          break;
        }
        final pageNumber = pageIndex + 1;
        final reportedTotal =
            estimatedTotal >= pageNumber ? estimatedTotal : 0;
        onProgress?.call(pageNumber, reportedTotal);

        final extracted = await _ocrRasterPage(
          raster: raster,
          recognizer: recognizer,
          pageNumber: pageNumber,
        );
        pages.add(extracted);
        pageIndex++;
      }
    } on BillImportException {
      rethrow;
    } on PlatformException catch (error) {
      final msg = '${error.code} ${error.message ?? ''}'.toLowerCase();
      if (msg.contains('password') ||
          msg.contains('encrypt') ||
          msg.contains('security')) {
        throw BillImportException(
          BillImportErrorCode.legacyXlsOrEncrypted,
          message: 'Password-protected PDF statements are not supported.',
          cause: error,
        );
      }
      throw BillImportException(
        BillImportErrorCode.corruptedSpreadsheet,
        message: 'Failed to rasterize PDF statement.',
        cause: error,
      );
    } catch (error) {
      final msg = error.toString().toLowerCase();
      if (msg.contains('password') || msg.contains('encrypt')) {
        throw BillImportException(
          BillImportErrorCode.legacyXlsOrEncrypted,
          message: 'Password-protected PDF statements are not supported.',
          cause: error,
        );
      }
      throw BillImportException(
        BillImportErrorCode.corruptedSpreadsheet,
        message: 'Failed to read PDF statement.',
        cause: error,
      );
    } finally {
      await recognizer.close();
    }

    if (pages.isEmpty) {
      throw const BillImportException(
        BillImportErrorCode.emptyFile,
        message: 'PDF statement contained no renderable pages.',
      );
    }

    return List<PdfBillPage>.unmodifiable(pages);
  }

  Future<PdfBillPage> _ocrRasterPage({
    required PdfRaster raster,
    required TextRecognizer recognizer,
    required int pageNumber,
  }) async {
    if (raster.width <= 0 || raster.height <= 0 || raster.pixels.isEmpty) {
      return PdfBillPage(pageNumber: pageNumber);
    }

    final tempPath = p.join(
      Directory.systemTemp.path,
      'leakguard_pdf_bill_${DateTime.now().microsecondsSinceEpoch}_p$pageNumber.png',
    );
    final tempFile = File(tempPath);

    try {
      // Composite transparent PdfRenderer RGBA onto opaque #FFFFFF RGB PNG
      // so ML Kit sees crisp dark ink on white paper.
      // ignore: invalid_use_of_visible_for_testing_member
      final pngBytes = MlKitOcrEngine.encodeRgbaOnWhiteToPng(
        rgbaPixels: raster.pixels,
        width: raster.width,
        height: raster.height,
      );
      await tempFile.writeAsBytes(pngBytes, flush: true);

      final inputImage = InputImage.fromFilePath(tempPath);
      final recognized = await recognizer.processImage(inputImage);

      final lines = <PdfBillTextLine>[];
      for (final block in recognized.blocks) {
        for (final line in block.lines) {
          final text = line.text.trim();
          if (text.isEmpty) {
            continue;
          }
          final box = line.boundingBox;
          lines.add(
            PdfBillTextLine(
              text: text,
              left: box.left,
              top: box.top,
              right: box.right,
              bottom: box.bottom,
              angle: line.angle,
            ),
          );
        }
      }

      return PdfBillPage(
        pageNumber: pageNumber,
        pageWidth: raster.width.toDouble(),
        pageHeight: raster.height.toDouble(),
        lines: List<PdfBillTextLine>.unmodifiable(lines),
        rawText: recognized.text,
      );
    } finally {
      if (await tempFile.exists()) {
        try {
          await tempFile.delete();
        } catch (_) {
          // Best-effort cleanup of temp PNG.
        }
      }
    }
  }
}
