import 'dart:convert';
import 'dart:typed_data';

import 'package:charset/charset.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:leakguard/core/database/app_database.dart';
import 'package:leakguard/core/domain/domain.dart';
import 'package:leakguard/core/money/exchange_rate_repository.dart';
import 'package:leakguard/core/money/money.dart';
import 'package:leakguard/features/bill_import/bill_import.dart';
import 'package:leakguard/features/piggy_bank/piggy_bank.dart';
import 'package:leakguard/features/subscriptions/data/drift_subscription_repository.dart';

final class _FakePdfExtractor implements PdfBillTextExtractor {
  const _FakePdfExtractor(this.pages);

  final List<PdfBillPage> pages;

  @override
  Future<List<PdfBillPage>> extractPages(
    Uint8List pdfBytes, {
    void Function(int currentPage, int totalPages)? onProgress,
  }) async {
    return pages;
  }
}

Uint8List _alipayRealPiggyCsvBytes() {
  const content = '''------------------------------------------------------------------------------------
支付宝（中国）网络技术有限公司  电子客户回单
姓    名：测试用户
---------------------------------支付宝交易明细列表------------------------------------
交易时间,交易分类,交易对方,对方账号,商品说明,收/支,金额,收/付款方式,交易状态,交易订单号,商家订单号,备注,
2026-12-23 07:30:00\t,投资理财,支付宝小荷包(??攒钱去旅行),xhb@alipay.com,支付宝小荷包-自动攒,支出,2.00,成都银行储蓄卡(1234),交易成功,2026122322001488880000000001\t ,S001\t ,,
2026-12-23 08:00:00\t,投资理财,支付宝小荷包(?私房钱),xhb@alipay.com,支付宝小荷包-转入,支出,100.00,余额,交易成功,2026122322001488880000000002\t ,S002\t ,,
2026-12-24 07:30:00\t,投资理财,支付宝小荷包(??攒钱去旅行),xhb@alipay.com,支付宝小荷包-自动攒,支出,5.00,成都银行储蓄卡(1234),交易成功,2026122422001488880000000003\t ,S003\t ,,
2026-12-24 18:00:00\t,投资理财,支付宝小荷包(??攒钱去旅行),xhb@alipay.com,支付宝小荷包-转出到银行卡,收入,1.50,成都银行储蓄卡(1234),交易成功,2026122422001488880000000004\t ,S004\t ,,
2026-12-25 12:15:00\t,餐饮美食,淘宝闪购,tbsg@alipay.com,双人午餐外卖,不计收支,27.26,支付宝小荷包(?私房钱)&闪购支付红包,交易成功,2026122522001488880000000005\t ,S005\t ,,
2026-12-25 19:00:00\t,餐饮美食,瑞幸咖啡,luckin@alipay.com,生椰拿铁,支出,18.00,余额宝,交易成功,2026122522001488880000000006\t ,S006\t ,,
2026-12-25 20:00:00\t,投资理财,天弘基金,th@alipay.com,余额宝-自动转入,不计收支,500.00,余额,交易成功,2026122522001488880000000007\t ,S007\t ,,
''';
  return Uint8List.fromList(gbk.encode(content));
}

Uint8List _chengduBankCsvBytes() {
  const content = '''成都银行交易明细
交易日期,交易渠道,交易类型,交易金额,余额,对方户名,摘要
20261223,网联前置,支付宝支付,-2.00,100.00,测试用户,支付宝-支付宝小荷包-自动攒
20261224,网联前置,支付宝支付,-5.00,95.00,测试用户,支付宝-支付宝小荷包-自动攒
20261226,网联前置,支付宝支付,-3.00,92.00,测试用户,支付宝-支付宝小荷包-自动攒
20261226,网联前置,快捷支付,-12.50,79.50,成都天府通,成都天府通乘车
''';
  return Uint8List.fromList(utf8.encode(content));
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('Piggy Bank Auto-Recognition in Bill Import', () {
    late AppDatabase db;
    late DriftExchangeRateRepository exchangeRates;
    late DriftSubscriptionRepository subscriptions;
    late PiggyBankRepositoryImpl piggyBankService;
    late BillImportServiceImpl importService;

    final fixedNowUtc = DateTime.utc(2026, 12, 29, 12, 0);

    setUp(() {
      db = AppDatabase.inMemory();
      exchangeRates = DriftExchangeRateRepository(db);
      subscriptions = DriftSubscriptionRepository(
        db,
        clockUtc: () => fixedNowUtc,
      );
      piggyBankService = PiggyBankRepositoryImpl(
        db: db,
        exchangeRateRepository: exchangeRates,
        defaultBaseCurrency: 'CNY',
        clockUtc: () => fixedNowUtc,
      );
      importService = BillImportServiceImpl(
        db: db,
        exchangeRateRepository: exchangeRates,
        subscriptionRepository: subscriptions,
        clockUtc: () => fixedNowUtc,
      );
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'Alipay CSV recognizes 小荷包 deposits, withdrawals, and 不计收支 spendFromJar without inflating daily expenses, and 1-tap undo rolls back cleanly',
      () async {
        final preview = await importService.parseFile(
          bytes: _alipayRealPiggyCsvBytes(),
          filename: 'alipay_202612.csv',
          defaultCurrency: 'CNY',
        );

        expect(preview.detectedSource, equals(BillSource.alipay));
        expect(preview.rows, hasLength(7));

        // Row 0: 支付宝小荷包(??攒钱去旅行) deposit ¥2.00
        expect(preview.rows[0].status, equals(BillRowStatus.ready));
        expect(preview.rows[0].piggyBankKind, equals(PiggyBankImportKind.deposit));
        expect(preview.rows[0].piggyBankJarName, equals('攒钱去旅行'));
        expect(preview.rows[0].amount, equals(Money(amountMinor: 200, currencyCode: 'CNY')));

        // Row 1: 支付宝小荷包(?私房钱) deposit ¥100.00
        expect(preview.rows[1].status, equals(BillRowStatus.ready));
        expect(preview.rows[1].piggyBankKind, equals(PiggyBankImportKind.deposit));
        expect(preview.rows[1].piggyBankJarName, equals('私房钱'));

        // Row 2: 支付宝小荷包(??攒钱去旅行) deposit ¥5.00
        expect(preview.rows[2].piggyBankKind, equals(PiggyBankImportKind.deposit));
        expect(preview.rows[2].piggyBankJarName, equals('攒钱去旅行'));

        // Row 3: 支付宝小荷包(??攒钱去旅行) withdraw ¥1.50
        expect(preview.rows[3].status, equals(BillRowStatus.ready));
        expect(preview.rows[3].piggyBankKind, equals(PiggyBankImportKind.withdraw));
        expect(preview.rows[3].piggyBankJarName, equals('攒钱去旅行'));

        // Row 4: CRITICAL — 不计收支 + 交易成功 paid from 支付宝小荷包(?私房钱) -> spendFromJar, NOT skipped!
        expect(preview.rows[4].status, equals(BillRowStatus.ready));
        expect(preview.rows[4].piggyBankKind, equals(PiggyBankImportKind.spendFromJar));
        expect(preview.rows[4].piggyBankJarName, equals('私房钱'));
        expect(preview.rows[4].type, equals(LedgerTransactionType.expense));
        expect(preview.rows[4].category, equals(LedgerCategory.food));
        expect(preview.rows[4].merchant, equals('淘宝闪购'));
        expect(preview.rows[4].amount, equals(Money(amountMinor: 2726, currencyCode: 'CNY')));

        // Row 5: Regular Luckin Coffee ¥18.00
        expect(preview.rows[5].status, equals(BillRowStatus.ready));
        expect(preview.rows[5].piggyBankKind, isNull);

        // Row 6: Regular 余额宝-自动转入 不计收支 -> STILL skipped as neutralTransfer!
        expect(preview.rows[6].status, equals(BillRowStatus.skipped));
        expect(preview.rows[6].skipReason, equals(BillSkipReason.neutralTransfer));
        expect(preview.rows[6].piggyBankKind, isNull);

        // Commit all default-selected rows (rows 0..5).
        final selectedIds = preview.rows
            .where((r) => r.defaultSelected)
            .map((r) => r.rowId)
            .toSet();
        expect(selectedIds, hasLength(6));

        final result = await importService.commitImport(
          preview: preview,
          selectedRowIds: selectedIds,
          baseCurrency: 'CNY',
        );

        // Only 2 real ledger transactions: 淘宝闪购 ¥27.26 + 瑞幸咖啡 ¥18.00 = ¥45.26!
        // Pure deposits/withdrawals MUST NOT inflate daily Ledger expenses or income!
        expect(result.insertedTransactions, hasLength(2));
        expect(
          result.totalExpenseByCurrency['CNY'],
          equals(Money(amountMinor: 4526, currencyCode: 'CNY')),
        );
        expect(result.totalIncomeByCurrency, isEmpty);

        // 5 piggy bank entries inserted: 3 deposits + 1 withdraw + 1 spendFromJar!
        expect(result.piggyBankCount, equals(5));

        final overview = await piggyBankService.getOverview();
        expect(overview.jars, hasLength(2));

        final travelJar = overview.jars.firstWhere((j) => j.jar.name == '攒钱去旅行');
        // 200 + 500 - 150 = 550 (¥5.50)
        expect(travelJar.balanceMinor, equals(550));
        expect(travelJar.totalDepositedMinor, equals(700));
        expect(travelJar.totalOutflowMinor, equals(150));

        final secretJar = overview.jars.firstWhere((j) => j.jar.name == '私房钱');
        // 10000 - 2726 = 7274 (¥72.74)
        expect(secretJar.balanceMinor, equals(7274));

        // Verify spendFromJar entry is linked to the real 淘宝闪购 ledger transaction!
        final secretEntries = await piggyBankService.getEntriesForJar(secretJar.jar.id);
        final spendEntry = secretEntries.firstWhere((e) => e.kind == SavingsJarKind.spend);
        final taobaoTx = result.insertedTransactions.firstWhere((t) => t.merchant == '淘宝闪购');
        expect(spendEntry.linkedLedgerTxId, equals(taobaoTx.id));
        expect(spendEntry.importBatchId, equals(result.batch.id));

        // Re-importing the exact same Alipay CSV marks ALL 6 rows as exactExternalId duplicate!
        final reimportPreview = await importService.parseFile(
          bytes: _alipayRealPiggyCsvBytes(),
          filename: 'alipay_202612.csv',
          defaultCurrency: 'CNY',
        );
        expect(reimportPreview.readyCount, equals(0));
        expect(reimportPreview.duplicateCount, equals(6));

        // 1-tap undoImportBatch atomically rolls back BOTH ledger transactions AND jar entries!
        final undo = await importService.undoImportBatch(result.batch.id);
        expect(undo.deletedTransactionsCount, equals(2));
        expect(undo.deletedPiggyBankEntriesCount, equals(5));
        expect(await db.ledgerDao.getAllTransactions(), isEmpty);
        expect(await db.piggyBankDao.getAllEntries(), isEmpty);

        final afterUndoOverview = await piggyBankService.getOverview();
        for (final j in afterUndoOverview.jars) {
          expect(j.balanceMinor, equals(0));
        }
      },
    );

    test(
      'cross-source dedup prevents double-depositing 小荷包-自动攒 when importing BOTH Alipay CSV and Chengdu Bank CSV/PDF',
      () async {
        // 1. Import Alipay CSV first (contains 2026-12-23 ¥2.00 and 2026-12-24 ¥5.00 小荷包-自动攒).
        final alipayPreview = await importService.parseFile(
          bytes: _alipayRealPiggyCsvBytes(),
          filename: 'alipay_202612.csv',
          defaultCurrency: 'CNY',
        );
        await importService.commitImport(
          preview: alipayPreview,
          selectedRowIds: alipayPreview.rows
              .where((r) => r.defaultSelected)
              .map((r) => r.rowId)
              .toSet(),
          baseCurrency: 'CNY',
        );

        // 2. Now import Chengdu Bank CSV containing:
        //    - 2026-12-23 -2.00 支付宝-支付宝小荷包-自动攒 -> MUST be flagged probableCrossSource duplicate!
        //    - 2026-12-24 -5.00 支付宝-支付宝小荷包-自动攒 -> MUST be flagged probableCrossSource duplicate!
        //    - 2026-12-26 -3.00 支付宝-支付宝小荷包-自动攒 -> NEW ready deposit!
        //    - 2026-12-26 -12.50 成都天府通乘车 -> NEW ready ledger expense!
        final bankPreview = await importService.parseFile(
          bytes: _chengduBankCsvBytes(),
          filename: 'cdbank_202612.csv',
          defaultCurrency: 'CNY',
        );

        expect(bankPreview.rows, hasLength(4));
        expect(bankPreview.rows[0].piggyBankKind, equals(PiggyBankImportKind.deposit));
        expect(bankPreview.rows[0].status, equals(BillRowStatus.duplicate));
        expect(bankPreview.rows[0].duplicateKind, equals(BillDuplicateKind.probableCrossSource));

        expect(bankPreview.rows[1].piggyBankKind, equals(PiggyBankImportKind.deposit));
        expect(bankPreview.rows[1].status, equals(BillRowStatus.duplicate));
        expect(bankPreview.rows[1].duplicateKind, equals(BillDuplicateKind.probableCrossSource));

        expect(bankPreview.rows[2].piggyBankKind, equals(PiggyBankImportKind.deposit));
        expect(bankPreview.rows[2].piggyBankJarName, equals('支付宝小荷包'));
        expect(bankPreview.rows[2].status, equals(BillRowStatus.ready));

        expect(bankPreview.rows[3].piggyBankKind, isNull);
        expect(bankPreview.rows[3].status, equals(BillRowStatus.ready));

        final bankResult = await importService.commitImport(
          preview: bankPreview,
          selectedRowIds: bankPreview.rows
              .where((r) => r.defaultSelected)
              .map((r) => r.rowId)
              .toSet(),
          baseCurrency: 'CNY',
        );

        // Only 1 new ledger expense (¥12.50) and 1 new piggy deposit (¥3.00)!
        expect(bankResult.insertedTransactions, hasLength(1));
        expect(bankResult.piggyBankCount, equals(1));

        // Total saved across all jars: 攒钱去旅行(550) + 私房钱(7274) + 支付宝小荷包(300) = 8124 (NO double-deposit of 200+500!)
        final overview = await piggyBankService.getOverview();
        expect(
          overview.totalSavedIn('CNY'),
          equals(Money(amountMinor: 8124, currencyCode: 'CNY')),
        );
      },
    );

    test(
      'cross-source dedup also works in reverse order (Chengdu Bank PDF first, then Alipay CSV)',
      () async {
        const pdfText = '''
成都银行交易明细
Transaction Statement of Bank of Chengdu
交易日期 / Transaction Date | 渠道 / Transaction Channel | 交易类型 / Transaction Type | 交易金额 / Transaction Amount | 余额 / Account Balance | 对方账号 / Counterparty Account | 对方名称 / Counterparty Account Name | 摘要 / Business Summary
20261223 | 网联前置 | 支付宝支付 | -2.00 | 2.09 | 2088000000000001 | 测试用户 | 支付宝-支付宝小荷包-自动攒
20261224 | 网联前置 | 支付宝支付 | -5.00 | 7.09 | 2088000000000001 | 测试用户 | 支付宝-支付宝小荷包-自动攒
''';
        final pdfService = BillImportServiceImpl(
          db: db,
          exchangeRateRepository: exchangeRates,
          subscriptionRepository: subscriptions,
          pdfBillTextExtractor: const _FakePdfExtractor([
            PdfBillPage(pageNumber: 1, rawText: pdfText),
          ]),
          clockUtc: () => fixedNowUtc,
        );

        final pdfPreview = await pdfService.parseFile(
          bytes: Uint8List.fromList(utf8.encode('%PDF-1.7\n')),
          filename: 'cdbank.pdf',
          defaultCurrency: 'CNY',
        );
        expect(pdfPreview.readyCount, equals(2));
        expect(pdfPreview.rows[0].piggyBankKind, equals(PiggyBankImportKind.deposit));
        expect(pdfPreview.rows[1].piggyBankKind, equals(PiggyBankImportKind.deposit));

        final pdfCommit = await pdfService.commitImport(
          preview: pdfPreview,
          selectedRowIds: pdfPreview.rows.map((r) => r.rowId).toSet(),
          baseCurrency: 'CNY',
        );
        expect(pdfCommit.insertedTransactions, isEmpty);
        expect(pdfCommit.piggyBankCount, equals(2));

        // Now import Alipay CSV -> 2026-12-23 ¥2.00 and 2026-12-24 ¥5.00 MUST be flagged cross-source duplicates!
        final alipayPreview = await pdfService.parseFile(
          bytes: _alipayRealPiggyCsvBytes(),
          filename: 'alipay_202612.csv',
          defaultCurrency: 'CNY',
        );
        expect(alipayPreview.rows[0].status, equals(BillRowStatus.duplicate));
        expect(alipayPreview.rows[0].duplicateKind, equals(BillDuplicateKind.probableCrossSource));
        expect(alipayPreview.rows[2].status, equals(BillRowStatus.duplicate));
        expect(alipayPreview.rows[2].duplicateKind, equals(BillDuplicateKind.probableCrossSource));
        // Other rows (¥100.00 deposit to 私房钱, ¥1.50 withdraw, ¥27.26 spendFromJar, ¥18.00 Luckin) remain ready!
        expect(alipayPreview.rows[1].status, equals(BillRowStatus.ready));
        expect(alipayPreview.rows[3].status, equals(BillRowStatus.ready));
        expect(alipayPreview.rows[4].status, equals(BillRowStatus.ready));
        expect(alipayPreview.rows[5].status, equals(BillRowStatus.ready));
      },
    );
  });
}
