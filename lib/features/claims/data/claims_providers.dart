import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leakguard/core/database/app_database.dart';
import 'package:leakguard/core/domain/domain.dart';
import 'package:leakguard/core/money/exchange_rate_repository.dart';

import '../domain/claims_repository.dart';
import '../domain/default_receipt_parser.dart';
import '../domain/duplicate_detector.dart';
import '../domain/ocr_engine_port.dart';
import '../domain/receipt_parser.dart';
import 'claims_repository_impl.dart';
import 'mlkit_ocr_engine.dart';

/// Offline rule-based receipt & invoice parser provider.
final receiptParserProvider = Provider<ReceiptParser>((ref) {
  return const DefaultReceiptParser();
});

/// Pure Dart duplicate receipt & expense detector provider.
final duplicateDetectorProvider = Provider<DuplicateDetector>((ref) {
  return const DuplicateDetector();
});

/// On-device ML Kit + pdfrx OCR engine provider.
final ocrEngineProvider = Provider<OcrEnginePort>((ref) {
  final engine = MlKitOcrEngine();
  ref.onDispose(() {
    unawaited(engine.close());
  });
  return engine;
});

/// Drift-backed [ClaimsRepository] provider wired to [appDatabaseProvider],
/// [exchangeRateRepositoryProvider], and optional vault/notification ports.
final claimsRepositoryProvider = Provider<ClaimsRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final exchangeRateRepo = ref.watch(exchangeRateRepositoryProvider);
  final vaultPort = _tryWatchOptionalPort<AttachmentVaultPort>(
    ref,
    attachmentVaultProvider,
  );
  final notificationPort = _tryWatchOptionalPort<NotificationSchedulerPort>(
    ref,
    notificationSchedulerProvider,
  );
  return ClaimsRepositoryImpl(
    db: db,
    exchangeRateRepository: exchangeRateRepo,
    vaultPort: vaultPort,
    notificationPort: notificationPort,
  );
});

/// Reactive stream of all reimbursement projects ordered by `updatedAt DESC`.
final projectsStreamProvider = StreamProvider<List<ReimbursementProject>>((ref) {
  final repo = ref.watch(claimsRepositoryProvider);
  return repo.watchProjects();
});

/// Reactive stream of reimbursement projects filtered by optional [ProjectStatus].
final projectsByStatusStreamProvider =
    StreamProvider.family<List<ReimbursementProject>, ProjectStatus?>((
      ref,
      status,
    ) {
      final repo = ref.watch(claimsRepositoryProvider);
      return repo.watchProjects(status: status);
    });

/// Reactive stream of a single project with its ordered expenses and attachments.
final projectDetailStreamProvider = StreamProvider.family<ProjectDetail?, String>((ref, projectId) {
  final repo = ref.watch(claimsRepositoryProvider);
  return repo.watchProjectDetail(projectId);
});

T? _tryWatchOptionalPort<T>(Ref ref, Provider<T> provider) {
  try {
    return ref.watch(provider);
  } on UnimplementedError {
    return null;
  } catch (error) {
    // Riverpod 3 wraps provider initialization errors in ProviderException.
    if (error.toString().contains('UnimplementedError')) {
      return null;
    }
    rethrow;
  }
}
