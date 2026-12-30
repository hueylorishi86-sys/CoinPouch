import 'receipt_parser.dart';

/// Platform port for offline on-device image OCR and PDF text extraction.
abstract interface class OcrEnginePort {
  Future<OcrDocument> recognizeImage(String absoluteImagePath);

  Future<OcrDocument> extractFromPdf(String absolutePdfPath);
}
