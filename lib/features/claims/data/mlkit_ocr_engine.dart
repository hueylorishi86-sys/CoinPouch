import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:printing/printing.dart';

import '../domain/ocr_engine_port.dart';
import '../domain/receipt_parser.dart';

/// Offline on-device OCR engine backed by Google ML Kit (`chinese` primary +
/// `latin` fallback/preference for non-CJK receipts) and `printing`
/// (`Printing.raster` via native `PdfRenderer`) for serial page-by-page PDF OCR.
final class MlKitOcrEngine implements OcrEnginePort {
  MlKitOcrEngine({
    this.maxPdfPages = 3,
    this.pdfRenderDpi = 220,
  });

  final int maxPdfPages;
  final int pdfRenderDpi;

  TextRecognizer? _chineseRecognizer;
  TextRecognizer? _latinRecognizer;
  bool _closed = false;

  static final RegExp _cjkChar = RegExp(r'[\u4E00-\u9FFF\u3400-\u4DBF]');

  TextRecognizer _getChineseRecognizer() {
    _ensureOpen();
    return _chineseRecognizer ??= TextRecognizer(
      script: TextRecognitionScript.chinese,
    );
  }

  TextRecognizer _getLatinRecognizer() {
    _ensureOpen();
    return _latinRecognizer ??= TextRecognizer(
      script: TextRecognitionScript.latin,
    );
  }

  @override
  Future<OcrDocument> recognizeImage(String absoluteImagePath) async {
    _ensureOpen();
    final file = File(absoluteImagePath);
    if (!await file.exists()) {
      throw FileSystemException('OCR image file not found.', absoluteImagePath);
    }

    final inputImage = InputImage.fromFilePath(absoluteImagePath);

    RecognizedText? chineseResult;
    Object? chineseError;
    try {
      chineseResult = await _getChineseRecognizer().processImage(inputImage);
    } catch (error) {
      chineseError = error;
    }

    final chineseText = chineseResult?.text.trim() ?? '';
    final hasCjk = _cjkChar.hasMatch(chineseText);

    RecognizedText? latinResult;
    if (chineseResult == null || chineseText.isEmpty || !hasCjk) {
      try {
        latinResult = await _getLatinRecognizer().processImage(inputImage);
      } catch (_) {
        // Keep chineseResult if Latin recognizer fails.
      }
    }

    final RecognizedText? selected;
    if (chineseResult != null && latinResult != null) {
      final latinText = latinResult.text.trim();
      if (hasCjk) {
        selected = chineseResult;
      } else if (latinText.isNotEmpty && latinText.length * 100 >= chineseText.length * 85) {
        // For non-CJK English/European receipts, the Latin model yields cleaner
        // punctuation, currency symbols, and spacing.
        selected = latinResult;
      } else {
        selected = chineseResult;
      }
    } else if (chineseResult != null) {
      selected = chineseResult;
    } else if (latinResult != null) {
      selected = latinResult;
    } else if (chineseError != null) {
      return const OcrDocument(
        fullText: '',
        sourceHint: OcrSourceHint.image,
      );
    } else {
      selected = null;
    }

    if (selected == null) {
      return const OcrDocument(
        fullText: '',
        sourceHint: OcrSourceHint.image,
      );
    }

    return _toOcrDocument(selected);
  }

  @override
  Future<OcrDocument> extractFromPdf(String absolutePdfPath) async {
    _ensureOpen();
    final file = File(absolutePdfPath);
    if (!await file.exists()) {
      throw FileSystemException('OCR PDF file not found.', absolutePdfPath);
    }

    final pdfBytes = await file.readAsBytes();
    if (pdfBytes.isEmpty) {
      return const OcrDocument(
        fullText: '',
        sourceHint: OcrSourceHint.pdfText,
      );
    }

    final ocrTexts = <String>[];
    final ocrBlocks = <OcrTextBlock>[];
    var processedPages = 0;

    // Rasterize strictly serially (concurrency == 1) via native PdfRenderer
    // and feed each temporary PNG into offline ML Kit OCR.
    await for (final raster in Printing.raster(
      pdfBytes,
      dpi: pdfRenderDpi.toDouble(),
    )) {
      if (processedPages >= maxPdfPages) {
        break;
      }
      final pageDoc = await _ocrPdfRaster(raster, pageIndex: processedPages);
      processedPages++;
      if (pageDoc != null && pageDoc.fullText.trim().isNotEmpty) {
        ocrTexts.add(pageDoc.fullText.trim());
        ocrBlocks.addAll(pageDoc.blocks);
      }
    }

    return OcrDocument(
      fullText: ocrTexts.join('\n'),
      blocks: List<OcrTextBlock>.unmodifiable(ocrBlocks),
      sourceHint: OcrSourceHint.image,
    );
  }

  Future<OcrDocument?> _ocrPdfRaster(
    PdfRaster raster, {
    required int pageIndex,
  }) async {
    if (raster.width <= 0 || raster.height <= 0 || raster.pixels.isEmpty) {
      return null;
    }

    final tempPath = p.join(
      Directory.systemTemp.path,
      'leakguard_pdf_ocr_${DateTime.now().microsecondsSinceEpoch}_$pageIndex.png',
    );
    final tempFile = File(tempPath);

    try {
      final pngBytes = _encodeRgbaToPng(raster);
      await tempFile.writeAsBytes(pngBytes, flush: true);
      return await recognizeImage(tempPath);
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

  List<int> _encodeRgbaToPng(PdfRaster raster) {
    return encodeRgbaOnWhiteToPng(
      rgbaPixels: raster.pixels,
      width: raster.width,
      height: raster.height,
    );
  }

  /// Composites an RGBA8888 PDF raster buffer onto an opaque white (`#FFFFFF`)
  /// 3-channel RGB canvas and encodes PNG bytes.
  ///
  /// Android `PdfRenderer` renders PDF pages onto a transparent `ARGB_8888`
  /// bitmap (`0x00000000`). Without flattening onto white, ML Kit strips alpha
  /// and sees dark text on a black background.
  @visibleForTesting
  static Uint8List encodeRgbaOnWhiteToPng({
    required Uint8List rgbaPixels,
    required int width,
    required int height,
  }) {
    final pixelCount = width * height;
    final rgbBytes = Uint8List(pixelCount * 3);
    final availablePixels = rgbaPixels.length ~/ 4;
    final limit = pixelCount < availablePixels ? pixelCount : availablePixels;

    for (var i = 0; i < limit; i++) {
      final src = i * 4;
      final dst = i * 3;
      final r = rgbaPixels[src];
      final g = rgbaPixels[src + 1];
      final b = rgbaPixels[src + 2];
      final a = rgbaPixels[src + 3];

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
        // Android PdfRenderer ARGB_8888 & iOS CGContext output premultiplied
        // RGBA (r/g/b <= a); fall back to straight-alpha blend if any channel > a.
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

    // Fill any remaining pixels (if buffer was short) with opaque white.
    for (var i = limit; i < pixelCount; i++) {
      final dst = i * 3;
      rgbBytes[dst] = 255;
      rgbBytes[dst + 1] = 255;
      rgbBytes[dst + 2] = 255;
    }

    final rgbImage = img.Image.fromBytes(
      width: width,
      height: height,
      bytes: rgbBytes.buffer,
      numChannels: 3,
      order: img.ChannelOrder.rgb,
    );
    return Uint8List.fromList(img.encodePng(rgbImage));
  }

  OcrDocument _toOcrDocument(RecognizedText recognized) {
    var maxX = 0.0;
    var maxY = 0.0;
    for (final block in recognized.blocks) {
      final box = block.boundingBox;
      if (box.right > maxX) maxX = box.right;
      if (box.bottom > maxY) maxY = box.bottom;
    }

    final blocks = recognized.blocks
        .map((block) {
          final box = block.boundingBox;
          final rect = (maxX > 0 && maxY > 0)
              ? OcrRect(
                  left: (box.left / maxX).clamp(0.0, 1.0),
                  top: (box.top / maxY).clamp(0.0, 1.0),
                  right: (box.right / maxX).clamp(0.0, 1.0),
                  bottom: (box.bottom / maxY).clamp(0.0, 1.0),
                )
              : null;
          return OcrTextBlock(
            text: block.text,
            lines: block.lines.map((line) => line.text).toList(growable: false),
            boundingBox: rect,
          );
        })
        .toList(growable: false);

    return OcrDocument(
      fullText: recognized.text,
      blocks: List<OcrTextBlock>.unmodifiable(blocks),
      sourceHint: OcrSourceHint.image,
    );
  }

  void _ensureOpen() {
    if (_closed) {
      throw StateError('MlKitOcrEngine has already been closed.');
    }
  }

  /// Releases native ML Kit recognizer resources.
  Future<void> close() async {
    if (_closed) {
      return;
    }
    _closed = true;
    final cn = _chineseRecognizer;
    final latin = _latinRecognizer;
    _chineseRecognizer = null;
    _latinRecognizer = null;
    if (cn != null) {
      await cn.close();
    }
    if (latin != null) {
      await latin.close();
    }
  }
}
