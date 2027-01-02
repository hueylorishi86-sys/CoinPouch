import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../../app/l10n/l10n_extensions.dart';
import '../../../app/platform/share_intent_channel.dart';
import '../../../app/router/app_router.dart';
import '../../../app/theme/coinpouch_icons.dart';
import '../../../app/theme/coinpouch_theme.dart';
import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/widgets.dart';
import '../../ledger/data/ledger_providers.dart' show ledgerBaseCurrencyProvider;
import '../../ledger/presentation/ledger_ui_helpers.dart';
import '../data/bill_import_providers.dart';
import '../domain/bill_encoding_decoder.dart';
import '../domain/bill_import_models.dart';
import 'bill_category_picker_sheet.dart';
import 'bill_import_ui_helpers.dart';
import 'manual_column_mapping_sheet.dart';

enum _PreviewFilterTab { all, ready, skipped, duplicate }

/// 3-step offline bill statement import screen (`/bill-import`):
/// - **Step 1**: Offline privacy hero + file picker (`.csv` / `.xlsx` / `.pdf`)
///   + expandable WeChat / Alipay / Bank export guide + recent import batches
///   with 1-tap full batch undo.
/// - **Step 2**: Interactive preview & review (4 filter tabs, inline category
///   picker, semantic duplicate/skip/partial-refund badges, sticky integer
///   total CTA) + fallback [ManualColumnMappingSheet] for custom bank headers.
/// - **Step 3**: Commit summary + 1-tap latent recurring subscription discovery
///   ("Add to Radar").
class BillImportScreen extends ConsumerStatefulWidget {
  const BillImportScreen({
    super.key,
    this.initialSharedFile,
    this.onNavigate,
  });

  /// Optional file delivered via Android `ACTION_SEND` share intent.
  final SharedBillFilePayload? initialSharedFile;

  /// Optional navigation callback overriding default GoRouter navigation.
  final void Function(String location, {bool push})? onNavigate;

  @override
  ConsumerState<BillImportScreen> createState() => _BillImportScreenState();
}

class _BillImportScreenState extends ConsumerState<BillImportScreen> {
  Uint8List? _rawBytes;
  String? _rawFilename;
  BillImportPreview? _preview;
  ImportBatchResult? _commitResult;
  Object? _error;

  bool _isParsing = false;
  bool _isCommitting = false;
  bool _guideExpanded = false;
  int? _pdfCurrentPage;
  int? _pdfTotalPages;

  _PreviewFilterTab _activeTab = _PreviewFilterTab.ready;
  final Set<String> _selectedRowIds = <String>{};
  final Map<String, LedgerCategory> _categoryOverrides =
      <String, LedgerCategory>{};
  final Set<String> _addedSubscriptionKeys = <String>{};
  final Set<String> _addingSubscriptionKeys = <String>{};

  @override
  void initState() {
    super.initState();
    if (widget.initialSharedFile != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        unawaited(_loadSharedFile(widget.initialSharedFile!));
      });
    }
  }

  void _navigate(String location, {bool push = true}) {
    if (widget.onNavigate != null) {
      widget.onNavigate!(location, push: push);
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router == null) {
      return;
    }
    if (push) {
      unawaited(router.push(location));
    } else {
      router.go(location);
    }
  }

  String _currentBaseCurrency() {
    return CurrencyRegistry.of(ref.read(ledgerBaseCurrencyProvider)).code;
  }

  Future<void> _loadSharedFile(SharedBillFilePayload payload) async {
    final shared = payload.file;
    final filename = shared.originalName.trim().isNotEmpty
        ? shared.originalName.trim()
        : p.basename(shared.path);

    setState(() {
      _isParsing = true;
      _error = null;
      _commitResult = null;
    });

    try {
      final file = File(shared.path);
      if (!file.existsSync()) {
        throw const BillImportException(
          BillImportErrorCode.corruptedSpreadsheet,
          message: 'Shared bill file could not be accessed.',
        );
      }
      final length = file.lengthSync();
      if (length > BillEncodingDecoder.defaultMaxFileSizeBytes) {
        throw const BillImportException(
          BillImportErrorCode.fileTooLarge,
          message: 'Shared bill file exceeds size limit.',
        );
      }
      final bytes = file.readAsBytesSync();
      if (!mounted) {
        return;
      }
      await _parseBytes(bytes: bytes, filename: filename);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isParsing = false;
        _error = error;
      });
    }
  }

  Future<void> _pickFile() async {
    if (_isParsing || _isCommitting) {
      return;
    }
    setState(() => _error = null);
    try {
      final picked = await ref.read(billFilePickerProvider).pickBillFile();
      if (!mounted || picked == null) {
        return;
      }
      await _parseBytes(bytes: picked.bytes, filename: picked.filename);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isParsing = false;
        _error = error;
      });
    }
  }

  Future<void> _parseBytes({
    required Uint8List bytes,
    required String filename,
  }) async {
    setState(() {
      _isParsing = true;
      _error = null;
      _rawBytes = bytes;
      _rawFilename = filename;
      _commitResult = null;
      _pdfCurrentPage = null;
      _pdfTotalPages = null;
    });

    try {
      final service = ref.read(billImportServiceProvider);
      final preview = await service.parseFile(
        bytes: bytes,
        filename: filename,
        defaultCurrency: _currentBaseCurrency(),
        onProgress: (currentPage, totalPages) {
          if (!mounted) {
            return;
          }
          setState(() {
            _pdfCurrentPage = currentPage;
            _pdfTotalPages = totalPages;
          });
        },
      );
      if (!mounted) {
        return;
      }
      _applyPreview(preview);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isParsing = false;
        _pdfCurrentPage = null;
        _pdfTotalPages = null;
        _preview = null;
        _error = error;
      });
    }
  }

  Future<void> _applyManualMapping(ManualColumnMapping mapping) async {
    final bytes = _rawBytes;
    final filename = _rawFilename;
    if (bytes == null || filename == null || _isParsing) {
      return;
    }

    setState(() {
      _isParsing = true;
      _error = null;
    });

    try {
      final service = ref.read(billImportServiceProvider);
      final preview = await service.parseWithManualMapping(
        bytes: bytes,
        filename: filename,
        mapping: mapping,
      );
      if (!mounted) {
        return;
      }
      if (preview.rows.isEmpty && !preview.requiresManualMapping) {
        setState(() {
          _isParsing = false;
          _error = const BillImportException(
            BillImportErrorCode.emptyFile,
            message: 'No readable rows produced by manual mapping.',
          );
        });
        return;
      }
      _applyPreview(preview);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isParsing = false;
        _error = error;
      });
    }
  }

  void _applyPreview(BillImportPreview preview) {
    final initialSelected = <String>{
      for (final row in preview.rows)
        if (row.defaultSelected) row.rowId,
    };
    final defaultTab = preview.readyCount > 0
        ? _PreviewFilterTab.ready
        : _PreviewFilterTab.all;

    setState(() {
      _isParsing = false;
      _pdfCurrentPage = null;
      _pdfTotalPages = null;
      _preview = preview;
      _commitResult = null;
      _error = null;
      _activeTab = defaultTab;
      _selectedRowIds
        ..clear()
        ..addAll(initialSelected);
      _categoryOverrides.clear();
    });
  }

  void _resetToStep1() {
    setState(() {
      _rawBytes = null;
      _rawFilename = null;
      _preview = null;
      _commitResult = null;
      _error = null;
      _pdfCurrentPage = null;
      _pdfTotalPages = null;
      _selectedRowIds.clear();
      _categoryOverrides.clear();
      _addedSubscriptionKeys.clear();
      _addingSubscriptionKeys.clear();
    });
  }

  List<ParsedBillRow> _visibleRowsForTab(BillImportPreview preview) {
    return switch (_activeTab) {
      _PreviewFilterTab.all => preview.rows,
      _PreviewFilterTab.ready =>
        preview.rows
            .where((row) => row.status == BillRowStatus.ready)
            .toList(growable: false),
      _PreviewFilterTab.skipped =>
        preview.rows
            .where((row) => row.status == BillRowStatus.skipped)
            .toList(growable: false),
      _PreviewFilterTab.duplicate =>
        preview.rows
            .where((row) => row.status == BillRowStatus.duplicate)
            .toList(growable: false),
    };
  }

  void _toggleRowSelection(ParsedBillRow row, bool? selected) {
    if (!row.isSelectable) {
      return;
    }
    setState(() {
      if (selected ?? false) {
        _selectedRowIds.add(row.rowId);
      } else {
        _selectedRowIds.remove(row.rowId);
      }
    });
  }

  void _toggleSelectAllVisible(List<ParsedBillRow> visibleRows) {
    final selectable = visibleRows
        .where((row) => row.isSelectable)
        .toList(growable: false);
    if (selectable.isEmpty) {
      return;
    }
    final allSelected = selectable.every(
      (row) => _selectedRowIds.contains(row.rowId),
    );
    setState(() {
      if (allSelected) {
        for (final row in selectable) {
          _selectedRowIds.remove(row.rowId);
        }
      } else {
        for (final row in selectable) {
          _selectedRowIds.add(row.rowId);
        }
      }
    });
  }

  Future<void> _pickRowCategory(ParsedBillRow row) async {
    final current = _categoryOverrides[row.rowId] ?? row.category;
    final picked = await showBillCategoryPickerSheet(
      context,
      type: row.type,
      currentCategory: current,
    );
    if (picked != null && picked != current && mounted) {
      setState(() {
        _categoryOverrides[row.rowId] = picked;
      });
    }
  }

  void _showSnackBar(String message) {
    showCoinPouchSnackBar(context, message: message);
  }

  Future<void> _commitImport() async {
    final preview = _preview;
    if (preview == null || _selectedRowIds.isEmpty || _isCommitting) {
      return;
    }

    setState(() {
      _isCommitting = true;
      _error = null;
    });

    try {
      final service = ref.read(billImportServiceProvider);
      final result = await service.commitImport(
        preview: preview,
        selectedRowIds: Set<String>.of(_selectedRowIds),
        baseCurrency: _currentBaseCurrency(),
        categoryOverrides: Map<String, LedgerCategory>.of(_categoryOverrides),
      );
      if (!mounted) {
        return;
      }
      unawaited(CoinPouchHaptics.confirm());
      setState(() {
        _isCommitting = false;
        _commitResult = result;
        _addedSubscriptionKeys.clear();
        _addingSubscriptionKeys.clear();
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isCommitting = false;
      });
      _showSnackBar(billImportErrorMessage(context.l10n, error));
    }
  }

  Future<void> _confirmAndUndoBatch(
    ImportBatch batch, {
    bool resetToStep1OnUndo = false,
  }) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const ValueKey('bill_import_undo_dialog'),
          title: Text(l10n.billImportUndoConfirmTitle),
          content: Text(
            l10n.billImportUndoConfirmBody(batch.importedCount, batch.filename),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.actionCancel),
            ),
            FilledButton(
              key: const ValueKey('bill_import_undo_confirm_btn'),
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(dialogContext).colorScheme.error,
                foregroundColor: Theme.of(dialogContext).colorScheme.onError,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.actionConfirm),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) {
      return;
    }

    try {
      final result = await ref
          .read(billImportServiceProvider)
          .undoImportBatch(batch.id);
      if (!mounted) {
        return;
      }
      if (resetToStep1OnUndo) {
        _resetToStep1();
      }
      _showSnackBar(
        l10n.billImportUndoSuccessToast(result.deletedTransactionsCount),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      _showSnackBar(billImportErrorMessage(l10n, error));
    }
  }

  Future<void> _addLatentSubscription(
    LatentSubscriptionCandidate candidate,
  ) async {
    if (_addedSubscriptionKeys.contains(candidate.candidateKey) ||
        _addingSubscriptionKeys.contains(candidate.candidateKey)) {
      return;
    }

    setState(() {
      _addingSubscriptionKeys.add(candidate.candidateKey);
    });

    try {
      await ref
          .read(billImportServiceProvider)
          .addLatentSubscription(candidate);
      if (!mounted) {
        return;
      }
      unawaited(CoinPouchHaptics.confirm());
      setState(() {
        _addingSubscriptionKeys.remove(candidate.candidateKey);
        _addedSubscriptionKeys.add(candidate.candidateKey);
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _addingSubscriptionKeys.remove(candidate.candidateKey);
      });
      _showSnackBar(billImportErrorMessage(context.l10n, error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final hasPreviewOrResult = _preview != null || _commitResult != null;
    final showPreviewBottomBar =
        !_isParsing &&
        _commitResult == null &&
        _preview != null &&
        !_preview!.requiresManualMapping;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.billImportTitle),
        actions: <Widget>[
          if (hasPreviewOrResult && !_isParsing && !_isCommitting)
            IconButton(
              key: const ValueKey('bill_import_pick_another_action'),
              tooltip: l10n.billImportPickAnotherCta,
              onPressed: _resetToStep1,
              icon: const Icon(Icons.upload_file_rounded),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: !showPreviewBottomBar,
        child: _buildBody(context),
      ),
      bottomNavigationBar: showPreviewBottomBar
          ? _buildStickyCommitBar(context, _preview!)
          : null,
    );
  }

  Widget _buildBody(BuildContext context) {
    final l10n = context.l10n;
    final Widget stepChild;
    final String stepKey;

    if (_isParsing && _preview == null) {
      stepKey = 'parsing';
      final currentPage = _pdfCurrentPage;
      final totalPages = _pdfTotalPages;
      final hasKnownPdfTotal =
          currentPage != null &&
          currentPage > 0 &&
          totalPages != null &&
          totalPages > 0;
      final statusLabel = hasKnownPdfTotal
          ? l10n.billImportParsingPdfProgress(currentPage, totalPages)
          : (currentPage != null && currentPage > 0)
          ? l10n.billImportParsingPdfPage(currentPage)
          : l10n.billImportParsing;

      stepChild = Center(
        child: Padding(
          padding: const EdgeInsets.all(CoinPouchSpacing.lg),
          child: ElevatedSurfaceCard(
            key: const ValueKey('bill_import_parsing_card'),
            padding: const EdgeInsets.all(CoinPouchSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (hasKnownPdfTotal)
                  SizedBox(
                    width: 220,
                    child: LinearProgressIndicator(
                      key: const ValueKey('bill_import_pdf_progress_bar'),
                      value: (currentPage / totalPages).clamp(0.0, 1.0),
                    ),
                  )
                else
                  const CircularProgressIndicator(),
                const SizedBox(height: CoinPouchSpacing.md),
                Text(
                  statusLabel,
                  key: const ValueKey('bill_import_parsing_status_text'),
                  style: Theme.of(context).textTheme.titleSmall?.tabular,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    } else if (_commitResult != null) {
      stepKey = 'step3_result';
      stepChild = _buildStep3Result(context, _commitResult!);
    } else if (_preview != null) {
      if (_preview!.requiresManualMapping) {
        stepKey = 'step2_manual_mapping';
        stepChild = ManualColumnMappingSheet(
          preview: _preview!,
          initialCurrency: _currentBaseCurrency(),
          isParsing: _isParsing,
          errorMessage:
              _error != null ? billImportErrorMessage(l10n, _error!) : null,
          onApply: _applyManualMapping,
          onPickAnother: _resetToStep1,
        );
      } else {
        stepKey = 'step2_preview';
        stepChild = _buildStep2Preview(context, _preview!);
      }
    } else {
      stepKey = 'step1_pick';
      stepChild = _buildStep1PickAndHistory(context);
    }

    return AnimatedSwitcher(
      duration: CoinPouchMotion.resolveDuration(
        context,
        CoinPouchMotion.enterStandard,
      ),
      switchInCurve: CoinPouchMotion.emphasizedDecel,
      switchOutCurve: CoinPouchMotion.exitCurve,
      child: KeyedSubtree(
        key: ValueKey<String>('bill_import_phase_$stepKey'),
        child: stepChild,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Step 1: Offline Hero, File Picker, Export Guide & Recent Import Batches
  // ---------------------------------------------------------------------------

  Widget _buildStep1PickAndHistory(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colorScheme = theme.colorScheme;
    final heroTokens = theme.heroTokens;
    final semantic = theme.semanticColors;
    final batchesAsync = ref.watch(importBatchesStreamProvider);

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: CoinPouchBreakpoints.tabletContentMaxWidth,
        ),
        child: ListView(
          key: const ValueKey('bill_import_step1_list'),
          padding: const EdgeInsets.fromLTRB(
            CoinPouchSpacing.md,
            CoinPouchSpacing.md,
            CoinPouchSpacing.md,
            CoinPouchSpacing.xl,
          ),
          children: <Widget>[
            // Offline Privacy Hero Card + Primary File Picker CTA
            StaggeredEntrance(
              index: 0,
              child: GradientHeroCard(
                key: const ValueKey('bill_import_hero_card'),
                variant: GradientHeroVariant.cashflow,
                padding: const EdgeInsets.all(CoinPouchSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    GlassSurface(
                      variant: GlassSurfaceVariant.heroPill,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(CoinPouchRadius.md),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: CoinPouchSpacing.sm,
                        vertical: CoinPouchSpacing.xs,
                      ),
                      child: Row(
                        children: <Widget>[
                          ExcludeSemantics(
                            child: Icon(
                              Icons.verified_user_rounded,
                              size: CoinPouchIconSize.xs,
                              color: heroTokens.onHeroPrimary,
                            ),
                          ),
                          const SizedBox(width: CoinPouchSpacing.xs),
                          Expanded(
                            child: Text(
                              l10n.billImportOfflineBadge,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: heroTokens.onHeroPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: CoinPouchSpacing.md),
                    Text(
                      l10n.billImportSubtitle,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: heroTokens.onHeroPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: CoinPouchSpacing.md),
                    FilledButton.icon(
                      key: const ValueKey('bill_import_pick_file_cta'),
                      onPressed: _isParsing ? null : _pickFile,
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor:
                            isDark ? colorScheme.surface : colorScheme.primary,
                        minimumSize: const Size(
                          0,
                          CoinPouchSpacing.minTouchTarget,
                        ),
                      ),
                      icon: const Icon(Icons.upload_file_rounded),
                      label: Text(l10n.billImportPickFileCta),
                    ),
                  ],
                ),
              ),
            ),

            // Friendly Inline Error Card (.zip / .xls / empty / large file)
            if (_error != null) ...<Widget>[
              const SizedBox(height: CoinPouchSpacing.md),
              ElevatedSurfaceCard(
                key: const ValueKey('bill_import_error_card'),
                backgroundColor: semantic.dangerContainer,
                borderColor: semantic.dangerBorder,
                padding: const EdgeInsets.all(CoinPouchSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(
                          Icons.error_outline_rounded,
                          color: semantic.onDangerContainer,
                          size: CoinPouchIconSize.sm,
                        ),
                        const SizedBox(width: CoinPouchSpacing.xs),
                        Expanded(
                          child: Text(
                            billImportErrorMessage(l10n, _error!),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: semantic.onDangerContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: CoinPouchSpacing.sm),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: OutlinedButton.icon(
                        key: const ValueKey('bill_import_error_retry_cta'),
                        onPressed: _pickFile,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: semantic.onDangerContainer,
                          side: BorderSide(color: semantic.dangerBorder),
                        ),
                        icon: const Icon(Icons.folder_open_rounded, size: 18),
                        label: Text(l10n.billImportPickAnotherCta),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: CoinPouchSpacing.md),

            // Expandable Export Guide Accordion
            ElevatedSurfaceCard(
              key: const ValueKey('bill_import_guide_card'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      key: const ValueKey('bill_import_guide_toggle'),
                      onTap: () {
                        CoinPouchHaptics.selection();
                        setState(() => _guideExpanded = !_guideExpanded);
                      },
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: CoinPouchSpacing.minTouchTarget,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: CoinPouchSpacing.md,
                            vertical: CoinPouchSpacing.sm,
                          ),
                          child: Row(
                            children: <Widget>[
                              const CategorySquircle.byKey(
                                categoryKey: 'utilities',
                                iconOverride: Icons.help_outline_rounded,
                                size: CategorySquircleSize.compact,
                              ),
                              const SizedBox(width: CoinPouchSpacing.sm),
                              Expanded(
                                child: Text(
                                  l10n.billImportGuideTitle,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: CoinPouchSpacing.xs),
                              AnimatedRotation(
                                turns: _guideExpanded ? 0.5 : 0.0,
                                duration: CoinPouchMotion.resolveDuration(
                                  context,
                                  CoinPouchMotion.stateChange,
                                ),
                                curve: CoinPouchMotion.emphasizedDecel,
                                child: Icon(
                                  Icons.expand_more_rounded,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  AnimatedSize(
                    duration: CoinPouchMotion.resolveDuration(
                      context,
                      CoinPouchMotion.enterStandard,
                    ),
                    curve: CoinPouchMotion.emphasizedDecel,
                    alignment: Alignment.topCenter,
                    child: _guideExpanded
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              const Divider(height: 1),
                              Padding(
                                padding: const EdgeInsets.all(
                                  CoinPouchSpacing.md,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    _GuideChannelItem(
                                      categoryKey: 'salary',
                                      icon: Icons.chat_bubble_rounded,
                                      iconBuilder: (iconSize, iconColor) =>
                                          WeChatBrandGlyph(
                                            size: iconSize,
                                            color: iconColor,
                                          ),
                                      title: l10n.billImportGuideWechatTitle,
                                      steps: l10n.billImportGuideWechatSteps,
                                    ),
                                    const SizedBox(height: CoinPouchSpacing.sm),
                                    _GuideChannelItem(
                                      categoryKey: 'transport',
                                      icon:
                                          Icons.account_balance_wallet_rounded,
                                      iconBuilder: (iconSize, iconColor) =>
                                          AlipayBrandGlyph(
                                            size: iconSize,
                                            color: iconColor,
                                          ),
                                      title: l10n.billImportGuideAlipayTitle,
                                      steps: l10n.billImportGuideAlipaySteps,
                                    ),
                                    const SizedBox(height: CoinPouchSpacing.sm),
                                    _GuideChannelItem(
                                      categoryKey: 'education',
                                      icon: Icons.account_balance_rounded,
                                      title: l10n.billImportGuideBankTitle,
                                      steps: l10n.billImportGuideBankSteps,
                                    ),
                                    const SizedBox(height: CoinPouchSpacing.sm),
                                    Container(
                                      padding: const EdgeInsets.all(
                                        CoinPouchSpacing.sm,
                                      ),
                                      decoration: BoxDecoration(
                                        color: semantic.infoContainer,
                                        borderRadius:
                                            CoinPouchRadius.cardBorderRadius,
                                        border: Border.all(
                                          color: semantic.infoBorder.withValues(
                                            alpha: 0.4,
                                          ),
                                        ),
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Icon(
                                            Icons.folder_zip_outlined,
                                            size: CoinPouchIconSize.sm,
                                            color: semantic.onInfoContainer,
                                          ),
                                          const SizedBox(
                                            width: CoinPouchSpacing.xs,
                                          ),
                                          Expanded(
                                            child: Text(
                                              l10n.billImportGuideZipTip,
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                    color: semantic
                                                        .onInfoContainer,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),

            const SizedBox(height: CoinPouchSpacing.lg),

            // Recent Import Batches Card
            SectionHeader(title: l10n.billImportRecentBatches),
            const SizedBox(height: CoinPouchSpacing.xs),
            ElevatedSurfaceCard(
              key: const ValueKey('bill_import_batches_card'),
              padding: const EdgeInsets.all(CoinPouchSpacing.md),
              child: batchesAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: CoinPouchSpacing.md),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (_, _) => Text(
                  l10n.errorDatabaseLoad,
                  style: theme.textTheme.bodyMedium,
                ),
                data: (batches) {
                  if (batches.isEmpty) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(
                          Icons.history_rounded,
                          size: CoinPouchIconSize.md,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: CoinPouchSpacing.sm),
                        Expanded(
                          child: Text(
                            l10n.billImportHistoryEmpty,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (var i = 0; i < batches.length; i++) ...<Widget>[
                        _ImportBatchItem(
                          batch: batches[i],
                          onUndo: () => _confirmAndUndoBatch(batches[i]),
                        ),
                        if (i < batches.length - 1)
                          const Padding(
                            padding: EdgeInsets.symmetric(
                              vertical: CoinPouchSpacing.sm,
                            ),
                            child: Divider(height: 1),
                          ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Step 2: Interactive Preview & Review
  // ---------------------------------------------------------------------------

  Widget _buildStep2Preview(BuildContext context, BillImportPreview preview) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
    final fallbackCurrency = _currentBaseCurrency();

    final selectedRows = preview.rows
        .where((row) => _selectedRowIds.contains(row.rowId) && row.isSelectable)
        .toList(growable: false);
    final expenseTotals = Money.sumByCurrency(
      selectedRows
          .where((row) => row.type == LedgerTransactionType.expense)
          .map((row) => row.amount),
    );
    final incomeTotals = Money.sumByCurrency(
      selectedRows
          .where((row) => row.type == LedgerTransactionType.income)
          .map((row) => row.amount),
    );

    final visibleRows = _visibleRowsForTab(preview);
    final selectableVisible = visibleRows
        .where((row) => row.isSelectable)
        .toList(growable: false);
    final allVisibleSelected =
        selectableVisible.isNotEmpty &&
        selectableVisible.every((row) => _selectedRowIds.contains(row.rowId));

    final piggyRows = preview.rows
        .where((row) => row.isPiggyBankRow)
        .toList(growable: false);
    final piggyDepositCount = piggyRows
        .where((row) => row.piggyBankKind == PiggyBankImportKind.deposit)
        .length;
    final piggyOutflowCount = piggyRows.length - piggyDepositCount;
    final semantic = theme.semanticColors;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: CoinPouchBreakpoints.tabletContentMaxWidth,
        ),
        child: CustomScrollView(
          key: const ValueKey('bill_import_preview_scroll'),
          slivers: <Widget>[
            // Top Summary Strip
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                CoinPouchSpacing.md,
                CoinPouchSpacing.md,
                CoinPouchSpacing.md,
                CoinPouchSpacing.sm,
              ),
              sliver: SliverToBoxAdapter(
                child: ElevatedSurfaceCard(
                  key: const ValueKey('bill_import_preview_summary'),
                  padding: const EdgeInsets.all(CoinPouchSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Wrap(
                        spacing: CoinPouchSpacing.xs,
                        runSpacing: CoinPouchSpacing.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          StatusBadge(
                            label: billSourceLabel(
                              l10n,
                              preview.detectedSource,
                            ),
                            icon: billSourceIcon(preview.detectedSource),
                            leading: switch (preview.detectedSource) {
                              BillSource.wechat =>
                                const PaymentAccountBrandIcon(
                                  account: PaymentAccount.wechat,
                                  size: 13,
                                  showBadge: false,
                                ),
                              BillSource.alipay =>
                                const PaymentAccountBrandIcon(
                                  account: PaymentAccount.alipay,
                                  size: 13,
                                  showBadge: false,
                                ),
                              _ => null,
                            },
                            tone: StatusBadgeTone.info,
                            compact: true,
                          ),
                          StatusBadge(
                            label: billEncodingLabel(preview.detectedEncoding),
                            icon: Icons.text_snippet_outlined,
                            tone: StatusBadgeTone.neutral,
                            compact: true,
                          ),
                          if (preview.earliestDateUtc != null &&
                              preview.latestDateUtc != null)
                            Text(
                              l10n.billImportDateRange(
                                formatIsoCalendarDate(preview.earliestDateUtc!),
                                formatIsoCalendarDate(preview.latestDateUtc!),
                              ),
                              style: theme.textTheme.labelMedium?.tabular
                                  .copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                            ),
                        ],
                      ),
                      const SizedBox(height: CoinPouchSpacing.xs),
                      Text(
                        preview.filename,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: CoinPouchSpacing.sm),

                      // 4-metric summary grid (Ready / Skipped / Duplicates + Expense/Income integer totals)
                      Wrap(
                        spacing: CoinPouchSpacing.xs,
                        runSpacing: CoinPouchSpacing.xs,
                        children: <Widget>[
                          StatusBadge(
                            label: l10n.billImportTabReady(preview.readyCount),
                            icon: Icons.check_circle_outline_rounded,
                            tone: StatusBadgeTone.success,
                            compact: true,
                          ),
                          StatusBadge(
                            label: l10n.billImportTabSkipped(
                              preview.skippedCount,
                            ),
                            icon: Icons.block_rounded,
                            tone: StatusBadgeTone.neutral,
                            compact: true,
                          ),
                          StatusBadge(
                            label: l10n.billImportTabDuplicate(
                              preview.duplicateCount,
                            ),
                            icon: Icons.copy_all_rounded,
                            tone: StatusBadgeTone.warning,
                            compact: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: CoinPouchSpacing.sm),
                      _IntegerTotalsStrip(
                        expenseLabel: l10n.billImportPreviewExpense,
                        expenseText: formatMoneyTotalsByCurrency(
                          expenseTotals,
                          locale: locale,
                          fallbackCurrency: fallbackCurrency,
                        ),
                        incomeLabel: l10n.billImportPreviewIncome,
                        incomeText: formatMoneyTotalsByCurrency(
                          incomeTotals,
                          locale: locale,
                          fallbackCurrency: fallbackCurrency,
                        ),
                      ),
                      if (piggyRows.isNotEmpty) ...<Widget>[
                        const SizedBox(height: CoinPouchSpacing.sm),
                        Container(
                          key: const ValueKey('bill_import_piggy_banner'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: CoinPouchSpacing.sm,
                            vertical: CoinPouchSpacing.xs,
                          ),
                          decoration: BoxDecoration(
                            color: semantic.successContainer,
                            borderRadius: CoinPouchRadius.cardBorderRadius,
                            border: Border.all(
                              color: semantic.successBorder.withValues(
                                alpha: 0.45,
                              ),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Icon(
                                Icons.savings_rounded,
                                size: CoinPouchIconSize.sm,
                                color: semantic.onSuccessContainer,
                              ),
                              const SizedBox(width: CoinPouchSpacing.xs),
                              Expanded(
                                child: Text(
                                  l10n.piggyBillDetectedBanner(
                                    piggyRows.length,
                                    piggyDepositCount,
                                    piggyOutflowCount,
                                  ),
                                  style: theme.textTheme.bodySmall?.tabular
                                      .copyWith(
                                        color: semantic.onSuccessContainer,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),

            // Filter Tabs (All / Ready / Skipped / Duplicates) + Select All toggle
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                CoinPouchSpacing.md,
                0,
                CoinPouchSpacing.md,
                CoinPouchSpacing.xs,
              ),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: <Widget>[
                          ChoiceChip(
                            key: const ValueKey('bill_import_tab_all'),
                            label: Text(
                              '${l10n.commonAll} (${preview.rows.length})',
                              style: theme.textTheme.labelLarge?.tabular,
                            ),
                            selected: _activeTab == _PreviewFilterTab.all,
                            onSelected: (_) => setState(
                              () => _activeTab = _PreviewFilterTab.all,
                            ),
                          ),
                          const SizedBox(width: CoinPouchSpacing.xs),
                          ChoiceChip(
                            key: const ValueKey('bill_import_tab_ready'),
                            label: Text(
                              l10n.billImportTabReady(preview.readyCount),
                              style: theme.textTheme.labelLarge?.tabular,
                            ),
                            selected: _activeTab == _PreviewFilterTab.ready,
                            onSelected: (_) => setState(
                              () => _activeTab = _PreviewFilterTab.ready,
                            ),
                          ),
                          const SizedBox(width: CoinPouchSpacing.xs),
                          ChoiceChip(
                            key: const ValueKey('bill_import_tab_skipped'),
                            label: Text(
                              l10n.billImportTabSkipped(preview.skippedCount),
                              style: theme.textTheme.labelLarge?.tabular,
                            ),
                            selected: _activeTab == _PreviewFilterTab.skipped,
                            onSelected: (_) => setState(
                              () => _activeTab = _PreviewFilterTab.skipped,
                            ),
                          ),
                          const SizedBox(width: CoinPouchSpacing.xs),
                          ChoiceChip(
                            key: const ValueKey('bill_import_tab_duplicate'),
                            label: Text(
                              l10n.billImportTabDuplicate(
                                preview.duplicateCount,
                              ),
                              style: theme.textTheme.labelLarge?.tabular,
                            ),
                            selected: _activeTab == _PreviewFilterTab.duplicate,
                            onSelected: (_) => setState(
                              () => _activeTab = _PreviewFilterTab.duplicate,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (selectableVisible.isNotEmpty)
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: TextButton.icon(
                          key: const ValueKey('bill_import_toggle_select_all'),
                          onPressed: () => _toggleSelectAllVisible(visibleRows),
                          icon: Icon(
                            allVisibleSelected
                                ? Icons.deselect_rounded
                                : Icons.select_all_rounded,
                            size: 18,
                          ),
                          label: Text(
                            allVisibleSelected
                                ? l10n.billImportDeselectAll
                                : l10n.billImportSelectAll,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // Rows list or empty-tab placeholder
            if (visibleRows.isEmpty)
              SliverPadding(
                padding: const EdgeInsets.all(CoinPouchSpacing.md),
                sliver: SliverToBoxAdapter(
                  child: ElevatedSurfaceCard(
                    padding: const EdgeInsets.all(CoinPouchSpacing.lg),
                    child: Center(
                      child: Text(
                        l10n.billImportEmptyTab,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  CoinPouchSpacing.md,
                  0,
                  CoinPouchSpacing.md,
                  CoinPouchSpacing.xl,
                ),
                sliver: SliverList.separated(
                  itemCount: visibleRows.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: CoinPouchSpacing.xs),
                  itemBuilder: (itemContext, index) {
                    final row = visibleRows[index];
                    final effectiveCategory =
                        _categoryOverrides[row.rowId] ?? row.category;
                    final isSelected = _selectedRowIds.contains(row.rowId);
                    return _PreviewRowCard(
                      row: row,
                      effectiveCategory: effectiveCategory,
                      selected: isSelected,
                      onChanged: (value) => _toggleRowSelection(row, value),
                      onTapCategory: () => _pickRowCategory(row),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStickyCommitBar(
    BuildContext context,
    BillImportPreview preview,
  ) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
    final fallbackCurrency = _currentBaseCurrency();

    final selectedRows = preview.rows
        .where((row) => _selectedRowIds.contains(row.rowId) && row.isSelectable)
        .toList(growable: false);
    final expenseTotals = Money.sumByCurrency(
      selectedRows
          .where((row) => row.type == LedgerTransactionType.expense)
          .map((row) => row.amount),
    );
    final expenseSummary = formatMoneyTotalsByCurrency(
      expenseTotals,
      locale: locale,
      fallbackCurrency: fallbackCurrency,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        border: Border(
          top: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            CoinPouchSpacing.md,
            CoinPouchSpacing.sm,
            CoinPouchSpacing.md,
            CoinPouchSpacing.sm,
          ),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: CoinPouchBreakpoints.tabletContentMaxWidth,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    l10n.billImportSelectedSummary(
                      selectedRows.length,
                      expenseSummary,
                    ),
                    key: const ValueKey('bill_import_selected_summary'),
                    style: theme.textTheme.labelMedium?.tabular.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: CoinPouchSpacing.xs),
                  FilledButton.icon(
                    key: const ValueKey('bill_import_commit_cta'),
                    onPressed: selectedRows.isEmpty || _isCommitting
                        ? null
                        : _commitImport,
                    icon: _isCommitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.download_done_rounded),
                    label: Text(
                      _isCommitting
                          ? l10n.billImportImporting
                          : l10n.billImportCommitCta(selectedRows.length),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Step 3: Commit Result & Latent Subscription Discovery
  // ---------------------------------------------------------------------------

  Widget _buildStep3Result(BuildContext context, ImportBatchResult result) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final semantic = theme.semanticColors;
    final heroTokens = theme.heroTokens;
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
    final fallbackCurrency = _currentBaseCurrency();

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: CoinPouchBreakpoints.tabletContentMaxWidth,
        ),
        child: ListView(
          key: const ValueKey('bill_import_step3_list'),
          padding: const EdgeInsets.fromLTRB(
            CoinPouchSpacing.md,
            CoinPouchSpacing.md,
            CoinPouchSpacing.md,
            CoinPouchSpacing.xl,
          ),
          children: <Widget>[
            // Success Summary Card
            ElevatedSurfaceCard(
              key: const ValueKey('bill_import_result_card'),
              padding: const EdgeInsets.all(CoinPouchSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: semantic.successContainer,
                          borderRadius: CoinPouchRadius.squircleBorderRadius,
                        ),
                        child: Icon(
                          Icons.check_circle_rounded,
                          color: semantic.success,
                          size: CoinPouchIconSize.md,
                        ),
                      ),
                      const SizedBox(width: CoinPouchSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              l10n.billImportSummaryTitle,
                              style: theme.textTheme.headlineSmall,
                            ),
                            const SizedBox(height: CoinPouchSpacing.xxs),
                            Text(
                              l10n.billImportSummaryStats(
                                result.batch.importedCount,
                                result.batch.skippedCount,
                                result.batch.duplicateCount,
                              ),
                              style: theme.textTheme.bodyMedium?.tabular
                                  .copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                            ),
                            if (result.piggyBankCount > 0) ...<Widget>[
                              const SizedBox(height: CoinPouchSpacing.xs),
                              StatusBadge(
                                key: const ValueKey(
                                  'bill_import_result_piggy_pill',
                                ),
                                label:
                                    '${l10n.piggyBadgeTag} · ${l10n.chartItemCount(result.piggyBankCount)}',
                                icon: Icons.savings_rounded,
                                tone: StatusBadgeTone.success,
                                compact: true,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: CoinPouchSpacing.md),
                  _IntegerTotalsStrip(
                    expenseLabel: l10n.billImportPreviewExpense,
                    expenseText: formatMoneyTotalsByCurrency(
                      result.totalExpenseByCurrency,
                      locale: locale,
                      fallbackCurrency: fallbackCurrency,
                    ),
                    incomeLabel: l10n.billImportPreviewIncome,
                    incomeText: formatMoneyTotalsByCurrency(
                      result.totalIncomeByCurrency,
                      locale: locale,
                      fallbackCurrency: fallbackCurrency,
                    ),
                  ),
                  const SizedBox(height: CoinPouchSpacing.md),
                  FilledButton.icon(
                    key: const ValueKey('bill_import_view_ledger_cta'),
                    onPressed: () =>
                        _navigate(AppRoutePaths.ledger, push: false),
                    icon: const Icon(Icons.account_balance_wallet_rounded),
                    label: Text(
                      l10n.billImportViewLedgerCta,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: CoinPouchSpacing.xs),
                  Wrap(
                    spacing: CoinPouchSpacing.xs,
                    runSpacing: CoinPouchSpacing.xs,
                    alignment: WrapAlignment.spaceBetween,
                    children: <Widget>[
                      OutlinedButton.icon(
                        key: const ValueKey('bill_import_result_undo_cta'),
                        onPressed: () => _confirmAndUndoBatch(
                          result.batch,
                          resetToStep1OnUndo: true,
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: theme.colorScheme.error,
                          side: BorderSide(color: semantic.dangerBorder),
                        ),
                        icon: const Icon(Icons.undo_rounded, size: 18),
                        label: Text(
                          l10n.billImportUndoBatchCta,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      TextButton.icon(
                        key: const ValueKey('bill_import_result_another_cta'),
                        onPressed: _resetToStep1,
                        icon: const Icon(Icons.upload_file_rounded, size: 18),
                        label: Text(
                          l10n.billImportPickAnotherCta,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Latent Subscription Discovery Section
            if (result.latentSubscriptions.isNotEmpty) ...<Widget>[
              const SizedBox(height: CoinPouchSpacing.lg),
              GradientHeroCard(
                key: const ValueKey('bill_import_latent_subs_section'),
                variant: GradientHeroVariant.subscription,
                padding: const EdgeInsets.all(CoinPouchSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(
                          Icons.radar_rounded,
                          color: heroTokens.onHeroPrimary,
                          size: CoinPouchIconSize.md,
                        ),
                        const SizedBox(width: CoinPouchSpacing.xs),
                        Expanded(
                          child: Text(
                            l10n.billImportLatentSubTitle(
                              result.latentSubscriptions.length,
                            ),
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: heroTokens.onHeroPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: CoinPouchSpacing.xxs),
                    Text(
                      l10n.billImportLatentSubSub,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: heroTokens.onHeroSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: CoinPouchSpacing.sm),
              for (var i = 0; i < result.latentSubscriptions.length; i++) ...<Widget>[
                StaggeredEntrance(
                  index: i,
                  child: _LatentSubscriptionCard(
                    candidate: result.latentSubscriptions[i],
                    added: _addedSubscriptionKeys.contains(
                      result.latentSubscriptions[i].candidateKey,
                    ),
                    adding: _addingSubscriptionKeys.contains(
                      result.latentSubscriptions[i].candidateKey,
                    ),
                    onAdd: () =>
                        _addLatentSubscription(result.latentSubscriptions[i]),
                  ),
                ),
                const SizedBox(height: CoinPouchSpacing.xs),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Private Modular Helper Widgets
// -----------------------------------------------------------------------------

class _GuideChannelItem extends StatelessWidget {
  const _GuideChannelItem({
    required this.categoryKey,
    required this.icon,
    required this.title,
    required this.steps,
    this.iconBuilder,
  });

  final String categoryKey;
  final IconData icon;
  final String title;
  final String steps;
  final Widget Function(double iconSize, Color iconColor)? iconBuilder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        CategorySquircle.byKey(
          categoryKey: categoryKey,
          iconOverride: icon,
          iconBuilder: iconBuilder,
          size: CategorySquircleSize.compact,
        ),
        const SizedBox(width: CoinPouchSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                steps,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ImportBatchItem extends StatelessWidget {
  const _ImportBatchItem({
    required this.batch,
    required this.onUndo,
  });

  final ImportBatch batch;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final semantic = theme.semanticColors;

    return Column(
      key: ValueKey('bill_import_batch_${batch.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            CategorySquircle.byKey(
              categoryKey: ledgerImportSourceCategoryKey(batch.source),
              iconOverride: ledgerImportSourceIcon(batch.source),
              iconBuilder: switch (batch.source) {
                LedgerImportSource.wechat => (iconSize, iconColor) =>
                    WeChatBrandGlyph(size: iconSize, color: iconColor),
                LedgerImportSource.alipay => (iconSize, iconColor) =>
                    AlipayBrandGlyph(size: iconSize, color: iconColor),
                _ => null,
              },
              size: CategorySquircleSize.standard,
            ),
            const SizedBox(width: CoinPouchSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: CoinPouchSpacing.xs,
                    runSpacing: CoinPouchSpacing.xxs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      StatusBadge(
                        label: ledgerImportSourceLabel(l10n, batch.source),
                        icon: ledgerImportSourceIcon(batch.source),
                        leading: switch (batch.source) {
                          LedgerImportSource.wechat =>
                            const PaymentAccountBrandIcon(
                              account: PaymentAccount.wechat,
                              size: 13,
                              showBadge: false,
                            ),
                          LedgerImportSource.alipay =>
                            const PaymentAccountBrandIcon(
                              account: PaymentAccount.alipay,
                              size: 13,
                              showBadge: false,
                            ),
                          _ => null,
                        },
                        tone: StatusBadgeTone.info,
                        compact: true,
                      ),
                      Text(
                        formatBatchDateTime(context, batch.createdAtUtc),
                        style: theme.textTheme.labelSmall?.tabular.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: CoinPouchSpacing.xxs),
                  Text(
                    batch.filename,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.billImportHistoryBatchStats(
                      batch.importedCount,
                      batch.skippedCount,
                      batch.duplicateCount,
                    ),
                    style: theme.textTheme.bodySmall?.tabular.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: CoinPouchSpacing.xs),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: OutlinedButton.icon(
            key: ValueKey('bill_import_undo_batch_${batch.id}'),
            onPressed: onUndo,
            style: OutlinedButton.styleFrom(
              foregroundColor: theme.colorScheme.error,
              side: BorderSide(color: semantic.dangerBorder),
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(
                horizontal: CoinPouchSpacing.sm,
                vertical: CoinPouchSpacing.xs,
              ),
            ),
            icon: const Icon(Icons.undo_rounded, size: 16),
            label: Text(l10n.billImportHistoryUndoAction),
          ),
        ),
      ],
    );
  }
}

class _IntegerTotalsStrip extends StatelessWidget {
  const _IntegerTotalsStrip({
    required this.expenseLabel,
    required this.expenseText,
    required this.incomeLabel,
    required this.incomeText,
  });

  final String expenseLabel;
  final String expenseText;
  final String incomeLabel;
  final String incomeText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;

    Widget buildBox({
      required String label,
      required String value,
      required Color valueColor,
    }) {
      return Container(
        padding: const EdgeInsets.symmetric(
          horizontal: CoinPouchSpacing.sm,
          vertical: CoinPouchSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLow,
          borderRadius: CoinPouchRadius.cardBorderRadius,
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                value,
                style: theme.textTheme.titleMedium?.tabular.copyWith(
                  color: valueColor,
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
              ),
            ),
          ],
        ),
      );
    }

    final expenseBox = buildBox(
      label: expenseLabel,
      value: expenseText,
      valueColor: colorScheme.onSurface,
    );
    final incomeBox = buildBox(
      label: incomeLabel,
      value: incomeText,
      valueColor: semantic.success,
    );

    if (textScale >= 1.5) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          expenseBox,
          const SizedBox(height: CoinPouchSpacing.xs),
          incomeBox,
        ],
      );
    }

    return Row(
      children: <Widget>[
        Expanded(child: expenseBox),
        const SizedBox(width: CoinPouchSpacing.xs),
        Expanded(child: incomeBox),
      ],
    );
  }
}

class _PreviewRowCard extends StatelessWidget {
  const _PreviewRowCard({
    required this.row,
    required this.effectiveCategory,
    required this.selected,
    required this.onChanged,
    required this.onTapCategory,
  });

  final ParsedBillRow row;
  final LedgerCategory effectiveCategory;
  final bool selected;
  final ValueChanged<bool?> onChanged;
  final VoidCallback onTapCategory;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;

    final displayMerchant = row.merchant.trim().isNotEmpty
        ? row.merchant.trim()
        : (row.notes.trim().isNotEmpty
              ? row.notes.trim()
              : ledgerCategoryLabel(l10n, effectiveCategory));
    final isExpense = row.type == LedgerTransactionType.expense;
    final amountColor = isExpense ? colorScheme.onSurface : semantic.success;
    final isLargeText = MediaQuery.textScalerOf(context).scale(14) >= 21;

    return ElevatedSurfaceCard(
      key: ValueKey('bill_import_row_${row.rowId}'),
      padding: const EdgeInsets.fromLTRB(
        CoinPouchSpacing.xs,
        CoinPouchSpacing.sm,
        CoinPouchSpacing.md,
        CoinPouchSpacing.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Checkbox(
            key: ValueKey('bill_import_checkbox_${row.rowId}'),
            value: selected,
            onChanged: row.isSelectable ? onChanged : null,
          ),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: CategorySquircle.byKey(
              categoryKey: effectiveCategory.dbValue,
              size: CategorySquircleSize.standard,
            ),
          ),
          const SizedBox(width: CoinPouchSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // Merchant + exact integer MoneyText
                if (isLargeText) ...<Widget>[
                  Text(
                    displayMerchant,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  MoneyText(
                    row.amount,
                    prefix: isExpense ? '-' : '+',
                    scaleDown: true,
                    style: theme.textTheme.titleSmall?.tabular.copyWith(
                      color: amountColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ] else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          displayMerchant,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: CoinPouchSpacing.xs),
                      Flexible(
                        child: MoneyText(
                          row.amount,
                          prefix: isExpense ? '-' : '+',
                          scaleDown: true,
                          style: theme.textTheme.titleSmall?.tabular.copyWith(
                            color: amountColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 2),
                Text(
                  l10n.billImportRowMeta(
                    formatIsoCalendarDate(row.occurredAtUtc),
                    paymentAccountLabel(l10n, row.account),
                  ),
                  style: theme.textTheme.bodySmall?.tabular.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                if (row.notes.trim().isNotEmpty &&
                    row.notes.trim() != displayMerchant) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    row.notes.trim(),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: CoinPouchSpacing.xs),
                // Tappable category pill + semantic status/warning badges
                Wrap(
                  spacing: CoinPouchSpacing.xs,
                  runSpacing: CoinPouchSpacing.xxs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Material(
                      color: colorScheme.surfaceContainerLow,
                      shape: StadiumBorder(
                        side: BorderSide(color: colorScheme.outlineVariant),
                      ),
                      child: InkWell(
                        key: ValueKey('bill_import_cat_pill_${row.rowId}'),
                        onTap: onTapCategory,
                        customBorder: const StadiumBorder(),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: CoinPouchSpacing.xs,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                ledgerCategoryLabel(l10n, effectiveCategory),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 15,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (row.isPiggyBankRow)
                      StatusBadge(
                        key: ValueKey('bill_import_piggy_badge_${row.rowId}'),
                        label: row.piggyBankJarName != null &&
                                row.piggyBankJarName!.trim().isNotEmpty
                            ? '${l10n.piggyBadgeTag} · ${row.piggyBankJarName!.trim()}'
                            : l10n.piggyBadgeTag,
                        icon: Icons.savings_rounded,
                        tone: row.piggyBankKind == PiggyBankImportKind.deposit
                            ? StatusBadgeTone.success
                            : StatusBadgeTone.info,
                        compact: true,
                      ),
                    if (row.status == BillRowStatus.duplicate &&
                        row.duplicateKind != null)
                      StatusBadge(
                        label: billDuplicateLabel(l10n, row),
                        icon: Icons.copy_all_rounded,
                        tone: StatusBadgeTone.warning,
                        compact: true,
                      ),
                    if (row.status == BillRowStatus.skipped &&
                        row.skipReason != null)
                      StatusBadge(
                        label: billSkipReasonLabel(l10n, row.skipReason!),
                        icon: Icons.block_rounded,
                        tone: StatusBadgeTone.neutral,
                        compact: true,
                      ),
                    for (final warning in row.warnings)
                      StatusBadge(
                        label: billWarningLabel(l10n, warning),
                        icon: Icons.info_outline_rounded,
                        tone: StatusBadgeTone.info,
                        compact: true,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LatentSubscriptionCard extends StatelessWidget {
  const _LatentSubscriptionCard({
    required this.candidate,
    required this.added,
    required this.adding,
    required this.onAdd,
  });

  final LatentSubscriptionCandidate candidate;
  final bool added;
  final bool adding;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final semantic = theme.semanticColors;
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';

    return ElevatedSurfaceCard(
      key: ValueKey('bill_import_latent_sub_${candidate.candidateKey}'),
      padding: const EdgeInsets.all(CoinPouchSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const CategorySquircle.byKey(
                categoryKey: 'subscription',
                iconOverride: Icons.event_repeat_rounded,
                size: CategorySquircleSize.standard,
              ),
              const SizedBox(width: CoinPouchSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      candidate.displayName,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.billImportLatentSubMeta(
                        candidate.occurrenceDatesUtc.length,
                        candidate.anchorDayOfMonth,
                        candidate.amount.format(locale: locale),
                      ),
                      style: theme.textTheme.bodySmall?.tabular.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: CoinPouchSpacing.sm),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: added
                ? StatusBadge(
                    key: ValueKey(
                      'bill_import_added_sub_${candidate.candidateKey}',
                    ),
                    label: l10n.billImportLatentSubAdded,
                    icon: Icons.check_circle_rounded,
                    tone: StatusBadgeTone.success,
                  )
                : FilledButton.tonalIcon(
                    key: ValueKey(
                      'bill_import_add_sub_${candidate.candidateKey}',
                    ),
                    onPressed: adding ? null : onAdd,
                    icon: adding
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            Icons.add_alert_rounded,
                            size: 18,
                            color: semantic.info,
                          ),
                    label: Text(l10n.billImportLatentSubAddCta),
                  ),
          ),
        ],
      ),
    );
  }
}
