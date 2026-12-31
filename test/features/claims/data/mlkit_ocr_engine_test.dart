import 'dart:typed_data';

import 'package:coinpouch/features/claims/data/mlkit_ocr_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  group('MlKitOcrEngine PDF raster white-background compositing', () {
    test('defaults to 220 DPI for crisp Chinese e-invoice OCR', () {
      final engine = MlKitOcrEngine();
      expect(engine.pdfRenderDpi, 220);
    });

    test('flattens transparent Android PdfRenderer RGBA background onto opaque white while keeping dark text', () {
      // 2x2 RGBA8888 buffer simulating Android PdfRenderer output:
      // (0,0): transparent background (0, 0, 0, 0) -> must become opaque white (255, 255, 255)
      // (1,0): opaque black glyph (0, 0, 0, 255) -> must stay black (0, 0, 0)
      // (0,1): 50% premultiplied black anti-aliased edge (0, 0, 0, 128) -> gray (127, 127, 127)
      // (1,1): opaque red stamp (200, 20, 30, 255) -> (200, 20, 30)
      final rgba = Uint8List.fromList(<int>[
        0, 0, 0, 0,
        0, 0, 0, 255,
        0, 0, 0, 128,
        200, 20, 30, 255,
      ]);

      final pngBytes = MlKitOcrEngine.encodeRgbaOnWhiteToPng(
        rgbaPixels: rgba,
        width: 2,
        height: 2,
      );

      final decoded = img.decodePng(pngBytes);
      expect(decoded, isNotNull);
      expect(decoded!.width, 2);
      expect(decoded.height, 2);
      expect(decoded.numChannels, 3); // 3-channel RGB PNG (no alpha channel)

      final bg = decoded.getPixel(0, 0);
      expect(bg.r.toInt(), 255);
      expect(bg.g.toInt(), 255);
      expect(bg.b.toInt(), 255);

      final glyph = decoded.getPixel(1, 0);
      expect(glyph.r.toInt(), 0);
      expect(glyph.g.toInt(), 0);
      expect(glyph.b.toInt(), 0);

      final aaEdge = decoded.getPixel(0, 1);
      expect(aaEdge.r.toInt(), 127);
      expect(aaEdge.g.toInt(), 127);
      expect(aaEdge.b.toInt(), 127);

      final stamp = decoded.getPixel(1, 1);
      expect(stamp.r.toInt(), 200);
      expect(stamp.g.toInt(), 20);
      expect(stamp.b.toInt(), 30);
    });
  });
}
