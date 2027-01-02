import 'dart:async';
import 'dart:io';

import 'package:coinpouch/app/l10n/app_localizations.dart';
import 'package:coinpouch/app/providers/app_preferences_provider.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/core/database/app_database.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/core/security/app_lock_service.dart';
import 'package:coinpouch/features/claims/data/claims_providers.dart';
import 'package:coinpouch/features/claims/data/export_providers.dart';
import 'package:coinpouch/features/claims/domain/excel_exporter.dart';
import 'package:coinpouch/features/claims/domain/ocr_engine_port.dart';
import 'package:coinpouch/features/claims/domain/pdf_packager.dart';
import 'package:coinpouch/features/claims/domain/receipt_parser.dart';
import 'package:coinpouch/features/claims/presentation/claim_detail_screen.dart';
import 'package:coinpouch/features/claims/presentation/claims_list_screen.dart';
import 'package:coinpouch/features/claims/presentation/claims_ui_helpers.dart';
import 'package:coinpouch/features/claims/presentation/receipt_capture_screen.dart';
import 'package:coinpouch/features/settings/presentation/app_lock_gate.dart';
import 'package:coinpouch/features/settings/presentation/settings_providers.dart';
import 'package:coinpouch/features/settlements/presentation/quick_settlement_sheet.dart';
import 'package:coinpouch/features/settlements/settlements.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

// -----------------------------------------------------------------------------
// Test Fakes & Harness
// -----------------------------------------------------------------------------

final class _FakeAttachmentVault implements AttachmentVaultPort {
  _FakeAttachmentVault(this.rootDir);

  final Directory rootDir;
  int _seq = 0;

  @override
  Future<VaultStoredFile> importFile(
    String sourcePath,
    AttachmentFileType type,
  ) async {
    _seq++;
    final ext = type == AttachmentFileType.pdf ? '.pdf' : '.jpg';
    final relPath = 'vault/2026/12/fake_$_seq$ext';
    final dest = File('${rootDir.path}/$relPath');
    dest.parent.createSync(recursive: true);
    final src = File(sourcePath);
    if (src.existsSync()) {
      src.copySync(dest.path);
    } else {
      dest.writeAsBytesSync(const <int>[1, 2, 3, 4]);
    }
    return VaultStoredFile(
      localRelPath: relPath,
      sha256Hash: _seq.toString().padLeft(64, 'a'),
      fileSizeBytes: dest.lengthSync(),
      mimeType: type == AttachmentFileType.pdf ? 'application/pdf' : 'image/jpeg',
    );
  }

  @override
  Future<String> resolveAbsolutePath(String localRelPath) async =>
      '${rootDir.path}/$localRelPath';

  @override
  Future<Uint8List> readDecryptedBytes(String localRelPath) async {
    final file = File('${rootDir.path}/$localRelPath');
    return file.existsSync() ? await file.readAsBytes() : Uint8List(0);
  }

  @override
  Future<void> deleteFile(String localRelPath) async {
    final file = File('${rootDir.path}/$localRelPath');
    if (file.existsSync()) {
      file.deleteSync();
    }
  }
}

final class _FakeOcrEngine implements OcrEnginePort {
  _FakeOcrEngine(this.document);

  final OcrDocument document;

  @override
  Future<OcrDocument> recognizeImage(String absoluteImagePath) async => document;

  @override
  Future<OcrDocument> extractFromPdf(String absolutePdfPath) async => document;
}

final class _StubLowConfidenceParser implements ReceiptParser {
  const _StubLowConfidenceParser({
    required this.parsedResult,
  });

  final ParsedReceipt parsedResult;

  @override
  ParsedReceipt parse(
    OcrDocument document, {
    String defaultCurrency = 'CNY',
    DateTime? clockNowUtc,
  }) {
    return parsedResult;
  }
}

final class _FakeReceiptMediaPicker implements ReceiptMediaPicker {
  _FakeReceiptMediaPicker({
    this.cameraPath,
    this.onPickCamera,
  });

  final String? cameraPath;
  final Future<String?> Function()? onPickCamera;
  int pickCameraCalls = 0;

  @override
  Future<String?> pickFromCamera() async {
    pickCameraCalls++;
    if (onPickCamera != null) {
      return onPickCamera!();
    }
    return cameraPath;
  }

  @override
  Future<String?> pickFromGallery() async => cameraPath;

  @override
  Future<String?> pickPdfFile() async => cameraPath;
}

final class _MemorySecureStore implements SecureKeyValueStore {
  final Map<String, String> _values = <String, String>{};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;

  @override
  Future<void> delete(String key) async => _values.remove(key);
}

final class _FakeBiometricAdapter implements BiometricAuthAdapter {
  _FakeBiometricAdapter({
    this.supported = true,
    this.succeed = true,
  });

  final bool supported;
  final bool succeed;
  int authenticateCalls = 0;

  @override
  Future<bool> isDeviceSupported() async => supported;

  @override
  Future<bool> canCheckBiometrics() async => supported;

  @override
  Future<List<BiometricType>> getAvailableBiometrics() async =>
      supported ? const <BiometricType>[BiometricType.fingerprint] : const [];

  @override
  Future<bool> authenticate({
    required String localizedReason,
    bool biometricOnly = false,
  }) async {
    authenticateCalls++;
    return succeed;
  }
}

final class _FakePdfPackager implements PdfPackager {
  PdfExportRequest? lastRequest;
  bool shouldThrowMissingFont = false;
  List<String> warningsToReturn = const <String>[];

  @override
  Future<PdfExportResult> package(
    PdfExportRequest request, {
    void Function(PdfExportProgress progress)? onProgress,
  }) async {
    lastRequest = request;
    if (shouldThrowMissingFont) {
      throw const PdfExportException(
        PdfExportErrorCode.missingFontAsset,
        'Missing CJK font bundle',
      );
    }
    onProgress?.call(
      const PdfExportProgress(
        stage: PdfExportStage.coverPage,
        completedUnits: 1,
        totalUnits: 3,
      ),
    );
    onProgress?.call(
      const PdfExportProgress(
        stage: PdfExportStage.processingAttachment,
        completedUnits: 2,
        totalUnits: 3,
        currentExpenseIndex: 1,
      ),
    );
    final file = File(request.outputFilePath);
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(const <int>[0x25, 0x50, 0x44, 0x46]);
    onProgress?.call(
      const PdfExportProgress(
        stage: PdfExportStage.done,
        completedUnits: 3,
        totalUnits: 3,
      ),
    );
    return PdfExportResult(
      outputFilePath: request.outputFilePath,
      totalPages: 2,
      coverPages: 1,
      attachmentPages: 1,
      missingAttachmentExpenseCount: 0,
      fileSizeBytes: 2048,
      warnings: warningsToReturn,
    );
  }
}

final class _FakeExcelExporter implements ExcelExporter {
  ExcelExportRequest? lastRequest;

  @override
  Uint8List buildWorkbookBytes(ExcelExportRequest request) =>
      Uint8List.fromList(const <int>[0x50, 0x4B, 0x03, 0x04]);

  @override
  Future<ExcelExportResult> export(ExcelExportRequest request) async {
    lastRequest = request;
    final file = File(request.outputFilePath);
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(const <int>[0x50, 0x4B, 0x03, 0x04]);
    return ExcelExportResult(
      outputFilePath: request.outputFilePath,
      sheetName: 'Expenses',
      dataRowCount: request.items.length,
      sumCellRef: 'H${request.items.length + 5}',
      sumFormula: 'SUM(H5:H${request.items.length + 4})',
      totalConverted: Money.sum(
        request.items.map((e) => e.convertedAmount),
        currencyCode: request.project.baseCurrency,
      ),
      missingAttachmentExpenseCount: 0,
      fileSizeBytes: 1024,
    );
  }
}

final class _FakePackSharePort implements PackSharePort {
  _FakePackSharePort({this.onShare});

  final Future<void> Function(List<String> filePaths)? onShare;
  final List<List<String>> sharedBatches = <List<String>>[];

  @override
  Future<void> shareFiles(
    List<String> filePaths, {
    String? subject,
    String? text,
  }) async {
    sharedBatches.add(List<String>.of(filePaths));
    if (onShare != null) {
      await onShare!(filePaths);
    }
  }
}

final class _FakeFontLoader implements ExportFontLoader {
  _FakeFontLoader({this.shouldThrow = false});

  final bool shouldThrow;

  @override
  Future<PdfFontBundle> loadFonts() async {
    if (shouldThrow) {
      throw const PdfExportException(
        PdfExportErrorCode.missingFontAsset,
        'Font file not found',
      );
    }
    return PdfFontBundle(
      regularTtfBytes: Uint8List.fromList(const <int>[0, 1, 0, 0]),
      boldTtfBytes: Uint8List.fromList(const <int>[0, 1, 0, 0]),
    );
  }
}

final class _NoopNotificationScheduler implements NotificationSchedulerPort {
  const _NoopNotificationScheduler();

  @override
  Future<bool> requestPermissions() async => true;

  @override
  Future<bool> hasExactAlarmPermission() async => true;

  @override
  Future<void> schedule(
    ScheduledReminderPlan plan,
    String localizedTitle,
    String localizedBody, {
    String? payload,
  }) async {}

  @override
  Future<void> cancel(int notificationId) async {}

  @override
  Future<void> cancelAll() async {}

  @override
  Future<void> reconcileAllReminders({
    required LocalWallTime nowLocal,
    required DateTime todayUtc,
  }) async {}
}

Widget _wrapTestApp({
  required Widget child,
  required List<Override> overrides,
  ThemeMode themeMode = ThemeMode.light,
  Locale locale = const Locale('en'),
}) {
  return ProviderScope(
    retry: (retryCount, error) => null,
    overrides: [
      notificationSchedulerProvider.overrideWithValue(
        const _NoopNotificationScheduler(),
      ),
      appThemeModeProvider.overrideWith(() => _FixedThemeModeNotifier(themeMode)),
      appLocaleProvider.overrideWith(() => _FixedLocaleNotifier(locale)),
      ...overrides,
    ],
    child: MaterialApp(
      theme: CoinPouchTheme.light,
      darkTheme: CoinPouchTheme.dark,
      themeMode: themeMode,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: child,
    ),
  );
}

class _FixedThemeModeNotifier extends AppThemeModeNotifier {
  _FixedThemeModeNotifier(this._mode);
  final ThemeMode _mode;

  @override
  ThemeMode build() => _mode;
}

class _FixedLocaleNotifier extends AppLocaleNotifier {
  _FixedLocaleNotifier(this._locale);
  final Locale _locale;

  @override
  Locale? build() => _locale;
}

/// Closes [AppDatabase] inside `testWidgets` BEFORE unmounting `ProviderScope`
/// so Drift's `StreamQueryStore._isShuttingDown` is set to `true` and zero
/// `Timer.run(...)` cache-cleanup timers remain pending at post-test invariant
/// verification.
Future<void> _closeDbAndUnmount(
  WidgetTester tester,
  AppDatabase db,
  VoidCallback markClosed,
) async {
  markClosed();
  final closeFuture = db.close();
  await tester.pump(Duration.zero);
  await closeFuture;
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(Duration.zero);
}

Uint8List _sampleJpegBytes() {
  final image = img.Image(width: 16, height: 16);
  img.fill(image, color: img.ColorRgb8(240, 245, 250));
  return Uint8List.fromList(img.encodeJpg(image, quality: 80));
}

void main() {
  group('Claims presentation widget tests', () {
    late AppDatabase db;
    late bool dbClosed;
    late Directory tempDir;

    setUp(() {
      db = AppDatabase.inMemory();
      dbClosed = false;
      tempDir = Directory.systemTemp.createTempSync('coinpouch_claims_ui_test_');
    });

    tearDown(() async {
      if (!dbClosed) {
        await db.close();
      }
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    testWidgets(
      'ClaimsListScreen creates a project, displays totals & overdue warning, and filters by ProjectStatus',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final vault = _FakeAttachmentVault(tempDir);
        final container = ProviderContainer(
          retry: (retryCount, error) => null,
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            attachmentVaultProvider.overrideWithValue(vault),
            notificationSchedulerProvider.overrideWithValue(
              const _NoopNotificationScheduler(),
            ),
          ],
        );
        addTearDown(container.dispose);

        final repo = container.read(claimsRepositoryProvider);
        final pastDeadline = DateTime.now().toUtc().subtract(const Duration(days: 2));
        final submittedProject = await repo.createProject(
          title: 'Beijing Summit',
          baseCurrency: 'CNY',
          deadlineAtUtc: pastDeadline,
        );
        await repo.addExpense(
          projectId: submittedProject.id,
          amount: Money(amountMinor: 12550, currencyCode: 'CNY'),
          incurredAtUtc: DateTime.utc(2026, 12, 20),
          merchant: 'Air China',
          category: ExpenseCategory.transport,
        );
        await repo.transitionProjectStatus(
          submittedProject.id,
          ProjectStatus.submitted,
        );

        String? openedProjectId;
        await tester.pumpWidget(
          _wrapTestApp(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              attachmentVaultProvider.overrideWithValue(vault),
            ],
            child: ClaimsListScreen(
              onOpenProject: (id, {bool openExport = false}) {
                openedProjectId = id;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Beijing Summit'), findsOneWidget);
        expect(find.textContaining('125.50'), findsAtLeastNWidgets(1));
        expect(find.text('Overdue'), findsOneWidget);
        expect(find.text('In Review'), findsAtLeastNWidgets(1));

        // Create a new Draft project via "+ New Project" dialog
        await tester.tap(find.byKey(const ValueKey('claims_new_project_button')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('project_title_field')),
          'Shanghai Client Trip',
        );
        await tester.enterText(
          find.byKey(const ValueKey('project_budget_field')),
          '2500.00',
        );
        await tester.tap(find.byKey(const ValueKey('project_save_button')));
        await tester.pumpAndSettle();

        expect(openedProjectId, isNotNull);
        expect(find.text('Shanghai Client Trip'), findsOneWidget);

        // Verify all 5 v3 filter chips exist: All / Reimburse / Lend / Borrow / Settled.
        for (final key in const <String>[
          'claims_filter_all',
          'claims_filter_reimburse',
          'claims_filter_lend',
          'claims_filter_borrow',
          'claims_filter_settled',
        ]) {
          expect(find.byKey(ValueKey(key)), findsOneWidget);
        }

        // Filter by Reimburse -> both open projects remain visible.
        await tester.tap(find.byKey(const ValueKey('claims_filter_reimburse')));
        await tester.pumpAndSettle();
        expect(find.text('Shanghai Client Trip'), findsOneWidget);
        expect(find.text('Beijing Summit'), findsOneWidget);

        // Filter by Lend -> no claim projects appear under Lend.
        await tester.ensureVisible(find.byKey(const ValueKey('claims_filter_lend')));
        await tester.tap(find.byKey(const ValueKey('claims_filter_lend')));
        await tester.pumpAndSettle();
        expect(find.text('Beijing Summit'), findsNothing);
        expect(find.text('Shanghai Client Trip'), findsNothing);

        // Mark Beijing Summit reimbursed -> appears under Settled filter only.
        await repo.transitionProjectStatus(
          submittedProject.id,
          ProjectStatus.reimbursed,
        );
        await tester.ensureVisible(find.byKey(const ValueKey('claims_filter_settled')));
        await tester.tap(find.byKey(const ValueKey('claims_filter_settled')));
        await tester.pumpAndSettle();
        expect(find.text('Beijing Summit'), findsOneWidget);
        expect(find.text('Shanghai Client Trip'), findsNothing);

        await _closeDbAndUnmount(tester, db, () => dbClosed = true);
      },
    );

    testWidgets(
      'ClaimsListScreen V3 supports 1-step QuickSettlementSheet (reimburse/lend/borrow), summary strip, settle + undo, and keeps ledger_transactions untouched',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final vault = _FakeAttachmentVault(tempDir);
        await tester.pumpWidget(
          _wrapTestApp(
            locale: const Locale('zh'),
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              attachmentVaultProvider.overrideWithValue(vault),
              settlementClockProvider.overrideWithValue(
                () => DateTime.utc(2026, 12, 28),
              ),
            ],
            child: const ClaimsListScreen(),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Add a 报销 settlement (¥120.50) via 1-step QuickSettlementSheet.
        await tester.tap(find.byKey(const ValueKey('settlement_add_button')));
        await tester.pumpAndSettle();
        expect(find.byType(QuickSettlementSheet), findsOneWidget);
        await tester.enterText(
          find.byKey(const ValueKey('settlement_amount_field')),
          '120.50',
        );
        await tester.enterText(
          find.byKey(const ValueKey('settlement_title_field')),
          '客户打车费',
        );
        await tester.enterText(
          find.byKey(const ValueKey('settlement_counterparty_field')),
          '公司财务',
        );
        await tester.tap(find.byKey(const ValueKey('settlement_save_button')));
        await tester.pumpAndSettle();
        expect(find.byType(QuickSettlementSheet), findsNothing);

        // 2. Add a 借出 settlement (¥300.00).
        await tester.tap(find.byKey(const ValueKey('settlement_add_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('settlement_kind_lend')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('settlement_amount_field')),
          '300',
        );
        await tester.enterText(
          find.byKey(const ValueKey('settlement_title_field')),
          '聚餐垫付',
        );
        await tester.enterText(
          find.byKey(const ValueKey('settlement_counterparty_field')),
          '小明',
        );
        await tester.tap(find.byKey(const ValueKey('settlement_save_button')));
        await tester.pumpAndSettle();

        // 3. Add a 待还 settlement (¥80.00).
        await tester.tap(find.byKey(const ValueKey('settlement_add_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('settlement_kind_borrow')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('settlement_amount_field')),
          '80',
        );
        await tester.enterText(
          find.byKey(const ValueKey('settlement_title_field')),
          '演唱会门票',
        );
        await tester.tap(find.byKey(const ValueKey('settlement_save_button')));
        await tester.pumpAndSettle();

        // Verify summary strip exact integer totals.
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('settlement_summary_reimburse')),
            matching: find.text('¥120.50'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('settlement_summary_lend')),
            matching: find.text('¥300.00'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('settlement_summary_borrow')),
            matching: find.text('¥80.00'),
          ),
          findsOneWidget,
        );

        // Filter to 借出 -> only 聚餐垫付 visible; mark settled + Undo!
        await tester.tap(find.byKey(const ValueKey('claims_filter_lend')));
        await tester.pumpAndSettle();
        expect(find.text('聚餐垫付'), findsOneWidget);
        expect(find.text('客户打车费'), findsNothing);
        expect(find.text('演唱会门票'), findsNothing);

        final settleBtn = find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith(
                'settlement_settle_',
              ),
        );
        expect(settleBtn, findsOneWidget);
        await tester.tap(settleBtn);
        await tester.pumpAndSettle();

        // Lend total drops to ¥0.00 immediately after marking settled.
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('settlement_summary_lend')),
            matching: find.text('¥0.00'),
          ),
          findsOneWidget,
        );

        // Tap Undo on SnackBar -> reopens record and restores ¥300.00!
        await tester.tap(find.text('撤销'));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('settlement_summary_lend')),
            matching: find.text('¥300.00'),
          ),
          findsOneWidget,
        );

        // Verify ledger_transactions table remained 100% untouched (0 rows)!
        final ledgerRows = await tester.runAsync(
          () => db.select(db.ledgerTransactions).get(),
        );
        expect(ledgerRows, isEmpty);

        // Let transient snackbar timer settle before unmount.
        await tester.pump(const Duration(seconds: 5));
        await _closeDbAndUnmount(tester, db, () => dbClosed = true);
      },
    );

    testWidgets(
      'ClaimDetailScreen transitions project status, shows missing receipt banner, and triggers ExportPackSheet',
      (tester) async {
        final vault = _FakeAttachmentVault(tempDir);
        final fakePdf = _FakePdfPackager();
        final fakeExcel = _FakeExcelExporter();
        var lockSuppressedDuringShare = false;
        AppLockController? capturedLockController;
        final fakeShare = _FakePackSharePort(
          onShare: (_) async {
            lockSuppressedDuringShare =
                capturedLockController?.isSuppressionActive ?? false;
          },
        );
        final fakeFonts = _FakeFontLoader();

        final container = ProviderContainer(
          retry: (retryCount, error) => null,
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            attachmentVaultProvider.overrideWithValue(vault),
            notificationSchedulerProvider.overrideWithValue(
              const _NoopNotificationScheduler(),
            ),
          ],
        );
        addTearDown(container.dispose);

        final repo = container.read(claimsRepositoryProvider);
        final project = await repo.createProject(
          title: 'Shenzhen Trip',
          baseCurrency: 'CNY',
          budget: Money(amountMinor: 50000, currencyCode: 'CNY'),
        );
        await repo.addExpense(
          projectId: project.id,
          amount: Money(amountMinor: 18600, currencyCode: 'CNY'),
          incurredAtUtc: DateTime.utc(2026, 12, 22),
          merchant: 'Didi Chuxing',
          category: ExpenseCategory.transport,
        );

        await tester.pumpWidget(
          _wrapTestApp(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              attachmentVaultProvider.overrideWithValue(vault),
              pdfPackagerProvider.overrideWithValue(fakePdf),
              excelExporterProvider.overrideWithValue(fakeExcel),
              packSharePortProvider.overrideWithValue(fakeShare),
              exportFontLoaderProvider.overrideWithValue(fakeFonts),
              exportDirectoryProvider.overrideWithValue(() async => tempDir),
            ],
            child: ClaimDetailScreen(projectId: project.id),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Shenzhen Trip'), findsOneWidget);
        expect(find.byKey(const ValueKey('claim_missing_receipt_banner')), findsOneWidget);

        // Transition status: Draft -> Submitted (top stepper visible)
        await tester.tap(find.byKey(const ValueKey('transition_to_submitted')));
        await tester.pumpAndSettle();
        final updated = await repo.getProjectById(project.id);
        expect(updated!.status, ProjectStatus.submitted);

        // Scroll down to verify expense ledger item and missing-receipt badge
        await tester.scrollUntilVisible(
          find.text('Didi Chuxing'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Didi Chuxing'), findsOneWidget);
        expect(find.text('No Receipt'), findsOneWidget);

        // Scroll back to Export Pack CTA and open ExportPackSheet
        await tester.ensureVisible(
          find.byKey(const ValueKey('claim_export_pack_cta')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('claim_export_pack_cta')));
        await tester.pumpAndSettle();
        expect(find.text('Export Reimbursement Pack'), findsOneWidget);

        // Switch PDF layout to 1-up and generate pack
        await tester.tap(find.text('1 / A4 Page'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('export_generate_button')));
        await tester.pumpAndSettle();

        expect(find.text('Reimbursement pack ready'), findsOneWidget);
        expect(fakePdf.lastRequest?.config.layout, PdfImageLayout.onePerPage);
        expect(fakeExcel.lastRequest?.items.length, 1);

        // Invoke share and verify ExportPackSheet suppresses AppLock while sharing
        final ctx = tester.element(find.byKey(const ValueKey('export_share_button')));
        final lockController =
            ProviderScope.containerOf(ctx).read(appLockControllerProvider.notifier);
        capturedLockController = lockController;
        final epochBeforeShare = lockController.suppressionEpoch;
        await tester.tap(find.byKey(const ValueKey('export_share_button')));
        await tester.pumpAndSettle();
        expect(fakeShare.sharedBatches.length, 1);
        expect(fakeShare.sharedBatches.first.length, 2);
        expect(lockSuppressedDuringShare, isTrue);
        expect(lockController.suppressionEpoch, greaterThan(epochBeforeShare));
        expect(lockController.isSuppressionActive, isFalse);

        await _closeDbAndUnmount(tester, db, () => dbClosed = true);
      },
    );

    testWidgets(
      'ExportPackSheet renders actionable error state when font asset is missing',
      (tester) async {
        final vault = _FakeAttachmentVault(tempDir);
        final container = ProviderContainer(
          retry: (retryCount, error) => null,
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            attachmentVaultProvider.overrideWithValue(vault),
            notificationSchedulerProvider.overrideWithValue(
              const _NoopNotificationScheduler(),
            ),
          ],
        );
        addTearDown(container.dispose);

        final repo = container.read(claimsRepositoryProvider);
        final project = await repo.createProject(title: 'Font Test Trip');
        await repo.addExpense(
          projectId: project.id,
          amount: Money(amountMinor: 5000, currencyCode: 'CNY'),
          incurredAtUtc: DateTime.utc(2026, 12, 23),
          merchant: 'Metro',
        );

        await tester.pumpWidget(
          _wrapTestApp(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              attachmentVaultProvider.overrideWithValue(vault),
              exportFontLoaderProvider.overrideWithValue(
                _FakeFontLoader(shouldThrow: true),
              ),
              exportDirectoryProvider.overrideWithValue(() async => tempDir),
            ],
            child: ClaimDetailScreen(
              projectId: project.id,
              openExportOnStart: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('export_generate_button')));
        await tester.pumpAndSettle();

        expect(find.textContaining('Font file not found'), findsOneWidget);
        expect(find.byKey(const ValueKey('export_retry_button')), findsOneWidget);

        await _closeDbAndUnmount(tester, db, () => dbClosed = true);
      },
    );

    testWidgets(
      'ReceiptCaptureScreen highlights low-confidence OCR fields, shows raw OCR text, warns on duplicates without blocking save',
      (tester) async {
        final vault = _FakeAttachmentVault(tempDir);
        final sampleFile = File('${tempDir.path}/didi_receipt.jpg')
          ..writeAsBytesSync(_sampleJpegBytes());

        final container = ProviderContainer(
          retry: (retryCount, error) => null,
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            attachmentVaultProvider.overrideWithValue(vault),
            notificationSchedulerProvider.overrideWithValue(
              const _NoopNotificationScheduler(),
            ),
          ],
        );
        addTearDown(container.dispose);

        final repo = container.read(claimsRepositoryProvider);
        final project = await repo.createProject(
          title: 'Dec Shanghai Trip',
          baseCurrency: 'CNY',
        );
        // Existing expense to trigger duplicate warning on invoiceNumber & date+amount
        await repo.addExpense(
          projectId: project.id,
          amount: Money(amountMinor: 6850, currencyCode: 'CNY'),
          incurredAtUtc: DateTime.utc(2026, 12, 24),
          merchant: 'Didi Chuxing',
          category: ExpenseCategory.transport,
          invoiceNumber: '24312000000123456789',
        );

        final stubParsed = ParsedReceipt(
          documentType: ReceiptDocumentType.chinaVatInvoice,
          amount: ParsedField<Money>(
            value: Money(amountMinor: 6850, currencyCode: 'CNY'),
            confidence: 0.55, // < 0.75 => needsReview == true!
          ),
          incurredDate: ParsedField<DateTime>(
            value: DateTime.utc(2026, 12, 24),
            confidence: 0.92,
          ),
          merchant: const ParsedField<String>(
            value: 'Didi Chuxing',
            confidence: 0.60, // < 0.75 => needsReview == true!
          ),
          category: const ParsedField<ExpenseCategory>(
            value: ExpenseCategory.transport,
            confidence: 0.85,
          ),
          invoiceNumber: const ParsedField<String>(
            value: '24312000000123456789',
            confidence: 0.95,
          ),
          invoiceCode: const ParsedField<String>.empty(),
          rawText: 'RAW OCR TEXT: Didi Chuxing CNY 68.50 INV 24312000000123456789',
        );

        ExpenseItem? savedItem;
        await tester.pumpWidget(
          _wrapTestApp(
            themeMode: ThemeMode.dark,
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              attachmentVaultProvider.overrideWithValue(vault),
              receiptMediaPickerProvider.overrideWithValue(
                _FakeReceiptMediaPicker(cameraPath: sampleFile.path),
              ),
              ocrEngineProvider.overrideWithValue(
                _FakeOcrEngine(OcrDocument.fromRawText(stubParsed.rawText)),
              ),
              receiptParserProvider.overrideWithValue(
                _StubLowConfidenceParser(parsedResult: stubParsed),
              ),
            ],
            child: ReceiptCaptureScreen(
              projectId: project.id,
              initialFilePath: sampleFile.path,
              onSaved: (item) => savedItem = item,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Low-confidence OCR banner & amber "Verify OCR result" helper visible
        expect(find.byKey(const ValueKey('ocr_autofilled_banner')), findsOneWidget);
        expect(find.text('Verify OCR result'), findsAtLeastNWidgets(2));

        // Verify raw OCR text sheet opens cleanly
        await tester.tap(find.byKey(const ValueKey('receipt_raw_ocr_button')));
        await tester.pumpAndSettle();
        expect(find.text('Recognized OCR Text'), findsOneWidget);
        expect(find.textContaining('RAW OCR TEXT: Didi Chuxing'), findsOneWidget);
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();

        // Non-blocking duplicate warning banner appears
        expect(find.byKey(const ValueKey('receipt_duplicate_banner')), findsOneWidget);
        expect(find.text('Possible duplicate invoice detected'), findsOneWidget);

        // Dismiss warning ("Keep Anyway") and save
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, -250),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('receipt_duplicate_keep_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('receipt_duplicate_banner')), findsNothing);

        await tester.tap(find.byKey(const ValueKey('receipt_save_button')));
        await tester.pumpAndSettle();

        expect(savedItem, isNotNull);
        expect(savedItem!.amount, Money(amountMinor: 6850, currencyCode: 'CNY'));
        expect(savedItem!.duplicateWarningDismissed, isTrue);

        await _closeDbAndUnmount(tester, db, () => dbClosed = true);
      },
    );

    testWidgets(
      'ClaimsListScreen renders cleanly in Dark theme and Chinese locale',
      (tester) async {
        final vault = _FakeAttachmentVault(tempDir);
        await tester.pumpWidget(
          _wrapTestApp(
            themeMode: ThemeMode.dark,
            locale: const Locale('zh'),
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              attachmentVaultProvider.overrideWithValue(vault),
            ],
            child: const ClaimsListScreen(showCreateFab: true),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('往来账'), findsOneWidget);
        expect(find.text('暂无往来账记录'), findsOneWidget);
        final ctx = tester.element(find.text('往来账'));
        expect(Theme.of(ctx).brightness, Brightness.dark);

        await _closeDbAndUnmount(tester, db, () => dbClosed = true);
      },
    );

    testWidgets(
      'ReceiptCaptureScreen(initialMode: camera) cancels cleanly without triggering AppLock or re-launching camera across paused -> resumed',
      (tester) async {
        var fakeNow = DateTime.utc(2026, 12, 28, 15, 0, 0);
        final vault = _FakeAttachmentVault(tempDir);
        final store = _MemorySecureStore();
        final biometric = _FakeBiometricAdapter(supported: true, succeed: true);
        final lockService = AppLockService(
          secureStore: store,
          biometricAdapter: biometric,
          pbkdf2Iterations: 1000,
        );
        await lockService.setLockEnabled(true);

        final container = ProviderContainer(
          retry: (retryCount, error) => null,
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            attachmentVaultProvider.overrideWithValue(vault),
            notificationSchedulerProvider.overrideWithValue(
              const _NoopNotificationScheduler(),
            ),
          ],
        );
        addTearDown(container.dispose);

        final repo = container.read(claimsRepositoryProvider);
        final project = await repo.createProject(title: 'Camera Cancel Trip');

        Completer<String?>? activeCameraCompleter;
        final picker = _FakeReceiptMediaPicker(
          onPickCamera: () {
            final completer = Completer<String?>();
            activeCameraCompleter = completer;
            return completer.future;
          },
        );

        void simulatePause() {
          tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
          tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
          tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        }

        void simulateResume() {
          tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
          tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
          tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        }

        await tester.pumpWidget(
          _wrapTestApp(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              attachmentVaultProvider.overrideWithValue(vault),
              appLockServiceProvider.overrideWithValue(lockService),
              appLockClockProvider.overrideWithValue(() => fakeNow),
              receiptMediaPickerProvider.overrideWithValue(picker),
            ],
            child: AppLockGate(
              clock: () => fakeNow,
              child: ReceiptCaptureScreen(
                projectId: project.id,
                initialMode: ReceiptCaptureMode.camera,
              ),
            ),
          ),
        );
        // Pump to complete initial AppLockController.refresh & unlock via biometric.
        await tester.pump();
        await tester.pump();
        await tester.pump();
        final initialAuthCalls = biometric.authenticateCalls;

        // Camera should have been launched exactly once by initialMode.
        expect(picker.pickCameraCalls, 1);
        expect(activeCameraCompleter, isNotNull);

        // Simulate Android pausing CoinPouch for 30s while external Camera Activity is open.
        simulatePause();
        await tester.pump();
        fakeNow = fakeNow.add(const Duration(seconds: 30));

        // User cancels Camera (returns null), then Android resumes CoinPouch.
        activeCameraCompleter!.complete(null);
        await tester.pump();
        simulateResume();
        await tester.pump();
        await tester.pump();
        await tester.pump();

        // AppLock must NOT have triggered and camera must NOT have re-launched!
        expect(find.byKey(const ValueKey('app_lock_gate_overlay')), findsNothing);
        expect(biometric.authenticateCalls, initialAuthCalls);
        expect(picker.pickCameraCalls, 1);
        expect(find.byKey(const ValueKey('receipt_amount_field')), findsOneWidget);

        // Enter partial merchant text, then genuinely background for >10s ->
        // triggers lock & biometric unlock, yet ReceiptCaptureScreen stays mounted
        // (preserving user input) and NEVER re-launches camera!
        await tester.enterText(
          find.byKey(const ValueKey('receipt_merchant_field')),
          'Starbucks Airport',
        );
        await tester.pump();

        fakeNow = fakeNow.add(const Duration(seconds: 5));
        simulatePause();
        await tester.pump();
        fakeNow = fakeNow.add(const Duration(seconds: 15));
        simulateResume();
        await tester.pump();
        await tester.pump();
        await tester.pump();

        expect(biometric.authenticateCalls, initialAuthCalls + 1);
        expect(find.byKey(const ValueKey('app_lock_gate_overlay')), findsNothing);
        expect(picker.pickCameraCalls, 1);
        expect(find.text('Starbucks Airport'), findsOneWidget);

        await _closeDbAndUnmount(tester, db, () => dbClosed = true);
      },
    );

    testWidgets(
      'Regression (Bug 3): tapping Save on pushed ReceiptCaptureScreen persists expense and pops cleanly with ZERO discard dialog',
      (tester) async {
        final vault = _FakeAttachmentVault(tempDir);
        final container = ProviderContainer(
          retry: (retryCount, error) => null,
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            attachmentVaultProvider.overrideWithValue(vault),
            notificationSchedulerProvider.overrideWithValue(
              const _NoopNotificationScheduler(),
            ),
          ],
        );
        addTearDown(container.dispose);

        final repo = container.read(claimsRepositoryProvider);
        final project = await repo.createProject(
          title: 'Chengdu Trip',
          baseCurrency: 'CNY',
        );

        ExpenseItem? poppedResult;
        await tester.pumpWidget(
          _wrapTestApp(
            locale: const Locale('zh'),
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              attachmentVaultProvider.overrideWithValue(vault),
            ],
            child: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: FilledButton(
                    key: const ValueKey('open_capture_btn'),
                    onPressed: () async {
                      poppedResult = await Navigator.of(context).push<ExpenseItem>(
                        MaterialPageRoute<ExpenseItem>(
                          builder: (_) => ReceiptCaptureScreen(
                            projectId: project.id,
                          ),
                        ),
                      );
                    },
                    child: const Text('Open Capture'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Push ReceiptCaptureScreen onto a real Navigator route (canPop == true)
        await tester.tap(find.byKey(const ValueKey('open_capture_btn')));
        await tester.pumpAndSettle();
        expect(find.byType(ReceiptCaptureScreen), findsOneWidget);

        // Fill fields so _isDirty == true
        await tester.enterText(
          find.byKey(const ValueKey('receipt_amount_field')),
          '407.00',
        );
        await tester.enterText(
          find.byKey(const ValueKey('receipt_merchant_field')),
          '成都市新都区开源加油站',
        );
        await tester.enterText(
          find.byKey(const ValueKey('receipt_invoice_field')),
          '26512000004789536526',
        );
        await tester.pump();

        // Tap Save ("保存票据")
        await tester.tap(find.byKey(const ValueKey('receipt_save_button')));
        await tester.pumpAndSettle();

        // MUST NOT show "放弃未保存的修改" dialog!
        expect(find.text('放弃未保存的修改？'), findsNothing);
        expect(find.text('继续编辑'), findsNothing);
        expect(find.text('放弃'), findsNothing);

        // MUST have popped cleanly back to launcher screen with saved ExpenseItem
        expect(find.byType(ReceiptCaptureScreen), findsNothing);
        expect(find.byKey(const ValueKey('open_capture_btn')), findsOneWidget);
        expect(poppedResult, isNotNull);
        expect(poppedResult!.amount, Money(amountMinor: 40700, currencyCode: 'CNY'));
        expect(poppedResult!.merchant, '成都市新都区开源加油站');
        expect(poppedResult!.invoiceNumber, '26512000004789536526');

        // Verify persisted in Drift DB
        final expenses = await db.claimsDao.getExpensesForProject(project.id);
        expect(expenses.length, 1);
        expect(expenses.first.amountMinor, 40700);
        expect(expenses.first.currency, 'CNY');

        // Also verify unsaved dirty Back STILL shows discard confirmation
        await tester.tap(find.byKey(const ValueKey('open_capture_btn')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('receipt_merchant_field')),
          'Unsaved Draft Merchant',
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(find.text('放弃未保存的修改？'), findsOneWidget);
        await tester.tap(find.text('放弃'));
        await tester.pumpAndSettle();
        expect(find.byType(ReceiptCaptureScreen), findsNothing);

        // Dismiss the SnackBar timer and cleanly unmount before closing DB
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
        dbClosed = true;
        await db.close();
      },
    );

    testWidgets(
      'ClaimsListScreen shows Owed to Me / I Owe clarity, due-date badge, and offline reminder text sheet with tone switching and copy',
      (tester) async {
        final vault = _FakeAttachmentVault(tempDir);
        final nowLocal = DateTime.now();
        final todayUtc = DateTime.utc(
          nowLocal.year,
          nowLocal.month,
          nowLocal.day,
        );
        final overdueDateUtc = todayUtc.subtract(const Duration(days: 3));

        final settlementRepo = DriftSettlementRepository(
          db: db,
          clockUtc: () => todayUtc,
        );
        final lendRecord = await settlementRepo.add(
          SettlementDraft(
            kind: SettlementKind.lend,
            title: '借给小林聚餐费',
            counterparty: '小林',
            amount: Money(amountMinor: 28000, currencyCode: 'CNY'),
            occurredAtUtc: todayUtc.subtract(const Duration(days: 10)),
            dueAtUtc: overdueDateUtc,
          ),
        );
        await settlementRepo.add(
          SettlementDraft(
            kind: SettlementKind.borrow,
            title: '欠老周停车费',
            counterparty: '老周',
            amount: Money(amountMinor: 5000, currencyCode: 'CNY'),
            occurredAtUtc: todayUtc.subtract(const Duration(days: 2)),
          ),
        );

        await tester.pumpWidget(
          _wrapTestApp(
            locale: const Locale('zh'),
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              attachmentVaultProvider.overrideWithValue(vault),
              settlementRepositoryProvider.overrideWithValue(settlementRepo),
              settlementClockProvider.overrideWithValue(() => todayUtc),
            ],
            child: const Scaffold(
              body: ClaimsListScreen(embeddedInHub: true),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Clarity tiles: 别人欠我 & 我欠别人
        expect(
          find.byKey(const ValueKey('balances_owed_to_me_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('balances_i_owe_card')),
          findsOneWidget,
        );
        expect(find.text('别人欠我'), findsOneWidget);
        expect(find.text('我欠别人'), findsOneWidget);

        // Overdue due-date badge rendered on the lend card
        final overdueFinder = find.text('已逾期 3 天');
        await tester.scrollUntilVisible(
          overdueFinder,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(overdueFinder, findsOneWidget);

        // Tap reminder text button -> opens offline reminder sheet
        final reminderBtn = find.byKey(
          ValueKey('settlement_reminder_btn_${lendRecord.id}'),
        );
        await tester.scrollUntilVisible(
          reminderBtn,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(reminderBtn);
        await tester.pumpAndSettle();
        await tester.tap(reminderBtn);
        await tester.pumpAndSettle();

        expect(find.text('一键生成催还文案'), findsOneWidget);
        expect(find.byType(ChoiceChip), findsAtLeastNWidgets(3));
        expect(
          find.byKey(const ValueKey('settlement_reminder_tone_gentle')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('settlement_reminder_tone_direct')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('settlement_reminder_tone_reimburse')),
          findsOneWidget,
        );

        // Switch tone to direct
        await tester.tap(
          find.byKey(const ValueKey('settlement_reminder_tone_direct')),
        );
        await tester.pumpAndSettle();
        final directChip = tester.widget<ChoiceChip>(
          find.byKey(const ValueKey('settlement_reminder_tone_direct')),
        );
        expect(directChip.selected, isTrue);

        // Copy button is present and tappable without throwing
        final copyBtn = find.text('复制文案');
        expect(copyBtn, findsOneWidget);
        await tester.tap(copyBtn);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        await _closeDbAndUnmount(tester, db, () => dbClosed = true);
      },
    );

    test(
      'l10n/app_zh.arb contains zero legacy 报销借还 / 报销与借还 / 报销管理 wording',
      () {
        final zhArb = File('l10n/app_zh.arb').readAsStringSync();
        expect(zhArb.contains('报销借还'), isFalse);
        expect(zhArb.contains('报销与借还'), isFalse);
        expect(zhArb.contains('报销管理'), isFalse);
        expect(zhArb, contains('"settlementSectionTitle": "往来账"'));
        expect(zhArb, contains('"a11yModeSwitcher": "切换日常记账与往来账模式"'));
      },
    );

    testWidgets(
      'Balances hero net math, receivable/payable direct filtering, due-date urgency sorting, and receivable-only reminder copy flow (<= 3 taps)',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        String? copiedClipboardText;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              final args = call.arguments as Map<Object?, Object?>?;
              copiedClipboardText = args?['text'] as String?;
            }
            return null;
          },
        );
        addTearDown(() {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          );
        });

        final vault = _FakeAttachmentVault(tempDir);
        final nowLocal = DateTime.now();
        final todayUtc = DateTime.utc(
          nowLocal.year,
          nowLocal.month,
          nowLocal.day,
        );
        final settlementRepo = DriftSettlementRepository(
          db: db,
          clockUtc: () => todayUtc,
        );

        // Undated newer record (occurred today)
        final undatedReimburse = await settlementRepo.add(
          SettlementDraft(
            kind: SettlementKind.reimburse,
            title: '近期报销单',
            counterparty: '财务部',
            amount: Money(amountMinor: 15050, currencyCode: 'CNY'),
            occurredAtUtc: todayUtc,
          ),
        );
        // Due soon (+2 days)
        final dueSoonBorrow = await settlementRepo.add(
          SettlementDraft(
            kind: SettlementKind.borrow,
            title: '两天后到期欠款',
            counterparty: '老周',
            amount: Money(amountMinor: 10025, currencyCode: 'CNY'),
            occurredAtUtc: todayUtc.subtract(const Duration(days: 5)),
            dueAtUtc: todayUtc.add(const Duration(days: 2)),
          ),
        );
        // Overdue (-4 days)
        final overdueLend = await settlementRepo.add(
          SettlementDraft(
            kind: SettlementKind.lend,
            title: '已逾期借出款',
            counterparty: '阿明',
            amount: Money(amountMinor: 32075, currencyCode: 'CNY'),
            occurredAtUtc: todayUtc.subtract(const Duration(days: 14)),
            dueAtUtc: todayUtc.subtract(const Duration(days: 4)),
          ),
        );

        await tester.pumpWidget(
          _wrapTestApp(
            locale: const Locale('zh'),
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              attachmentVaultProvider.overrideWithValue(vault),
              settlementRepositoryProvider.overrideWithValue(settlementRepo),
              settlementClockProvider.overrideWithValue(() => todayUtc),
            ],
            child: const Scaffold(
              body: ClaimsListScreen(embeddedInHub: true),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Exact integer math:
        // Owed to Me = 150.50 + 320.75 = 471.25
        // I Owe = 100.25
        // Net = +371.00
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('balances_net_position_row')),
            matching: find.text('+¥371.00'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('balances_owed_to_me_card')),
            matching: find.text('¥471.25'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('balances_i_owe_card')),
            matching: find.text('¥100.25'),
          ),
          findsOneWidget,
        );
        // Urgent due count chip reflects 2 items (overdue + due in 2 days)
        expect(
          find.byKey(const ValueKey('claims_hero_due_urgent_chip')),
          findsOneWidget,
        );
        expect(find.text('2 笔到期提醒'), findsOneWidget);

        // Verify due-date urgency sort order: overdue -> due soon -> undated.
        final overdueY = tester
            .getTopLeft(find.byKey(ValueKey('settlement_card_${overdueLend.id}')))
            .dy;
        final dueSoonY = tester
            .getTopLeft(find.byKey(ValueKey('settlement_card_${dueSoonBorrow.id}')))
            .dy;
        expect(overdueY, lessThan(dueSoonY));

        // Reminder button exists on receivable (lend) but NOT on borrow card.
        expect(
          find.byKey(ValueKey('settlement_reminder_btn_${overdueLend.id}')),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey('settlement_reminder_btn_${dueSoonBorrow.id}')),
          findsNothing,
        );

        // Tapping "别人欠我" filters directly to receivables (reimburse + lend), hiding borrow.
        await tester.tap(find.byKey(const ValueKey('balances_owed_to_me_card')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(ValueKey('settlement_card_${overdueLend.id}')),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey('settlement_card_${undatedReimburse.id}')),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey('settlement_card_${dueSoonBorrow.id}')),
          findsNothing,
        );

        // Tapping "我欠别人" filters directly to borrow only.
        await tester.tap(find.byKey(const ValueKey('balances_i_owe_card')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(ValueKey('settlement_card_${dueSoonBorrow.id}')),
          findsOneWidget,
        );
        expect(
          find.byKey(ValueKey('settlement_card_${overdueLend.id}')),
          findsNothing,
        );

        // Toggle back to all and test <= 3-tap reminder copy flow on overdue lend.
        await tester.tap(find.byKey(const ValueKey('balances_i_owe_card')));
        await tester.pumpAndSettle();
        final reminderBtn = find.byKey(
          ValueKey('settlement_reminder_btn_${overdueLend.id}'),
        );
        await tester.ensureVisible(reminderBtn);
        await tester.tap(reminderBtn); // Tap 1: open reminder sheet
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('settlement_reminder_copy_button')),
        ); // Tap 2: copy to clipboard
        await tester.pumpAndSettle();
        expect(copiedClipboardText, isNotNull);
        expect(copiedClipboardText, contains('阿明'));
        expect(copiedClipboardText, contains('¥320.75'));
        expect(copiedClipboardText, contains('已逾期 4 天'));
        expect(find.text('催还文案已复制到剪贴板'), findsOneWidget);

        // Settle & archive flow (1 tap) moves overdue lend into settled/archived.
        final settleBtn = find.byKey(
          ValueKey('settlement_settle_${overdueLend.id}'),
        );
        await tester.ensureVisible(settleBtn);
        await tester.tap(settleBtn);
        await tester.pumpAndSettle();
        expect(find.text('已结清并归档'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const ValueKey('claims_filter_settled')),
        );
        await tester.tap(find.byKey(const ValueKey('claims_filter_settled')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(ValueKey('settlement_card_${overdueLend.id}')),
          findsOneWidget,
        );

        await tester.pump(const Duration(seconds: 5));
        await _closeDbAndUnmount(tester, db, () => dbClosed = true);
      },
    );
  });
}
