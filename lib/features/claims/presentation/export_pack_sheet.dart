import 'dart:async';
import 'dart:io';

import 'package:coinpouch/app/l10n/l10n_extensions.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/security/attachment_vault.dart';
import 'package:coinpouch/core/widgets/widgets.dart';
import 'package:coinpouch/features/claims/data/claims_providers.dart';
import 'package:coinpouch/features/claims/data/export_providers.dart';
import 'package:coinpouch/features/claims/domain/claims_repository.dart';
import 'package:coinpouch/features/claims/domain/excel_exporter.dart';
import 'package:coinpouch/features/claims/domain/pdf_packager.dart';
import 'package:coinpouch/features/settings/presentation/settings_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'claims_ui_helpers.dart';

/// Opens the Material 3 Modal Bottom Sheet for generating and sharing a
/// reimbursement pack (merged A4 PDF + standard `.xlsx` ledger).
Future<void> showExportPackSheet(
  BuildContext context, {
  required ProjectDetail detail,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => ExportPackSheet(detail: detail),
  );
}

enum _ExportSheetPhase { configure, generating, ready, error }

/// Self-contained Material 3 bottom sheet orchestrating [PdfPackager],
/// [ExcelExporter], and [PackSharePort] (`SharePlus.instance.share`).
class ExportPackSheet extends ConsumerStatefulWidget {
  const ExportPackSheet({
    super.key,
    required this.detail,
  });

  final ProjectDetail detail;

  @override
  ConsumerState<ExportPackSheet> createState() => _ExportPackSheetState();
}

class _ExportPackSheetState extends ConsumerState<ExportPackSheet> {
  _ExportSheetPhase _phase = _ExportSheetPhase.configure;
  bool _includePdf = true;
  bool _includeExcel = true;
  PdfImageLayout _pdfLayout = PdfImageLayout.twoPerPage;

  String? _formatValidationError;
  double? _progressValue;
  String? _progressMessage;
  bool _cancelled = false;

  PdfExportResult? _pdfResult;
  ExcelExportResult? _excelResult;
  List<String> _warnings = const <String>[];
  String? _errorTitle;
  String? _errorMessage;
  bool _canSkipBrokenAttachments = false;
  bool _markedSubmitted = false;

  List<String> get _generatedFilePaths => <String>[
    if (_pdfResult != null) _pdfResult!.outputFilePath,
    if (_excelResult != null) _excelResult!.outputFilePath,
  ];

  String _sanitizeFilename(String raw) {
    final cleaned = raw
        .trim()
        .replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    return cleaned.isEmpty ? 'CoinPouch_Claim' : cleaned;
  }

  Future<void> _generatePack({
    MissingFilePolicy missingFilePolicy = MissingFilePolicy.insertPlaceholderPage,
  }) async {
    final l10n = context.l10n;
    if (!_includePdf && !_includeExcel) {
      setState(() {
        _formatValidationError = l10n.exportSelectFormatError;
      });
      return;
    }

    final localeTag = Localizations.localeOf(context).languageCode == 'zh'
        ? 'zh_CN'
        : 'en_US';

    setState(() {
      _formatValidationError = null;
      _phase = _ExportSheetPhase.generating;
      _cancelled = false;
      _progressValue = 0.0;
      _progressMessage = l10n.commonLoading;
      _pdfResult = null;
      _excelResult = null;
      _warnings = const <String>[];
      _errorTitle = null;
      _errorMessage = null;
      _canSkipBrokenAttachments = false;
    });

    try {
      final exportDirProvider = ref.read(exportDirectoryProvider);
      final baseDir = await exportDirProvider();
      final nowUtc = DateTime.now().toUtc();
      final dateStamp =
          '${nowUtc.year.toString().padLeft(4, '0')}'
          '${nowUtc.month.toString().padLeft(2, '0')}'
          '${nowUtc.day.toString().padLeft(2, '0')}';
      final safeBase = '${_sanitizeFilename(widget.detail.project.title)}_$dateStamp';
      final outputDir = Directory(p.join(baseDir.path, 'coinpouch_exports'));
      if (!outputDir.existsSync()) {
        outputDir.createSync(recursive: true);
      }

      final items = widget.detail.expenses
          .map((entry) => entry.expense)
          .toList(growable: false);
      final attachmentsByExpenseId = <String, List<AttachmentFile>>{
        for (final entry in widget.detail.expenses) entry.expense.id: entry.attachments,
      };
      final attachmentCountsByExpenseId = <String, int>{
        for (final entry in widget.detail.expenses)
          entry.expense.id: entry.attachments.length,
      };

      final vault = tryReadOptionalProvider(ref, attachmentVaultProvider);
      final resolvedPaths = <String, String>{};
      Directory? decTempDir;
      try {
        if (vault is AttachmentVaultImpl && _includePdf) {
          decTempDir = await Directory.systemTemp.createTemp('coinpouch_export_dec_');
        }
        if (vault != null) {
          for (final entry in widget.detail.expenses) {
            for (final att in entry.attachments) {
              try {
                if (vault is AttachmentVaultImpl && decTempDir != null) {
                  final tempFile = await vault.materializeDecryptedTempFile(
                    att.localRelPath,
                    tempDir: decTempDir,
                  );
                  resolvedPaths[att.id] = tempFile.path;
                } else {
                  resolvedPaths[att.id] = await vault.resolveAbsolutePath(att.localRelPath);
                }
              } catch (_) {
                // Handled gracefully by PdfPackager's missingFilePolicy.
              }
            }
          }
        }

        PdfExportResult? pdfResult;
        if (_includePdf) {
          final fontLoader = ref.read(exportFontLoaderProvider);
          final fontBundle = await fontLoader.loadFonts();
          if (_cancelled || !mounted) return;

          final pdfPackager = ref.read(pdfPackagerProvider);
          final pdfPath = p.join(outputDir.path, '$safeBase.pdf');

          pdfResult = await pdfPackager.package(
            PdfExportRequest(
              project: widget.detail.project,
              items: items,
              attachmentsByExpenseId: attachmentsByExpenseId,
              resolvedPathsByAttachmentId: resolvedPaths,
              outputFilePath: pdfPath,
              exportedAtUtc: nowUtc,
              fontBundle: fontBundle,
              config: PdfExportConfig(
                layout: _pdfLayout,
                missingFilePolicy: missingFilePolicy,
                locale: localeTag,
              ),
            ),
            onProgress: (progress) {
              if (!mounted || _cancelled) return;
              final ratio = progress.totalUnits > 0
                  ? (progress.completedUnits / progress.totalUnits).clamp(0.0, 1.0)
                  : 0.0;
              final totalFactor = _includeExcel ? 0.85 : 1.0;
              setState(() {
                _progressValue = ratio * totalFactor;
                _progressMessage = progress.currentExpenseIndex != null
                    ? l10n.exportProgressStep(
                        progress.currentExpenseIndex!,
                        widget.detail.expenseCount > 0 ? widget.detail.expenseCount : 1,
                      )
                    : l10n.commonLoading;
              });
            },
          );
        }

        if (_cancelled || !mounted) return;

        ExcelExportResult? excelResult;
        if (_includeExcel) {
          setState(() {
            _progressValue = _includePdf ? 0.90 : 0.40;
            _progressMessage = l10n.exportProgressExcel;
          });

          final excelExporter = ref.read(excelExporterProvider);
          final xlsxPath = p.join(outputDir.path, '$safeBase.xlsx');
          excelResult = await excelExporter.export(
            ExcelExportRequest(
              project: widget.detail.project,
              items: items,
              attachmentCountsByExpenseId: attachmentCountsByExpenseId,
              outputFilePath: xlsxPath,
              exportedAtUtc: nowUtc,
              config: ExcelExportConfig(locale: localeTag),
            ),
          );
        }

        if (_cancelled || !mounted) return;

        unawaited(CoinPouchHaptics.confirm());
        setState(() {
          _pdfResult = pdfResult;
          _excelResult = excelResult;
          _warnings = pdfResult?.warnings ?? const <String>[];
          _progressValue = 1.0;
          _phase = _ExportSheetPhase.ready;
        });
      } finally {
        if (decTempDir != null && decTempDir.existsSync()) {
          try {
            await decTempDir.delete(recursive: true);
          } on FileSystemException {
            // Best-effort temp cleanup.
          }
        }
      }
    } on PdfExportException catch (error) {
      if (!mounted) return;
      final isStorage = error.code == PdfExportErrorCode.diskWriteFailed;
      final canSkip =
          error.code == PdfExportErrorCode.attachmentReadFailed ||
          error.code == PdfExportErrorCode.corruptedAttachment;
      setState(() {
        _phase = _ExportSheetPhase.error;
        _errorTitle = isStorage ? l10n.errorStorageFull : l10n.errorUnexpected;
        _errorMessage = error.message;
        _canSkipBrokenAttachments = canSkip;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _phase = _ExportSheetPhase.error;
        _errorTitle = l10n.errorUnexpected;
        _errorMessage = error.toString();
        _canSkipBrokenAttachments = false;
      });
    }
  }

  Future<void> _shareGeneratedPack() async {
    final paths = _generatedFilePaths;
    if (paths.isEmpty) return;

    final l10n = context.l10n;
    try {
      final sharePort = ref.read(packSharePortProvider);
      await ref
          .read(appLockControllerProvider.notifier)
          .runWithLockSuppressed(
            () => sharePort.shareFiles(
              paths,
              subject: widget.detail.project.title,
              text: widget.detail.project.title,
            ),
          );
    } catch (_) {
      if (mounted) {
        showCoinPouchSnackBar(context, message: l10n.errorUnexpected);
      }
    }
  }

  Future<void> _markAsSubmitted() async {
    final l10n = context.l10n;
    try {
      await ref
          .read(claimsRepositoryProvider)
          .transitionProjectStatus(
            widget.detail.project.id,
            ProjectStatus.submitted,
          );
      if (mounted) {
        setState(() => _markedSubmitted = true);
        showCoinPouchSnackBar(context, message: l10n.claimStatusUpdated);
      }
    } catch (_) {
      if (mounted) {
        showCoinPouchSnackBar(context, message: l10n.errorUnexpected);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;
    final semantic = Theme.of(context).semanticColors;
    final detail = widget.detail;

    return PopScope(
      canPop: _phase != _ExportSheetPhase.generating,
      child: GlassSurface(
        variant: GlassSurfaceVariant.sheet,
        borderRadius: CoinPouchRadius.sheetTopBorderRadius,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              CoinPouchSpacing.lg,
              CoinPouchSpacing.sm,
              CoinPouchSpacing.lg,
              CoinPouchSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: CoinPouchSpacing.sm),
                      decoration: BoxDecoration(
                        color: colorScheme.onSurfaceVariant.withValues(alpha: 0.35),
                        borderRadius: CoinPouchRadius.pillBorderRadius,
                      ),
                    ),
                  ),
                  Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.exportSheetTitle,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.actionClose,
                      onPressed: _phase == _ExportSheetPhase.generating
                          ? null
                          : () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: CoinPouchSpacing.sm),

                // Pack summary header well
                Container(
                  padding: const EdgeInsets.all(CoinPouchSpacing.md),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerLow,
                    borderRadius: CoinPouchRadius.cardBorderRadius,
                    border: Border.all(color: colorScheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              detail.project.title,
                              style: Theme.of(context).textTheme.titleMedium,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: CoinPouchSpacing.sm),
                          Text(
                            detail.totalConverted.format(showCode: true),
                            style: CoinPouchTypography.ledgerMoney(
                              context,
                              color: colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: CoinPouchSpacing.xs),
                      Wrap(
                        spacing: CoinPouchSpacing.xs,
                        runSpacing: CoinPouchSpacing.xs,
                        children: [
                          ClaimsStatusBadge(
                            tone: projectStatusTone(detail.project.status),
                            icon: projectStatusIcon(detail.project.status),
                            label: projectStatusLabel(l10n, detail.project.status),
                          ),
                          ClaimsStatusBadge(
                            tone: ClaimsBadgeTone.neutral,
                            icon: Icons.receipt_long_rounded,
                            label: l10n.commonItemCount(detail.expenseCount),
                          ),
                          if (detail.missingReceiptCount > 0)
                            ClaimsStatusBadge(
                              tone: ClaimsBadgeTone.danger,
                              icon: Icons.receipt_long_outlined,
                              label: l10n.claimMissingCount(detail.missingReceiptCount),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),

                if (detail.missingReceiptCount > 0 &&
                    _phase == _ExportSheetPhase.configure) ...[
                  const SizedBox(height: CoinPouchSpacing.sm),
                  Container(
                    padding: const EdgeInsets.all(CoinPouchSpacing.sm),
                    decoration: BoxDecoration(
                      color: semantic.warningContainer,
                      borderRadius: CoinPouchRadius.cardBorderRadius,
                      border: Border.all(color: semantic.warningBorder),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          size: CoinPouchIconSize.sm,
                          color: semantic.onWarningContainer,
                        ),
                        const SizedBox(width: CoinPouchSpacing.xs),
                        Expanded(
                          child: Text(
                            l10n.exportMissingWarning(detail.missingReceiptCount),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: semantic.onWarningContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: CoinPouchSpacing.md),

                switch (_phase) {
                  _ExportSheetPhase.configure => _buildConfigureSection(context),
                  _ExportSheetPhase.generating => _buildGeneratingSection(context),
                  _ExportSheetPhase.ready => _buildReadySection(context),
                  _ExportSheetPhase.error => _buildErrorSection(context),
                },
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildConfigureSection(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CheckboxListTile(
          key: const ValueKey('export_pdf_checkbox'),
          value: _includePdf,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(l10n.exportOptionPdf),
          onChanged: (checked) {
            setState(() {
              _includePdf = checked ?? false;
              _formatValidationError = null;
            });
          },
        ),
        if (_includePdf) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: CoinPouchSpacing.sm),
            child: SegmentedButton<PdfImageLayout>(
              key: const ValueKey('export_pdf_layout_selector'),
              segments: [
                ButtonSegment<PdfImageLayout>(
                  value: PdfImageLayout.onePerPage,
                  icon: const Icon(Icons.crop_portrait_rounded),
                  label: Text(l10n.exportLayoutOneUp),
                ),
                ButtonSegment<PdfImageLayout>(
                  value: PdfImageLayout.twoPerPage,
                  icon: const Icon(Icons.view_agenda_outlined),
                  label: Text(l10n.exportLayoutTwoUp),
                ),
              ],
              selected: <PdfImageLayout>{_pdfLayout},
              onSelectionChanged: (selection) {
                CoinPouchHaptics.selection();
                setState(() => _pdfLayout = selection.first);
              },
            ),
          ),
        ],
        CheckboxListTile(
          key: const ValueKey('export_excel_checkbox'),
          value: _includeExcel,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(l10n.exportOptionExcel),
          onChanged: (checked) {
            setState(() {
              _includeExcel = checked ?? false;
              _formatValidationError = null;
            });
          },
        ),
        if (_formatValidationError != null) ...[
          const SizedBox(height: CoinPouchSpacing.xs),
          Text(
            _formatValidationError!,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: colorScheme.error,
            ),
          ),
        ],
        const SizedBox(height: CoinPouchSpacing.md),
        SizedBox(
          height: 52,
          child: FilledButton.icon(
            key: const ValueKey('export_generate_button'),
            onPressed: widget.detail.expenseCount == 0 ? null : () => _generatePack(),
            icon: const Icon(Icons.file_download_done_rounded),
            label: Text(l10n.exportGenerateCta),
          ),
        ),
      ],
    );
  }

  Widget _buildGeneratingSection(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LinearProgressIndicator(
          key: const ValueKey('export_progress_indicator'),
          value: _progressValue,
          minHeight: 8,
          borderRadius: const BorderRadius.all(Radius.circular(CoinPouchRadius.xs)),
        ),
        const SizedBox(height: CoinPouchSpacing.sm),
        Text(
          _progressMessage ?? l10n.commonLoading,
          style: Theme.of(context).textTheme.bodyMedium?.tabular,
        ),
        const SizedBox(height: CoinPouchSpacing.md),
        OutlinedButton(
          onPressed: () {
            setState(() {
              _cancelled = true;
              _phase = _ExportSheetPhase.configure;
            });
          },
          child: Text(l10n.actionCancel),
        ),
      ],
    );
  }

  Widget _buildReadySection(BuildContext context) {
    final l10n = context.l10n;
    final semantic = Theme.of(context).semanticColors;
    final canSuggestSubmit =
        !_markedSubmitted &&
        (widget.detail.project.status == ProjectStatus.draft ||
            widget.detail.project.status == ProjectStatus.pending);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(CoinPouchSpacing.md),
          decoration: BoxDecoration(
            color: semantic.successContainer,
            borderRadius: CoinPouchRadius.cardBorderRadius,
            border: Border.all(color: semantic.successBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    color: semantic.onSuccessContainer,
                  ),
                  const SizedBox(width: CoinPouchSpacing.xs),
                  Expanded(
                    child: Text(
                      l10n.exportReadyTitle,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: semantic.onSuccessContainer,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: CoinPouchSpacing.sm),
              Wrap(
                spacing: CoinPouchSpacing.xs,
                runSpacing: CoinPouchSpacing.xs,
                children: [
                  if (_pdfResult != null)
                    Chip(
                      avatar: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                      label: Text(
                        '${p.basename(_pdfResult!.outputFilePath)} '
                        '(${formatFileSizeBytes(_pdfResult!.fileSizeBytes)})',
                        style: Theme.of(context).textTheme.labelMedium?.tabular,
                      ),
                    ),
                  if (_excelResult != null)
                    Chip(
                      avatar: const Icon(Icons.table_chart_outlined, size: 18),
                      label: Text(
                        '${p.basename(_excelResult!.outputFilePath)} '
                        '(${formatFileSizeBytes(_excelResult!.fileSizeBytes)})',
                        style: Theme.of(context).textTheme.labelMedium?.tabular,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        if (_warnings.isNotEmpty) ...[
          const SizedBox(height: CoinPouchSpacing.sm),
          Container(
            padding: const EdgeInsets.all(CoinPouchSpacing.sm),
            decoration: BoxDecoration(
              color: semantic.warningContainer,
              borderRadius: CoinPouchRadius.cardBorderRadius,
              border: Border.all(color: semantic.warningBorder),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: CoinPouchIconSize.sm,
                  color: semantic.onWarningContainer,
                ),
                const SizedBox(width: CoinPouchSpacing.xs),
                Expanded(
                  child: Text(
                    l10n.exportMissingWarning(_warnings.length),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: semantic.onWarningContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: CoinPouchSpacing.md),
        SizedBox(
          height: 52,
          child: FilledButton.icon(
            key: const ValueKey('export_share_button'),
            onPressed: _shareGeneratedPack,
            icon: const Icon(Icons.share_rounded),
            label: Text(l10n.exportShareCta),
          ),
        ),
        if (canSuggestSubmit) ...[
          const SizedBox(height: CoinPouchSpacing.md),
          Container(
            padding: const EdgeInsets.all(CoinPouchSpacing.sm),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: CoinPouchRadius.cardBorderRadius,
              border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.exportMarkSubmittedPrompt,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: CoinPouchSpacing.xs),
                OutlinedButton.icon(
                  key: const ValueKey('export_mark_submitted_button'),
                  onPressed: _markAsSubmitted,
                  icon: const Icon(Icons.hourglass_top_rounded),
                  label: Text(l10n.exportMarkSubmittedCta),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildErrorSection(BuildContext context) {
    final l10n = context.l10n;
    final semantic = Theme.of(context).semanticColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(CoinPouchSpacing.md),
          decoration: BoxDecoration(
            color: semantic.dangerContainer,
            borderRadius: CoinPouchRadius.cardBorderRadius,
            border: Border.all(color: semantic.dangerBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.error_outline_rounded,
                color: semantic.onDangerContainer,
              ),
              const SizedBox(width: CoinPouchSpacing.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _errorTitle ?? l10n.errorUnexpected,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: semantic.onDangerContainer,
                      ),
                    ),
                    if (_errorMessage != null && _errorMessage!.isNotEmpty) ...[
                      const SizedBox(height: CoinPouchSpacing.xxs),
                      Text(
                        _errorMessage!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: semantic.onDangerContainer,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: CoinPouchSpacing.md),
        Wrap(
          spacing: CoinPouchSpacing.xs,
          runSpacing: CoinPouchSpacing.xs,
          children: [
            FilledButton.icon(
              key: const ValueKey('export_retry_button'),
              onPressed: () => _generatePack(),
              icon: const Icon(Icons.refresh_rounded),
              label: Text(l10n.actionRetry),
            ),
            if (_canSkipBrokenAttachments)
              OutlinedButton.icon(
                key: const ValueKey('export_skip_broken_button'),
                onPressed: () => _generatePack(
                  missingFilePolicy: MissingFilePolicy.insertPlaceholderPage,
                ),
                icon: const Icon(Icons.skip_next_rounded),
                label: Text(l10n.exportSkipBrokenCta),
              ),
          ],
        ),
      ],
    );
  }
}
