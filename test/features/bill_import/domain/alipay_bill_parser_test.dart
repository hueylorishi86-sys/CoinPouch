import 'package:flutter_test/flutter_test.dart';

import 'package:leakguard/core/domain/domain.dart';
import 'package:leakguard/core/money/money.dart';
import 'package:leakguard/features/bill_import/domain/alipay_bill_parser.dart';
import 'package:leakguard/features/bill_import/domain/bill_import_models.dart';
import 'package:leakguard/features/bill_import/domain/bill_parser_registry.dart';
import 'package:leakguard/features/bill_import/domain/csv_table_reader.dart';
import 'package:leakguard/features/bill_import/domain/xlsx_table_reader.dart';

import '../fixtures/bill_test_fixtures.dart';

void main() {
  const csvReader = CsvTableReader();
  const xlsxReader = XlsxTableReader();
  const parser = AlipayBillParser();
  const registry = BillParserRegistry();

  group('IMP-08: Alipay GBK CSV parsing (24-line preamble & 28-digit order IDs)', () {
    test('auto-decodes GBK, trims trailing tab/spaces on order IDs, maps native categories & accounts', () {
      final table = csvReader.readBytes(
        BillTestFixtures.alipayGbkCsvBytes(),
        filename: 'alipay_record_20261231.csv',
      );

      expect(table.encoding, BillTextEncoding.gbk);
      expect(parser.detectConfidence(table), 100);
      expect(registry.selectBestParser(table), isA<AlipayBillParser>());

      final output = parser.parse(table, defaultCurrency: 'CNY');

      expect(output.detectedSource, BillSource.alipay);
      expect(output.requiresManualMapping, isFalse);
      expect(output.rows.length, 7);

      // Row 0: Haidilao 餐饮美食 ¥268.50 via 余额宝
      final dinner = output.rows[0];
      expect(dinner.status, BillRowStatus.ready);
      expect(dinner.type, LedgerTransactionType.expense);
      expect(dinner.category, LedgerCategory.food);
      expect(dinner.rawCategory, '餐饮美食');
      expect(dinner.amount, Money(amountMinor: 26850, currencyCode: 'CNY'));
      expect(dinner.account, PaymentAccount.alipay);
      expect(dinner.occurredAtUtc, DateTime.utc(2026, 12, 2));
      expect(dinner.merchant, '海底捞火锅');
      expect(dinner.externalTxId, '2026120222001488881234567890');
      expect(dinner.externalTxId!.length, 28);

      // Row 1: Shanghai Metro 交通出行 ¥5.00 via 花呗
      final metro = output.rows[1];
      expect(metro.status, BillRowStatus.ready);
      expect(metro.category, LedgerCategory.transport);
      expect(metro.amount, Money(amountMinor: 500, currencyCode: 'CNY'));
      expect(metro.account, PaymentAccount.alipay);
      expect(metro.externalTxId, '2026120322001488881234567891');

      // Row 2: Salary income ¥8000.00 via CMB debit card
      final salary = output.rows[2];
      expect(salary.status, BillRowStatus.ready);
      expect(salary.type, LedgerTransactionType.income);
      expect(salary.category, LedgerCategory.salary);
      expect(salary.amount, Money(amountMinor: 800000, currencyCode: 'CNY'));
      expect(salary.account, PaymentAccount.bankCard);
      expect(salary.externalTxId, '2026120522001488881234567892');
    });
  });

  group('IMP-09: Alipay XLSX & legacy web CSV with footer and partial refund column', () {
    test('parses Alipay XLSX workbook cleanly', () {
      final table = xlsxReader.readBytes(
        BillTestFixtures.alipayXlsxBytes(),
        filename: 'alipay_202612.xlsx',
      );

      expect(table.encoding, BillTextEncoding.xlsxBinary);
      expect(parser.detectConfidence(table), 100);

      final output = parser.parse(table, defaultCurrency: 'CNY');

      expect(output.detectedSource, BillSource.alipay);
      expect(output.rows.length, 1);
      final hospital = output.rows.single;
      expect(hospital.status, BillRowStatus.ready);
      expect(hospital.category, LedgerCategory.health);
      expect(hospital.amount, Money(amountMinor: 4550, currencyCode: 'CNY'));
      expect(hospital.occurredAtUtc, DateTime.utc(2026, 12, 15));
      expect(hospital.externalTxId, '2026121522001488881234567899');
    });

    test('parses legacy web CSV, skips footer summary lines, and deducts 成功退款（元） in exact cents', () {
      final table = csvReader.readBytes(
        BillTestFixtures.alipayLegacyWebGbkCsvBytes(),
        filename: 'alipay_legacy.csv',
      );

      expect(table.encoding, BillTextEncoding.gbk);
      expect(parser.detectConfidence(table), greaterThanOrEqualTo(90));

      final output = parser.parse(table, defaultCurrency: 'CNY');

      expect(output.detectedSource, BillSource.alipay);
      expect(output.rows.length, 2);

      // Row 0: ¥120.00 - ¥20.50 refund = ¥99.50 (9950 minor)
      final partial = output.rows[0];
      expect(partial.status, BillRowStatus.ready);
      expect(partial.amount, Money(amountMinor: 9950, currencyCode: 'CNY'));
      expect(partial.warnings, contains(BillRowWarning.partialRefundAdjusted));
      expect(partial.externalTxId, '2026121022001488880000000001');

      // Row 1: ¥18.00 Luckin Coffee
      final coffee = output.rows[1];
      expect(coffee.status, BillRowStatus.ready);
      expect(coffee.amount, Money(amountMinor: 1800, currencyCode: 'CNY'));
      expect(coffee.category, LedgerCategory.food);
    });
  });

  group('IMP-10: Alipay auto-skip rules (不计收支, 交易关闭, 退款成功, 退款分类)', () {
    test('marks neutral, closed, and refund rows skipped & unchecked by default', () {
      final table = csvReader.readBytes(
        BillTestFixtures.alipayGbkCsvBytes(),
        filename: 'alipay.csv',
      );
      final output = parser.parse(table, defaultCurrency: 'CNY');

      // Row 3: 余额宝转入 不计收支 -> neutralTransfer
      final yeb = output.rows[3];
      expect(yeb.status, BillRowStatus.skipped);
      expect(yeb.skipReason, BillSkipReason.neutralTransfer);
      expect(yeb.defaultSelected, isFalse);

      // Row 4: 交易关闭 -> refundedOrClosed
      final closed = output.rows[4];
      expect(closed.status, BillRowStatus.skipped);
      expect(closed.skipReason, BillSkipReason.refundedOrClosed);
      expect(closed.account, PaymentAccount.creditCard);
      expect(closed.defaultSelected, isFalse);

      // Row 5: 交易分类 == '退款' && 交易状态 == '退款成功' -> refundRow, '&' cleaned
      final refund = output.rows[5];
      expect(refund.status, BillRowStatus.skipped);
      expect(refund.skipReason, BillSkipReason.refundRow);
      expect(refund.rawPaymentMethod, '');
      expect(refund.defaultSelected, isFalse);

      // Row 6: 花呗主动还款 不计收支 -> neutralTransfer
      final huabeiRepay = output.rows[6];
      expect(huabeiRepay.status, BillRowStatus.skipped);
      expect(huabeiRepay.skipReason, BillSkipReason.neutralTransfer);
      expect(huabeiRepay.defaultSelected, isFalse);
    });
  });
}
