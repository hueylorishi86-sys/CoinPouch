import 'dart:typed_data';

import 'package:flutter/foundation.dart' show immutable;

import '../../../core/domain/domain.dart';

/// Image placement density per A4 attachment page.
enum PdfImageLayout { onePerPage, twoPerPage }

/// Policy when an attachment file is missing or unreadable on disk.
enum MissingFilePolicy {
  /// Insert a clearly labeled A4 placeholder notice page and record a warning.
  insertPlaceholderPage,

  /// Abort export immediately with [PdfExportErrorCode.attachmentReadFailed].
  failFast,
}

/// Monotonic progress stages emitted by [PdfPackager.package].
enum PdfExportStage { coverPage, processingAttachment, writingFile, done }

/// Structured error codes for [PdfExportException].
enum PdfExportErrorCode {
  emptyProject,
  missingFontAsset,
  attachmentReadFailed,
  corruptedAttachment,
  fileSizeLimitExceeded,
  pageLimitExceeded,
  diskWriteFailed,
}

/// Domain exception thrown when PDF reimbursement packaging fails.
final class PdfExportException implements Exception {
  const PdfExportException(this.code, this.message, {this.cause});

  final PdfExportErrorCode code;
  final String message;
  final Object? cause;

  @override
  String toString() => 'PdfExportException(${code.name}): $message';
}

/// Memory-bounded JPEG-encoded image returned by [ImageDownscaler] and
/// [PdfPageRasterizer].
@immutable
final class DownscaledImage {
  const DownscaledImage({
    required this.jpegBytes,
    required this.widthPx,
    required this.heightPx,
  });

  final Uint8List jpegBytes;
  final int widthPx;
  final int heightPx;
}

/// Embedded TTF font bytes (regular + bold) required for CJK/Unicode PDF text.
@immutable
final class PdfFontBundle {
  const PdfFontBundle({
    required this.regularTtfBytes,
    required this.boldTtfBytes,
  });

  final Uint8List regularTtfBytes;
  final Uint8List boldTtfBytes;
}

/// Injectable adapter for memory-bounded image downscaling.
abstract interface class ImageDownscaler {
  Future<DownscaledImage> downscaleToJpeg({
    required String absoluteFilePath,
    required int maxLongEdgePx,
    required int jpegQuality,
  });
}

/// Injectable adapter for page-by-page PDF rasterization.
///
/// Implementations MUST release native bitmap memory immediately after
/// encoding each page.
abstract interface class PdfPageRasterizer {
  Future<int> getPageCount(String absolutePdfPath);

  Future<DownscaledImage> rasterizePageToJpeg({
    required String absolutePdfPath,
    required int pageIndexZeroBased,
    required int dpi,
    required int jpegQuality,
  });
}

/// Configuration for A4 reimbursement PDF export and memory guardrails.
@immutable
final class PdfExportConfig {
  const PdfExportConfig({
    this.layout = PdfImageLayout.twoPerPage,
    this.targetDpi = 150,
    this.jpegQuality = 82,
    this.includeCoverPage = true,
    this.missingFilePolicy = MissingFilePolicy.insertPlaceholderPage,
    this.maxTotalPages = 200,
    this.maxInputFileBytes = 25 * 1024 * 1024,
    this.locale = 'zh_CN',
  });

  final PdfImageLayout layout;
  final int targetDpi;
  final int jpegQuality;
  final bool includeCoverPage;
  final MissingFilePolicy missingFilePolicy;
  final int maxTotalPages;
  final int maxInputFileBytes;
  final String locale;

  /// Effective maximum image long-edge resolution in pixels:
  /// 1-up: 1754 px (A4 height at 150 DPI); 2-up: 1240 px (A4 width at 150 DPI).
  int get effectiveMaxImageLongEdgePx => layout == PdfImageLayout.onePerPage ? 1754 : 1240;
}

/// Immutable input payload for [PdfPackager.package].
@immutable
final class PdfExportRequest {
  const PdfExportRequest({
    required this.project,
    required this.items,
    required this.attachmentsByExpenseId,
    required this.resolvedPathsByAttachmentId,
    required this.outputFilePath,
    required this.exportedAtUtc,
    required this.fontBundle,
    this.config = const PdfExportConfig(),
  });

  final ReimbursementProject project;
  final List<ExpenseItem> items;
  final Map<String, List<AttachmentFile>> attachmentsByExpenseId;
  final Map<String, String> resolvedPathsByAttachmentId;
  final String outputFilePath;
  final DateTime exportedAtUtc;
  final PdfFontBundle fontBundle;
  final PdfExportConfig config;
}

/// Progress snapshot emitted monotonically during PDF packaging.
@immutable
final class PdfExportProgress {
  const PdfExportProgress({
    required this.stage,
    required this.completedUnits,
    required this.totalUnits,
    this.currentExpenseIndex,
  });

  final PdfExportStage stage;
  final int completedUnits;
  final int totalUnits;
  final int? currentExpenseIndex;
}

/// Output summary metadata returned by [PdfPackager.package].
@immutable
final class PdfExportResult {
  const PdfExportResult({
    required this.outputFilePath,
    required this.totalPages,
    required this.coverPages,
    required this.attachmentPages,
    required this.missingAttachmentExpenseCount,
    required this.fileSizeBytes,
    this.warnings = const [],
  });

  final String outputFilePath;
  final int totalPages;
  final int coverPages;
  final int attachmentPages;
  final int missingAttachmentExpenseCount;
  final int fileSizeBytes;
  final List<String> warnings;
}

/// OOM-safe reimbursement pack PDF orchestrator contract.
abstract interface class PdfPackager {
  Future<PdfExportResult> package(
    PdfExportRequest request, {
    void Function(PdfExportProgress progress)? onProgress,
  });
}
