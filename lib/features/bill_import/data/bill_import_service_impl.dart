/// Drift/SQLite transactional implementation of [BillImportService]
/// (`docs/BILL_IMPORT_SPEC.md` §3.6).
///
/// Strictly zero floating-point monetary arithmetic: all amounts and currency
/// conversions use exact integer [Money] and [BigInt] [ExchangeRate] math.
library;

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/domain/domain.dart';
import '../../../core/money/exchange_rate_repository.dart';
import '../../../core/money/money.dart';
import '../../piggy_bank/domain/piggy_bank_bill_matcher.dart';
import '../../piggy_bank/domain/piggy_bank_models.dart';
import '../../subscriptions/domain/subscription_repository.dart';
import '../domain/bill_category_classifier.dart';
import '../domain/bill_deduplicator.dart';
import '../domain/bill_encoding_decoder.dart';
import '../domain/bill_import_models.dart';
import '../domain/bill_parser_registry.dart';
import '../domain/latent_subscription_detector.dart';
import '../domain/pdf_bank_statement_parser.dart';
import 'mlkit_pdf_bill_extractor.dart';

/// Maps a Drift [ImportBatchRow] into an immutable domain [ImportBatch].
ImportBatch mapImportBatchRow(ImportBatchRow row) {
  return ImportBatch(
    id: row.id,
    source: row.source,
    filename: row.filename,
    importedCount: row.importedCount,
    skippedCount: row.skippedCount,
    duplicateCount: row.duplicateCount,
    createdAtUtc: DateTime.fromMillisecondsSinceEpoch(
      row.createdAt,
      isUtc: true,
    ),
  );
}

/// Maps a Drift [LedgerTransactionRow] into an immutable domain
/// [LedgerTransaction], preserving all v3 bill-import provenance columns
/// (`importSource`, `externalTxId`, `importBatchId`, `importFingerprint`).
LedgerTransaction mapBillLedgerTransactionRow(LedgerTransactionRow row) {
  return LedgerTransaction(
    id: row.id,
    type: row.type,
    category: row.category,
    amount: Money(
      amountMinor: row.amountMinor,
      currencyCode: row.currency,
    ),
    exchangeRate: ExchangeRate(
      fromCurrency: row.currency,
      toCurrency: row.baseCurrency,
      rateMicros: row.exchangeRateMicros,
    ),
    convertedAmount: Money(
      amountMinor: row.convertedAmountMinor,
      currencyCode: row.baseCurrency,
    ),
    account: row.account,
    occurredAtUtc: DateTime.fromMillisecondsSinceEpoch(
      row.occurredAt,
      isUtc: true,
    ),
    merchant: row.merchant,
    notes: row.notes,
    isReimbursable: row.isReimbursable,
    linkedExpenseId: row.linkedExpenseId,
    linkedSubscriptionId: row.linkedSubscriptionId,
    subscriptionCycleDateUtc: row.subscriptionCycleDateUtc == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(
            row.subscriptionCycleDateUtc!,
            isUtc: true,
          ),
    importSource: row.importSource,
    externalTxId: row.externalTxId,
    importBatchId: row.importBatchId,
    importFingerprint: row.importFingerprint,
    createdAtUtc: DateTime.fromMillisecondsSinceEpoch(
      row.createdAt,
      isUtc: true,
    ),
    updatedAtUtc: DateTime.fromMillisecondsSinceEpoch(
      row.updatedAt,
      isUtc: true,
    ),
  );
}

/// Optional lazy resolver for [NotificationSchedulerPort], allowing services
/// wired via Riverpod to degrade gracefully when notifications are unavailable.
typedef NotificationSchedulerResolver = NotificationSchedulerPort? Function();

/// Offline-first Drift implementation of [BillImportService].
final class BillImportServiceImpl implements BillImportService {
  BillImportServiceImpl({
    required AppDatabase db,
    required ExchangeRateRepository exchangeRateRepository,
    required SubscriptionRepository subscriptionRepository,
    BillParserRegistry parserRegistry = const BillParserRegistry(),
    BillCategoryClassifier categoryClassifier =
        const DefaultBillCategoryClassifier(),
    BillDeduplicator deduplicator = const DefaultBillDeduplicator(),
    LatentSubscriptionDetector latentSubscriptionDetector =
        const DefaultLatentSubscriptionDetector(),
    PdfBillTextExtractor? pdfBillTextExtractor,
    PdfBankStatementParser pdfBankStatementParser =
        const PdfBankStatementParser(),
    NotificationSchedulerPort? notificationScheduler,
    NotificationSchedulerResolver? notificationSchedulerResolver,
    DateTime Function()? clockUtc,
    LocalWallTime Function()? localWallClock,
    Uuid? uuid,
  }) : this._(
         db,
         exchangeRateRepository,
         subscriptionRepository,
         parserRegistry,
         categoryClassifier,
         deduplicator,
         latentSubscriptionDetector,
         pdfBillTextExtractor,
         pdfBankStatementParser,
         notificationScheduler,
         notificationSchedulerResolver,
         clockUtc ?? _defaultClockUtc,
         localWallClock,
         uuid ?? const Uuid(),
       );

  BillImportServiceImpl._(
    this._db,
    this._exchangeRateRepository,
    this._subscriptionRepository,
    this._parserRegistry,
    this._categoryClassifier,
    this._deduplicator,
    this._latentSubscriptionDetector,
    this._pdfBillTextExtractor,
    this._pdfBankStatementParser,
    this._notificationScheduler,
    this._notificationSchedulerResolver,
    this._clockUtc,
    this._localWallClock,
    this._uuid,
  );

  final AppDatabase _db;
  final ExchangeRateRepository _exchangeRateRepository;
  final SubscriptionRepository _subscriptionRepository;
  final BillParserRegistry _parserRegistry;
  final BillCategoryClassifier _categoryClassifier;
  final BillDeduplicator _deduplicator;
  final LatentSubscriptionDetector _latentSubscriptionDetector;
  final PdfBillTextExtractor? _pdfBillTextExtractor;
  final PdfBankStatementParser _pdfBankStatementParser;
  final NotificationSchedulerPort? _notificationScheduler;
  final NotificationSchedulerResolver? _notificationSchedulerResolver;
  final DateTime Function() _clockUtc;
  final LocalWallTime Function()? _localWallClock;
  final Uuid _uuid;

  static const int _maxFilenameLength = 255;
  static const int _maxMerchantLength = 200;
  static const int _maxNotesLength = 500;
  static const int _maxExternalTxIdLength = 128;
  static const int _maxSubscriptionNameLength = 100;

  static DateTime _defaultClockUtc() => DateTime.now().toUtc();

  @override
  Future<BillImportPreview> parseFile({
    required Uint8List bytes,
    required String filename,
    required String defaultCurrency,
    void Function(int currentPage, int totalPages)? onProgress,
  }) async {
    final normalizedCurrency = CurrencyRegistry.of(defaultCurrency).code;
    final sanitizedName = _sanitizeFilename(filename);

    if (_isPdfPayload(bytes, sanitizedName)) {
      if (bytes.isEmpty) {
        throw const BillImportException(
          BillImportErrorCode.emptyFile,
          message: 'PDF bill file is empty.',
        );
      }
      if (bytes.length > BillEncodingDecoder.defaultMaxFileSizeBytes) {
        throw const BillImportException(
          BillImportErrorCode.fileTooLarge,
          message: 'PDF bill file exceeds 20 MB limit.',
        );
      }
      final extractor = _pdfBillTextExtractor;
      if (extractor == null) {
        throw const BillImportException(
          BillImportErrorCode.unsupportedFormat,
          message: 'PDF bill text extractor is not configured.',
        );
      }
      final pages = await extractor.extractPages(
        bytes,
        onProgress: onProgress,
      );
      final parseOutput = _pdfBankStatementParser.parse(
        pages,
        filename: sanitizedName,
        defaultCurrency: normalizedCurrency,
        classifier: _categoryClassifier,
      );
      return _buildPreview(
        filename: sanitizedName,
        encoding: BillTextEncoding.pdf,
        parseOutput: parseOutput,
      );
    }

    final table = _parserRegistry.readTable(
      bytes: bytes,
      filename: sanitizedName,
    );
    final parseOutput = _parserRegistry.parseTable(
      table,
      defaultCurrency: normalizedCurrency,
      classifier: _categoryClassifier,
    );
    return _buildPreview(
      filename: sanitizedName,
      encoding: table.encoding,
      parseOutput: parseOutput,
    );
  }

  static bool _isPdfPayload(Uint8List bytes, String filename) {
    if (filename.toLowerCase().endsWith('.pdf')) {
      return true;
    }
    return MlKitPdfBillExtractor.hasPdfMagicHeader(bytes);
  }

  @override
  Future<BillImportPreview> parseWithManualMapping({
    required Uint8List bytes,
    required String filename,
    required ManualColumnMapping mapping,
    String? defaultCurrency,
  }) async {
    final sanitizedName = _sanitizeFilename(filename);
    final effectiveMapping = defaultCurrency == null
        ? mapping.copyWith(
            defaultCurrency: CurrencyRegistry.of(mapping.defaultCurrency).code,
          )
        : mapping.copyWith(
            defaultCurrency: CurrencyRegistry.of(defaultCurrency).code,
          );
    final table = _parserRegistry.readTable(
      bytes: bytes,
      filename: sanitizedName,
    );
    final parseOutput = _parserRegistry.parseTableWithManualMapping(
      table,
      effectiveMapping,
      classifier: _categoryClassifier,
    );
    return _buildPreview(
      filename: sanitizedName,
      encoding: table.encoding,
      parseOutput: parseOutput,
    );
  }

  @override
  Future<ImportBatchResult> commitImport({
    required BillImportPreview preview,
    required Set<String> selectedRowIds,
    required String baseCurrency,
    Map<String, LedgerCategory> categoryOverrides =
        const <String, LedgerCategory>{},
    DateTime? nowUtc,
    String localeCode = 'zh',
  }) async {
    final targetBaseCurrency = CurrencyRegistry.of(baseCurrency).code;
    final commitNowUtc = (nowUtc ?? _clockUtc()).toUtc();
    final nowMs = commitNowUtc.millisecondsSinceEpoch;
    final todayUtc = toUtcCalendarDate(commitNowUtc);

    final selectedRows = <ParsedBillRow>[];
    var unselectedSkippedCount = 0;
    var unselectedDuplicateCount = 0;

    for (final row in preview.rows) {
      if (selectedRowIds.contains(row.rowId) && row.isSelectable) {
        selectedRows.add(row);
      } else if (row.status == BillRowStatus.duplicate) {
        unselectedDuplicateCount++;
      } else {
        // Skipped rows or ready rows manually unchecked by the user.
        unselectedSkippedCount++;
      }
    }

    // Validate overrides & resolve all integer FX rates before opening the DB
    // write transaction.
    final rateCache = <String, ExchangeRate>{};
    final batchId = _uuid.v4().toLowerCase();
    final sanitizedFilename = _sanitizeFilename(preview.filename);
    final ledgerCompanions = <LedgerTransactionsCompanion>[];
    final pendingJarEntries = <({
      String jarName,
      String kindDbValue,
      int amountMinor,
      String currency,
      int occurredAtMs,
      String title,
      String notes,
      String? linkedLedgerTxId,
      String? externalTxId,
      String fingerprint,
    })>[];
    var purePiggySelectedCount = 0;

    for (final row in selectedRows) {
      final normalizedExtId = _normalizeExternalTxId(row.externalTxId);
      final normalizedMerchant =
          _truncate(row.merchant.trim(), _maxMerchantLength);
      final normalizedNotes = _truncate(row.notes.trim(), _maxNotesLength);
      final normalizedFingerprint = _normalizeFingerprint(row);
      final occurredMidnightMs =
          toUtcCalendarDate(row.occurredAtUtc).millisecondsSinceEpoch;
      final piggyKind = row.piggyBankKind;

      // Pure Piggy Bank deposit / withdraw rows go ONLY into savings_jar_entries
      // so they do NOT inflate daily Ledger expenses or income.
      if (piggyKind == PiggyBankImportKind.deposit ||
          piggyKind == PiggyBankImportKind.withdraw) {
        purePiggySelectedCount++;
        final jarName = PiggyBankBillMatcher.cleanJarName(
          row.piggyBankJarName ?? PiggyBankBillMatcher.defaultAlipayJarName,
        );
        pendingJarEntries.add((
          jarName: jarName,
          kindDbValue: piggyKind == PiggyBankImportKind.deposit
              ? SavingsJarKind.deposit.dbValue
              : SavingsJarKind.withdraw.dbValue,
          amountMinor: row.amount.amountMinor,
          currency: row.amount.currencyCode,
          occurredAtMs: occurredMidnightMs,
          title: normalizedMerchant.isNotEmpty ? normalizedMerchant : jarName,
          notes: normalizedNotes,
          linkedLedgerTxId: null,
          externalTxId: normalizedExtId,
          fingerprint: normalizedFingerprint,
        ));
        continue;
      }

      final overriddenCategory = categoryOverrides[row.rowId];
      final effectiveCategory = overriddenCategory ?? row.category;
      if (effectiveCategory.transactionType != row.type) {
        throw ArgumentError.value(
          effectiveCategory,
          'categoryOverrides[${row.rowId}]',
          'Category ${effectiveCategory.dbValue} does not match transaction type ${row.type.dbValue}.',
        );
      }

      final rate = await _resolveExchangeRate(
        fromCurrency: row.amount.currencyCode,
        toCurrency: targetBaseCurrency,
        cache: rateCache,
      );
      final converted = row.amount.convertTo(targetBaseCurrency, rate);
      final txId = _uuid.v4().toLowerCase();

      ledgerCompanions.add(
        LedgerTransactionsCompanion.insert(
          id: txId,
          type: row.type,
          category: effectiveCategory,
          amountMinor: row.amount.amountMinor,
          currency: row.amount.currencyCode,
          baseCurrency: targetBaseCurrency,
          exchangeRateMicros: Value(rate.rateMicros),
          convertedAmountMinor: converted.amountMinor,
          account: Value(row.account),
          occurredAt: occurredMidnightMs,
          merchant: Value(normalizedMerchant),
          notes: Value(normalizedNotes),
          isReimbursable: const Value(false),
          linkedExpenseId: const Value(null),
          linkedSubscriptionId: const Value(null),
          subscriptionCycleDateUtc: const Value(null),
          importSource: Value(row.billSource.importSource),
          externalTxId: Value(normalizedExtId),
          importBatchId: Value(batchId),
          importFingerprint: Value(normalizedFingerprint),
          createdAt: nowMs,
          updatedAt: nowMs,
        ),
      );

      // `spendFromJar` rows import BOTH as a real Ledger expense AND as a
      // linked `spend` deduction from the target savings jar.
      if (piggyKind == PiggyBankImportKind.spendFromJar) {
        final jarName = PiggyBankBillMatcher.cleanJarName(
          row.piggyBankJarName ?? PiggyBankBillMatcher.defaultAlipayJarName,
        );
        pendingJarEntries.add((
          jarName: jarName,
          kindDbValue: SavingsJarKind.spend.dbValue,
          amountMinor: row.amount.amountMinor,
          currency: row.amount.currencyCode,
          occurredAtMs: occurredMidnightMs,
          title: normalizedMerchant.isNotEmpty ? normalizedMerchant : jarName,
          notes: normalizedNotes,
          linkedLedgerTxId: txId,
          externalTxId: normalizedExtId,
          fingerprint: normalizedFingerprint,
        ));
      }
    }

    final ({
      ImportBatch batch,
      List<LedgerTransaction> insertedTransactions,
      int skippedByDbConflictCount,
      int piggyBankCount,
    }) committed = await _db.transaction(() async {
      await _db.ledgerDao.insertImportBatch(
        ImportBatchesCompanion.insert(
          id: batchId,
          source: preview.detectedSource.importSource,
          filename: sanitizedFilename,
          importedCount: ledgerCompanions.length + purePiggySelectedCount,
          skippedCount: Value(unselectedSkippedCount),
          duplicateCount: Value(unselectedDuplicateCount),
          createdAt: nowMs,
        ),
      );

      final actualInsertedLedgerCount = await _db.ledgerDao
          .insertTransactionsBatch(
            ledgerCompanions,
            mode: InsertMode.insertOrIgnore,
          );
      final ledgerConflictCount =
          ledgerCompanions.length - actualInsertedLedgerCount;

      final persistedRows = await (_db.select(_db.ledgerTransactions)
            ..where(
              (t) =>
                  t.importBatchId.isNotNull() & t.importBatchId.equals(batchId),
            )
            ..orderBy([
              (t) => OrderingTerm.desc(t.occurredAt),
              (t) => OrderingTerm.desc(t.createdAt),
            ]))
          .get();
      final persistedTxIds = <String>{for (final r in persistedRows) r.id};

      // Auto-find-or-create jars and batch-insert piggy bank entries atomically.
      var actualInsertedPiggyCount = 0;
      var purePiggyConflictCount = 0;
      if (pendingJarEntries.isNotEmpty) {
        final jarIdCache = <String, String>{};
        final jarCompanions = <SavingsJarEntriesCompanion>[];
        var attemptedPurePiggy = 0;

        for (final item in pendingJarEntries) {
          // If this spend entry was paired with a ledger tx that hit a DB
          // conflict, skip creating an orphan jar deduction.
          if (item.linkedLedgerTxId != null &&
              !persistedTxIds.contains(item.linkedLedgerTxId)) {
            continue;
          }
          if (item.linkedLedgerTxId == null) {
            attemptedPurePiggy++;
          }
          final jarId = await _findOrCreateJarInTx(
            jarName: item.jarName,
            currency: item.currency,
            nowMs: nowMs,
            cache: jarIdCache,
          );
          jarCompanions.add(
            SavingsJarEntriesCompanion.insert(
              id: _uuid.v4().toLowerCase(),
              jarId: jarId,
              kind: item.kindDbValue,
              amountMinor: item.amountMinor,
              currency: item.currency,
              occurredAt: item.occurredAtMs,
              title: Value(item.title),
              notes: Value(item.notes),
              linkedLedgerTxId: Value(item.linkedLedgerTxId),
              importBatchId: Value(batchId),
              externalTxId: Value(item.externalTxId),
              importFingerprint: Value(item.fingerprint),
              createdAt: nowMs,
            ),
          );
        }

        actualInsertedPiggyCount = await _db.piggyBankDao.insertEntriesBatch(
          jarCompanions,
          mode: InsertMode.insertOrIgnore,
        );

        final insertedPurePiggyRows = await (_db.select(_db.savingsJarEntries)
              ..where(
                (t) =>
                    t.importBatchId.isNotNull() &
                    t.importBatchId.equals(batchId) &
                    t.linkedLedgerTxId.isNull(),
              ))
            .get();
        purePiggyConflictCount =
            attemptedPurePiggy - insertedPurePiggyRows.length;
      }

      final totalConflictCount = ledgerConflictCount + purePiggyConflictCount;
      final finalImportedCount =
          actualInsertedLedgerCount +
          (purePiggySelectedCount - purePiggyConflictCount);
      final finalDuplicateCount =
          unselectedDuplicateCount + totalConflictCount;

      if (totalConflictCount > 0) {
        await (_db.update(_db.importBatches)
              ..where((t) => t.id.equals(batchId)))
            .write(
              ImportBatchesCompanion(
                importedCount: Value(finalImportedCount),
                duplicateCount: Value(finalDuplicateCount),
              ),
            );
      }

      final savedBatchRow = await _db.ledgerDao.getImportBatchById(batchId);
      final inserted = List<LedgerTransaction>.unmodifiable(
        persistedRows.map(mapBillLedgerTransactionRow),
      );

      return (
        batch: mapImportBatchRow(savedBatchRow!),
        insertedTransactions: inserted,
        skippedByDbConflictCount: totalConflictCount,
        piggyBankCount: actualInsertedPiggyCount,
      );
    });

    final totalExpenseByCurrency = Money.sumByCurrency(
      committed.insertedTransactions
          .where((tx) => tx.type == LedgerTransactionType.expense)
          .map((tx) => tx.amount),
    );
    final totalIncomeByCurrency = Money.sumByCurrency(
      committed.insertedTransactions
          .where((tx) => tx.type == LedgerTransactionType.income)
          .map((tx) => tx.amount),
    );

    final allTxRows = await _db.ledgerDao.getAllTransactions();
    final allTransactions = allTxRows
        .map(mapBillLedgerTransactionRow)
        .toList(growable: false);
    final existingSubscriptions =
        await _subscriptionRepository.getAllSubscriptions();

    final latentSubscriptions = _latentSubscriptionDetector.detect(
      transactions: allTransactions,
      existingSubscriptions: existingSubscriptions,
      todayUtc: todayUtc,
      localeCode: localeCode,
    );

    return ImportBatchResult(
      batch: committed.batch,
      insertedTransactions: committed.insertedTransactions,
      skippedByDbConflictCount: committed.skippedByDbConflictCount,
      totalExpenseByCurrency: totalExpenseByCurrency,
      totalIncomeByCurrency: totalIncomeByCurrency,
      latentSubscriptions: latentSubscriptions,
      piggyBankCount: committed.piggyBankCount,
    );
  }

  @override
  Future<UndoImportBatchResult> undoImportBatch(String batchId) {
    return _db.transaction(() async {
      final existing = await _db.ledgerDao.getImportBatchById(batchId);
      if (existing == null) {
        throw BillImportException(
          BillImportErrorCode.batchNotFound,
          message: 'Import batch "$batchId" was not found.',
        );
      }

      final deletedPiggyCount = await _db.piggyBankDao.deleteEntriesByBatchId(
        batchId,
      );
      final deletedTxCount = await _db.ledgerDao.deleteTransactionsByBatchId(
        batchId,
      );
      await _db.ledgerDao.deleteImportBatchById(batchId);

      return UndoImportBatchResult(
        batchId: batchId,
        deletedTransactionsCount: deletedTxCount,
        deletedPiggyBankEntriesCount: deletedPiggyCount,
      );
    });
  }

  @override
  Future<Subscription> addLatentSubscription(
    LatentSubscriptionCandidate candidate, {
    DateTime? nowUtc,
  }) async {
    final effectiveNowUtc = (nowUtc ?? _clockUtc()).toUtc();
    final nowMs = effectiveNowUtc.millisecondsSinceEpoch;
    final sanitizedName = _sanitizeSubscriptionName(candidate.displayName);
    final anchorDay = candidate.anchorDayOfMonth.clamp(1, 31);
    final normalizedNextBilling = toUtcCalendarDate(candidate.nextBillingAtUtc);

    final draft = SubscriptionDraft(
      name: sanitizedName,
      templateKey: candidate.templateKey,
      providerChannel: candidate.providerChannel,
      category: candidate.category,
      amount: candidate.amount,
      billingCycle: candidate.billingCycle,
      anchorDayOfMonth: anchorDay,
      nextBillingAtUtc: normalizedNextBilling,
      cancelGuideNote: candidate.cancelGuideNote,
    );

    final subscription = await _db.transaction(() async {
      final created = await _subscriptionRepository.createSubscription(draft);

      // Back-link matched historical ledger transactions while respecting
      // `ux_ledger_sub_cycle` (unique `(linked_subscription_id, cycleDate)`).
      final linkedCycleMsSet = <int>{};
      for (final txId in candidate.matchedLedgerTxIds) {
        final txRow = await _db.ledgerDao.getTransactionById(txId);
        if (txRow == null ||
            txRow.type != LedgerTransactionType.expense ||
            txRow.linkedSubscriptionId != null) {
          continue;
        }
        final cycleDateMs = toUtcCalendarDate(
          DateTime.fromMillisecondsSinceEpoch(txRow.occurredAt, isUtc: true),
        ).millisecondsSinceEpoch;
        if (!linkedCycleMsSet.add(cycleDateMs)) {
          continue;
        }
        await _db.ledgerDao.updateTransactionById(
          txId,
          LedgerTransactionsCompanion(
            linkedSubscriptionId: Value(created.id),
            subscriptionCycleDateUtc: Value(cycleDateMs),
            updatedAt: Value(nowMs),
          ),
        );
      }

      return created;
    });

    await _reconcileRemindersSafely(effectiveNowUtc);
    return subscription;
  }

  @override
  Stream<List<ImportBatch>> watchImportBatches() {
    return _db.ledgerDao.watchAllImportBatches().map(
      (rows) => List<ImportBatch>.unmodifiable(rows.map(mapImportBatchRow)),
    );
  }

  @override
  Future<List<ImportBatch>> getImportBatches() async {
    final rows = await _db.ledgerDao.getAllImportBatches();
    return List<ImportBatch>.unmodifiable(rows.map(mapImportBatchRow));
  }

  // ---------------------------------------------------------------------------
  // Private Helpers
  // ---------------------------------------------------------------------------

  Future<BillImportPreview> _buildPreview({
    required String filename,
    required BillTextEncoding encoding,
    required BillParseOutput parseOutput,
  }) async {
    if (parseOutput.requiresManualMapping || parseOutput.rows.isEmpty) {
      return BillImportPreview(
        filename: filename,
        detectedSource: parseOutput.detectedSource,
        detectedEncoding: encoding,
        rows: const <ParsedBillRow>[],
        rawHeaders: parseOutput.rawHeaders,
        sampleRows: parseOutput.sampleRows,
        requiresManualMapping: parseOutput.requiresManualMapping,
        appliedManualMapping: parseOutput.appliedManualMapping,
        headerRowIndex: parseOutput.headerRowIndex,
        parseWarnings: parseOutput.parseWarnings,
      );
    }

    // 1. Assign canonical same-day ordinal SHA-256 fingerprints before DB lookup.
    final fingerprintedRows = DefaultBillDeduplicator.assignFingerprints(
      parseOutput.rows,
    );

    // 2. Collect lookup keys & date window bounds across valid rows.
    final externalIdsBySource = <LedgerImportSource, Set<String>>{};
    final fingerprints = <String>{};
    DateTime? minDateUtc;
    DateTime? maxDateUtc;

    for (final row in fingerprintedRows) {
      if (row.skipReason != BillSkipReason.invalidAmountOrDate) {
        final dateUtc = toUtcCalendarDate(row.occurredAtUtc);
        if (minDateUtc == null || dateUtc.isBefore(minDateUtc)) {
          minDateUtc = dateUtc;
        }
        if (maxDateUtc == null || dateUtc.isAfter(maxDateUtc)) {
          maxDateUtc = dateUtc;
        }
      }

      if (row.status == BillRowStatus.skipped) {
        continue;
      }

      final extId = _normalizeExternalTxId(row.externalTxId);
      if (extId != null) {
        externalIdsBySource
            .putIfAbsent(row.billSource.importSource, () => <String>{})
            .add(extId);
      }
      if (row.fingerprint.isNotEmpty) {
        fingerprints.add(row.fingerprint);
      }
    }

    // 3. Read-only DB queries for 3-tier deduplication.
    final existingExternalTxIdsBySource = <LedgerImportSource, Set<String>>{};
    for (final entry in externalIdsBySource.entries) {
      final found = await _db.ledgerDao.findExistingExternalTxIds(
        entry.key,
        entry.value,
      );
      if (found.isNotEmpty) {
        existingExternalTxIdsBySource[entry.key] = found;
      }
    }

    final existingFingerprints = fingerprints.isEmpty
        ? const <String>{}
        : await _db.ledgerDao.findExistingImportFingerprints(fingerprints);

    final List<LedgerTransaction> existingTransactionsInWindow;
    if (minDateUtc != null && maxDateUtc != null) {
      final windowStartUtc = DateTime.utc(
        minDateUtc.year,
        minDateUtc.month,
        minDateUtc.day - 1,
      );
      final windowEndUtc = DateTime.utc(
        maxDateUtc.year,
        maxDateUtc.month,
        maxDateUtc.day + 1,
      );
      final windowRows = await _db.ledgerDao.getTransactionsInDateWindow(
        windowStartUtc.millisecondsSinceEpoch,
        windowEndUtc.millisecondsSinceEpoch,
      );
      existingTransactionsInWindow = windowRows
          .map(mapBillLedgerTransactionRow)
          .toList(growable: false);
    } else {
      existingTransactionsInWindow = const <LedgerTransaction>[];
    }

    // 4. Execute pure-Dart 3-tier deduplication against ledger_transactions.
    var deduplicatedRows = _deduplicator.deduplicate(
      incomingRows: fingerprintedRows,
      existingExternalTxIdsBySource: existingExternalTxIdsBySource,
      existingFingerprints: existingFingerprints,
      existingTransactionsInWindow: existingTransactionsInWindow,
    );

    // 5. Deduplicate Piggy Bank rows against persisted `savings_jar_entries`
    //    (exact externalTxId, exact fingerprint, and same-day same-amount
    //    cross-source match across Bank <-> Alipay).
    final hasPiggyRows = deduplicatedRows.any((r) => r.isPiggyBankRow);
    if (hasPiggyRows) {
      final piggyExtIds = <String>{
        for (final row in deduplicatedRows)
          if (row.isPiggyBankRow && _normalizeExternalTxId(row.externalTxId) != null)
            _normalizeExternalTxId(row.externalTxId)!,
      };
      final piggyFingerprints = <String>{
        for (final row in deduplicatedRows)
          if (row.isPiggyBankRow && row.fingerprint.isNotEmpty) row.fingerprint,
      };
      final existingJarExtIds = piggyExtIds.isEmpty
          ? const <String>{}
          : await _db.piggyBankDao.findExistingExternalTxIds(piggyExtIds);
      final existingJarFps = piggyFingerprints.isEmpty
          ? const <String>{}
          : await _db.piggyBankDao.findExistingImportFingerprints(
              piggyFingerprints,
            );

      final List<ExistingJarEntryRef> existingJarRefs;
      if (minDateUtc != null && maxDateUtc != null) {
        final jarWindowRows = await _db.piggyBankDao.getEntriesInDateWindow(
          minDateUtc.millisecondsSinceEpoch,
          maxDateUtc.millisecondsSinceEpoch,
        );
        final allBatches = await _db.ledgerDao.getAllImportBatches();
        final batchSourceById = <String, LedgerImportSource>{
          for (final b in allBatches) b.id: b.source,
        };
        existingJarRefs = jarWindowRows
            .map(
              (entry) => ExistingJarEntryRef(
                id: entry.id,
                kind: SavingsJarKind.fromDbValue(entry.kind),
                amountMinor: entry.amountMinor,
                currency: entry.currency,
                occurredAtUtc: DateTime.fromMillisecondsSinceEpoch(
                  entry.occurredAt,
                  isUtc: true,
                ),
                importSource: entry.importBatchId != null
                    ? (batchSourceById[entry.importBatchId!] ??
                          LedgerImportSource.manual)
                    : LedgerImportSource.manual,
                externalTxId: entry.externalTxId,
                importFingerprint: entry.importFingerprint,
              ),
            )
            .toList(growable: false);
      } else {
        existingJarRefs = const <ExistingJarEntryRef>[];
      }

      deduplicatedRows = DefaultBillDeduplicator.deduplicatePiggyBankRows(
        rows: deduplicatedRows,
        existingJarExternalTxIds: existingJarExtIds,
        existingJarFingerprints: existingJarFps,
        existingJarEntriesInWindow: existingJarRefs,
      );
    }

    return BillImportPreview(
      filename: filename,
      detectedSource: parseOutput.detectedSource,
      detectedEncoding: encoding,
      rows: deduplicatedRows,
      rawHeaders: parseOutput.rawHeaders,
      sampleRows: parseOutput.sampleRows,
      requiresManualMapping: false,
      appliedManualMapping: parseOutput.appliedManualMapping,
      headerRowIndex: parseOutput.headerRowIndex,
      earliestDateUtc: minDateUtc,
      latestDateUtc: maxDateUtc,
      parseWarnings: parseOutput.parseWarnings,
    );
  }

  Future<String> _findOrCreateJarInTx({
    required String jarName,
    required String currency,
    required int nowMs,
    required Map<String, String> cache,
  }) async {
    final cleaned = PiggyBankBillMatcher.cleanJarName(jarName);
    final key = cleaned.toLowerCase();
    final cached = cache[key];
    if (cached != null) {
      return cached;
    }

    final existing = await _db.piggyBankDao.findJarByNameIgnoreCase(cleaned);
    if (existing != null) {
      cache[key] = existing.id;
      return existing.id;
    }

    final allJars = await _db.piggyBankDao.getAllJars();
    final newJarId = _uuid.v4().toLowerCase();
    final normalizedCurrency = CurrencyRegistry.of(currency).code;
    await _db.piggyBankDao.insertJar(
      SavingsJarsCompanion.insert(
        id: newJarId,
        name: cleaned,
        currency: Value(normalizedCurrency),
        sortOrder: Value(allJars.length),
        createdAt: nowMs,
        updatedAt: nowMs,
      ),
    );
    cache[key] = newJarId;
    return newJarId;
  }

  Future<ExchangeRate> _resolveExchangeRate({
    required String fromCurrency,
    required String toCurrency,
    required Map<String, ExchangeRate> cache,
  }) async {
    final from = CurrencyRegistry.of(fromCurrency).code;
    final to = CurrencyRegistry.of(toCurrency).code;
    if (from == to) {
      return ExchangeRate.identity(from);
    }
    final cached = cache[from];
    if (cached != null) {
      return cached;
    }
    final rate = await _exchangeRateRepository.getRate(from, to);
    if (rate == null) {
      throw MissingExchangeRateException(
        fromCurrency: from,
        toCurrency: to,
      );
    }
    cache[from] = rate;
    return rate;
  }

  Future<void> _reconcileRemindersSafely(DateTime effectiveNowUtc) async {
    try {
      final scheduler =
          _notificationScheduler ?? _notificationSchedulerResolver?.call();
      if (scheduler == null) {
        return;
      }
      final nowLocal =
          _localWallClock?.call() ?? _localWallTimeFrom(effectiveNowUtc.toLocal());
      await scheduler.reconcileAllReminders(
        nowLocal: nowLocal,
        todayUtc: toUtcCalendarDate(effectiveNowUtc),
      );
    } catch (_) {
      // Never block or roll back subscription creation if platform reminders
      // are unavailable (e.g. headless tests or desktop hosts).
    }
  }

  static LocalWallTime _localWallTimeFrom(DateTime localDt) {
    return LocalWallTime(
      year: localDt.year,
      month: localDt.month,
      day: localDt.day,
      hour: localDt.hour,
      minute: localDt.minute,
    );
  }

  static String _sanitizeFilename(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return 'bill_statement.csv';
    }
    return _truncate(trimmed, _maxFilenameLength);
  }

  static String _sanitizeSubscriptionName(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return 'Subscription';
    }
    return _truncate(trimmed, _maxSubscriptionNameLength);
  }

  static String? _normalizeExternalTxId(String? raw) {
    if (raw == null) {
      return null;
    }
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    return _truncate(trimmed, _maxExternalTxIdLength);
  }

  static String _normalizeFingerprint(ParsedBillRow row) {
    final existing = row.fingerprint.trim().toLowerCase();
    if (existing.length >= 16 && existing.length <= 128) {
      return existing;
    }
    return DefaultBillDeduplicator.computeImportFingerprint(
      source: row.billSource.importSource,
      occurredAtUtc: row.occurredAtUtc,
      type: row.type,
      currencyCode: row.amount.currencyCode,
      amountMinor: row.amount.amountMinor,
      merchant: row.merchant,
      notes: row.notes,
    );
  }

  /// Truncates [input] safely by Unicode scalar value so multi-byte characters
  /// (Chinese/Emoji) are never split mid-surrogate pair.
  static String _truncate(String input, int maxCodeUnits) {
    if (input.length <= maxCodeUnits) {
      return input;
    }
    final buffer = StringBuffer();
    var codeUnits = 0;
    for (final rune in input.runes) {
      final char = String.fromCharCode(rune);
      if (codeUnits + char.length > maxCodeUnits) {
        break;
      }
      buffer.write(char);
      codeUnits += char.length;
    }
    return buffer.toString();
  }
}
