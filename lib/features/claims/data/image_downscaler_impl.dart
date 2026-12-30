import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../domain/pdf_packager.dart';

/// Memory-bounded JPEG downscaler backed by `package:image`.
///
/// Decodes an image file, bakes EXIF orientation, resizes proportionally to
/// fit within [maxLongEdgePx] if larger, and re-encodes as baseline JPEG.
final class ImageDownscalerImpl implements ImageDownscaler {
  const ImageDownscalerImpl();

  @override
  Future<DownscaledImage> downscaleToJpeg({
    required String absoluteFilePath,
    required int maxLongEdgePx,
    required int jpegQuality,
  }) async {
    if (maxLongEdgePx <= 0) {
      throw ArgumentError.value(
        maxLongEdgePx,
        'maxLongEdgePx',
        'maxLongEdgePx must be strictly positive.',
      );
    }

    final file = File(absoluteFilePath);
    if (!await file.exists()) {
      throw PdfExportException(
        PdfExportErrorCode.attachmentReadFailed,
        'Image attachment file does not exist: $absoluteFilePath',
      );
    }

    final Uint8List sourceBytes;
    try {
      sourceBytes = await file.readAsBytes();
    } on Object catch (error) {
      throw PdfExportException(
        PdfExportErrorCode.attachmentReadFailed,
        'Failed to read image file: $absoluteFilePath',
        cause: error,
      );
    }

    final img.Image? decoded;
    try {
      decoded = img.decodeNamedImage(absoluteFilePath, sourceBytes) ?? img.decodeImage(sourceBytes);
    } on Object catch (error) {
      throw PdfExportException(
        PdfExportErrorCode.corruptedAttachment,
        'Failed to decode image file: $absoluteFilePath',
        cause: error,
      );
    }

    if (decoded == null || decoded.width <= 0 || decoded.height <= 0) {
      throw PdfExportException(
        PdfExportErrorCode.corruptedAttachment,
        'Unsupported or corrupted image file: $absoluteFilePath',
      );
    }

    var processed = img.bakeOrientation(decoded);
    if (processed.width > maxLongEdgePx || processed.height > maxLongEdgePx) {
      if (processed.width >= processed.height) {
        processed = img.copyResize(
          processed,
          width: maxLongEdgePx,
          interpolation: img.Interpolation.linear,
        );
      } else {
        processed = img.copyResize(
          processed,
          height: maxLongEdgePx,
          interpolation: img.Interpolation.linear,
        );
      }
    }

    final quality = jpegQuality.clamp(1, 100);
    final jpegBytes = Uint8List.fromList(img.encodeJpg(processed, quality: quality));
    return DownscaledImage(
      jpegBytes: jpegBytes,
      widthPx: processed.width,
      heightPx: processed.height,
    );
  }
}
