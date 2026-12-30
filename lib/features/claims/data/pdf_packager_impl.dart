import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';
import '../domain/pdf_packager.dart';

/// Callback type for writing bytes to the atomic `.tmp` target file.
typedef TempFileWriter = Future<void> Function(File tempFile, Uint8List bytes);

/// Concrete OOM-safe implementation of [PdfPackager].
///
/// Guarantees:
/// - Strict serial processing (`concurrency == 1`, never `Future.wait`).
/// - Pre-flight page count & file size checks before rasterizing attachments.
/// - Auto-paginated A4 cover table (`pw.MultiPage`) using embedded CJK TTFs.
/// - Expense-ordered 1-up / 2-up attachment packaging with partial-page flush
///   before PDFs, placeholders, or end-of-pack.
/// - Atomic `.tmp` write with cleanup on failure.
final class PdfPackagerImpl implements PdfPackager {
  const PdfPackagerImpl({
    required this.imageDownscaler,
    required this.pdfRasterizer,
    @visibleForTesting this.writeTempFile,
  });

  final ImageDownscaler imageDownscaler;
  final PdfPageRasterizer pdfRasterizer;
  final TempFileWriter? writeTempFile;

  // A4 portrait geometry (595.28 x 841.89 pt, 28 pt margins -> 539.28 x 785.89 pt)
  static const double _pageMarginPt = 28.0;
  static const double _contentWidthPt = 539.28;
  static const double _oneUpTitleHeightPt = 24.0;
  static const double _oneUpSpacerPt = 8.0;
  static const double _oneUpImageHeightPt = 753.89;
  static const double _twoUpTitleHeightPt = 20.0;
  static const double _twoUpImageHeightPt = 360.0;
  static const double _twoUpDividerHeightPt = 16.0;

  @override
  Future<PdfExportResult> package(
    PdfExportRequest request, {
    void Function(PdfExportProgress progress)? onProgress,
  }) async {
    final config = request.config;
    final isZh = _isChineseLocale(config.locale);

    if (request.items.isEmpty) {
      throw const PdfExportException(
        PdfExportErrorCode.emptyProject,
        'Cannot export an empty reimbursement project.',
      );
    }

    final (regularFont, boldFont) = _loadFonts(request.fontBundle);

    // Deterministic expense ordering (incurredAt ASC, createdAt ASC, id ASC)
    final sortedItems = List<ExpenseItem>.of(request.items)
      ..sort((a, b) {
        final dateCmp = a.incurredAtUtc.compareTo(b.incurredAtUtc);
        if (dateCmp != 0) {
          return dateCmp;
        }
        final createdCmp = a.createdAtUtc.compareTo(b.createdAtUtc);
        if (createdCmp != 0) {
          return createdCmp;
        }
        return a.id.compareTo(b.id);
      });

    var missingAttachmentExpenseCount = 0;
    for (final item in sortedItems) {
      final attachments = request.attachmentsByExpenseId[item.id];
      if (attachments == null || attachments.isEmpty) {
        missingAttachmentExpenseCount++;
      }
    }

    // -----------------------------------------------------------------------
    // Step 1: Pre-flight scan (strictly serial, ZERO image/PDF rasterization)
    // -----------------------------------------------------------------------
    final workItems = <_AttachmentWorkItem>[];
    final warnings = <String>[];
    var plannedAttachmentPages = 0;
    var attachmentWorkUnits = 0;
    var pendingPlannedTwoUp = false;

    void flushPlannedTwoUp() {
      if (pendingPlannedTwoUp) {
        plannedAttachmentPages++;
        pendingPlannedTwoUp = false;
      }
    }

    void checkPreFlightPageLimit() {
      final minCoverPages = config.includeCoverPage ? 1 : 0;
      final minTotalPages = minCoverPages + plannedAttachmentPages + (pendingPlannedTwoUp ? 1 : 0);
      if (minTotalPages > config.maxTotalPages) {
        throw PdfExportException(
          PdfExportErrorCode.pageLimitExceeded,
          'Planned PDF page count ($minTotalPages) exceeds maxTotalPages (${config.maxTotalPages}).',
        );
      }
    }

    for (var i = 0; i < sortedItems.length; i++) {
      final expense = sortedItems[i];
      final expenseIndex = i + 1;
      final rawAttachments = request.attachmentsByExpenseId[expense.id];
      if (rawAttachments == null || rawAttachments.isEmpty) {
        continue;
      }

      final sortedAttachments = List<AttachmentFile>.of(rawAttachments)
        ..sort((a, b) {
          final orderCmp = a.sortOrder.compareTo(b.sortOrder);
          if (orderCmp != 0) {
            return orderCmp;
          }
          final createdCmp = a.createdAtUtc.compareTo(b.createdAtUtc);
          if (createdCmp != 0) {
            return createdCmp;
          }
          return a.id.compareTo(b.id);
        });

      for (final att in sortedAttachments) {
        final resolvedPath = request.resolvedPathsByAttachmentId[att.id];
        final bool fileExists =
            resolvedPath != null && resolvedPath.isNotEmpty && await File(resolvedPath).exists();

        if (!fileExists) {
          if (config.missingFilePolicy == MissingFilePolicy.failFast) {
            throw PdfExportException(
              PdfExportErrorCode.attachmentReadFailed,
              'Attachment file not found for attachment ${att.id} (${att.originalFilename}).',
            );
          }
          warnings.add('missing_attachment:${att.id}');
          flushPlannedTwoUp();
          plannedAttachmentPages++;
          attachmentWorkUnits++;
          workItems.add(
            _PlaceholderWorkItem(
              expenseIndex1Based: expenseIndex,
              expense: expense,
              attachment: att,
              reason: resolvedPath == null || resolvedPath.isEmpty
                  ? 'unresolved_path'
                  : 'file_not_found',
            ),
          );
          checkPreFlightPageLimit();
          continue;
        }

        final diskBytes = await File(resolvedPath).length();
        if (att.fileSizeBytes > config.maxInputFileBytes || diskBytes > config.maxInputFileBytes) {
          throw PdfExportException(
            PdfExportErrorCode.fileSizeLimitExceeded,
            'Attachment ${att.originalFilename} exceeds maxInputFileBytes (${config.maxInputFileBytes}).',
          );
        }

        if (att.fileType == AttachmentFileType.image) {
          workItems.add(
            _ImageWorkItem(
              expenseIndex1Based: expenseIndex,
              expense: expense,
              attachment: att,
              absolutePath: resolvedPath,
            ),
          );
          attachmentWorkUnits++;
          if (config.layout == PdfImageLayout.onePerPage) {
            plannedAttachmentPages++;
          } else {
            if (pendingPlannedTwoUp) {
              plannedAttachmentPages++;
              pendingPlannedTwoUp = false;
            } else {
              pendingPlannedTwoUp = true;
            }
          }
          checkPreFlightPageLimit();
        } else {
          // PDF attachment: flush any half-filled 2-up image page first!
          flushPlannedTwoUp();
          final int pageCount;
          try {
            pageCount = await pdfRasterizer.getPageCount(resolvedPath);
          } on PdfExportException catch (e) {
            if (e.code == PdfExportErrorCode.attachmentReadFailed &&
                config.missingFilePolicy == MissingFilePolicy.insertPlaceholderPage) {
              warnings.add('unreadable_attachment:${att.id}');
              plannedAttachmentPages++;
              attachmentWorkUnits++;
              workItems.add(
                _PlaceholderWorkItem(
                  expenseIndex1Based: expenseIndex,
                  expense: expense,
                  attachment: att,
                  reason: e.message,
                ),
              );
              checkPreFlightPageLimit();
              continue;
            }
            rethrow;
          } on FileSystemException catch (e) {
            if (config.missingFilePolicy == MissingFilePolicy.failFast) {
              throw PdfExportException(
                PdfExportErrorCode.attachmentReadFailed,
                'Failed to read PDF attachment ${att.originalFilename}.',
                cause: e,
              );
            }
            warnings.add('unreadable_attachment:${att.id}');
            plannedAttachmentPages++;
            attachmentWorkUnits++;
            workItems.add(
              _PlaceholderWorkItem(
                expenseIndex1Based: expenseIndex,
                expense: expense,
                attachment: att,
                reason: e.message,
              ),
            );
            checkPreFlightPageLimit();
            continue;
          } on Object catch (e) {
            throw PdfExportException(
              PdfExportErrorCode.corruptedAttachment,
              'Failed to inspect PDF attachment ${att.originalFilename}.',
              cause: e,
            );
          }

          if (pageCount <= 0) {
            throw PdfExportException(
              PdfExportErrorCode.corruptedAttachment,
              'PDF attachment ${att.originalFilename} reports 0 pages.',
            );
          }

          plannedAttachmentPages += pageCount;
          attachmentWorkUnits += pageCount;
          workItems.add(
            _PdfWorkItem(
              expenseIndex1Based: expenseIndex,
              expense: expense,
              attachment: att,
              absolutePath: resolvedPath,
              pageCount: pageCount,
            ),
          );
          checkPreFlightPageLimit();
        }
      }
    }
    flushPlannedTwoUp();
    checkPreFlightPageLimit();

    // -----------------------------------------------------------------------
    // Step 2: Build document with embedded TTF fonts & auto-paginated cover
    // -----------------------------------------------------------------------
    final coverUnits = config.includeCoverPage ? 1 : 0;
    final totalUnits = coverUnits + attachmentWorkUnits + 1; // +1 for writing file
    var completedUnits = 0;

    void emitProgress(PdfExportStage stage, {int? expenseIndex}) {
      onProgress?.call(
        PdfExportProgress(
          stage: stage,
          completedUnits: completedUnits,
          totalUnits: totalUnits,
          currentExpenseIndex: expenseIndex,
        ),
      );
    }

    final pdfTheme = pw.ThemeData.withFont(
      base: regularFont,
      bold: boldFont,
      italic: regularFont,
      boldItalic: boldFont,
      fontFallback: <pw.Font>[regularFont],
    );
    final document = pw.Document(
      theme: pdfTheme,
      title: request.project.title,
      creator: 'LeakGuard',
    );

    var coverPages = 0;
    if (config.includeCoverPage) {
      emitProgress(PdfExportStage.coverPage);
      document.addPage(
        _buildCoverMultiPage(
          request: request,
          sortedItems: sortedItems,
          missingAttachmentExpenseCount: missingAttachmentExpenseCount,
          isZh: isZh,
        ),
      );
      coverPages = document.document.pdfPageList.pages.length;

      if (coverPages + plannedAttachmentPages > config.maxTotalPages) {
        throw PdfExportException(
          PdfExportErrorCode.pageLimitExceeded,
          'Total pages (${coverPages + plannedAttachmentPages}) exceeds maxTotalPages (${config.maxTotalPages}).',
        );
      }

      completedUnits++;
      emitProgress(PdfExportStage.coverPage);
    }

    // -----------------------------------------------------------------------
    // Step 3: Strict serial attachment rendering (concurrency == 1)
    // -----------------------------------------------------------------------
    final effectiveDpi = config.targetDpi.clamp(120, 200);
    final effectiveQuality = config.jpegQuality.clamp(60, 92);
    final maxLongEdgePx = config.effectiveMaxImageLongEdgePx;

    var actualAttachmentPages = 0;
    _RenderedImageSlot? pendingTwoUpSlot;

    void flushPendingTwoUpSlot() {
      final slot = pendingTwoUpSlot;
      if (slot == null) {
        return;
      }
      pendingTwoUpSlot = null;
      document.addPage(_buildTwoUpPage(top: slot, bottom: null));
      actualAttachmentPages++;
    }

    for (final workItem in workItems) {
      switch (workItem) {
        case _ImageWorkItem():
          final DownscaledImage downscaled;
          try {
            downscaled = await imageDownscaler.downscaleToJpeg(
              absoluteFilePath: workItem.absolutePath,
              maxLongEdgePx: maxLongEdgePx,
              jpegQuality: effectiveQuality,
            );
          } on PdfExportException catch (e) {
            if (e.code == PdfExportErrorCode.attachmentReadFailed &&
                config.missingFilePolicy == MissingFilePolicy.insertPlaceholderPage) {
              warnings.add('unreadable_attachment:${workItem.attachment.id}');
              flushPendingTwoUpSlot();
              document.addPage(
                _buildPlaceholderPage(
                  expenseIndex1Based: workItem.expenseIndex1Based,
                  expense: workItem.expense,
                  attachment: workItem.attachment,
                  isZh: isZh,
                ),
              );
              actualAttachmentPages++;
              completedUnits++;
              emitProgress(
                PdfExportStage.processingAttachment,
                expenseIndex: workItem.expenseIndex1Based,
              );
              continue;
            }
            rethrow;
          } on Object catch (e) {
            throw PdfExportException(
              PdfExportErrorCode.corruptedAttachment,
              'Failed to process image attachment ${workItem.attachment.originalFilename}.',
              cause: e,
            );
          }

          final slot = _RenderedImageSlot(
            caption: _buildAttachmentCaption(
              expenseIndex1Based: workItem.expenseIndex1Based,
              expense: workItem.expense,
              filename: workItem.attachment.originalFilename,
              isZh: isZh,
            ),
            jpegBytes: downscaled.jpegBytes,
          );

          if (config.layout == PdfImageLayout.onePerPage) {
            document.addPage(_buildOneUpPage(slot));
            actualAttachmentPages++;
          } else {
            if (pendingTwoUpSlot == null) {
              pendingTwoUpSlot = slot;
            } else {
              final top = pendingTwoUpSlot!;
              pendingTwoUpSlot = null;
              document.addPage(_buildTwoUpPage(top: top, bottom: slot));
              actualAttachmentPages++;
            }
          }

          completedUnits++;
          emitProgress(
            PdfExportStage.processingAttachment,
            expenseIndex: workItem.expenseIndex1Based,
          );

        case _PdfWorkItem():
          flushPendingTwoUpSlot();
          for (var pageIdx = 0; pageIdx < workItem.pageCount; pageIdx++) {
            final DownscaledImage rasterized;
            try {
              rasterized = await pdfRasterizer.rasterizePageToJpeg(
                absolutePdfPath: workItem.absolutePath,
                pageIndexZeroBased: pageIdx,
                dpi: effectiveDpi,
                jpegQuality: effectiveQuality,
              );
            } on PdfExportException {
              rethrow;
            } on Object catch (e) {
              throw PdfExportException(
                PdfExportErrorCode.corruptedAttachment,
                'Failed to rasterize PDF page ${pageIdx + 1} of ${workItem.attachment.originalFilename}.',
                cause: e,
              );
            }

            final slot = _RenderedImageSlot(
              caption: _buildAttachmentCaption(
                expenseIndex1Based: workItem.expenseIndex1Based,
                expense: workItem.expense,
                filename: workItem.attachment.originalFilename,
                pageNumber1Based: pageIdx + 1,
                totalPdfPages: workItem.pageCount,
                isZh: isZh,
              ),
              jpegBytes: rasterized.jpegBytes,
            );
            document.addPage(_buildOneUpPage(slot));
            actualAttachmentPages++;

            completedUnits++;
            emitProgress(
              PdfExportStage.processingAttachment,
              expenseIndex: workItem.expenseIndex1Based,
            );
          }

        case _PlaceholderWorkItem():
          flushPendingTwoUpSlot();
          document.addPage(
            _buildPlaceholderPage(
              expenseIndex1Based: workItem.expenseIndex1Based,
              expense: workItem.expense,
              attachment: workItem.attachment,
              isZh: isZh,
            ),
          );
          actualAttachmentPages++;

          completedUnits++;
          emitProgress(
            PdfExportStage.processingAttachment,
            expenseIndex: workItem.expenseIndex1Based,
          );
      }
    }

    flushPendingTwoUpSlot();

    // -----------------------------------------------------------------------
    // Step 4: Save & atomically write via `.tmp` rename
    // -----------------------------------------------------------------------
    emitProgress(PdfExportStage.writingFile);

    final Uint8List pdfBytes;
    try {
      pdfBytes = await document.save();
    } on Object catch (e) {
      throw PdfExportException(
        PdfExportErrorCode.diskWriteFailed,
        'Failed to serialize PDF document.',
        cause: e,
      );
    }

    final targetFile = File(request.outputFilePath);
    final tempFile = File('${request.outputFilePath}.tmp');
    try {
      await targetFile.parent.create(recursive: true);
      if (writeTempFile != null) {
        await writeTempFile!(tempFile, pdfBytes);
      } else {
        await tempFile.writeAsBytes(pdfBytes, flush: true);
      }
      await tempFile.rename(targetFile.path);
    } on Object catch (e) {
      if (await tempFile.exists()) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }
      throw PdfExportException(
        PdfExportErrorCode.diskWriteFailed,
        'Failed to write PDF file to ${request.outputFilePath}.',
        cause: e,
      );
    }

    completedUnits = totalUnits;
    emitProgress(PdfExportStage.done);

    return PdfExportResult(
      outputFilePath: request.outputFilePath,
      totalPages: coverPages + actualAttachmentPages,
      coverPages: coverPages,
      attachmentPages: actualAttachmentPages,
      missingAttachmentExpenseCount: missingAttachmentExpenseCount,
      fileSizeBytes: pdfBytes.length,
      warnings: List<String>.unmodifiable(warnings),
    );
  }

  static (pw.Font, pw.Font) _loadFonts(PdfFontBundle bundle) {
    if (bundle.regularTtfBytes.isEmpty || bundle.boldTtfBytes.isEmpty) {
      throw const PdfExportException(
        PdfExportErrorCode.missingFontAsset,
        'PdfFontBundle must contain non-empty regular and bold TTF font bytes.',
      );
    }
    try {
      final regular = pw.Font.ttf(ByteData.sublistView(bundle.regularTtfBytes));
      final bold = pw.Font.ttf(ByteData.sublistView(bundle.boldTtfBytes));
      return (regular, bold);
    } on Object catch (e) {
      throw PdfExportException(
        PdfExportErrorCode.missingFontAsset,
        'Failed to parse TTF bytes in PdfFontBundle.',
        cause: e,
      );
    }
  }

  static pw.MultiPage _buildCoverMultiPage({
    required PdfExportRequest request,
    required List<ExpenseItem> sortedItems,
    required int missingAttachmentExpenseCount,
    required bool isZh,
  }) {
    final project = request.project;
    final totalConverted = Money.sum(
      sortedItems.map((e) => e.convertedAmount),
      currencyCode: project.baseCurrency,
    );
    final originalTotalsByCurrency = Money.sumByCurrency(sortedItems.map((e) => e.amount));

    final headers = isZh
        ? <String>[
            '#',
            '日期',
            '类别',
            '商户/事由',
            '原币金额',
            '折算(${project.baseCurrency})',
            '发票号码',
            '附件',
          ]
        : <String>[
            '#',
            'Date',
            'Category',
            'Merchant',
            'Original',
            'Converted (${project.baseCurrency})',
            'Invoice No.',
            'Receipt',
          ];

    final rows = <List<String>>[
      for (var i = 0; i < sortedItems.length; i++)
        _buildCoverRow(
          index1Based: i + 1,
          item: sortedItems[i],
          attachmentCount: request.attachmentsByExpenseId[sortedItems[i].id]?.length ?? 0,
          isZh: isZh,
        ),
    ];

    final breakdownText = originalTotalsByCurrency.entries
        .map((e) => '${e.key} ${e.value.format(includeSymbol: true)}')
        .join('  |  ');

    return pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(_pageMarginPt),
      maxPages: request.config.maxTotalPages,
      header: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Expanded(
                child: pw.Text(
                  project.title,
                  style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
                ),
              ),
              pw.Text(
                isZh
                    ? '导出日期: ${_formatUtcDate(request.exportedAtUtc)}'
                    : 'Exported: ${_formatUtcDate(request.exportedAtUtc)}',
                style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
              ),
            ],
          ),
          pw.SizedBox(height: 6),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              border: pw.Border.all(color: PdfColors.grey300, width: 0.6),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      isZh
                          ? '状态: ${_localizeStatus(project.status, true)}  |  共 ${sortedItems.length} 笔  |  缺票 $missingAttachmentExpenseCount 笔'
                          : 'Status: ${_localizeStatus(project.status, false)}  |  Items: ${sortedItems.length}  |  Missing: $missingAttachmentExpenseCount',
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                    if (originalTotalsByCurrency.length > 1) ...[
                      pw.SizedBox(height: 2),
                      pw.Text(
                        isZh ? '原币汇总: $breakdownText' : 'By Currency: $breakdownText',
                        style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
                      ),
                    ],
                  ],
                ),
                pw.Text(
                  isZh
                      ? '报销总额: ${totalConverted.format(showCode: true)}'
                      : 'Total: ${totalConverted.format(showCode: true)}',
                  style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 10),
        ],
      ),
      footer: (context) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 8),
        padding: const pw.EdgeInsets.only(top: 4),
        decoration: const pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(color: PdfColors.grey300, width: 0.5)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              isZh ? '报账卫士 LeakGuard · 离线报销单' : 'LeakGuard · Offline Reimbursement Pack',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
            ),
            pw.Text(
              isZh
                  ? '第 ${context.pageNumber} / ${context.pagesCount} 页'
                  : 'Page ${context.pageNumber} of ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
            ),
          ],
        ),
      ),
      build: (context) => <pw.Widget>[
        pw.TableHelper.fromTextArray(
          headers: headers,
          data: rows,
          headerHeight: 24,
          cellHeight: 22,
          headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
          cellStyle: const pw.TextStyle(fontSize: 8.5),
          cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5),
          border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
          columnWidths: const <int, pw.TableColumnWidth>{
            0: pw.FixedColumnWidth(24),
            1: pw.FixedColumnWidth(56),
            2: pw.FixedColumnWidth(46),
            3: pw.FlexColumnWidth(2.4),
            4: pw.FixedColumnWidth(66),
            5: pw.FixedColumnWidth(72),
            6: pw.FlexColumnWidth(1.8),
            7: pw.FixedColumnWidth(44),
          },
          cellAlignments: const <int, pw.Alignment>{
            0: pw.Alignment.center,
            1: pw.Alignment.center,
            2: pw.Alignment.center,
            3: pw.Alignment.centerLeft,
            4: pw.Alignment.centerRight,
            5: pw.Alignment.centerRight,
            6: pw.Alignment.centerLeft,
            7: pw.Alignment.center,
          },
        ),
      ],
    );
  }

  static List<String> _buildCoverRow({
    required int index1Based,
    required ExpenseItem item,
    required int attachmentCount,
    required bool isZh,
  }) {
    return <String>[
      '$index1Based',
      _formatUtcDate(item.incurredAtUtc),
      _localizeCategory(item.category, isZh),
      item.merchant.isEmpty ? '-' : item.merchant,
      item.amount.format(showCode: item.amount.currencyCode != item.convertedAmount.currencyCode),
      item.convertedAmount.format(),
      (item.invoiceNumber ?? '').isEmpty ? '-' : item.invoiceNumber!,
      attachmentCount > 0
          ? (isZh ? '已附($attachmentCount)' : 'Yes($attachmentCount)')
          : (isZh ? '缺票' : 'Missing'),
    ];
  }

  static pw.Page _buildOneUpPage(_RenderedImageSlot slot) {
    final memoryImage = pw.MemoryImage(slot.jpegBytes);
    return pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(_pageMarginPt),
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Container(
            height: _oneUpTitleHeightPt,
            alignment: pw.Alignment.centerLeft,
            padding: const pw.EdgeInsets.symmetric(horizontal: 8),
            decoration: const pw.BoxDecoration(
              color: PdfColors.grey100,
              border: pw.Border(left: pw.BorderSide(color: PdfColors.blueGrey700, width: 3)),
            ),
            child: pw.Text(
              slot.caption,
              style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold),
              maxLines: 1,
            ),
          ),
          pw.SizedBox(height: _oneUpSpacerPt),
          pw.SizedBox(
            width: _contentWidthPt,
            height: _oneUpImageHeightPt,
            child: pw.Center(
              child: pw.Image(memoryImage, fit: pw.BoxFit.contain),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Page _buildTwoUpPage({
    required _RenderedImageSlot top,
    required _RenderedImageSlot? bottom,
  }) {
    return pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(_pageMarginPt),
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          _buildTwoUpSlotWidget(top),
          pw.SizedBox(
            height: _twoUpDividerHeightPt,
            child: pw.Center(
              child: pw.CustomPaint(
                size: const PdfPoint(_contentWidthPt, 1),
                painter: (canvas, size) {
                  canvas
                    ..setStrokeColor(PdfColors.grey500)
                    ..setLineWidth(0.7)
                    ..setLineDashPattern(const <double>[4, 4])
                    ..drawLine(0, 0.5, size.x, 0.5)
                    ..strokePath();
                },
              ),
            ),
          ),
          if (bottom != null)
            _buildTwoUpSlotWidget(bottom)
          else
            pw.SizedBox(height: _twoUpTitleHeightPt + _twoUpImageHeightPt),
        ],
      ),
    );
  }

  static pw.Widget _buildTwoUpSlotWidget(_RenderedImageSlot slot) {
    final memoryImage = pw.MemoryImage(slot.jpegBytes);
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Container(
          height: _twoUpTitleHeightPt,
          alignment: pw.Alignment.centerLeft,
          padding: const pw.EdgeInsets.symmetric(horizontal: 6),
          decoration: const pw.BoxDecoration(
            color: PdfColors.grey100,
            border: pw.Border(left: pw.BorderSide(color: PdfColors.blueGrey700, width: 2.5)),
          ),
          child: pw.Text(
            slot.caption,
            style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
            maxLines: 1,
          ),
        ),
        pw.SizedBox(
          width: _contentWidthPt,
          height: _twoUpImageHeightPt,
          child: pw.Center(
            child: pw.Image(memoryImage, fit: pw.BoxFit.contain),
          ),
        ),
      ],
    );
  }

  static pw.Page _buildPlaceholderPage({
    required int expenseIndex1Based,
    required ExpenseItem expense,
    required AttachmentFile attachment,
    required bool isZh,
  }) {
    final title = _buildAttachmentCaption(
      expenseIndex1Based: expenseIndex1Based,
      expense: expense,
      filename: attachment.originalFilename,
      isZh: isZh,
    );
    return pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(_pageMarginPt),
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Container(
            height: _oneUpTitleHeightPt,
            alignment: pw.Alignment.centerLeft,
            padding: const pw.EdgeInsets.symmetric(horizontal: 8),
            color: PdfColors.amber50,
            child: pw.Text(
              title,
              style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold),
              maxLines: 1,
            ),
          ),
          pw.SizedBox(height: 24),
          pw.Expanded(
            child: pw.Container(
              alignment: pw.Alignment.center,
              padding: const pw.EdgeInsets.all(24),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.amber700, width: 1.2),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                color: PdfColors.amber50,
              ),
              child: pw.Column(
                mainAxisSize: pw.MainAxisSize.min,
                children: [
                  pw.Text(
                    isZh ? '票据附件原件缺失或无法读取' : 'Receipt Attachment File Missing or Unreadable',
                    style: pw.TextStyle(
                      fontSize: 14,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.amber900,
                    ),
                  ),
                  pw.SizedBox(height: 10),
                  pw.Text(
                    isZh
                        ? '关联费用序号: #$expenseIndex1Based (${expense.merchant})'
                        : 'Expense Item: #$expenseIndex1Based (${expense.merchant})',
                    style: const pw.TextStyle(fontSize: 10),
                  ),
                  pw.SizedBox(height: 6),
                  pw.Text(
                    isZh
                        ? '原始文件名: ${attachment.originalFilename.isEmpty ? attachment.localRelPath : attachment.originalFilename}'
                        : 'Original File: ${attachment.originalFilename.isEmpty ? attachment.localRelPath : attachment.originalFilename}',
                    style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _buildAttachmentCaption({
    required int expenseIndex1Based,
    required ExpenseItem expense,
    required String filename,
    int? pageNumber1Based,
    int? totalPdfPages,
    required bool isZh,
  }) {
    final merchant = expense.merchant.isEmpty ? '-' : expense.merchant;
    final date = _formatUtcDate(expense.incurredAtUtc);
    final amountText = expense.amount.format(showCode: true);
    final pageSuffix = pageNumber1Based != null && totalPdfPages != null
        ? (isZh
              ? ' (第$pageNumber1Based/$totalPdfPages页)'
              : ' (Page $pageNumber1Based/$totalPdfPages)')
        : '';
    final fileSuffix = filename.isNotEmpty ? ' · $filename' : '';
    return '#$expenseIndex1Based · $date · $merchant · $amountText$fileSuffix$pageSuffix';
  }

  static bool _isChineseLocale(String locale) => locale.trim().toLowerCase().startsWith('zh');

  static String _formatUtcDate(DateTime dateTime) {
    final utc = dateTime.toUtc();
    final y = utc.year.toString().padLeft(4, '0');
    final m = utc.month.toString().padLeft(2, '0');
    final d = utc.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String _localizeStatus(ProjectStatus status, bool isZh) => switch (status) {
    ProjectStatus.draft => isZh ? '草稿' : 'Draft',
    ProjectStatus.pending => isZh ? '待报销' : 'Pending',
    ProjectStatus.submitted => isZh ? '已提交' : 'Submitted',
    ProjectStatus.reimbursed => isZh ? '已报销' : 'Reimbursed',
  };

  static String _localizeCategory(ExpenseCategory category, bool isZh) => switch (category) {
    ExpenseCategory.transport => isZh ? '交通' : 'Transport',
    ExpenseCategory.meal => isZh ? '餐饮' : 'Meal',
    ExpenseCategory.lodging => isZh ? '住宿' : 'Lodging',
    ExpenseCategory.office => isZh ? '办公' : 'Office',
    ExpenseCategory.telecom => isZh ? '通讯' : 'Telecom',
    ExpenseCategory.other => isZh ? '其他' : 'Other',
  };
}

sealed class _AttachmentWorkItem {
  const _AttachmentWorkItem({
    required this.expenseIndex1Based,
    required this.expense,
    required this.attachment,
  });

  final int expenseIndex1Based;
  final ExpenseItem expense;
  final AttachmentFile attachment;
}

final class _ImageWorkItem extends _AttachmentWorkItem {
  const _ImageWorkItem({
    required super.expenseIndex1Based,
    required super.expense,
    required super.attachment,
    required this.absolutePath,
  });

  final String absolutePath;
}

final class _PdfWorkItem extends _AttachmentWorkItem {
  const _PdfWorkItem({
    required super.expenseIndex1Based,
    required super.expense,
    required super.attachment,
    required this.absolutePath,
    required this.pageCount,
  });

  final String absolutePath;
  final int pageCount;
}

final class _PlaceholderWorkItem extends _AttachmentWorkItem {
  const _PlaceholderWorkItem({
    required super.expenseIndex1Based,
    required super.expense,
    required super.attachment,
    required this.reason,
  });

  final String reason;
}

final class _RenderedImageSlot {
  const _RenderedImageSlot({
    required this.caption,
    required this.jpegBytes,
  });

  final String caption;
  final Uint8List jpegBytes;
}
