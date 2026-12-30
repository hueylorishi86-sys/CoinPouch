import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:leakguard/core/domain/domain.dart';
import 'package:leakguard/core/money/money.dart';
import 'package:leakguard/features/bill_import/domain/bank_statement_parser.dart';
import 'package:leakguard/features/bill_import/domain/bill_import_models.dart';
import 'package:leakguard/features/bill_import/domain/bill_parser_registry.dart';
import 'package:leakguard/features/bill_import/domain/csv_table_reader.dart';

import '../fixtures/bill_test_fixtures.dart';

void main() {
  const csvReader = CsvTableReader();
  const bankParser = BankStatementParser();
  const registry = BillParserRegistry();

  group('IMP-11: CMB (debit & credit card) and ICBC (GBK split columns + multi-currency)', () {
    test('parses CMB debit card signed single column and skips credit card repayment', () {
      final table = csvReader.readBytes(
        BillTestFixtures.cmbDebitCsvBytes(),
        filename: 'cmb_debit.csv',
      );

      expect(bankParser.detectConfidence(table), greaterThanOrEqualTo(80));
      final output = bankParser.parse(table, defaultCurrency: 'CNY');

      expect(output.detectedSource, BillSource.cmb);
      expect(output.rows.length, 3);

      // Expense -38.00
      expect(output.rows[0].status, BillRowStatus.ready);
      expect(output.rows[0].type, LedgerTransactionType.expense);
      expect(output.rows[0].amount, Money(amountMinor: 3800, currencyCode: 'CNY'));
      expect(output.rows[0].account, PaymentAccount.bankCard);
      expect(output.rows[0].occurredAtUtc, DateTime.utc(2026, 12, 4));
      expect(output.rows[0].externalTxId, 'CMB202612040001');

      // Income +25000.00 salary
      expect(output.rows[1].status, BillRowStatus.ready);
      expect(output.rows[1].type, LedgerTransactionType.income);
      expect(output.rows[1].category, LedgerCategory.salary);
      expect(output.rows[1].amount, Money(amountMinor: 2500000, currencyCode: 'CNY'));

      // Internal repayment -> skipped
      expect(output.rows[2].status, BillRowStatus.skipped);
      expect(output.rows[2].skipReason, BillSkipReason.internalTransferOrRepayment);
      expect(output.rows[2].defaultSelected, isFalse);
    });

    test('parses CMB credit card with inverted sign (positive = expense, negative = income/repayment)', () {
      final table = csvReader.readBytes(
        BillTestFixtures.cmbCreditCardCsvBytes(),
        filename: 'cmb_credit_card.csv',
      );

      final output = bankParser.parse(table, defaultCurrency: 'CNY');

      expect(output.detectedSource, BillSource.cmb);
      expect(output.rows.length, 4);

      // Starbucks +42.50 -> expense on creditCard
      expect(output.rows[0].status, BillRowStatus.ready);
      expect(output.rows[0].type, LedgerTransactionType.expense);
      expect(output.rows[0].category, LedgerCategory.food);
      expect(output.rows[0].amount, Money(amountMinor: 4250, currencyCode: 'CNY'));
      expect(output.rows[0].account, PaymentAccount.creditCard);
      expect(output.rows[0].occurredAtUtc, DateTime.utc(2026, 12, 6));
      expect(output.rows[0].warnings, contains(BillRowWarning.inferredCreditCardSign));

      // Netflix +108.00 -> subscription expense
      expect(output.rows[1].status, BillRowStatus.ready);
      expect(output.rows[1].type, LedgerTransactionType.expense);
      expect(output.rows[1].category, LedgerCategory.subscription);
      expect(output.rows[1].amount, Money(amountMinor: 10800, currencyCode: 'CNY'));

      // Auto repayment -500.00 -> skipped internalTransferOrRepayment
      expect(output.rows[2].status, BillRowStatus.skipped);
      expect(output.rows[2].skipReason, BillSkipReason.internalTransferOrRepayment);

      // Ticket refund -320.00 -> income (or refund)
      expect(output.rows[3].type, LedgerTransactionType.income);
      expect(output.rows[3].amount, Money(amountMinor: 32000, currencyCode: 'CNY'));
    });

    test('parses ICBC GBK split debit/credit columns, YYYYMMDD dates, multi-currency USD & CNY, and skips footer total', () {
      final table = csvReader.readBytes(
        BillTestFixtures.icbcMultiCurrencyGbkCsvBytes(),
        filename: 'icbc_statement.csv',
      );

      expect(table.encoding, BillTextEncoding.gbk);
      final output = bankParser.parse(table, defaultCurrency: 'CNY');

      expect(output.detectedSource, BillSource.icbc);
      expect(output.rows.length, 3);

      // Row 0: USD 19.99 Apple Services
      expect(output.rows[0].type, LedgerTransactionType.expense);
      expect(output.rows[0].amount, Money(amountMinor: 1999, currencyCode: 'USD'));
      expect(output.rows[0].occurredAtUtc, DateTime.utc(2026, 12, 1));
      expect(output.rows[0].category, LedgerCategory.subscription);

      // Row 1: CNY 350.00 Sinopec
      expect(output.rows[1].type, LedgerTransactionType.expense);
      expect(output.rows[1].amount, Money(amountMinor: 35000, currencyCode: 'CNY'));
      expect(output.rows[1].category, LedgerCategory.transport);

      // Row 2: CNY 1200.50 reimbursement income
      expect(output.rows[2].type, LedgerTransactionType.income);
      expect(output.rows[2].amount, Money(amountMinor: 120050, currencyCode: 'CNY'));
      expect(output.rows[2].category, LedgerCategory.reimbursementIn);
    });
  });

  group('IMP-12: CCB, ABC, BOC, BoCom & generic English bank CSVs', () {
    test('parses CCB split 支取金额/存入金额', () {
      final table = csvReader.readBytes(
        BillTestFixtures.ccbCsvBytes(),
        filename: 'ccb.csv',
      );
      final output = bankParser.parse(table, defaultCurrency: 'CNY');

      expect(output.detectedSource, BillSource.ccb);
      expect(output.rows.length, 2);
      expect(output.rows[0].type, LedgerTransactionType.expense);
      expect(output.rows[0].amount, Money(amountMinor: 8990, currencyCode: 'CNY'));
      expect(output.rows[0].category, LedgerCategory.shopping);
      expect(output.rows[1].type, LedgerTransactionType.income);
      expect(output.rows[1].amount, Money(amountMinor: 50000, currencyCode: 'CNY'));
      expect(output.rows[1].category, LedgerCategory.sideIncome);
    });

    test('parses ABC signed single column', () {
      final table = csvReader.readBytes(
        BillTestFixtures.abcCsvBytes(),
        filename: 'abc.csv',
      );
      final output = bankParser.parse(table, defaultCurrency: 'CNY');

      expect(output.detectedSource, BillSource.abc);
      expect(output.rows.length, 2);
      expect(output.rows[0].type, LedgerTransactionType.expense);
      expect(output.rows[0].amount, Money(amountMinor: 12800, currencyCode: 'CNY'));
      expect(output.rows[0].category, LedgerCategory.utilities);
      expect(output.rows[1].type, LedgerTransactionType.income);
      expect(output.rows[1].amount, Money(amountMinor: 680000, currencyCode: 'CNY'));
      expect(output.rows[1].category, LedgerCategory.salary);
    });

    test('parses BOC multi-currency HKD & 0-minor-unit JPY', () {
      final table = csvReader.readBytes(
        BillTestFixtures.bocCsvBytes(),
        filename: 'boc.csv',
      );
      final output = bankParser.parse(table, defaultCurrency: 'CNY');

      expect(output.detectedSource, BillSource.boc);
      expect(output.rows.length, 2);
      expect(output.rows[0].amount, Money(amountMinor: 25000, currencyCode: 'HKD'));
      expect(output.rows[0].occurredAtUtc, DateTime.utc(2026, 12, 9));
      expect(output.rows[1].amount, Money(amountMinor: 3500, currencyCode: 'JPY'));
      expect(output.rows[1].occurredAtUtc, DateTime.utc(2026, 12, 11));
    });

    test('parses BoCom direction flag (借/贷) and YYYY年M月D日 Chinese dates', () {
      final table = csvReader.readBytes(
        BillTestFixtures.bocomCsvBytes(),
        filename: 'bocom.csv',
      );
      final output = bankParser.parse(table, defaultCurrency: 'CNY');

      expect(output.detectedSource, BillSource.bocom);
      expect(output.rows.length, 2);
      expect(output.rows[0].type, LedgerTransactionType.expense);
      expect(output.rows[0].amount, Money(amountMinor: 6500, currencyCode: 'CNY'));
      expect(output.rows[0].occurredAtUtc, DateTime.utc(2026, 12, 8));
      expect(output.rows[0].category, LedgerCategory.transport);
      expect(output.rows[1].type, LedgerTransactionType.income);
      expect(output.rows[1].amount, Money(amountMinor: 150000, currencyCode: 'CNY'));
      expect(output.rows[1].occurredAtUtc, DateTime.utc(2026, 12, 20));
      expect(output.rows[1].category, LedgerCategory.bonus);
    });

    test('parses English bank CSV (MM/DD/YYYY, Debit/Credit, USD)', () {
      final table = csvReader.readBytes(
        BillTestFixtures.englishBankCsvBytes(),
        filename: 'chase_checking.csv',
      );
      final output = bankParser.parse(table, defaultCurrency: 'CNY');

      expect(output.detectedSource, BillSource.bankGeneric);
      expect(output.rows.length, 3);

      expect(output.rows[0].type, LedgerTransactionType.expense);
      expect(output.rows[0].amount, Money(amountMinor: 675, currencyCode: 'USD'));
      expect(output.rows[0].occurredAtUtc, DateTime.utc(2026, 12, 4));
      expect(output.rows[0].category, LedgerCategory.food);
      expect(output.rows[0].externalTxId, 'REF-1001');

      expect(output.rows[1].type, LedgerTransactionType.income);
      expect(output.rows[1].amount, Money(amountMinor: 450000, currencyCode: 'USD'));
      expect(output.rows[1].occurredAtUtc, DateTime.utc(2026, 12, 15));
      expect(output.rows[1].category, LedgerCategory.salary);

      expect(output.rows[2].type, LedgerTransactionType.expense);
      expect(output.rows[2].amount, Money(amountMinor: 2000, currencyCode: 'USD'));
      expect(output.rows[2].occurredAtUtc, DateTime.utc(2026, 12, 22));
      expect(output.rows[2].category, LedgerCategory.subscription);
    });
  });

  group('IMP-13 (part 1): Registry fallback & manual column mapping', () {
    test('signals requiresManualMapping for unrecognized headers and re-parses cleanly with ManualColumnMapping', () {
      final bytes = BillTestFixtures.unrecognizedCustomCsvBytes();

      final initial = registry.parseBytes(
        bytes: bytes,
        filename: 'custom_bank.csv',
        defaultCurrency: 'CNY',
      );

      expect(initial.requiresManualMapping, isTrue);
      expect(initial.rows, isEmpty);
      expect(initial.rawHeaders, <String>['ColA', 'ColB', 'ColC', 'ColD']);
      expect(initial.sampleRows.length, 2);

      const mapping = ManualColumnMapping(
        headerRowIndex: 0,
        dateColumnIndex: 0,
        merchantColumnIndex: 1,
        singleAmountColumnIndex: 2,
        currencyColumnIndex: 3,
        signConvention: BankAmountSignConvention.negativeIsExpense,
        defaultCurrency: 'CNY',
        defaultAccount: PaymentAccount.bankCard,
      );

      final reparsed = registry.parseBytesWithManualMapping(
        bytes: bytes,
        filename: 'custom_bank.csv',
        mapping: mapping,
      );

      expect(reparsed.requiresManualMapping, isFalse);
      expect(reparsed.appliedManualMapping, mapping);
      expect(reparsed.rows.length, 2);

      expect(reparsed.rows[0].type, LedgerTransactionType.expense);
      expect(reparsed.rows[0].amount, Money(amountMinor: 2450, currencyCode: 'CNY'));
      expect(reparsed.rows[0].occurredAtUtc, DateTime.utc(2026, 12, 1));
      expect(reparsed.rows[0].merchant, 'Coffee Shop');

      expect(reparsed.rows[1].type, LedgerTransactionType.income);
      expect(reparsed.rows[1].amount, Money(amountMinor: 80000, currencyCode: 'CNY'));
      expect(reparsed.rows[1].occurredAtUtc, DateTime.utc(2026, 12, 2));
      expect(reparsed.rows[1].category, LedgerCategory.bonus);
    });

    test('produces distinct same-day ordinal SHA-256 fingerprints for two identical coffees on the same day', () {
      final csv = csvReader.readText(
        'Transaction Date,Description,Debit,Credit,Currency\n'
        '2026-12-10,Luckin Coffee,15.00,,CNY\n'
        '2026-12-10,Luckin Coffee,15.00,,CNY\n',
        filename: 'two_coffees.csv',
      );

      final firstRun = bankParser.parse(csv, defaultCurrency: 'CNY');
      final secondRun = bankParser.parse(csv, defaultCurrency: 'CNY');

      expect(firstRun.rows.length, 2);
      expect(firstRun.rows[0].fingerprint.length, 64);
      expect(firstRun.rows[1].fingerprint.length, 64);
      expect(firstRun.rows[0].fingerprint, isNot(firstRun.rows[1].fingerprint));
      // Deterministic across repeated imports of the same file
      expect(firstRun.rows[0].fingerprint, secondRun.rows[0].fingerprint);
      expect(firstRun.rows[1].fingerprint, secondRun.rows[1].fingerprint);
    });

    test('disambiguates DD/MM/YYYY dates, parses accounting parentheses, and flags fallback currency', () {
      final table = csvReader.readText(
        'Date,Merchant,Amount,Currency\n'
        '25/12/2026,European Cafe,(45.00),EUR\n'
        '05/12/2026,Unknown Currency Vendor,-10.00,XYZ\n'
        'invalid-date,Bad Row,0.00,EUR\n',
        filename: 'eu_bank.csv',
      );

      final output = bankParser.parse(table, defaultCurrency: 'EUR');

      expect(output.rows.length, 3);

      // DD/MM/YYYY disambiguated across the whole column + accounting parentheses
      expect(output.rows[0].occurredAtUtc, DateTime.utc(2026, 12, 25));
      expect(output.rows[0].type, LedgerTransactionType.expense);
      expect(output.rows[0].amount, Money(amountMinor: 4500, currencyCode: 'EUR'));

      expect(output.rows[1].occurredAtUtc, DateTime.utc(2026, 12, 5));
      expect(output.rows[1].amount, Money(amountMinor: 1000, currencyCode: 'EUR'));
      expect(output.rows[1].warnings, contains(BillRowWarning.fallbackCurrencyUsed));

      // Invalid date / zero amount row is skipped and non-selectable
      expect(output.rows[2].status, BillRowStatus.skipped);
      expect(output.rows[2].skipReason, BillSkipReason.invalidAmountOrDate);
      expect(output.rows[2].isSelectable, isFalse);
      expect(output.rows[2].defaultSelected, isFalse);
    });

    test('end-to-end BillParserRegistry.parseBytes routes WeChat XLSX, Alipay GBK CSV, and Bank CSV accurately', () {
      final wechatOut = registry.parseBytes(
        bytes: BillTestFixtures.wechatXlsxBytes(),
        filename: 'wechat.xlsx',
        defaultCurrency: 'CNY',
      );
      expect(wechatOut.detectedSource, BillSource.wechat);
      expect(wechatOut.rows.length, 3);

      final alipayOut = registry.parseBytes(
        bytes: BillTestFixtures.alipayGbkCsvBytes(),
        filename: 'alipay.csv',
        defaultCurrency: 'CNY',
      );
      expect(alipayOut.detectedSource, BillSource.alipay);
      expect(alipayOut.rows.length, 7);

      final icbcOut = registry.parseBytes(
        bytes: BillTestFixtures.icbcMultiCurrencyGbkCsvBytes(),
        filename: 'icbc.csv',
        defaultCurrency: 'CNY',
      );
      expect(icbcOut.detectedSource, BillSource.icbc);
      expect(icbcOut.rows.length, 3);
    });
  });

  group('Regression: Chengdu Bank XLSX statement (摘要 vs 交易渠道)', () {
    Uint8List buildChengduBankXlsxBytes() {
      final excel = Excel.createExcel();
      final sheetName = excel.getDefaultSheet() ?? 'Sheet1';
      final sheet = excel[sheetName];

      void writeRow(int rowIndex, List<CellValue?> values) {
        for (var c = 0; c < values.length; c++) {
          final v = values[c];
          if (v != null) {
            sheet.updateCell(
              CellIndex.indexByColumnRow(columnIndex: c, rowIndex: rowIndex),
              v,
            );
          }
        }
      }

      // Row 1 (index 0): Title
      writeRow(0, [TextCellValue('成都银行交易明细')]);
      // Row 2 (index 1): Query range metadata
      writeRow(1, [
        TextCellValue('查询开始日期'),
        TextCellValue('20260930'),
        TextCellValue('查询终止日期'),
        TextCellValue('20261229'),
      ]);
      // Row 3 (index 2): Account metadata
      writeRow(2, [
        TextCellValue('户名'),
        TextCellValue('测试用户'),
        TextCellValue('开户行'),
        TextCellValue('示例支行'),
        TextCellValue('账户类型'),
        TextCellValue('对私活期存款(本币)'),
      ]);
      // Row 4 (index 3): Headers
      writeRow(3, [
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

      // Sample rows from real Chengdu Bank statement
      final dataRows = <List<CellValue?>>[
        [
          TextCellValue('20261225'),
          TextCellValue('内部业务'),
          TextCellValue('费用支取'),
          null,
          TextCellValue('2.00'),
          TextCellValue('0.09'),
          null,
          null,
          TextCellValue('收取2026年12月短信通费用'),
        ],
        [
          TextCellValue('20261222'),
          TextCellValue('网联前置'),
          TextCellValue('财付通支付'),
          null,
          TextCellValue('2.50'),
          TextCellValue('9.09'),
          TextCellValue('1000000001'),
          TextCellValue('氢马儿'),
          TextCellValue('3-氢马儿'),
        ],
        [
          TextCellValue('20261222'),
          TextCellValue('网联前置'),
          TextCellValue('抖音支付'),
          null,
          TextCellValue('5.94'),
          TextCellValue('11.59'),
          TextCellValue('6000000000000001'),
          TextCellValue('成都天府通数字科技有限公司'),
          TextCellValue('成都天府通-成都天府通'),
        ],
        [
          TextCellValue('20261218'),
          TextCellValue('网联前置'),
          TextCellValue('支付宝支付'),
          null,
          TextCellValue('19.92'),
          TextCellValue('18.70'),
          TextCellValue('2088000000000002'),
          TextCellValue('泰贸商行'),
          TextCellValue('支付宝外部商户-泰贸商行'),
        ],
        [
          TextCellValue('20261216'),
          TextCellValue('网联前置'),
          TextCellValue('滴滴支付'),
          null,
          TextCellValue('11.30'),
          TextCellValue('201.02'),
          TextCellValue('1000006256'),
          TextCellValue('滴滴出行科技有限公司'),
          TextCellValue('滴滴出行快车-滴滴出行快车'),
        ],
        [
          TextCellValue('20261103'),
          TextCellValue('网联前置'),
          TextCellValue('财付通支付'),
          null,
          TextCellValue('30.00'),
          TextCellValue('39.45'),
          TextCellValue('1000000002'),
          TextCellValue('QQ音乐会员'),
          TextCellValue('3-QQ音乐会员'),
        ],
        [
          TextCellValue('20261220'),
          TextCellValue('网联前置'),
          TextCellValue('支付机构转入'),
          TextCellValue('110.45'),
          null,
          TextCellValue('244.24'),
          TextCellValue('11000000001'),
          TextCellValue('测试用户'),
          TextCellValue('财付通-微信零钱提现'),
        ],
        [
          TextCellValue('20261221'),
          TextCellValue('内部业务'),
          TextCellValue('利息收入'),
          TextCellValue('0.01'),
          null,
          TextCellValue('44.95'),
          null,
          null,
          TextCellValue('利息收入'),
        ],
      ];

      for (var i = 0; i < dataRows.length; i++) {
        writeRow(4 + i, dataRows[i]);
      }

      return Uint8List.fromList(excel.encode()!);
    }

    test('uses 摘要 as primary merchant (NEVER 交易渠道) and parses dates, split amounts, and categories', () {
      final bytes = buildChengduBankXlsxBytes();
      final output = registry.parseBytes(
        bytes: bytes,
        filename: 'chengdu_bank.xlsx',
        defaultCurrency: 'CNY',
      );

      expect(output.requiresManualMapping, isFalse);
      expect(output.headerRowIndex, 3);
      expect(output.rows.length, 8);

      // Verify NO row ever uses 交易渠道 ('网联前置' / '内部业务') as merchant
      for (final row in output.rows) {
        expect(row.merchant, isNot(contains('网联前置')));
        expect(row.merchant, isNot(contains('内部业务')));
      }

      // Row 0: 20261225 | 支出 2.00 | 摘要: 收取2026年12月短信通费用
      expect(output.rows[0].occurredAtUtc, DateTime.utc(2026, 12, 25));
      expect(output.rows[0].type, LedgerTransactionType.expense);
      expect(output.rows[0].amount, Money(amountMinor: 200, currencyCode: 'CNY'));
      expect(output.rows[0].merchant, '收取2026年12月短信通费用');
      expect(output.rows[0].status, BillRowStatus.ready);

      // Row 1: 20261222 | 支出 2.50 | 摘要: 3-氢马儿
      expect(output.rows[1].occurredAtUtc, DateTime.utc(2026, 12, 22));
      expect(output.rows[1].type, LedgerTransactionType.expense);
      expect(output.rows[1].amount, Money(amountMinor: 250, currencyCode: 'CNY'));
      expect(output.rows[1].merchant, '3-氢马儿');

      // Row 2: 20261222 | 支出 5.94 | 摘要: 成都天府通-成都天府通 -> transport
      expect(output.rows[2].occurredAtUtc, DateTime.utc(2026, 12, 22));
      expect(output.rows[2].type, LedgerTransactionType.expense);
      expect(output.rows[2].amount, Money(amountMinor: 594, currencyCode: 'CNY'));
      expect(output.rows[2].merchant, '成都天府通-成都天府通');
      expect(output.rows[2].category, LedgerCategory.transport);

      // Row 3: 20261218 | 支出 19.92 | 摘要: 支付宝外部商户-泰贸商行
      expect(output.rows[3].occurredAtUtc, DateTime.utc(2026, 12, 18));
      expect(output.rows[3].type, LedgerTransactionType.expense);
      expect(output.rows[3].amount, Money(amountMinor: 1992, currencyCode: 'CNY'));
      expect(output.rows[3].merchant, '支付宝外部商户-泰贸商行');

      // Row 4: 20261216 | 支出 11.30 | 摘要: 滴滴出行快车-滴滴出行快车 -> transport
      expect(output.rows[4].occurredAtUtc, DateTime.utc(2026, 12, 16));
      expect(output.rows[4].type, LedgerTransactionType.expense);
      expect(output.rows[4].amount, Money(amountMinor: 1130, currencyCode: 'CNY'));
      expect(output.rows[4].merchant, '滴滴出行快车-滴滴出行快车');
      expect(output.rows[4].category, LedgerCategory.transport);

      // Row 5: 20261103 | 支出 30.00 | 摘要: 3-QQ音乐会员 -> subscription
      expect(output.rows[5].occurredAtUtc, DateTime.utc(2026, 11, 3));
      expect(output.rows[5].type, LedgerTransactionType.expense);
      expect(output.rows[5].amount, Money(amountMinor: 3000, currencyCode: 'CNY'));
      expect(output.rows[5].merchant, '3-QQ音乐会员');
      expect(output.rows[5].category, LedgerCategory.subscription);

      // Row 6: 20261220 | 收入 110.45 | 摘要: 财付通-微信零钱提现 (internal transfer)
      expect(output.rows[6].occurredAtUtc, DateTime.utc(2026, 12, 20));
      expect(output.rows[6].type, LedgerTransactionType.income);
      expect(output.rows[6].amount, Money(amountMinor: 11045, currencyCode: 'CNY'));
      expect(output.rows[6].merchant, '财付通-微信零钱提现');
      expect(output.rows[6].status, BillRowStatus.skipped);
      expect(output.rows[6].skipReason, BillSkipReason.internalTransferOrRepayment);

      // Row 7: 20261221 | 收入 0.01 | 摘要: 利息收入 -> investment
      expect(output.rows[7].occurredAtUtc, DateTime.utc(2026, 12, 21));
      expect(output.rows[7].type, LedgerTransactionType.income);
      expect(output.rows[7].amount, Money(amountMinor: 1, currencyCode: 'CNY'));
      expect(output.rows[7].merchant, '利息收入');
      expect(output.rows[7].category, LedgerCategory.investment);
      expect(output.rows[7].status, BillRowStatus.ready);
    });

    test('falls back to 对方账号名称 / 交易类型 when 摘要 is blank, never 交易渠道', () {
      final table = csvReader.readText(
        '交易日期,交易渠道,交易类型,收入,支出,余额,对方账号,对方账号名称,摘要\n'
        '20261222,网联前置,财付通支付,,15.00,100.00,1000000001,瑞幸咖啡,\n'
        '20261223,内部业务,年费扣收,,10.00,90.00,,,\n',
        filename: 'chengdu_fallback.csv',
      );

      final output = bankParser.parse(table, defaultCurrency: 'CNY');
      expect(output.rows.length, 2);
      expect(output.rows[0].merchant, '瑞幸咖啡');
      expect(output.rows[0].category, LedgerCategory.food);
      expect(output.rows[1].merchant, '年费扣收');
    });
  });
}
