import 'dart:convert';
import 'dart:typed_data';

import 'package:coinpouch/core/database/app_database.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/exchange_rate_repository.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/features/bill_import/bill_import.dart';
import 'package:coinpouch/features/ledger/data/drift_ledger_repository.dart';
import 'package:coinpouch/features/ledger/data/ledger_providers.dart';
import 'package:coinpouch/features/ledger/domain/ledger_repository.dart';
import 'package:coinpouch/features/subscriptions/data/drift_subscription_repository.dart';
import 'package:excel/excel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fixtures/bill_test_fixtures.dart';

final class _RecordingNotificationScheduler implements NotificationSchedulerPort {
  _RecordingNotificationScheduler({this.throwOnReconcile = false});

  final bool throwOnReconcile;
  int reconcileCallCount = 0;
  LocalWallTime? lastNowLocal;
  DateTime? lastTodayUtc;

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
  }) async {
    reconcileCallCount++;
    lastNowLocal = nowLocal;
    lastTodayUtc = todayUtc;
    if (throwOnReconcile) {
      throw StateError('Simulated platform notification failure');
    }
  }
}

void main() {
  late AppDatabase db;
  late DriftExchangeRateRepository exchangeRates;
  late DriftSubscriptionRepository subscriptions;
  late DriftLedgerRepository ledgerRepo;
  late _RecordingNotificationScheduler scheduler;
  late BillImportServiceImpl service;

  final fixedNowUtc = DateTime.utc(2026, 12, 28, 12, 30, 0);

  setUp(() {
    db = AppDatabase.inMemory();
    exchangeRates = DriftExchangeRateRepository(db);
    subscriptions = DriftSubscriptionRepository(
      db,
      clockUtc: () => fixedNowUtc,
    );
    ledgerRepo = DriftLedgerRepository(
      db: db,
      exchangeRateRepository: exchangeRates,
      defaultBaseCurrency: 'CNY',
      clockUtc: () => fixedNowUtc,
    );
    scheduler = _RecordingNotificationScheduler();
    service = BillImportServiceImpl(
      db: db,
      exchangeRateRepository: exchangeRates,
      subscriptionRepository: subscriptions,
      notificationScheduler: scheduler,
      clockUtc: () => fixedNowUtc,
      localWallClock: () => const LocalWallTime(
        year: 2026,
        month: 12,
        day: 28,
        hour: 20,
        minute: 30,
      ),
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('IMP-19: End-to-end parse, category override, FX conversion & commit', () {
    test('WeChat UTF-8 BOM CSV parse -> category override -> atomic commit', () async {
      final preview = await service.parseFile(
        bytes: BillTestFixtures.wechatCsvUtf8BomBytes(),
        filename: '微信支付账单(202612).csv',
        defaultCurrency: 'CNY',
      );

      expect(preview.requiresManualMapping, isFalse);
      expect(preview.detectedSource, BillSource.wechat);
      expect(preview.detectedEncoding, BillTextEncoding.utf8Bom);
      // 4 ready rows: Luckin ¥35.80, Apple Store ¥1,280.00, Red Packet ¥200.00,
      // Meituan partial refund net ¥37.50 (50.00 - 12.50).
      // 5 skipped rows: withdraw, lingqiantong, full refund, refund row, fully refunded partial.
      expect(preview.readyCount, 4);
      expect(preview.duplicateCount, 0);
      expect(preview.skippedCount, 5);
      expect(preview.earliestDateUtc, DateTime.utc(2026, 12, 5));
      expect(preview.latestDateUtc, DateTime.utc(2026, 12, 20));

      final readyRows = preview.rows.where((r) => r.defaultSelected).toList();
      expect(readyRows, hasLength(4));

      final appleRow = readyRows.firstWhere((r) => r.merchant.contains('苹果'));
      final partialRefundRow = readyRows.firstWhere(
        (r) => r.warnings.contains(BillRowWarning.partialRefundAdjusted),
      );
      expect(partialRefundRow.amount, Money(amountMinor: 3750, currencyCode: 'CNY'));

      final result = await service.commitImport(
        preview: preview,
        selectedRowIds: readyRows.map((r) => r.rowId).toSet(),
        categoryOverrides: {appleRow.rowId: LedgerCategory.social},
        baseCurrency: 'CNY',
        nowUtc: fixedNowUtc,
      );

      expect(result.batch.source, LedgerImportSource.wechat);
      expect(result.batch.filename, '微信支付账单(202612).csv');
      expect(result.batch.importedCount, 4);
      expect(result.batch.skippedCount, 5);
      expect(result.batch.duplicateCount, 0);
      expect(result.skippedByDbConflictCount, 0);
      expect(result.insertedTransactions, hasLength(4));

      // Exact integer totals: 3580 + 128000 + 3750 = 135330 fen; income = 20000 fen.
      expect(
        result.totalExpenseByCurrency,
        {'CNY': Money(amountMinor: 135330, currencyCode: 'CNY')},
      );
      expect(
        result.totalIncomeByCurrency,
        {'CNY': Money(amountMinor: 20000, currencyCode: 'CNY')},
      );

      final persistedRows = await db.ledgerDao.getAllTransactions();
      expect(persistedRows, hasLength(4));
      for (final row in persistedRows) {
        expect(row.importSource, LedgerImportSource.wechat);
        expect(row.importBatchId, result.batch.id);
        expect(row.externalTxId, isNotNull);
        expect(row.externalTxId, isNot(contains('\t')));
        expect(row.importFingerprint, isNotNull);
        expect(row.importFingerprint!.length, 64);
      }

      // Verify category override persisted accurately.
      final persistedApple = persistedRows.firstWhere(
        (r) => r.externalTxId == appleRow.externalTxId,
      );
      expect(persistedApple.category, LedgerCategory.social);
      expect(persistedApple.amountMinor, 128000);
      expect(persistedApple.convertedAmountMinor, 128000);

      // Verify watchImportBatches & getImportBatches.
      final batches = await service.getImportBatches();
      expect(batches, [result.batch]);
      final streamed = await service.watchImportBatches().first;
      expect(streamed, [result.batch]);
    });

    test('WeChat XLSX end-to-end parse -> commit', () async {
      final preview = await service.parseFile(
        bytes: BillTestFixtures.wechatXlsxBytes(),
        filename: '微信支付账单(202612).xlsx',
        defaultCurrency: 'CNY',
      );

      expect(preview.detectedSource, BillSource.wechat);
      expect(preview.detectedEncoding, BillTextEncoding.xlsxBinary);
      expect(preview.readyCount, 3);

      final result = await service.commitImport(
        preview: preview,
        selectedRowIds: preview.rows
            .where((r) => r.defaultSelected)
            .map((r) => r.rowId)
            .toSet(),
        baseCurrency: 'CNY',
      );

      expect(result.batch.importedCount, 3);
      expect(
        result.totalExpenseByCurrency['CNY'],
        Money(amountMinor: 131580, currencyCode: 'CNY'),
      );
      expect(
        result.totalIncomeByCurrency['CNY'],
        Money(amountMinor: 20000, currencyCode: 'CNY'),
      );
    });

    test('Alipay GBK CSV parse -> commit with native categories', () async {
      final preview = await service.parseFile(
        bytes: BillTestFixtures.alipayGbkCsvBytes(),
        filename: 'alipay_record_202612.csv',
        defaultCurrency: 'CNY',
      );

      expect(preview.detectedSource, BillSource.alipay);
      expect(preview.detectedEncoding, BillTextEncoding.gbk);
      expect(preview.readyCount, 3);
      expect(preview.skippedCount, 4);

      final result = await service.commitImport(
        preview: preview,
        selectedRowIds: preview.rows
            .where((r) => r.defaultSelected)
            .map((r) => r.rowId)
            .toSet(),
        baseCurrency: 'CNY',
      );

      expect(result.batch.source, LedgerImportSource.alipay);
      expect(result.batch.importedCount, 3);
      expect(
        result.totalExpenseByCurrency['CNY'],
        Money(amountMinor: 27350, currencyCode: 'CNY'), // 268.50 + 5.00
      );
      expect(
        result.totalIncomeByCurrency['CNY'],
        Money(amountMinor: 800000, currencyCode: 'CNY'),
      );

      final haidilao = result.insertedTransactions.firstWhere(
        (tx) => tx.merchant.contains('海底捞'),
      );
      expect(haidilao.category, LedgerCategory.food);
      expect(haidilao.importSource, LedgerImportSource.alipay);
      expect(haidilao.externalTxId, '2026120222001488881234567890');
    });

    test('Multi-currency ICBC GBK CSV applies exact BigInt FX conversion', () async {
      await exchangeRates.upsertUserRate(
        ExchangeRate(
          fromCurrency: 'USD',
          toCurrency: 'CNY',
          rateMicros: 7250000, // 7.250000
        ),
        nowUtc: fixedNowUtc,
      );

      final preview = await service.parseFile(
        bytes: BillTestFixtures.icbcMultiCurrencyGbkCsvBytes(),
        filename: 'icbc_202612.csv',
        defaultCurrency: 'CNY',
      );

      expect(preview.detectedSource, BillSource.icbc);
      expect(preview.readyCount, 3);

      final result = await service.commitImport(
        preview: preview,
        selectedRowIds: preview.rows
            .where((r) => r.defaultSelected)
            .map((r) => r.rowId)
            .toSet(),
        baseCurrency: 'CNY',
      );

      expect(result.batch.source, LedgerImportSource.bank);
      expect(result.insertedTransactions, hasLength(3));
      expect(
        result.totalExpenseByCurrency,
        {
          'CNY': Money(amountMinor: 35000, currencyCode: 'CNY'),
          'USD': Money(amountMinor: 1999, currencyCode: 'USD'),
        },
      );

      final usdTx = result.insertedTransactions.firstWhere(
        (tx) => tx.amount.currencyCode == 'USD',
      );
      // 1999 * 7_250_000 / 1_000_000 = 14492.75 -> halfUp = 14493 fen (¥144.93).
      expect(usdTx.exchangeRate.rateMicros, 7250000);
      expect(
        usdTx.convertedAmount,
        Money(amountMinor: 14493, currencyCode: 'CNY'),
      );
    });

    test('Unrecognized CSV signals requiresManualMapping then succeeds via parseWithManualMapping', () async {
      final bytes = BillTestFixtures.unrecognizedCustomCsvBytes();
      final initialPreview = await service.parseFile(
        bytes: bytes,
        filename: 'custom_bank.csv',
        defaultCurrency: 'CNY',
      );

      expect(initialPreview.requiresManualMapping, isTrue);
      expect(initialPreview.rows, isEmpty);
      expect(initialPreview.rawHeaders, ['ColA', 'ColB', 'ColC', 'ColD']);
      expect(initialPreview.sampleRows, hasLength(2));

      final mappedPreview = await service.parseWithManualMapping(
        bytes: bytes,
        filename: 'custom_bank.csv',
        mapping: const ManualColumnMapping(
          headerRowIndex: 0,
          dateColumnIndex: 0,
          merchantColumnIndex: 1,
          singleAmountColumnIndex: 2,
          currencyColumnIndex: 3,
          signConvention: BankAmountSignConvention.negativeIsExpense,
        ),
        defaultCurrency: 'CNY',
      );

      expect(mappedPreview.requiresManualMapping, isFalse);
      expect(mappedPreview.readyCount, 2);

      final committed = await service.commitImport(
        preview: mappedPreview,
        selectedRowIds: mappedPreview.rows.map((r) => r.rowId).toSet(),
        baseCurrency: 'CNY',
      );
      expect(committed.batch.importedCount, 2);
      expect(
        committed.totalExpenseByCurrency['CNY'],
        Money(amountMinor: 2450, currencyCode: 'CNY'),
      );
      expect(
        committed.totalIncomeByCurrency['CNY'],
        Money(amountMinor: 80000, currencyCode: 'CNY'),
      );
    });
  });

  group('IMP-20: Re-import 100% exact deduplication & DB conflict safety', () {
    test('WeChat CSV re-import marks 100% exactExternalId and forced commit inserts 0 rows', () async {
      final bytes = BillTestFixtures.wechatCsvUtf8BomBytes();

      final firstPreview = await service.parseFile(
        bytes: bytes,
        filename: 'wechat_dec.csv',
        defaultCurrency: 'CNY',
      );
      final firstCommit = await service.commitImport(
        preview: firstPreview,
        selectedRowIds: firstPreview.rows
            .where((r) => r.defaultSelected)
            .map((r) => r.rowId)
            .toSet(),
        baseCurrency: 'CNY',
      );
      expect(firstCommit.batch.importedCount, 4);

      // Re-parse the exact same file.
      final secondPreview = await service.parseFile(
        bytes: bytes,
        filename: 'wechat_dec_copy.csv',
        defaultCurrency: 'CNY',
      );
      expect(secondPreview.readyCount, 0);
      expect(secondPreview.duplicateCount, 4);
      expect(secondPreview.skippedCount, 5);

      final duplicateRows = secondPreview.rows
          .where((r) => r.status == BillRowStatus.duplicate)
          .toList();
      expect(duplicateRows, hasLength(4));
      for (final row in duplicateRows) {
        expect(row.duplicateKind, BillDuplicateKind.exactExternalId);
        expect(row.defaultSelected, isFalse);
        expect(row.duplicateMatchedTxId, isNotNull);
      }

      // Stress test: force-select every duplicate row and commit.
      final forcedCommit = await service.commitImport(
        preview: secondPreview,
        selectedRowIds: duplicateRows.map((r) => r.rowId).toSet(),
        baseCurrency: 'CNY',
      );
      expect(forcedCommit.insertedTransactions, isEmpty);
      expect(forcedCommit.skippedByDbConflictCount, 4);
      expect(forcedCommit.batch.importedCount, 0);
      expect(forcedCommit.batch.duplicateCount, 4);

      // Total DB rows must strictly remain 4 (zero duplication).
      final allDbRows = await db.ledgerDao.getAllTransactions();
      expect(allDbRows, hasLength(4));
    });

    test('WeChat XLSX re-import after WeChat CSV detects 100% exactExternalId overlap', () async {
      final csvPreview = await service.parseFile(
        bytes: BillTestFixtures.wechatCsvUtf8BomBytes(),
        filename: 'wechat_dec.csv',
        defaultCurrency: 'CNY',
      );
      await service.commitImport(
        preview: csvPreview,
        selectedRowIds: csvPreview.rows
            .where((r) => r.defaultSelected)
            .map((r) => r.rowId)
            .toSet(),
        baseCurrency: 'CNY',
      );

      final xlsxPreview = await service.parseFile(
        bytes: BillTestFixtures.wechatXlsxBytes(),
        filename: 'wechat_dec.xlsx',
        defaultCurrency: 'CNY',
      );
      expect(xlsxPreview.readyCount, 0);
      expect(xlsxPreview.duplicateCount, 3);
      expect(
        xlsxPreview.rows.every(
          (r) => r.duplicateKind == BillDuplicateKind.exactExternalId,
        ),
        isTrue,
      );
    });

    test('ID-less bank CSV re-import marks 100% exactFingerprint', () async {
      final bytes = BillTestFixtures.ccbCsvBytes();

      final first = await service.parseFile(
        bytes: bytes,
        filename: 'ccb_dec.csv',
        defaultCurrency: 'CNY',
      );
      expect(first.readyCount, 2);
      await service.commitImport(
        preview: first,
        selectedRowIds: first.rows.map((r) => r.rowId).toSet(),
        baseCurrency: 'CNY',
      );

      final second = await service.parseFile(
        bytes: bytes,
        filename: 'ccb_dec.csv',
        defaultCurrency: 'CNY',
      );
      expect(second.readyCount, 0);
      expect(second.duplicateCount, 2);
      for (final row in second.rows) {
        expect(row.duplicateKind, BillDuplicateKind.exactFingerprint);
        expect(row.duplicateMatchedTxId, isNotNull);
      }
    });
  });

  group('IMP-21: Atomic 1-tap batch undo preserves other batches & manual entries', () {
    test('undoImportBatch removes ONLY target batch and throws batchNotFound on repeat', () async {
      // 1. Seed 2 manual transactions.
      final manual1 = await ledgerRepo.addTransaction(
        LedgerTransactionDraft(
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amount: Money(amountMinor: 2500, currencyCode: 'CNY'),
          account: PaymentAccount.cash,
          occurredAtUtc: DateTime.utc(2026, 12, 1),
          merchant: '楼下早餐店',
        ),
      );
      final manual2 = await ledgerRepo.addTransaction(
        LedgerTransactionDraft(
          type: LedgerTransactionType.income,
          category: LedgerCategory.sideIncome,
          amount: Money(amountMinor: 60000, currencyCode: 'CNY'),
          account: PaymentAccount.bankCard,
          occurredAtUtc: DateTime.utc(2026, 12, 11),
          merchant: '技术咨询',
        ),
      );

      // 2. Import Batch A (WeChat: 4 rows) and Batch B (Alipay: 3 rows).
      final wechatPreview = await service.parseFile(
        bytes: BillTestFixtures.wechatCsvUtf8BomBytes(),
        filename: 'wechat_batch_a.csv',
        defaultCurrency: 'CNY',
      );
      final batchAResult = await service.commitImport(
        preview: wechatPreview,
        selectedRowIds: wechatPreview.rows
            .where((r) => r.defaultSelected)
            .map((r) => r.rowId)
            .toSet(),
        baseCurrency: 'CNY',
        nowUtc: DateTime.utc(2026, 12, 28, 10, 0),
      );

      final alipayPreview = await service.parseFile(
        bytes: BillTestFixtures.alipayGbkCsvBytes(),
        filename: 'alipay_batch_b.csv',
        defaultCurrency: 'CNY',
      );
      final batchBResult = await service.commitImport(
        preview: alipayPreview,
        selectedRowIds: alipayPreview.rows
            .where((r) => r.defaultSelected)
            .map((r) => r.rowId)
            .toSet(),
        baseCurrency: 'CNY',
        nowUtc: DateTime.utc(2026, 12, 28, 11, 0),
      );

      expect(await db.ledgerDao.getAllTransactions(), hasLength(9)); // 2 + 4 + 3
      expect(await service.getImportBatches(), hasLength(2));

      // 3. Undo Batch A only.
      final undoResult = await service.undoImportBatch(batchAResult.batch.id);
      expect(undoResult.batchId, batchAResult.batch.id);
      expect(undoResult.deletedTransactionsCount, 4);

      // 4. Verify Batch A gone, Batch B (3) + Manual (2) = 5 intact.
      final remainingTxs = await db.ledgerDao.getAllTransactions();
      expect(remainingTxs, hasLength(5));
      final remainingIds = remainingTxs.map((r) => r.id).toSet();
      expect(remainingIds, containsAll([manual1.id, manual2.id]));
      expect(
        remainingTxs.where((r) => r.importBatchId == batchAResult.batch.id),
        isEmpty,
      );
      expect(
        remainingTxs.where((r) => r.importBatchId == batchBResult.batch.id),
        hasLength(3),
      );

      final remainingBatches = await service.getImportBatches();
      expect(remainingBatches.map((b) => b.id), [batchBResult.batch.id]);

      // 5. Repeat undo throws BillImportException(batchNotFound).
      await expectLater(
        () => service.undoImportBatch(batchAResult.batch.id),
        throwsA(
          isA<BillImportException>().having(
            (e) => e.code,
            'code',
            BillImportErrorCode.batchNotFound,
          ),
        ),
      );
    });
  });

  group('IMP-22: Cross-source WeChat + CMB joint deduplication', () {
    test('WeChat card-funded expense flags T+1 CMB clearing row as probableCrossSource', () async {
      // 1. Import WeChat CSV (includes 2026-12-08 Apple Store ¥1,280.00 paid via
      //    招商银行信用卡(5678) and 2026-12-05 Luckin ¥35.80 paid via 零钱).
      final wechatPreview = await service.parseFile(
        bytes: BillTestFixtures.wechatCsvUtf8BomBytes(),
        filename: 'wechat_dec.csv',
        defaultCurrency: 'CNY',
      );
      final wechatCommit = await service.commitImport(
        preview: wechatPreview,
        selectedRowIds: wechatPreview.rows
            .where((r) => r.defaultSelected)
            .map((r) => r.rowId)
            .toSet(),
        baseCurrency: 'CNY',
      );
      final wechatAppleTx = wechatCommit.insertedTransactions.firstWhere(
        (tx) => tx.merchant.contains('苹果'),
      );

      // 2. Import CMB statement with T+1 clearing duplicate (¥1,280.00 on 2026-12-09)
      //    plus one genuinely new bank-only expense (¥88.00 盒马鲜生).
      const cmbCsv = '''招商银行一卡通交易明细
卡号：621483******5678
交易日期,交易时间,交易金额,联机余额,交易摘要,对方户名,交易备注,交易流水号
20261209,09:00:00,-1280.00,14000.00,快捷支付,财付通-苹果直营店,微信消费入账,CMB202612090001
20261211,18:30:00,-88.00,13912.00,POS消费,盒马鲜生,超市采购,CMB202612110002
''';
      final cmbPreview = await service.parseFile(
        bytes: Uint8List.fromList(utf8.encode(cmbCsv)),
        filename: 'cmb_dec.csv',
        defaultCurrency: 'CNY',
      );

      expect(cmbPreview.detectedSource, BillSource.cmb);
      expect(cmbPreview.readyCount, 1);
      expect(cmbPreview.duplicateCount, 1);

      final crossDupRow = cmbPreview.rows.firstWhere(
        (r) => r.status == BillRowStatus.duplicate,
      );
      expect(crossDupRow.duplicateKind, BillDuplicateKind.probableCrossSource);
      expect(crossDupRow.defaultSelected, isFalse);
      expect(crossDupRow.duplicateMatchedTxId, wechatAppleTx.id);

      final newBankRow = cmbPreview.rows.firstWhere(
        (r) => r.status == BillRowStatus.ready,
      );
      expect(newBankRow.merchant, contains('盒马'));
      expect(newBankRow.defaultSelected, isTrue);

      // 3. Commit default-selected rows -> only 盒马鲜生 is inserted!
      final cmbCommit = await service.commitImport(
        preview: cmbPreview,
        selectedRowIds: cmbPreview.rows
            .where((r) => r.defaultSelected)
            .map((r) => r.rowId)
            .toSet(),
        baseCurrency: 'CNY',
      );

      expect(cmbCommit.batch.importedCount, 1);
      expect(cmbCommit.batch.duplicateCount, 1);
      expect(
        cmbCommit.totalExpenseByCurrency['CNY'],
        Money(amountMinor: 8800, currencyCode: 'CNY'),
      );

      // Total expenses in DB = 4 (WeChat) + 1 (CMB) = 5, with zero double-count.
      final allRows = await db.ledgerDao.getAllTransactions();
      expect(allRows, hasLength(5));
    });
  });

  group('IMP-23: Latent subscription detection & 1-tap addLatentSubscription', () {
    test('detects recurring Bilibili & ChatGPT charges, creates Subscription, back-links txs, reconciles reminders', () async {
      const recurringCsv = '''微信支付账单明细,,,,,,,,
----------------------微信支付账单明细列表--------------------,,,,,,,,
交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注
2026-10-15 09:00:00,商户消费,哔哩哔哩,B站大会员连续包月,支出,¥25.00,零钱,支付成功,WXSUB20261015001,M1,/
2026-11-15 09:00:00,商户消费,哔哩哔哩,B站大会员连续包月,支出,¥25.00,零钱,支付成功,WXSUB20261115002,M2,/
2026-12-15 09:00:00,商户消费,哔哩哔哩,B站大会员连续包月,支出,¥25.00,零钱,支付成功,WXSUB20261215003,M3,/
2026-10-05 08:30:00,商户消费,瑞幸咖啡,拿铁,支出,¥9.90,零钱,支付成功,WXCOF20261005001,M4,/
2026-11-05 08:30:00,商户消费,瑞幸咖啡,拿铁,支出,¥9.90,零钱,支付成功,WXCOF20261105002,M5,/
2026-12-05 08:30:00,商户消费,瑞幸咖啡,拿铁,支出,¥9.90,零钱,支付成功,WXCOF20261205003,M6,/
''';

      final preview = await service.parseFile(
        bytes: Uint8List.fromList(utf8.encode(recurringCsv)),
        filename: 'wechat_q4.csv',
        defaultCurrency: 'CNY',
      );
      final commitResult = await service.commitImport(
        preview: preview,
        selectedRowIds: preview.rows.map((r) => r.rowId).toSet(),
        baseCurrency: 'CNY',
        nowUtc: fixedNowUtc,
        localeCode: 'zh',
      );

      expect(commitResult.batch.importedCount, 6);
      // Bilibili detected; Luckin Coffee noise suppressed.
      expect(commitResult.latentSubscriptions, hasLength(1));
      final candidate = commitResult.latentSubscriptions.single;
      expect(candidate.templateKey, 'bilibili_vip');
      expect(candidate.amount, Money(amountMinor: 2500, currencyCode: 'CNY'));
      expect(candidate.billingCycle, BillingCycle.monthly);
      expect(candidate.anchorDayOfMonth, 15);
      expect(candidate.nextBillingAtUtc, DateTime.utc(2027, 1, 15));
      expect(candidate.matchedLedgerTxIds, hasLength(3));
      expect(candidate.confidenceHigh, isTrue);

      // Promote latent subscription -> creates Subscription + back-links txs + reconciles reminders.
      final createdSub = await service.addLatentSubscription(
        candidate,
        nowUtc: fixedNowUtc,
      );

      expect(createdSub.templateKey, 'bilibili_vip');
      expect(createdSub.amount, Money(amountMinor: 2500, currencyCode: 'CNY'));
      expect(createdSub.billingCycle, BillingCycle.monthly);
      expect(createdSub.anchorDayOfMonth, 15);
      expect(createdSub.nextBillingAtUtc, DateTime.utc(2027, 1, 15));

      final storedSub = await subscriptions.getSubscription(createdSub.id);
      expect(storedSub, isNotNull);
      expect(storedSub!.name, createdSub.name);

      // All 3 matched ledger transactions are back-linked and queryable in billing history.
      final linkedHistory = await db.ledgerDao
          .watchBySubscriptionId(createdSub.id)
          .first;
      expect(linkedHistory, hasLength(3));
      expect(
        linkedHistory.map((r) => r.id).toSet(),
        candidate.matchedLedgerTxIds.toSet(),
      );
      expect(
        linkedHistory.every((r) => r.subscriptionCycleDateUtc != null),
        isTrue,
      );

      // Notification reconciliation was triggered safely.
      expect(scheduler.reconcileCallCount, 1);
      expect(scheduler.lastTodayUtc, DateTime.utc(2026, 12, 28));
    });

    test('addLatentSubscription succeeds gracefully even if NotificationSchedulerPort throws', () async {
      final failingScheduler = _RecordingNotificationScheduler(
        throwOnReconcile: true,
      );
      final resilientService = BillImportServiceImpl(
        db: db,
        exchangeRateRepository: exchangeRates,
        subscriptionRepository: subscriptions,
        notificationScheduler: failingScheduler,
        clockUtc: () => fixedNowUtc,
      );

      final candidate = LatentSubscriptionCandidate(
        candidateKey: 'icloud_plus_cny',
        displayName: 'iCloud+',
        amount: Money(amountMinor: 2100, currencyCode: 'CNY'),
        billingCycle: BillingCycle.monthly,
        anchorDayOfMonth: 20,
        nextBillingAtUtc: DateTime.utc(2027, 1, 20),
        category: SubscriptionCategory.cloud,
        providerChannel: BillingChannel.appleIap,
        occurrenceDatesUtc: [
          DateTime.utc(2026, 11, 20),
          DateTime.utc(2026, 12, 20),
        ],
        matchedLedgerTxIds: const <String>[],
        confidenceHigh: true,
        templateKey: 'icloud_plus',
      );

      final sub = await resilientService.addLatentSubscription(candidate);
      expect(sub.name, 'iCloud+');
      expect(failingScheduler.reconcileCallCount, 1);
      expect(await subscriptions.getAllSubscriptions(), hasLength(1));
    });
  });

  group('Riverpod provider wiring & lock-suppressed file picker', () {
    test('billImportServiceProvider and importBatchesStreamProvider work via ProviderContainer', () async {
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          ledgerClockProvider.overrideWithValue(() => fixedNowUtc),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(billParserRegistryProvider), isA<BillParserRegistry>());
      expect(container.read(billDeduplicatorProvider), isA<BillDeduplicator>());
      expect(
        container.read(latentSubscriptionDetectorProvider),
        isA<LatentSubscriptionDetector>(),
      );
      expect(container.read(billFilePickerProvider), isA<BillFilePickerPort>());

      final svc = container.read(billImportServiceProvider);
      final preview = await svc.parseFile(
        bytes: BillTestFixtures.wechatXlsxBytes(),
        filename: 'wechat_provider.xlsx',
        defaultCurrency: 'CNY',
      );
      await svc.commitImport(
        preview: preview,
        selectedRowIds: preview.rows.map((r) => r.rowId).toSet(),
        baseCurrency: 'CNY',
      );

      final sub = container.listen(importBatchesStreamProvider, (_, _) {});
      addTearDown(sub.close);
      final batches = await container.read(importBatchesStreamProvider.future);
      expect(batches, hasLength(1));
      expect(batches.single.filename, 'wechat_provider.xlsx');
      expect(batches.single.importedCount, 3);
    });

    test('DefaultBillFilePicker wraps picker execution inside LockSuppressionRunner', () async {
      var suppressionEntered = false;
      var innerRan = false;

      final picker = DefaultBillFilePicker(
        runWithLockSuppressed: <T>(Future<T> Function() action) async {
          suppressionEntered = true;
          try {
            return await action();
          } catch (_) {
            // Platform channel is unavailable in headless unit test; verify
            // suppression wrapper was entered before platform call.
            innerRan = true;
            return null as T;
          }
        },
      );

      await picker.pickBillFile();
      expect(suppressionEntered, isTrue);
      expect(innerRan, isTrue);
      expect(DefaultBillFilePicker.allowedExtensions, contains('pdf'));
    });
  });

  group('PDF bank statement import E2E, cross-format dedup & 1-tap undo', () {
    Uint8List buildChengduBankXlsxBytes() {
      final excel = Excel.createExcel();
      final sheetName = excel.getDefaultSheet() ?? 'Sheet1';
      final sheet = excel[sheetName];
      void writeRow(int r, List<CellValue?> values) {
        for (var c = 0; c < values.length; c++) {
          final v = values[c];
          if (v != null) {
            sheet.updateCell(
              CellIndex.indexByColumnRow(columnIndex: c, rowIndex: r),
              v,
            );
          }
        }
      }

      writeRow(0, [TextCellValue('成都银行交易明细')]);
      writeRow(1, [
        TextCellValue('交易日期'),
        TextCellValue('交易渠道'),
        TextCellValue('交易类型'),
        TextCellValue('收入'),
        TextCellValue('支出'),
        TextCellValue('余额'),
        TextCellValue('对方账号'),
        TextCellValue('对方账号名称'),
        TextCellValue('摘要'),
      ]);
      writeRow(2, [
        TextCellValue('20261225'),
        TextCellValue('内部业务'),
        TextCellValue('费用支取'),
        null,
        TextCellValue('2.00'),
        TextCellValue('0.09'),
        null,
        null,
        TextCellValue('收取2026年12月短信通费用'),
      ]);
      writeRow(3, [
        TextCellValue('20261222'),
        TextCellValue('网联前置'),
        TextCellValue('财付通支付'),
        null,
        TextCellValue('2.50'),
        TextCellValue('9.09'),
        TextCellValue('1722227434'),
        TextCellValue('氢马儿'),
        TextCellValue('3-氢马儿'),
      ]);
      writeRow(4, [
        TextCellValue('20261222'),
        TextCellValue('网联前置'),
        TextCellValue('抖音支付'),
        null,
        TextCellValue('5.94'),
        TextCellValue('11.59'),
        TextCellValue('6020251222211188'),
        TextCellValue('成都天府通数字科技有限公司'),
        TextCellValue('成都天府通-成都天府通'),
      ]);
      return Uint8List.fromList(excel.encode()!);
    }

    test('parses multi-page Chengdu Bank PDF with progress, deduplicates 100% against Chengdu Bank XLSX, commits new rows & undoes cleanly', () async {
      final progressEvents = <(int, int)>[];
      const fakePdfExtractor = _MockPdfBillTextExtractor(<PdfBillPage>[
        PdfBillPage(
          pageNumber: 1,
          rawText: '''
成都银行交易明细
交易日期 / Transaction Date | 渠道 / Transaction Channel | 交易类型 / Transaction Type | 交易金额 / Transaction Amount | 余额 / Account Balance | 对方账号 / Counterparty Account | 对方名称 / Counterparty Account Name | 摘要 / Business Summary
20261225 | 内部业务 | 费用支取 | -2.00 | 0.09 | | | 收取2026年12月短信通费用
20261222 | 网联前置 | 财付通支付 | -2.50 | 9.09 | 1722227434 | 氢马儿 | 3-氢马儿
''',
        ),
        PdfBillPage(
          pageNumber: 2,
          rawText: '''
20261222 | 网联前置 | 抖音支付 | -5.94 | 11.59 | 6020251222211188 | 成都天府通数字科技有限公司 | 成都天府通-成都天府通
20261207 | 网联前置 | 京东支付 | -334.53 | 467.68 | 11050163560000000837 | 宿迁钧腾信息科技有限公司 | 京东白条
''',
        ),
      ]);

      final pdfService = BillImportServiceImpl(
        db: db,
        exchangeRateRepository: exchangeRates,
        subscriptionRepository: subscriptions,
        pdfBillTextExtractor: fakePdfExtractor,
        notificationScheduler: scheduler,
        clockUtc: () => fixedNowUtc,
      );

      // 1. First import Chengdu Bank .xlsx (3 rows)
      final xlsxPreview = await pdfService.parseFile(
        bytes: buildChengduBankXlsxBytes(),
        filename: '成都银行交易明细.xlsx',
        defaultCurrency: 'CNY',
      );
      expect(xlsxPreview.readyCount, 3);
      await pdfService.commitImport(
        preview: xlsxPreview,
        selectedRowIds: xlsxPreview.rows.map((r) => r.rowId).toSet(),
        baseCurrency: 'CNY',
      );

      // 2. Now import Chengdu Bank .pdf containing the SAME 3 rows + 1 NEW row (京东白条 -334.53)
      final pdfBytes = Uint8List.fromList(utf8.encode('%PDF-1.7\nmock'));
      final pdfPreview = await pdfService.parseFile(
        bytes: pdfBytes,
        filename: '成都银行交易明细.pdf',
        defaultCurrency: 'CNY',
        onProgress: (current, total) => progressEvents.add((current, total)),
      );

      expect(progressEvents, [(1, 2), (2, 2)]);
      expect(pdfPreview.detectedEncoding, BillTextEncoding.pdf);
      expect(pdfPreview.rows, hasLength(4));
      // 3 overlapping rows deduplicated via exactFingerprint, 1 new row ready!
      expect(pdfPreview.duplicateCount, 3);
      expect(pdfPreview.readyCount, 1);

      final readyRow = pdfPreview.rows.singleWhere(
        (r) => r.status == BillRowStatus.ready,
      );
      expect(readyRow.merchant, '京东白条');
      expect(readyRow.amount, Money(amountMinor: 33453, currencyCode: 'CNY'));

      for (final dup in pdfPreview.rows.where((r) => r.status == BillRowStatus.duplicate)) {
        expect(dup.duplicateKind, BillDuplicateKind.exactFingerprint);
        expect(dup.defaultSelected, isFalse);
      }

      // 3. Commit the 1 new row from PDF
      final pdfCommit = await pdfService.commitImport(
        preview: pdfPreview,
        selectedRowIds: pdfPreview.rows
            .where((r) => r.defaultSelected)
            .map((r) => r.rowId)
            .toSet(),
        baseCurrency: 'CNY',
      );
      expect(pdfCommit.batch.importedCount, 1);
      expect(pdfCommit.batch.duplicateCount, 3);
      expect(await db.ledgerDao.getAllTransactions(), hasLength(4));

      // 4. 1-tap undo of PDF batch removes ONLY the 1 PDF row and preserves XLSX rows!
      final undo = await pdfService.undoImportBatch(pdfCommit.batch.id);
      expect(undo.deletedTransactionsCount, 1);
      expect(await db.ledgerDao.getAllTransactions(), hasLength(3));
    });
  });
}

final class _MockPdfBillTextExtractor implements PdfBillTextExtractor {
  const _MockPdfBillTextExtractor(this.pages);

  final List<PdfBillPage> pages;

  @override
  Future<List<PdfBillPage>> extractPages(
    Uint8List pdfBytes, {
    void Function(int currentPage, int totalPages)? onProgress,
  }) async {
    for (var i = 0; i < pages.length; i++) {
      onProgress?.call(i + 1, pages.length);
    }
    return pages;
  }
}
