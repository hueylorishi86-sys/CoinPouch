import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/excel_exporter.dart';
import '../domain/pdf_packager.dart';
import 'excel_exporter_impl.dart';
import 'image_downscaler_impl.dart';
import 'pdf_packager_impl.dart';
import 'pdfrx_rasterizer_impl.dart';

/// Riverpod provider for the memory-bounded [ImageDownscaler] adapter.
final imageDownscalerProvider = Provider<ImageDownscaler>((ref) {
  return const ImageDownscalerImpl();
});

/// Riverpod provider for the page-by-page [PdfPageRasterizer] adapter.
final pdfPageRasterizerProvider = Provider<PdfPageRasterizer>((ref) {
  return const PdfrxRasterizerImpl();
});

/// Riverpod provider for the OOM-safe [PdfPackager].
final pdfPackagerProvider = Provider<PdfPackager>((ref) {
  return PdfPackagerImpl(
    imageDownscaler: ref.watch(imageDownscalerProvider),
    pdfRasterizer: ref.watch(pdfPageRasterizerProvider),
  );
});

/// Riverpod provider for the financial `.xlsx` [ExcelExporter].
final excelExporterProvider = Provider<ExcelExporter>((ref) {
  return const ExcelExporterImpl();
});
