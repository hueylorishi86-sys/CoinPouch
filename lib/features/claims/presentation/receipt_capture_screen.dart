import 'dart:io';

import 'package:coinpouch/app/l10n/l10n_extensions.dart';
import 'package:coinpouch/app/platform/share_intent_channel.dart';
import 'package:coinpouch/app/router/app_router.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/core/database/app_database.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/exchange_rate_repository.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/core/widgets/widgets.dart';
import 'package:coinpouch/features/claims/data/claims_providers.dart';
import 'package:coinpouch/features/claims/domain/duplicate_detector.dart';
import 'package:coinpouch/features/settings/presentation/settings_providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'claims_ui_helpers.dart';

/// Optional initial capture trigger mode for [ReceiptCaptureScreen].
enum ReceiptCaptureMode { manual, camera, gallery, pdf }

/// Receipt quick capture, on-device offline OCR verification, low-confidence
/// amber review highlighting, and non-blocking duplicate warning screen
/// (`/receipt/capture` & `/receipt/:expenseId/edit`).
class ReceiptCaptureScreen extends ConsumerStatefulWidget {
  const ReceiptCaptureScreen({
    super.key,
    this.projectId,
    this.expenseId,
    this.initialFilePath,
    this.initialFileType,
    this.initialMode,
    this.sharedPayload,
    this.onSaved,
    this.onViewDuplicate,
  });

  final String? projectId;
  final String? expenseId;
  final String? initialFilePath;
  final AttachmentFileType? initialFileType;
  final ReceiptCaptureMode? initialMode;
  final SharedAttachmentPayload? sharedPayload;
  final void Function(ExpenseItem saved)? onSaved;
  final void Function(DuplicateMatch match)? onViewDuplicate;

  @override
  ConsumerState<ReceiptCaptureScreen> createState() => _ReceiptCaptureScreenState();
}

enum _OcrUiStatus { idle, scanning, autoFilled, failed }

class _ReceiptCaptureScreenState extends ConsumerState<ReceiptCaptureScreen> {
  final _formKey = GlobalKey<FormState>();
  final _errorSummaryFocusNode = FocusNode();

  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _rateController = TextEditingController();
  final TextEditingController _merchantController = TextEditingController();
  final TextEditingController _invoiceNoController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  late String _currency;
  late DateTime _incurredDateUtc;
  ExpenseCategory _category = ExpenseCategory.other;
  String? _selectedProjectId;
  String? _invoiceCode;

  ExpenseItem? _existingExpense;
  bool _loadingExisting = false;
  bool _isDirty = false;
  bool _saving = false;
  bool _allowPopWithoutConfirm = false;
  bool _hasSubmittedOnce = false;
  List<String> _validationErrors = const <String>[];

  // Media / Vault / OCR state
  String? _previewAbsolutePath;
  Uint8List? _previewBytes;
  String? _originalFilename;
  AttachmentFileType? _attachmentType;
  VaultStoredFile? _pendingStoredFile;
  _OcrUiStatus _ocrStatus = _OcrUiStatus.idle;
  int _ocrFilledCount = 0;
  String _ocrRawText = '';

  // Low-confidence (`needsReview`) field highlight flags
  bool _amountNeedsReview = false;
  bool _dateNeedsReview = false;
  bool _merchantNeedsReview = false;
  bool _categoryNeedsReview = false;
  bool _invoiceNeedsReview = false;

  // Duplicate detection state (non-blocking)
  List<DuplicateMatch> _duplicateMatches = const <DuplicateMatch>[];
  bool _duplicateDismissed = false;
  int _duplicateCheckSeq = 0;

  // Single-shot initialMode & re-entrancy guards
  bool _initialModeLaunched = false;
  bool _pickingMedia = false;

  @override
  void initState() {
    super.initState();
    _currency = ref.read(defaultBaseCurrencyProvider);
    _incurredDateUtc = toUtcCalendarDate(DateTime.now().toUtc());
    _selectedProjectId =
        widget.projectId ?? widget.sharedPayload?.preselectedProjectId;

    if (widget.expenseId != null) {
      _loadExistingExpense(widget.expenseId!);
    } else {
      final incomingPath =
          widget.initialFilePath ??
          (widget.sharedPayload != null && widget.sharedPayload!.files.isNotEmpty
              ? widget.sharedPayload!.files.first.path
              : null);
      final incomingType =
          widget.initialFileType ??
          (widget.sharedPayload != null && widget.sharedPayload!.files.isNotEmpty
              ? (widget.sharedPayload!.files.first.isPdf
                    ? AttachmentFileType.pdf
                    : AttachmentFileType.image)
              : null);

      if (incomingPath != null && incomingPath.isNotEmpty) {
        final inferredType =
            incomingType ??
            (incomingPath.toLowerCase().endsWith('.pdf')
                ? AttachmentFileType.pdf
                : AttachmentFileType.image);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _ingestFileAndRunOcr(incomingPath, inferredType);
          }
        });
      } else {
        _launchInitialModeOnce();
      }
    }
  }

  void _launchInitialModeOnce() {
    if (_initialModeLaunched) return;
    final mode = widget.initialMode;
    if (mode == null || mode == ReceiptCaptureMode.manual) return;
    _initialModeLaunched = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _pickMedia(mode);
      }
    });
  }

  @override
  void dispose() {
    _errorSummaryFocusNode.dispose();
    _amountController.dispose();
    _rateController.dispose();
    _merchantController.dispose();
    _invoiceNoController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadExistingExpense(String expenseId) async {
    setState(() => _loadingExisting = true);
    try {
      final db = ref.read(appDatabaseProvider);
      final row = await db.claimsDao.getExpenseById(expenseId);
      if (row == null || !mounted) {
        if (mounted) setState(() => _loadingExisting = false);
        return;
      }
      final projectRow = await db.claimsDao.getProjectById(row.projectId);
      final baseCurrency = projectRow?.baseCurrency ?? 'CNY';
      final attachments = await db.claimsDao.getAttachmentsForExpense(expenseId);

      final amount = Money(amountMinor: row.amountMinor, currencyCode: row.currency);
      final rate = ExchangeRate(
        fromCurrency: row.currency,
        toCurrency: baseCurrency,
        rateMicros: row.exchangeRateMicros,
      );
      final converted = Money(
        amountMinor: row.convertedAmountMinor,
        currencyCode: baseCurrency,
      );
      final item = ExpenseItem(
        id: row.id,
        projectId: row.projectId,
        amount: amount,
        exchangeRate: rate,
        convertedAmount: converted,
        incurredAtUtc: DateTime.fromMillisecondsSinceEpoch(
          row.incurredAt,
          isUtc: true,
        ),
        merchant: row.merchant,
        merchantNormalized: row.merchantNormalized,
        category: row.category,
        invoiceNumber: row.invoiceNumber,
        invoiceCode: row.invoiceCode,
        invoiceNumberNormalized: row.invoiceNumberNormalized,
        ocrRawText: row.ocrRawText,
        ocrVerified: row.ocrVerified,
        duplicateWarningDismissed: row.duplicateWarningDismissed,
        notes: row.notes,
        createdAtUtc: DateTime.fromMillisecondsSinceEpoch(
          row.createdAt,
          isUtc: true,
        ),
        updatedAtUtc: DateTime.fromMillisecondsSinceEpoch(
          row.updatedAt,
          isUtc: true,
        ),
      );

      String? previewPath;
      Uint8List? previewBytes;
      AttachmentFileType? previewType;
      String? originalName;
      if (attachments.isNotEmpty) {
        final first = attachments.first;
        previewType = first.fileType;
        originalName = first.originalFilename;
        final vault = tryReadOptionalProvider(ref, attachmentVaultProvider);
        if (vault != null) {
          try {
            previewBytes = await vault.readDecryptedBytes(first.localRelPath);
            if (previewBytes.isEmpty) {
              previewBytes = null;
            }
          } catch (_) {
            previewBytes = null;
          }
          if (previewBytes == null) {
            try {
              previewPath = await vault.resolveAbsolutePath(first.localRelPath);
            } catch (_) {
              previewPath = null;
            }
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _existingExpense = item;
        _selectedProjectId = item.projectId;
        _currency = item.amount.currencyCode;
        _amountController.text = item.amount.toDecimalString();
        _rateController.text = item.exchangeRate.toDecimalString();
        _incurredDateUtc = item.incurredAtUtc;
        _merchantController.text = item.merchant;
        _category = item.category;
        _invoiceNoController.text = item.invoiceNumber ?? '';
        _invoiceCode = item.invoiceCode;
        _notesController.text = item.notes;
        _ocrRawText = item.ocrRawText ?? '';
        _duplicateDismissed = item.duplicateWarningDismissed;
        _previewAbsolutePath = previewPath;
        _previewBytes = previewBytes;
        _attachmentType = previewType;
        _originalFilename = originalName;
        _loadingExisting = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingExisting = false);
    }
  }

  Future<void> _pickMedia(ReceiptCaptureMode mode) async {
    if (_pickingMedia || mode == ReceiptCaptureMode.manual) return;
    _pickingMedia = true;
    final picker = ref.read(receiptMediaPickerProvider);
    final lockController = ref.read(appLockControllerProvider.notifier);
    String? pickedPath;
    AttachmentFileType type = AttachmentFileType.image;

    try {
      pickedPath = await lockController.runWithLockSuppressed(() {
        switch (mode) {
          case ReceiptCaptureMode.camera:
            type = AttachmentFileType.image;
            return picker.pickFromCamera();
          case ReceiptCaptureMode.gallery:
            type = AttachmentFileType.image;
            return picker.pickFromGallery();
          case ReceiptCaptureMode.pdf:
            type = AttachmentFileType.pdf;
            return picker.pickPdfFile();
          case ReceiptCaptureMode.manual:
            return Future<String?>.value();
        }
      });
    } catch (_) {
      return;
    } finally {
      _pickingMedia = false;
    }

    if (pickedPath != null && pickedPath.isNotEmpty && mounted) {
      await _ingestFileAndRunOcr(pickedPath, type);
    }
  }

  Future<void> _ingestFileAndRunOcr(
    String sourcePath,
    AttachmentFileType fileType,
  ) async {
    setState(() {
      _isDirty = true;
      _attachmentType = fileType;
      _originalFilename = p.basename(sourcePath);
      _previewAbsolutePath = sourcePath;
      _previewBytes = null;
      _ocrStatus = _OcrUiStatus.scanning;
    });

    VaultStoredFile? stored;
    final vault = tryReadOptionalProvider(ref, attachmentVaultProvider);
    if (vault != null) {
      try {
        stored = await vault.importFile(sourcePath, fileType);
      } catch (_) {
        // Keep sourcePath for preview/OCR if vault import fails.
      }
    }

    if (!mounted) return;
    setState(() {
      _pendingStoredFile = stored;
      _previewAbsolutePath = sourcePath;
      _previewBytes = null;
    });

    try {
      // Always run OCR directly on the original plaintext sourcePath, never the
      // encrypted vault blob.
      final ocrEngine = ref.read(ocrEngineProvider);
      final ocrDoc = fileType == AttachmentFileType.pdf
          ? await ocrEngine.extractFromPdf(sourcePath)
          : await ocrEngine.recognizeImage(sourcePath);
      if (!mounted) return;

      final parser = ref.read(receiptParserProvider);
      final parsed = parser.parse(ocrDoc, defaultCurrency: _currency);

      var filledCount = 0;
      if (parsed.amount.value != null) {
        final parsedMoney = parsed.amount.value!;
        _currency = parsedMoney.currencyCode;
        _amountController.text = parsedMoney.toDecimalString();
        filledCount++;
      }
      if (parsed.incurredDate.value != null) {
        _incurredDateUtc = parsed.incurredDate.value!;
        filledCount++;
      }
      if (parsed.merchant.value != null && parsed.merchant.value!.trim().isNotEmpty) {
        _merchantController.text = parsed.merchant.value!.trim();
        filledCount++;
      }
      if (parsed.category.value != null) {
        _category = parsed.category.value!;
        filledCount++;
      }
      if (parsed.invoiceNumber.value != null &&
          parsed.invoiceNumber.value!.trim().isNotEmpty) {
        _invoiceNoController.text = parsed.invoiceNumber.value!.trim();
        filledCount++;
      }
      if (parsed.invoiceCode.value != null) {
        _invoiceCode = parsed.invoiceCode.value;
      }

      setState(() {
        _ocrRawText = parsed.rawText;
        _ocrFilledCount = filledCount;
        _ocrStatus =
            parsed.rawText.trim().isEmpty || filledCount == 0
                ? _OcrUiStatus.failed
                : _OcrUiStatus.autoFilled;
        _amountNeedsReview = parsed.amount.needsReview;
        _dateNeedsReview = parsed.incurredDate.needsReview;
        _merchantNeedsReview = parsed.merchant.needsReview;
        _categoryNeedsReview = parsed.category.needsReview;
        _invoiceNeedsReview =
            parsed.invoiceNumber.value != null && parsed.invoiceNumber.needsReview;
      });

      await _refreshExchangeRateIfNeeded();
      await _checkDuplicates();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _ocrStatus = _OcrUiStatus.failed;
      });
      await _checkDuplicates();
    }
  }

  Future<void> _refreshExchangeRateIfNeeded() async {
    final projects = ref.read(projectsStreamProvider).value ?? const <ReimbursementProject>[];
    final project = projects.where((p) => p.id == _selectedProjectId).firstOrNull;
    if (project == null || project.baseCurrency == _currency) {
      return;
    }
    final rate = await ref
        .read(exchangeRateRepositoryProvider)
        .getRate(_currency, project.baseCurrency);
    if (rate != null && mounted) {
      setState(() {
        _rateController.text = rate.toDecimalString();
      });
    }
  }

  Future<void> _checkDuplicates() async {
    final amount = Money.tryParse(_amountController.text, currencyCode: _currency);
    final invoiceNo = _invoiceNoController.text.trim();
    final hashes = _pendingStoredFile != null
        ? <String>[_pendingStoredFile!.sha256Hash]
        : const <String>[];

    if ((amount == null || !amount.isPositive) &&
        invoiceNo.isEmpty &&
        hashes.isEmpty) {
      if (mounted && _duplicateMatches.isNotEmpty) {
        setState(() => _duplicateMatches = const <DuplicateMatch>[]);
      }
      return;
    }

    final seq = ++_duplicateCheckSeq;
    try {
      final repo = ref.read(claimsRepositoryProvider);
      final matches = await repo.findDuplicates(
        incurredAtUtc: _incurredDateUtc,
        amount: amount ?? Money.zero(_currency),
        merchant: _merchantController.text.trim(),
        invoiceCode: _invoiceCode,
        invoiceNumber: invoiceNo.isEmpty ? null : invoiceNo,
        incomingSha256Hashes: hashes,
        excludeExpenseId: widget.expenseId,
      );
      if (!mounted || seq != _duplicateCheckSeq) return;
      setState(() {
        _duplicateMatches = matches;
        if (matches.isEmpty) {
          _duplicateDismissed = false;
        }
      });
    } catch (_) {
      // Non-blocking check; never crash user entry.
    }
  }

  Future<void> _pickDate() async {
    final initial = DateTime(
      _incurredDateUtc.year,
      _incurredDateUtc.month,
      _incurredDateUtc.day,
    );
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 1),
    );
    if (picked != null && mounted) {
      setState(() {
        _incurredDateUtc = DateTime.utc(picked.year, picked.month, picked.day);
        _dateNeedsReview = false;
        _isDirty = true;
      });
      await _checkDuplicates();
    }
  }

  Future<void> _createInlineProject() async {
    final defaultCurrency = ref.read(defaultBaseCurrencyProvider);
    final created = await showProjectFormDialog(
      context,
      ref: ref,
      defaultCurrency: defaultCurrency,
    );
    if (created != null && mounted) {
      setState(() {
        _selectedProjectId = created.id;
        _isDirty = true;
      });
      await _refreshExchangeRateIfNeeded();
    }
  }

  Future<void> _showRawOcrSheet() async {
    final l10n = context.l10n;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            CoinPouchSpacing.lg,
            0,
            CoinPouchSpacing.lg,
            CoinPouchSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.receiptRawOcrSheetTitle,
                      style: Theme.of(sheetContext).textTheme.headlineSmall,
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.actionCopy,
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: _ocrRawText));
                      showCoinPouchSnackBar(
                        context,
                        message: l10n.feedbackCopied,
                      );
                    },
                    icon: const Icon(Icons.copy_rounded),
                  ),
                  IconButton(
                    tooltip: l10n.actionClose,
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: CoinPouchSpacing.sm),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 360),
                child: SingleChildScrollView(
                  child: SelectableText(
                    _ocrRawText.isEmpty ? '-' : _ocrRawText,
                    style: Theme.of(sheetContext).textTheme.bodyMedium,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openFullscreenImagePreview({String? absolutePath, Uint8List? bytes}) {
    final l10n = context.l10n;
    final Widget imageWidget = bytes != null
        ? Image.memory(bytes)
        : Image.file(File(absolutePath!));
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog.fullscreen(
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: l10n.actionClose,
              onPressed: () => Navigator.of(dialogContext).pop(),
              icon: const Icon(Icons.close_rounded),
            ),
            title: Text(_originalFilename ?? l10n.receiptConfirmTitle),
          ),
          body: InteractiveViewer(
            minScale: 1.0,
            maxScale: 4.0,
            child: Center(
              child: imageWidget,
            ),
          ),
        ),
      ),
    );
  }

  Future<bool> _confirmDiscardChanges() async {
    final l10n = context.l10n;
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.discardChangesTitle),
        content: Text(l10n.discardChangesBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.discardChangesKeep),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.discardChangesConfirm),
          ),
        ],
      ),
    );
    return discard == true;
  }

  Future<void> _deleteCurrentExpense() async {
    final existing = _existingExpense;
    if (existing == null) return;
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.actionDelete),
        content: Text(
          existing.merchant.isNotEmpty
              ? '${existing.merchant} · ${existing.amount.format(showCode: true)}'
              : existing.amount.format(showCode: true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.actionDelete),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(claimsRepositoryProvider).deleteExpense(existing.id);
      if (mounted) {
        setState(() {
          _isDirty = false;
          _allowPopWithoutConfirm = true;
        });
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      }
    }
  }

  Future<void> _saveReceipt(List<ReimbursementProject> projects) async {
    if (_saving) return;
    final l10n = context.l10n;

    setState(() => _hasSubmittedOnce = true);
    final errors = <String>[];
    final parsedAmount = Money.tryParse(
      _amountController.text,
      currencyCode: _currency,
    );
    if (parsedAmount == null || !parsedAmount.isPositive) {
      errors.add(l10n.errorAmountRequired);
    }
    if (_selectedProjectId == null ||
        !projects.any((p) => p.id == _selectedProjectId)) {
      errors.add(l10n.errorProjectRequired);
    }

    final formValid = _formKey.currentState?.validate() ?? false;
    if (!formValid || errors.isNotEmpty) {
      setState(() => _validationErrors = errors);
      if (errors.length >= 2) {
        _errorSummaryFocusNode.requestFocus();
      }
      return;
    }

    setState(() {
      _saving = true;
      _validationErrors = const <String>[];
    });

    try {
      final project = projects.firstWhere((p) => p.id == _selectedProjectId);
      ExchangeRate? exchangeRate;
      if (_currency != project.baseCurrency) {
        final rateRaw = _rateController.text.trim();
        if (rateRaw.isNotEmpty) {
          try {
            exchangeRate = ExchangeRate.parse(
              rateRaw,
              fromCurrency: _currency,
              toCurrency: project.baseCurrency,
              allowRounding: true,
            );
          } on MoneyException {
            exchangeRate = null;
          }
        }
        exchangeRate ??= await ref
            .read(exchangeRateRepositoryProvider)
            .getRate(_currency, project.baseCurrency);
      } else {
        exchangeRate = ExchangeRate.identity(_currency);
      }

      final repo = ref.read(claimsRepositoryProvider);
      final invoiceNo = _invoiceNoController.text.trim();
      final merchant = _merchantController.text.trim();
      final notes = _notesController.text.trim();
      final allReviewed =
          !_amountNeedsReview &&
          !_dateNeedsReview &&
          !_merchantNeedsReview &&
          !_categoryNeedsReview &&
          !_invoiceNeedsReview;

      final ExpenseItem saved;
      if (_existingExpense == null) {
        saved = await repo.addExpense(
          projectId: project.id,
          amount: parsedAmount!,
          exchangeRate: exchangeRate,
          incurredAtUtc: _incurredDateUtc,
          merchant: merchant,
          category: _category,
          invoiceNumber: invoiceNo.isEmpty ? null : invoiceNo,
          invoiceCode: _invoiceCode,
          ocrRawText: _ocrRawText.isEmpty ? null : _ocrRawText,
          ocrVerified: _ocrRawText.isNotEmpty && allReviewed,
          duplicateWarningDismissed: _duplicateDismissed,
          notes: notes,
        );
      } else {
        final effectiveRate = exchangeRate ?? _existingExpense!.exchangeRate;
        final converted = parsedAmount!.convertTo(project.baseCurrency, effectiveRate);
        saved = await repo.updateExpense(
          _existingExpense!.copyWith(
            projectId: project.id,
            amount: parsedAmount,
            exchangeRate: effectiveRate,
            convertedAmount: converted,
            incurredAtUtc: _incurredDateUtc,
            merchant: merchant,
            category: _category,
            invoiceNumber: invoiceNo.isEmpty ? null : invoiceNo,
            invoiceCode: _invoiceCode,
            ocrRawText: _ocrRawText.isEmpty ? null : _ocrRawText,
            ocrVerified: _ocrRawText.isNotEmpty ? allReviewed : _existingExpense!.ocrVerified,
            duplicateWarningDismissed: _duplicateDismissed,
            notes: notes,
          ),
        );
      }

      if (_pendingStoredFile != null && _attachmentType != null) {
        await repo.attachFile(
          expenseId: saved.id,
          fileType: _attachmentType!,
          storedFile: _pendingStoredFile!,
          originalFilename: _originalFilename ?? '',
        );
      }

      if (!mounted) return;
      setState(() {
        _saving = false;
        _isDirty = false;
        _allowPopWithoutConfirm = true;
      });
      showCoinPouchSnackBar(context, message: l10n.receiptSavedFeedback);
      widget.onSaved?.call(saved);
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(saved);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        showCoinPouchSnackBar(context, message: l10n.errorUnexpected);
      }
    }
  }

  InputDecoration _buildReviewAwareDecoration(
    BuildContext context, {
    required String labelText,
    required bool needsReview,
    required VoidCallback onAcknowledgeReview,
    Widget? prefixIcon,
    String? prefixText,
  }) {
    final l10n = context.l10n;
    final semantic = Theme.of(context).semanticColors;

    if (!needsReview) {
      return InputDecoration(
        labelText: labelText,
        prefixIcon: prefixIcon,
        prefixText: prefixText,
      );
    }

    final amberBorder = OutlineInputBorder(
      borderRadius: CoinPouchRadius.cardBorderRadius,
      borderSide: BorderSide(
        color: semantic.ocrLowConfidenceBorder,
        width: 1.5,
      ),
    );

    return InputDecoration(
      labelText: labelText,
      prefixIcon: prefixIcon,
      prefixText: prefixText,
      filled: true,
      fillColor: semantic.ocrLowConfidenceFill,
      enabledBorder: amberBorder,
      focusedBorder: amberBorder.copyWith(
        borderSide: BorderSide(
          color: semantic.ocrLowConfidenceBorder,
          width: 2,
        ),
      ),
      helperText: l10n.receiptVerifyOcrHelper,
      helperStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: semantic.ocrLowConfidenceText,
        fontWeight: FontWeight.w500,
      ),
      suffixIcon: IconButton(
        tooltip: l10n.badgeOcrVerified,
        onPressed: onAcknowledgeReview,
        icon: Icon(
          Icons.auto_fix_high_rounded,
          color: semantic.ocrLowConfidenceText,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final projectsAsync = ref.watch(projectsStreamProvider);
    final projects = projectsAsync.value ?? const <ReimbursementProject>[];

    // Auto-select first project when none preselected and projects exist.
    if (_selectedProjectId == null && projects.isNotEmpty) {
      final preferred = projects
          .where((p) => p.status != ProjectStatus.reimbursed)
          .firstOrNull;
      _selectedProjectId = (preferred ?? projects.first).id;
    }

    final selectedProject = projects
        .where((p) => p.id == _selectedProjectId)
        .firstOrNull;
    final isEditing = widget.expenseId != null;

    return PopScope(
      canPop: !_isDirty || _saving || _allowPopWithoutConfirm,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (!_isDirty || _saving || _allowPopWithoutConfirm) {
          if (context.mounted && Navigator.of(context).canPop()) {
            Navigator.of(context).pop(result);
          }
          return;
        }
        final discard = await _confirmDiscardChanges();
        if (discard && context.mounted) {
          setState(() {
            _isDirty = false;
            _allowPopWithoutConfirm = true;
          });
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(isEditing ? l10n.receiptEditTitle : l10n.receiptConfirmTitle),
          actions: [
            if (isEditing && _existingExpense != null)
              IconButton(
                tooltip: l10n.actionDelete,
                onPressed: _deleteCurrentExpense,
                icon: const Icon(Icons.delete_outline_rounded),
              ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.all(CoinPouchSpacing.md),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border(
                top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
              ),
            ),
            child: SizedBox(
              height: 52,
              child: FilledButton(
                key: const ValueKey('receipt_save_button'),
                onPressed: _saving ? null : () => _saveReceipt(projects),
                child: _saving
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(width: CoinPouchSpacing.xs),
                          Text(l10n.receiptSavingCta),
                        ],
                      )
                    : Text(l10n.receiptSaveCta),
              ),
            ),
          ),
        ),
        body: _loadingExisting
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(
                top: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: CoinPouchBreakpoints.tabletSheetMaxWidth,
                    ),
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        CoinPouchSpacing.md,
                        CoinPouchSpacing.md,
                        CoinPouchSpacing.md,
                        CoinPouchSpacing.xl + MediaQuery.viewInsetsOf(context).bottom,
                      ),
                      child: Form(
                        key: _formKey,
                        autovalidateMode: _hasSubmittedOnce
                            ? AutovalidateMode.onUserInteraction
                            : AutovalidateMode.disabled,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildMediaSection(context),
                            const SizedBox(height: CoinPouchSpacing.sm),
                            _buildOcrStatusBanner(context),
                            if (_duplicateMatches.isNotEmpty && !_duplicateDismissed) ...[
                              const SizedBox(height: CoinPouchSpacing.sm),
                              _buildDuplicateBanner(context, _duplicateMatches.first),
                            ],
                            if (_validationErrors.length >= 2) ...[
                              const SizedBox(height: CoinPouchSpacing.sm),
                              _buildErrorSummaryBanner(context),
                            ],
                            const SizedBox(height: CoinPouchSpacing.md),
                            _buildAmountRow(context, selectedProject),
                            if (selectedProject != null &&
                                selectedProject.baseCurrency != _currency) ...[
                              const SizedBox(height: CoinPouchSpacing.sm),
                              _buildExchangeRateRow(context, selectedProject),
                            ],
                            const SizedBox(height: CoinPouchSpacing.md),
                            _buildDateSection(context),
                            const SizedBox(height: CoinPouchSpacing.md),
                            TextFormField(
                              key: const ValueKey('receipt_merchant_field'),
                              controller: _merchantController,
                              textInputAction: TextInputAction.next,
                              decoration: _buildReviewAwareDecoration(
                                context,
                                labelText: l10n.fieldMerchantLabel,
                                needsReview: _merchantNeedsReview,
                                onAcknowledgeReview: () =>
                                    setState(() => _merchantNeedsReview = false),
                              ),
                              onChanged: (_) {
                                setState(() {
                                  _isDirty = true;
                                  _merchantNeedsReview = false;
                                });
                                _checkDuplicates();
                              },
                            ),
                            const SizedBox(height: CoinPouchSpacing.md),
                            _buildCategorySection(context),
                            const SizedBox(height: CoinPouchSpacing.md),
                            _buildProjectSelector(context, projects),
                            const SizedBox(height: CoinPouchSpacing.md),
                            TextFormField(
                              key: const ValueKey('receipt_invoice_field'),
                              controller: _invoiceNoController,
                              style: CoinPouchTypography.invoiceCode(context),
                              textInputAction: TextInputAction.next,
                              decoration: _buildReviewAwareDecoration(
                                context,
                                labelText: l10n.fieldInvoiceNoLabel,
                                needsReview: _invoiceNeedsReview,
                                onAcknowledgeReview: () =>
                                    setState(() => _invoiceNeedsReview = false),
                              ),
                              onChanged: (_) {
                                setState(() {
                                  _isDirty = true;
                                  _invoiceNeedsReview = false;
                                });
                                _checkDuplicates();
                              },
                            ),
                            const SizedBox(height: CoinPouchSpacing.md),
                            TextFormField(
                              key: const ValueKey('receipt_notes_field'),
                              controller: _notesController,
                              minLines: 2,
                              maxLines: 4,
                              decoration: InputDecoration(
                                labelText: l10n.fieldNotesLabel,
                              ),
                              onChanged: (_) => setState(() => _isDirty = true),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildMediaSection(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;

    if ((_previewAbsolutePath == null && _previewBytes == null) ||
        _attachmentType == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(CoinPouchSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.add_a_photo_outlined,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: CoinPouchSpacing.xs),
                  Expanded(
                    child: Text(
                      l10n.receiptAttachBanner,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: CoinPouchSpacing.sm),
              Wrap(
                spacing: CoinPouchSpacing.xs,
                runSpacing: CoinPouchSpacing.xs,
                children: [
                  FilledButton.tonalIcon(
                    key: const ValueKey('capture_camera_button'),
                    onPressed: () => _pickMedia(ReceiptCaptureMode.camera),
                    icon: const Icon(Icons.document_scanner_rounded),
                    label: Text(l10n.quickCaptureCamera),
                  ),
                  OutlinedButton.icon(
                    key: const ValueKey('capture_gallery_button'),
                    onPressed: () => _pickMedia(ReceiptCaptureMode.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(l10n.quickCaptureGallery),
                  ),
                  OutlinedButton.icon(
                    key: const ValueKey('capture_pdf_button'),
                    onPressed: () => _pickMedia(ReceiptCaptureMode.pdf),
                    icon: const Icon(Icons.picture_as_pdf_rounded),
                    label: Text(l10n.quickCapturePdf),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final isPdf = _attachmentType == AttachmentFileType.pdf;
    final hasMemoryPreview = _previewBytes != null && _previewBytes!.isNotEmpty;
    final hasFilePreview =
        _previewAbsolutePath != null && File(_previewAbsolutePath!).existsSync();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 200,
          decoration: BoxDecoration(
            color: colorScheme.surfaceDim,
            borderRadius: const BorderRadius.all(
              Radius.circular(CoinPouchRadius.lg),
            ),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: isPdf
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(CoinPouchSpacing.md),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.picture_as_pdf_rounded,
                          size: 48,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(height: CoinPouchSpacing.xs),
                        Text(
                          _originalFilename ?? l10n.claimAttachmentPdf,
                          style: Theme.of(context).textTheme.titleSmall,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              : hasMemoryPreview
              ? InkWell(
                  onTap: () => _openFullscreenImagePreview(bytes: _previewBytes),
                  child: Image.memory(
                    _previewBytes!,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) => Center(
                      child: Icon(
                        Icons.broken_image_outlined,
                        size: 40,
                        color: colorScheme.error,
                      ),
                    ),
                  ),
                )
              : hasFilePreview
              ? InkWell(
                  onTap: () => _openFullscreenImagePreview(
                    absolutePath: _previewAbsolutePath,
                  ),
                  child: Image.file(
                    File(_previewAbsolutePath!),
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) => Center(
                      child: Icon(
                        Icons.broken_image_outlined,
                        size: 40,
                        color: colorScheme.error,
                      ),
                    ),
                  ),
                )
              : Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.broken_image_outlined,
                        size: 40,
                        color: colorScheme.error,
                      ),
                      const SizedBox(height: CoinPouchSpacing.xs),
                      Text(
                        l10n.claimAttachmentMissingFile,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
        ),
        const SizedBox(height: CoinPouchSpacing.xs),
        Wrap(
          spacing: CoinPouchSpacing.xs,
          runSpacing: CoinPouchSpacing.xs,
          children: [
            OutlinedButton.icon(
              key: const ValueKey('receipt_retake_button'),
              onPressed: () => _pickMedia(
                isPdf ? ReceiptCaptureMode.pdf : ReceiptCaptureMode.camera,
              ),
              icon: Icon(
                isPdf ? Icons.picture_as_pdf_rounded : Icons.camera_alt_outlined,
                size: CoinPouchIconSize.sm,
              ),
              label: Text(l10n.receiptRetake),
            ),
            if (_ocrRawText.isNotEmpty)
              OutlinedButton.icon(
                key: const ValueKey('receipt_raw_ocr_button'),
                onPressed: _showRawOcrSheet,
                icon: const Icon(
                  Icons.text_snippet_outlined,
                  size: CoinPouchIconSize.sm,
                ),
                label: Text(l10n.receiptRawOcr),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildOcrStatusBanner(BuildContext context) {
    final l10n = context.l10n;
    final semantic = Theme.of(context).semanticColors;

    return switch (_ocrStatus) {
      _OcrUiStatus.idle => const SizedBox.shrink(),
      _OcrUiStatus.scanning => Container(
        key: const ValueKey('ocr_scanning_banner'),
        padding: const EdgeInsets.all(CoinPouchSpacing.sm),
        decoration: BoxDecoration(
          color: semantic.infoContainer,
          borderRadius: CoinPouchRadius.cardBorderRadius,
          border: Border.all(color: semantic.infoBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.receiptScanningBanner,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: semantic.onInfoContainer,
              ),
            ),
            const SizedBox(height: CoinPouchSpacing.xs),
            const LinearProgressIndicator(),
          ],
        ),
      ),
      _OcrUiStatus.autoFilled => Container(
        key: const ValueKey('ocr_autofilled_banner'),
        padding: const EdgeInsets.all(CoinPouchSpacing.sm),
        decoration: BoxDecoration(
          color: semantic.infoContainer,
          borderRadius: CoinPouchRadius.cardBorderRadius,
          border: Border.all(color: semantic.infoBorder),
        ),
        child: Row(
          children: [
            Icon(
              Icons.auto_fix_high_rounded,
              size: CoinPouchIconSize.sm,
              color: semantic.onInfoContainer,
            ),
            const SizedBox(width: CoinPouchSpacing.xs),
            Expanded(
              child: Text(
                l10n.receiptAutoFilledBanner(_ocrFilledCount),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: semantic.onInfoContainer,
                ),
              ),
            ),
          ],
        ),
      ),
      _OcrUiStatus.failed => Container(
        key: const ValueKey('ocr_failed_banner'),
        padding: const EdgeInsets.all(CoinPouchSpacing.sm),
        decoration: BoxDecoration(
          color: semantic.warningContainer,
          borderRadius: CoinPouchRadius.cardBorderRadius,
          border: Border.all(color: semantic.warningBorder),
        ),
        child: Row(
          children: [
            Icon(
              Icons.warning_amber_rounded,
              size: CoinPouchIconSize.sm,
              color: semantic.onWarningContainer,
            ),
            const SizedBox(width: CoinPouchSpacing.xs),
            Expanded(
              child: Text(
                l10n.receiptOcrFailedBanner,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: semantic.onWarningContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    };
  }

  Widget _buildDuplicateBanner(BuildContext context, DuplicateMatch match) {
    final l10n = context.l10n;
    final semantic = Theme.of(context).semanticColors;
    final parsedAmount = Money.tryParse(_amountController.text, currencyCode: _currency);
    final displayAmount =
        parsedAmount?.format(showCode: true) ?? _amountController.text.trim();
    final displayMerchant = _merchantController.text.trim().isNotEmpty
        ? _merchantController.text.trim()
        : expenseCategoryLabel(l10n, _category);

    return Container(
      key: const ValueKey('receipt_duplicate_banner'),
      padding: const EdgeInsets.all(CoinPouchSpacing.md),
      decoration: BoxDecoration(
        color: semantic.warningContainer,
        borderRadius: CoinPouchRadius.cardBorderRadius,
        border: Border.all(color: semantic.warningBorder, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.content_copy_rounded,
                size: CoinPouchIconSize.sm,
                color: semantic.onWarningContainer,
              ),
              const SizedBox(width: CoinPouchSpacing.xs),
              Expanded(
                child: Text(
                  l10n.receiptDuplicateTitle,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: semantic.onWarningContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: CoinPouchSpacing.xxs),
          Text(
            l10n.receiptDuplicateBody(
              displayMerchant,
              displayAmount,
              match.existingProjectTitle,
              formatIsoDate(_incurredDateUtc),
            ),
            style: Theme.of(context).textTheme.bodySmall?.tabular.copyWith(
              color: semantic.onWarningContainer,
            ),
          ),
          const SizedBox(height: CoinPouchSpacing.sm),
          Wrap(
            spacing: CoinPouchSpacing.xs,
            runSpacing: CoinPouchSpacing.xs,
            children: [
              OutlinedButton(
                key: const ValueKey('receipt_duplicate_view_button'),
                onPressed: () {
                  if (widget.onViewDuplicate != null) {
                    widget.onViewDuplicate!(match);
                    return;
                  }
                  final router = GoRouter.maybeOf(context);
                  if (router != null) {
                    router.push(AppRoutePaths.receiptEditPath(match.existingExpenseId));
                  }
                },
                child: Text(l10n.receiptDuplicateView),
              ),
              FilledButton.tonal(
                key: const ValueKey('receipt_duplicate_keep_button'),
                onPressed: () => setState(() => _duplicateDismissed = true),
                child: Text(l10n.receiptDuplicateKeep),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildErrorSummaryBanner(BuildContext context) {
    final l10n = context.l10n;
    final semantic = Theme.of(context).semanticColors;

    return Focus(
      focusNode: _errorSummaryFocusNode,
      child: Container(
        key: const ValueKey('receipt_error_summary'),
        padding: const EdgeInsets.all(CoinPouchSpacing.md),
        decoration: BoxDecoration(
          color: semantic.dangerContainer,
          borderRadius: CoinPouchRadius.cardBorderRadius,
          border: Border.all(color: semantic.dangerBorder, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.error_outline_rounded,
                  size: CoinPouchIconSize.sm,
                  color: semantic.onDangerContainer,
                ),
                const SizedBox(width: CoinPouchSpacing.xs),
                Expanded(
                  child: Text(
                    l10n.errorSummaryTitle,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: semantic.onDangerContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: CoinPouchSpacing.xs),
            for (final error in _validationErrors)
              Text(
                '• $error',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: semantic.onDangerContainer,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAmountRow(
    BuildContext context,
    ReimbursementProject? selectedProject,
  ) {
    final l10n = context.l10n;
    final currencies = CurrencyRegistry.all.values.toList(growable: false);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 112,
          child: DropdownButtonFormField<String>(
            key: const ValueKey('receipt_currency_dropdown'),
            initialValue: _currency,
            isExpanded: true,
            items: currencies
                .map(
                  (info) => DropdownMenuItem<String>(
                    value: info.code,
                    child: Text(
                      '${info.code} ${info.symbol}',
                      style: Theme.of(context).textTheme.labelLarge?.tabular,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(growable: false),
            onChanged: (value) async {
              if (value == null || value == _currency) return;
              setState(() {
                _currency = value;
                _isDirty = true;
              });
              await _refreshExchangeRateIfNeeded();
              await _checkDuplicates();
            },
          ),
        ),
        const SizedBox(width: CoinPouchSpacing.xs),
        Expanded(
          child: TextFormField(
            key: const ValueKey('receipt_amount_field'),
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: CoinPouchTypography.kpiMoney(context),
            decoration: _buildReviewAwareDecoration(
              context,
              labelText: l10n.fieldAmountLabel,
              needsReview: _amountNeedsReview,
              onAcknowledgeReview: () =>
                  setState(() => _amountNeedsReview = false),
            ),
            validator: (value) {
              final parsed = Money.tryParse(value ?? '', currencyCode: _currency);
              if (parsed == null || !parsed.isPositive) {
                return l10n.errorAmountRequired;
              }
              return null;
            },
            onChanged: (_) {
              setState(() {
                _isDirty = true;
                _amountNeedsReview = false;
              });
              _checkDuplicates();
            },
          ),
        ),
      ],
    );
  }

  Widget _buildExchangeRateRow(
    BuildContext context,
    ReimbursementProject project,
  ) {
    final l10n = context.l10n;
    final parsedAmount = Money.tryParse(_amountController.text, currencyCode: _currency);
    Money? previewConverted;
    if (parsedAmount != null && parsedAmount.isPositive) {
      try {
        final rate = ExchangeRate.parse(
          _rateController.text,
          fromCurrency: _currency,
          toCurrency: project.baseCurrency,
          allowRounding: true,
        );
        previewConverted = parsedAmount.convertTo(project.baseCurrency, rate);
      } on MoneyException {
        previewConverted = null;
      }
    }

    return Row(
      children: [
        Expanded(
          child: TextFormField(
            key: const ValueKey('receipt_exchange_rate_field'),
            controller: _rateController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: Theme.of(context).textTheme.bodyMedium?.tabular,
            decoration: InputDecoration(
              labelText:
                  '${l10n.receiptExchangeRateLabel} ($_currency → ${project.baseCurrency})',
            ),
            onChanged: (_) => setState(() => _isDirty = true),
          ),
        ),
        if (previewConverted != null) ...[
          const SizedBox(width: CoinPouchSpacing.sm),
          Text(
            l10n.receiptConvertedPreview(
              previewConverted.format(),
              project.baseCurrency,
            ),
            style: Theme.of(context).textTheme.labelLarge?.tabular.copyWith(
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDateSection(BuildContext context) {
    final l10n = context.l10n;
    final todayUtc = toUtcCalendarDate(DateTime.now().toUtc());
    final yesterdayUtc = DateTime.utc(
      todayUtc.year,
      todayUtc.month,
      todayUtc.day - 1,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          key: const ValueKey('receipt_date_picker_field'),
          borderRadius: CoinPouchRadius.cardBorderRadius,
          onTap: _pickDate,
          child: InputDecorator(
            decoration: _buildReviewAwareDecoration(
              context,
              labelText: l10n.fieldDateLabel,
              needsReview: _dateNeedsReview,
              onAcknowledgeReview: () => setState(() => _dateNeedsReview = false),
              prefixIcon: const Icon(Icons.calendar_today_rounded),
            ),
            child: Text(
              formatIsoDate(_incurredDateUtc),
              style: Theme.of(context).textTheme.bodyLarge?.tabular,
            ),
          ),
        ),
        const SizedBox(height: CoinPouchSpacing.xs),
        Wrap(
          spacing: CoinPouchSpacing.xs,
          runSpacing: CoinPouchSpacing.xs,
          children: [
            ChoiceChip(
              label: Text(l10n.commonToday),
              selected: _incurredDateUtc == todayUtc,
              onSelected: (_) {
                setState(() {
                  _incurredDateUtc = todayUtc;
                  _dateNeedsReview = false;
                  _isDirty = true;
                });
                _checkDuplicates();
              },
            ),
            ChoiceChip(
              label: Text(l10n.commonYesterday),
              selected: _incurredDateUtc == yesterdayUtc,
              onSelected: (_) {
                setState(() {
                  _incurredDateUtc = yesterdayUtc;
                  _dateNeedsReview = false;
                  _isDirty = true;
                });
                _checkDuplicates();
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCategorySection(BuildContext context) {
    final l10n = context.l10n;
    final semantic = Theme.of(context).semanticColors;

    return Container(
      padding: _categoryNeedsReview
          ? const EdgeInsets.all(CoinPouchSpacing.sm)
          : EdgeInsets.zero,
      decoration: _categoryNeedsReview
          ? BoxDecoration(
              color: semantic.ocrLowConfidenceFill,
              borderRadius: CoinPouchRadius.cardBorderRadius,
              border: Border.all(
                color: semantic.ocrLowConfidenceBorder,
                width: 1.5,
              ),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                l10n.fieldCategoryLabel,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              if (_categoryNeedsReview) ...[
                const SizedBox(width: CoinPouchSpacing.xs),
                Icon(
                  Icons.auto_fix_high_rounded,
                  size: 16,
                  color: semantic.ocrLowConfidenceText,
                ),
                const SizedBox(width: CoinPouchSpacing.xxs),
                Text(
                  l10n.receiptVerifyOcrHelper,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: semantic.ocrLowConfidenceText,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: CoinPouchSpacing.xs),
          Wrap(
            spacing: CoinPouchSpacing.xs,
            runSpacing: CoinPouchSpacing.xs,
            children: [
              for (final cat in ExpenseCategory.values)
                ChoiceChip(
                  key: ValueKey('receipt_category_${cat.dbValue}'),
                  avatar: Icon(expenseCategoryIcon(cat), size: 18),
                  label: Text(expenseCategoryLabel(l10n, cat)),
                  selected: _category == cat,
                  onSelected: (_) {
                    setState(() {
                      _category = cat;
                      _categoryNeedsReview = false;
                      _isDirty = true;
                    });
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProjectSelector(
    BuildContext context,
    List<ReimbursementProject> projects,
  ) {
    final l10n = context.l10n;
    final effectiveValue = projects.any((p) => p.id == _selectedProjectId)
        ? _selectedProjectId
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          key: const ValueKey('receipt_project_dropdown'),
          initialValue: effectiveValue,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: l10n.fieldProjectLabel,
          ),
          items: projects
              .map(
                (project) => DropdownMenuItem<String>(
                  value: project.id,
                  child: Text(
                    '${project.title} (${project.baseCurrency})',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(growable: false),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return l10n.errorProjectRequired;
            }
            return null;
          },
          onChanged: (value) async {
            setState(() {
              _selectedProjectId = value;
              _isDirty = true;
            });
            await _refreshExchangeRateIfNeeded();
          },
        ),
        const SizedBox(height: CoinPouchSpacing.xs),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('receipt_create_project_inline'),
            onPressed: _createInlineProject,
            icon: const Icon(Icons.add_rounded, size: CoinPouchIconSize.sm),
            label: Text(l10n.receiptCreateProjectOption),
          ),
        ),
      ],
    );
  }
}
