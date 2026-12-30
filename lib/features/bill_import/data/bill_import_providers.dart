/// Riverpod 3.5.0 provider topology and lock-suppressed file picker port for
/// the offline bill import pipeline (`docs/BILL_IMPORT_SPEC.md` §3.6).
library;

import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/domain/domain.dart';
import '../../../core/money/exchange_rate_repository.dart';
import '../../ledger/data/ledger_providers.dart' show ledgerClockProvider;
import '../../settings/presentation/settings_providers.dart'
    show LockSuppressionRunner, appLockControllerProvider;
import '../../subscriptions/data/subscription_providers.dart'
    show renewalSchedulerProvider, subscriptionRepositoryProvider;
import '../domain/bill_category_classifier.dart';
import '../domain/bill_deduplicator.dart';
import '../domain/bill_encoding_decoder.dart';
import '../domain/bill_import_models.dart';
import '../domain/bill_parser_registry.dart';
import '../domain/latent_subscription_detector.dart';
import '../domain/pdf_bank_statement_parser.dart';
import 'bill_import_service_impl.dart';
import 'mlkit_pdf_bill_extractor.dart';

/// Selected bill statement file payload returned by [BillFilePickerPort].
@immutable
final class PickedBillFile {
  const PickedBillFile({
    required this.filename,
    required this.bytes,
    this.path,
  });

  final String filename;
  final Uint8List bytes;
  final String? path;

  @override
  String toString() =>
      'PickedBillFile(filename: $filename, bytes: ${bytes.length}, path: $path)';
}

/// Injectable file picker port for selecting CSV/XLSX/ZIP bill files without
/// triggering [AppLockGate].
abstract interface class BillFilePickerPort {
  Future<PickedBillFile?> pickBillFile();
}

/// Default [BillFilePickerPort] wrapping `FilePicker.pickFile` inside
/// [AppLockController.runWithLockSuppressed].
final class DefaultBillFilePicker implements BillFilePickerPort {
  const DefaultBillFilePicker({
    this.runWithLockSuppressed,
  });

  /// File extensions accepted by the bill statement file picker (including
  /// `.pdf`, `.xls`, and `.zip` so PDF statements parse directly and legacy
  /// containers display actionable guidance).
  static const List<String> allowedExtensions = <String>[
    'csv',
    'xlsx',
    'xls',
    'txt',
    'zip',
    'pdf',
  ];

  final LockSuppressionRunner? runWithLockSuppressed;

  @override
  Future<PickedBillFile?> pickBillFile() async {
    Future<PickedBillFile?> pick() async {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: allowedExtensions,
      );
      if (file == null) {
        return null;
      }
      final knownLength = file.lengthSync();
      if (knownLength != null &&
          knownLength > BillEncodingDecoder.defaultMaxFileSizeBytes) {
        throw const BillImportException(
          BillImportErrorCode.fileTooLarge,
          message:
              'Bill file exceeds maximum supported size (${BillEncodingDecoder.defaultMaxFileSizeBytes} bytes).',
        );
      }
      final bytes = await file.readAsBytes();
      final name = file.name.trim().isNotEmpty
          ? file.name.trim()
          : 'bill_statement.csv';
      return PickedBillFile(
        filename: name,
        bytes: bytes,
        path: file.path,
      );
    }

    final runner = runWithLockSuppressed;
    return runner != null ? runner(pick) : pick();
  }
}

/// Pure-Dart encoding detector & magic-byte sniffer provider.
final billEncodingDecoderProvider = Provider<BillEncodingDecoder>(
  (ref) => const BillEncodingDecoder(),
);

/// Pure-Dart 18-category deterministic bill classifier provider.
final billCategoryClassifierProvider = Provider<BillCategoryClassifier>(
  (ref) => const DefaultBillCategoryClassifier(),
);

/// Stateless parser registry orchestrating WeChat, Alipay, and Bank parsers.
final billParserRegistryProvider = Provider<BillParserRegistry>((ref) {
  final decoder = ref.watch(billEncodingDecoderProvider);
  return BillParserRegistry(encodingDecoder: decoder);
});

/// Pure-Dart 3-tier deduplication engine provider.
final billDeduplicatorProvider = Provider<BillDeduplicator>(
  (ref) => const DefaultBillDeduplicator(),
);

/// Pure-Dart latent recurring subscription detector provider.
final latentSubscriptionDetectorProvider =
    Provider<LatentSubscriptionDetector>((ref) {
      final scheduler = ref.watch(renewalSchedulerProvider);
      return DefaultLatentSubscriptionDetector(scheduler: scheduler);
    });

/// Offline multi-page PDF raster + ML Kit OCR extractor provider.
final pdfBillTextExtractorProvider = Provider<PdfBillTextExtractor>(
  (ref) => const MlKitPdfBillExtractor(),
);

/// Pure-Dart multi-page PDF bank statement parser provider.
final pdfBankStatementParserProvider = Provider<PdfBankStatementParser>(
  (ref) => const PdfBankStatementParser(),
);

/// Drift-backed offline-first [BillImportService] provider.
final billImportServiceProvider = Provider<BillImportService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final exchangeRateRepo = ref.watch(exchangeRateRepositoryProvider);
  final subscriptionRepo = ref.watch(subscriptionRepositoryProvider);
  final parserRegistry = ref.watch(billParserRegistryProvider);
  final classifier = ref.watch(billCategoryClassifierProvider);
  final deduplicator = ref.watch(billDeduplicatorProvider);
  final latentDetector = ref.watch(latentSubscriptionDetectorProvider);
  final pdfExtractor = ref.watch(pdfBillTextExtractorProvider);
  final pdfParser = ref.watch(pdfBankStatementParserProvider);
  final clockUtc = ref.watch(ledgerClockProvider);

  return BillImportServiceImpl(
    db: db,
    exchangeRateRepository: exchangeRateRepo,
    subscriptionRepository: subscriptionRepo,
    parserRegistry: parserRegistry,
    categoryClassifier: classifier,
    deduplicator: deduplicator,
    latentSubscriptionDetector: latentDetector,
    pdfBillTextExtractor: pdfExtractor,
    pdfBankStatementParser: pdfParser,
    notificationSchedulerResolver: () {
      try {
        return ref.read(notificationSchedulerProvider);
      } catch (_) {
        return null;
      }
    },
    clockUtc: clockUtc,
  );
});

/// Reactive stream of all committed import batches ordered newest first.
final importBatchesStreamProvider = StreamProvider<List<ImportBatch>>((ref) {
  final service = ref.watch(billImportServiceProvider);
  return service.watchImportBatches();
});

/// Injectable lock-suppressed file picker provider for selecting bill files.
final billFilePickerProvider = Provider<BillFilePickerPort>(
  (ref) => DefaultBillFilePicker(
    runWithLockSuppressed: <T>(Future<T> Function() action) => ref
        .read(appLockControllerProvider.notifier)
        .runWithLockSuppressed(action),
  ),
);
