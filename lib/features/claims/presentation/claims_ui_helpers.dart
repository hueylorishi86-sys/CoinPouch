import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:leakguard/app/l10n/app_localizations.dart';
import 'package:leakguard/app/l10n/l10n_extensions.dart';
import 'package:leakguard/app/theme/leakguard_theme.dart';
import 'package:leakguard/core/domain/domain.dart';
import 'package:leakguard/core/money/money.dart';
import 'package:leakguard/core/widgets/widgets.dart';
import 'package:leakguard/features/claims/data/claims_providers.dart';
import 'package:leakguard/features/claims/domain/pdf_packager.dart';
import 'package:leakguard/features/settings/presentation/settings_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Semantic visual tones for [ClaimsStatusBadge], strictly pairing
/// color + icon + text (`docs/UI_SPECS.md` §6).
enum ClaimsBadgeTone { neutral, warning, info, success, danger }

/// Self-contained Material 3 semantic status badge (`color + icon + text`).
/// Delegates cleanly to core [StatusBadge] for unified soft-capsule styling
/// across Light & Dark themes while preserving backward compatibility.
class ClaimsStatusBadge extends StatelessWidget {
  const ClaimsStatusBadge({
    super.key,
    required this.tone,
    required this.icon,
    required this.label,
  });

  final ClaimsBadgeTone tone;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final mappedTone = switch (tone) {
      ClaimsBadgeTone.neutral => StatusBadgeTone.neutral,
      ClaimsBadgeTone.warning => StatusBadgeTone.warning,
      ClaimsBadgeTone.info => StatusBadgeTone.info,
      ClaimsBadgeTone.success => StatusBadgeTone.success,
      ClaimsBadgeTone.danger => StatusBadgeTone.danger,
    };

    return StatusBadge(
      label: label,
      icon: icon,
      tone: mappedTone,
      compact: true,
    );
  }
}

/// Maps [ProjectStatus] to its localized label.
String projectStatusLabel(AppLocalizations l10n, ProjectStatus status) =>
    switch (status) {
      ProjectStatus.draft => l10n.statusClaimDraft,
      ProjectStatus.pending => l10n.statusClaimPending,
      ProjectStatus.submitted => l10n.statusClaimSubmitted,
      ProjectStatus.reimbursed => l10n.statusClaimReimbursed,
    };

/// Maps [ProjectStatus] to its Material Rounded vector glyph.
IconData projectStatusIcon(ProjectStatus status) => switch (status) {
  ProjectStatus.draft => Icons.edit_note_rounded,
  ProjectStatus.pending => Icons.schedule_send_rounded,
  ProjectStatus.submitted => Icons.hourglass_top_rounded,
  ProjectStatus.reimbursed => Icons.check_circle_rounded,
};

/// Maps [ProjectStatus] to its semantic badge tone.
ClaimsBadgeTone projectStatusTone(ProjectStatus status) => switch (status) {
  ProjectStatus.draft => ClaimsBadgeTone.neutral,
  ProjectStatus.pending => ClaimsBadgeTone.warning,
  ProjectStatus.submitted => ClaimsBadgeTone.info,
  ProjectStatus.reimbursed => ClaimsBadgeTone.success,
};

/// Maps [ExpenseCategory] to its localized label.
String expenseCategoryLabel(AppLocalizations l10n, ExpenseCategory category) =>
    switch (category) {
      ExpenseCategory.transport => l10n.categoryTransport,
      ExpenseCategory.meal => l10n.categoryMeal,
      ExpenseCategory.lodging => l10n.categoryLodging,
      ExpenseCategory.office => l10n.categoryOffice,
      ExpenseCategory.telecom => l10n.categoryTelecom,
      ExpenseCategory.other => l10n.categoryOther,
    };

/// Maps [ExpenseCategory] to its Material Rounded vector glyph.
IconData expenseCategoryIcon(ExpenseCategory category) => switch (category) {
  ExpenseCategory.transport => Icons.directions_car_outlined,
  ExpenseCategory.meal => Icons.restaurant_outlined,
  ExpenseCategory.lodging => Icons.hotel_outlined,
  ExpenseCategory.office => Icons.work_outline_rounded,
  ExpenseCategory.telecom => Icons.wifi_rounded,
  ExpenseCategory.other => Icons.category_outlined,
};

/// Formats a UTC date as `YYYY-MM-DD`.
String formatIsoDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Formats a UTC date as `MM/DD`.
String formatMonthDay(DateTime date) {
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$m/$d';
}

/// Formats byte count cleanly for file size chips (e.g. `18 KB`, `2.4 MB`).
String formatFileSizeBytes(int bytes) {
  if (bytes < 1024) {
    return '$bytes B';
  }
  if (bytes < 1024 * 1024) {
    final kb = (bytes / 1024).round();
    return '$kb KB';
  }
  final mb = (bytes / (1024 * 1024)).toStringAsFixed(1);
  return '$mb MB';
}

/// Builds a concise localized currency display string (e.g. `CNY · ¥ 人民币`).
String formatCurrencyOption(CurrencyInfo info, Locale locale) {
  final name = locale.languageCode == 'zh' ? info.chineseName : info.englishName;
  return '${info.code} · ${info.symbol} $name';
}

/// Formats multi-currency breakdown for secondary captions.
String formatCurrencyBreakdown(Map<String, Money> totalsByCurrency) {
  return totalsByCurrency.entries
      .map((entry) => entry.value.format(showCode: true))
      .join(' · ');
}

/// Safely computes whole-day difference `targetDate - todayDate` in UTC calendar days.
int calendarDaysUntil(DateTime targetUtc, {DateTime? nowUtc}) {
  final today = toUtcCalendarDate((nowUtc ?? DateTime.now()).toUtc());
  final target = toUtcCalendarDate(targetUtc.toUtc());
  return target.difference(today).inDays;
}

/// Safely reads an optional provider that may throw [UnimplementedError] when
/// not overridden in standalone widget tests.
T? tryReadOptionalProvider<T>(WidgetRef ref, Provider<T> provider) {
  try {
    return ref.read(provider);
  } on UnimplementedError {
    return null;
  } catch (error) {
    if (error.toString().contains('UnimplementedError')) {
      return null;
    }
    rethrow;
  }
}

/// Safely watches an optional provider that may throw [UnimplementedError].
T? tryWatchOptionalProvider<T>(WidgetRef ref, Provider<T> provider) {
  try {
    return ref.watch(provider);
  } on UnimplementedError {
    return null;
  } catch (error) {
    if (error.toString().contains('UnimplementedError')) {
      return null;
    }
    rethrow;
  }
}

// -----------------------------------------------------------------------------
// Injectable Presentation Ports (Camera / Gallery / PDF / Share / Fonts)
// -----------------------------------------------------------------------------

/// Injectable media & document picker port for receipt capture.
abstract interface class ReceiptMediaPicker {
  Future<String?> pickFromCamera();

  Future<String?> pickFromGallery();

  Future<String?> pickPdfFile();
}

/// Production [ReceiptMediaPicker] backed by `image_picker` and `file_picker`.
final class DefaultReceiptMediaPicker implements ReceiptMediaPicker {
  DefaultReceiptMediaPicker({
    ImagePicker? imagePicker,
    this.runWithLockSuppressed,
  }) : _imagePicker = imagePicker ?? ImagePicker();

  final ImagePicker _imagePicker;
  final LockSuppressionRunner? runWithLockSuppressed;

  Future<T> _suppressLock<T>(Future<T> Function() action) {
    final runner = runWithLockSuppressed;
    return runner != null ? runner(action) : action();
  }

  @override
  Future<String?> pickFromCamera() => _suppressLock(() async {
    final file = await _imagePicker.pickImage(source: ImageSource.camera);
    return file?.path;
  });

  @override
  Future<String?> pickFromGallery() => _suppressLock(() async {
    final file = await _imagePicker.pickImage(source: ImageSource.gallery);
    return file?.path;
  });

  @override
  Future<String?> pickPdfFile() => _suppressLock(() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const <String>['pdf'],
    );
    return picked?.path;
  });
}

final receiptMediaPickerProvider = Provider<ReceiptMediaPicker>(
  (ref) => DefaultReceiptMediaPicker(
    runWithLockSuppressed: <T>(Future<T> Function() action) =>
        ref.read(appLockControllerProvider.notifier).runWithLockSuppressed(action),
  ),
);

/// Injectable file sharing port wrapping `SharePlus.instance.share(...)`.
abstract interface class PackSharePort {
  Future<void> shareFiles(
    List<String> filePaths, {
    String? subject,
    String? text,
  });
}

/// Production [PackSharePort] backed by `share_plus`.
final class DefaultPackSharePort implements PackSharePort {
  const DefaultPackSharePort({
    this.runWithLockSuppressed,
  });

  final LockSuppressionRunner? runWithLockSuppressed;

  @override
  Future<void> shareFiles(
    List<String> filePaths, {
    String? subject,
    String? text,
  }) async {
    Future<void> performShare() async {
      final xFiles = filePaths.map(XFile.new).toList(growable: false);
      await SharePlus.instance.share(
        ShareParams(
          files: xFiles,
          subject: subject,
          text: text,
        ),
      );
    }

    final runner = runWithLockSuppressed;
    if (runner != null) {
      await runner(performShare);
    } else {
      await performShare();
    }
  }
}

final packSharePortProvider = Provider<PackSharePort>(
  (ref) => DefaultPackSharePort(
    runWithLockSuppressed: <T>(Future<T> Function() action) =>
        ref.read(appLockControllerProvider.notifier).runWithLockSuppressed(action),
  ),
);

/// Injectable TTF font loader for [PdfPackager].
abstract interface class ExportFontLoader {
  Future<PdfFontBundle> loadFonts();
}

/// Production [ExportFontLoader] that attempts bundled asset fonts first, then
/// falls back to installed OS TrueType fonts, throwing
/// [PdfExportException] with [PdfExportErrorCode.missingFontAsset] if none exist.
final class DefaultExportFontLoader implements ExportFontLoader {
  const DefaultExportFontLoader();

  static const List<String> _assetRegularCandidates = <String>[
    'assets/fonts/NotoSansSC-Regular.ttf',
    'assets/fonts/IBMPlexSans-Regular.ttf',
  ];

  static const List<String> _assetBoldCandidates = <String>[
    'assets/fonts/NotoSansSC-Bold.ttf',
    'assets/fonts/IBMPlexSans-SemiBold.ttf',
    'assets/fonts/IBMPlexSans-Bold.ttf',
  ];

  static const List<String> _systemRegularCandidates = <String>[
    '/system/fonts/Roboto-Regular.ttf',
    '/system/fonts/DroidSansFallback.ttf',
    r'C:\Windows\Fonts\Deng.ttf',
    r'C:\Windows\Fonts\simhei.ttf',
    r'C:\Windows\Fonts\arial.ttf',
    '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
  ];

  static const List<String> _systemBoldCandidates = <String>[
    '/system/fonts/Roboto-Bold.ttf',
    r'C:\Windows\Fonts\Dengb.ttf',
    r'C:\Windows\Fonts\arialbd.ttf',
    '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',
  ];

  @override
  Future<PdfFontBundle> loadFonts() async {
    final regularAsset = await _tryLoadAsset(_assetRegularCandidates);
    final boldAsset = await _tryLoadAsset(_assetBoldCandidates);
    if (regularAsset != null && regularAsset.isNotEmpty) {
      return PdfFontBundle(
        regularTtfBytes: regularAsset,
        boldTtfBytes: (boldAsset != null && boldAsset.isNotEmpty)
            ? boldAsset
            : regularAsset,
      );
    }

    final regularDisk = await _tryLoadDisk(_systemRegularCandidates);
    final boldDisk = await _tryLoadDisk(_systemBoldCandidates);
    if (regularDisk != null && regularDisk.isNotEmpty) {
      return PdfFontBundle(
        regularTtfBytes: regularDisk,
        boldTtfBytes: (boldDisk != null && boldDisk.isNotEmpty)
            ? boldDisk
            : regularDisk,
      );
    }

    throw const PdfExportException(
      PdfExportErrorCode.missingFontAsset,
      'No compatible TrueType (.ttf) font asset was found for PDF generation.',
    );
  }

  Future<Uint8List?> _tryLoadAsset(List<String> keys) async {
    for (final key in keys) {
      try {
        final data = await rootBundle.load(key);
        if (data.lengthInBytes > 0) {
          return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
        }
      } catch (_) {
        // Try next asset key.
      }
    }
    return null;
  }

  Future<Uint8List?> _tryLoadDisk(List<String> paths) async {
    for (final path in paths) {
      final file = File(path);
      if (file.existsSync()) {
        try {
          final bytes = await file.readAsBytes();
          if (bytes.isNotEmpty) {
            return bytes;
          }
        } catch (_) {
          // Try next path.
        }
      }
    }
    return null;
  }
}

final exportFontLoaderProvider = Provider<ExportFontLoader>(
  (ref) => const DefaultExportFontLoader(),
);

/// Directory provider for temporary generated PDF/Excel packs.
final exportDirectoryProvider = Provider<Future<Directory> Function()>(
  (ref) => getTemporaryDirectory,
);

// -----------------------------------------------------------------------------
// Create / Edit Reimbursement Project Dialog
// -----------------------------------------------------------------------------

/// Shows a Material 3 dialog to create a new [ReimbursementProject] or edit an
/// existing one. Uses strict integer [Money.tryParse] for budget input.
Future<ReimbursementProject?> showProjectFormDialog(
  BuildContext context, {
  required WidgetRef ref,
  ReimbursementProject? existing,
  String defaultCurrency = 'CNY',
}) {
  return showDialog<ReimbursementProject>(
    context: context,
    builder: (dialogContext) => _ProjectFormDialog(
      existing: existing,
      defaultCurrency: existing?.baseCurrency ?? defaultCurrency,
    ),
  );
}

class _ProjectFormDialog extends ConsumerStatefulWidget {
  const _ProjectFormDialog({
    required this.defaultCurrency,
    this.existing,
  });

  final ReimbursementProject? existing;
  final String defaultCurrency;

  @override
  ConsumerState<_ProjectFormDialog> createState() => _ProjectFormDialogState();
}

class _ProjectFormDialogState extends ConsumerState<_ProjectFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _budgetController;
  late final TextEditingController _notesController;
  late String _baseCurrency;
  DateTime? _deadlineAtUtc;
  bool _submitting = false;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _baseCurrency = CurrencyRegistry.isSupported(widget.defaultCurrency)
        ? CurrencyRegistry.of(widget.defaultCurrency).code
        : 'CNY';
    _titleController = TextEditingController(text: existing?.title ?? '');
    _budgetController = TextEditingController(
      text: existing?.budget?.toDecimalString() ?? '',
    );
    _notesController = TextEditingController(text: existing?.notes ?? '');
    _deadlineAtUtc = existing?.deadlineAtUtc;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _budgetController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDeadline() async {
    final now = DateTime.now();
    final initial = _deadlineAtUtc ?? now.add(const Duration(days: 14));
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(initial.year, initial.month, initial.day),
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 5),
    );
    if (picked != null && mounted) {
      setState(() {
        _deadlineAtUtc = DateTime.utc(picked.year, picked.month, picked.day);
      });
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final budgetRaw = _budgetController.text.trim();
    Money? parsedBudget;
    if (budgetRaw.isNotEmpty) {
      parsedBudget = Money.tryParse(budgetRaw, currencyCode: _baseCurrency);
      if (parsedBudget == null || !parsedBudget.isPositive) {
        setState(() {
          _submitError = context.l10n.errorAmountRequired;
        });
        return;
      }
    }

    setState(() {
      _submitting = true;
      _submitError = null;
    });

    try {
      final repo = ref.read(claimsRepositoryProvider);
      final ReimbursementProject saved;
      if (widget.existing == null) {
        saved = await repo.createProject(
          title: _titleController.text.trim(),
          baseCurrency: _baseCurrency,
          budget: parsedBudget,
          deadlineAtUtc: _deadlineAtUtc,
          notes: _notesController.text.trim(),
        );
      } else {
        saved = await repo.updateProject(
          widget.existing!.copyWith(
            title: _titleController.text.trim(),
            baseCurrency: _baseCurrency,
            budget: parsedBudget,
            deadlineAtUtc: _deadlineAtUtc,
            notes: _notesController.text.trim(),
          ),
        );
      }
      if (mounted) {
        Navigator.of(context).pop(saved);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _submitError = context.l10n.errorUnexpected;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context);
    final isEditing = widget.existing != null;
    final currencies = CurrencyRegistry.all.values.toList(growable: false);

    return AlertDialog(
      title: Text(
        isEditing ? l10n.claimEditDialogTitle : l10n.claimCreateDialogTitle,
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_submitError != null) ...[
                  Container(
                    padding: const EdgeInsets.all(LeakGuardSpacing.sm),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.errorContainer,
                      borderRadius: LeakGuardRadius.cardBorderRadius,
                    ),
                    child: Text(
                      _submitError!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                  const SizedBox(height: LeakGuardSpacing.sm),
                ],
                TextFormField(
                  key: const ValueKey('project_title_field'),
                  controller: _titleController,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: l10n.claimProjectTitleLabel,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return l10n.errorNameRequired;
                    }
                    return null;
                  },
                ),
                const SizedBox(height: LeakGuardSpacing.md),
                DropdownButtonFormField<String>(
                  key: const ValueKey('project_currency_field'),
                  initialValue: _baseCurrency,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: l10n.claimBaseCurrencyLabel,
                  ),
                  items: currencies
                      .map(
                        (info) => DropdownMenuItem<String>(
                          value: info.code,
                          child: Text(
                            formatCurrencyOption(info, locale),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _baseCurrency = value);
                    }
                  },
                ),
                const SizedBox(height: LeakGuardSpacing.md),
                TextFormField(
                  key: const ValueKey('project_budget_field'),
                  controller: _budgetController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: Theme.of(context).textTheme.bodyLarge?.tabular,
                  decoration: InputDecoration(
                    labelText: l10n.claimBudgetLabel,
                    prefixText: '${CurrencyRegistry.of(_baseCurrency).symbol} ',
                  ),
                  validator: (value) {
                    final raw = value?.trim() ?? '';
                    if (raw.isEmpty) return null;
                    final parsed = Money.tryParse(raw, currencyCode: _baseCurrency);
                    if (parsed == null || !parsed.isPositive) {
                      return l10n.errorAmountRequired;
                    }
                    return null;
                  },
                ),
                const SizedBox(height: LeakGuardSpacing.md),
                InkWell(
                  borderRadius: LeakGuardRadius.cardBorderRadius,
                  onTap: _pickDeadline,
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: l10n.claimDeadlineFieldLabel,
                      prefixIcon: const Icon(Icons.calendar_today_rounded),
                      suffixIcon: _deadlineAtUtc == null
                          ? null
                          : IconButton(
                              tooltip: l10n.actionClearFilter,
                              onPressed: () => setState(() => _deadlineAtUtc = null),
                              icon: const Icon(Icons.close_rounded),
                            ),
                    ),
                    child: Text(
                      _deadlineAtUtc == null
                          ? l10n.commonOptional
                          : formatIsoDate(_deadlineAtUtc!),
                      style: Theme.of(context).textTheme.bodyLarge?.tabular.copyWith(
                        color: _deadlineAtUtc == null
                            ? Theme.of(context).colorScheme.onSurfaceVariant
                            : Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: LeakGuardSpacing.md),
                TextFormField(
                  key: const ValueKey('project_notes_field'),
                  controller: _notesController,
                  minLines: 2,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: l10n.fieldNotesLabel,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(
          key: const ValueKey('project_save_button'),
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(l10n.actionSave),
        ),
      ],
    );
  }
}
