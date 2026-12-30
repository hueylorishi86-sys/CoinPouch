import 'package:flutter_test/flutter_test.dart';

import 'package:leakguard/core/domain/domain.dart';
import 'package:leakguard/core/money/money.dart';
import 'package:leakguard/features/bill_import/domain/bill_import_models.dart';
import 'package:leakguard/features/bill_import/domain/bill_parser_registry.dart';
import 'package:leakguard/features/bill_import/domain/csv_table_reader.dart';
import 'package:leakguard/features/bill_import/domain/wechat_bill_parser.dart';
import 'package:leakguard/features/bill_import/domain/xlsx_table_reader.dart';

import '../fixtures/bill_test_fixtures.dart';

void main() {
  const csvReader = CsvTableReader();
  const xlsxReader = XlsxTableReader();
  const parser = WeChatBillParser();
  const registry = BillParserRegistry();

  group('IMP-05: WeChat Pay UTF-8 BOM CSV parsing', () {
    test('skips 17-line preamble, strips currency symbols & trailing tabs, parses exact minor units', () {
      final table = csvReader.readBytes(
        BillTestFixtures.wechatCsvUtf8BomBytes(),
        filename: '微信支付账单(20261201-20261231).csv',
      );

      expect(table.encoding, BillTextEncoding.utf8Bom);
      expect(parser.detectConfidence(table), 100);
      expect(registry.selectBestParser(table), isA<WeChatBillParser>());

      final output = parser.parse(table, defaultCurrency: 'CNY');

      expect(output.detectedSource, BillSource.wechat);
      expect(output.requiresManualMapping, isFalse);
      expect(output.rows.length, 9);

      // Row 0: Luckin Coffee ¥35.80 via 零钱
      final coffee = output.rows[0];
      expect(coffee.status, BillRowStatus.ready);
      expect(coffee.defaultSelected, isTrue);
      expect(coffee.type, LedgerTransactionType.expense);
      expect(coffee.category, LedgerCategory.food);
      expect(coffee.amount, Money(amountMinor: 3580, currencyCode: 'CNY'));
      expect(coffee.account, PaymentAccount.wechat);
      expect(coffee.occurredAtUtc, DateTime.utc(2026, 12, 5));
      expect(coffee.merchant, '瑞幸咖啡');
      expect(coffee.externalTxId, '4200002310202612051111111111');
      expect(coffee.fingerprint.length, 64);

      // Row 1: Apple Store "¥1,280.00" with comma inside quoted product, paid via CMB credit card
      final apple = output.rows[1];
      expect(apple.status, BillRowStatus.ready);
      expect(apple.type, LedgerTransactionType.expense);
      expect(apple.category, LedgerCategory.shopping);
      expect(apple.amount, Money(amountMinor: 128000, currencyCode: 'CNY'));
      expect(apple.account, PaymentAccount.creditCard);
      expect(apple.rawPaymentMethod, '招商银行信用卡(5678)');
      expect(apple.occurredAtUtc, DateTime.utc(2026, 12, 8));
      expect(apple.merchant, '苹果直营店');
      expect(apple.notes, contains('AirPods, Pro 2'));
      expect(apple.notes, contains('生日礼物'));
      expect(apple.externalTxId, '4200002310202612082222222222');

      // Row 2: Red packet income ¥200.00
      final redPacket = output.rows[2];
      expect(redPacket.status, BillRowStatus.ready);
      expect(redPacket.type, LedgerTransactionType.income);
      expect(redPacket.category.isIncome, isTrue);
      expect(redPacket.amount, Money(amountMinor: 20000, currencyCode: 'CNY'));
      expect(redPacket.account, PaymentAccount.wechat);
      expect(redPacket.merchant, '张三');
      expect(redPacket.externalTxId, '4200002310202612103333333333');
    });
  });

  group('IMP-06: WeChat Pay XLSX parsing parity', () {
    test('reads real generated XLSX with 18 preamble rows & DateTimeCellValue identically to CSV', () {
      final table = xlsxReader.readBytes(
        BillTestFixtures.wechatXlsxBytes(),
        filename: '微信支付账单.xlsx',
      );

      expect(table.encoding, BillTextEncoding.xlsxBinary);
      expect(parser.detectConfidence(table), 100);

      final output = parser.parse(table, defaultCurrency: 'CNY');

      expect(output.detectedSource, BillSource.wechat);
      expect(output.rows.length, 3);

      expect(output.rows[0].occurredAtUtc, DateTime.utc(2026, 12, 5));
      expect(output.rows[0].amount, Money(amountMinor: 3580, currencyCode: 'CNY'));
      expect(output.rows[0].externalTxId, '4200002310202612051111111111');
      expect(output.rows[0].account, PaymentAccount.wechat);

      expect(output.rows[1].occurredAtUtc, DateTime.utc(2026, 12, 8));
      expect(output.rows[1].amount, Money(amountMinor: 128000, currencyCode: 'CNY'));
      expect(output.rows[1].account, PaymentAccount.creditCard);

      expect(output.rows[2].occurredAtUtc, DateTime.utc(2026, 12, 10));
      expect(output.rows[2].type, LedgerTransactionType.income);
      expect(output.rows[2].amount, Money(amountMinor: 20000, currencyCode: 'CNY'));
    });
  });

  group('IMP-07: WeChat neutral transfers, full refunds, refund rows & partial refund integer deduction', () {
    test('auto-skips neutral/full-refund/refund rows and deducts partial refund in exact integer cents', () {
      final table = csvReader.readBytes(
        BillTestFixtures.wechatCsvUtf8BomBytes(),
        filename: 'wechat.csv',
      );
      final output = parser.parse(table, defaultCurrency: 'CNY');

      // Row 3: 零钱提现 (收/支 == '/') -> skipped neutralTransfer
      final withdraw = output.rows[3];
      expect(withdraw.status, BillRowStatus.skipped);
      expect(withdraw.skipReason, BillSkipReason.neutralTransfer);
      expect(withdraw.defaultSelected, isFalse);

      // Row 4: 转入零钱通 (收/支 == '中性交易') -> skipped neutralTransfer
      final lingqiantong = output.rows[4];
      expect(lingqiantong.status, BillRowStatus.skipped);
      expect(lingqiantong.skipReason, BillSkipReason.neutralTransfer);
      expect(lingqiantong.defaultSelected, isFalse);

      // Row 5: 已全额退款 -> skipped refundedOrClosed
      final fullRefund = output.rows[5];
      expect(fullRefund.status, BillRowStatus.skipped);
      expect(fullRefund.skipReason, BillSkipReason.refundedOrClosed);
      expect(fullRefund.defaultSelected, isFalse);

      // Row 6: Standalone refund row -> skipped refundRow
      final refundRow = output.rows[6];
      expect(refundRow.status, BillRowStatus.skipped);
      expect(refundRow.skipReason, BillSkipReason.refundRow);
      expect(refundRow.defaultSelected, isFalse);

      // Row 7: Partial refund 已退款(￥12.50) on ¥50.00 -> net 3750 minor units + warning
      final partial = output.rows[7];
      expect(partial.status, BillRowStatus.ready);
      expect(partial.defaultSelected, isTrue);
      expect(partial.amount, Money(amountMinor: 3750, currencyCode: 'CNY'));
      expect(partial.account, PaymentAccount.bankCard);
      expect(partial.warnings, contains(BillRowWarning.partialRefundAdjusted));
      expect(partial.notes, contains('原额'));
      expect(partial.notes, contains('已退'));

      // Row 8: Partial refund string equal to full amount 已退款(¥20.00) on ¥20.00 -> skipped refundedOrClosed
      final zeroNetPartial = output.rows[8];
      expect(zeroNetPartial.status, BillRowStatus.skipped);
      expect(zeroNetPartial.skipReason, BillSkipReason.refundedOrClosed);
      expect(zeroNetPartial.defaultSelected, isFalse);
    });

    test('parses preamble-trimmed WeChat CSV and marks zero-amount or invalid-date rows non-selectable', () {
      final table = csvReader.readText(
        '交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注\n'
        '2026-12-21 10:00:00,商户消费,星巴克,美式,支出,¥30.00,零钱,支付成功,42000099990001\t,M1,/\n'
        'not-a-date,商户消费,异常商户,测试,支出,¥0.00,零钱,支付成功,42000099990002\t,M2,/\n',
        filename: 'wechat_trimmed.csv',
      );

      expect(parser.detectConfidence(table), greaterThanOrEqualTo(90));
      final output = parser.parse(table, defaultCurrency: 'CNY');
      expect(output.rows.length, 2);
      expect(output.rows[0].status, BillRowStatus.ready);
      expect(output.rows[0].amount, Money(amountMinor: 3000, currencyCode: 'CNY'));
      expect(output.rows[1].status, BillRowStatus.skipped);
      expect(output.rows[1].skipReason, BillSkipReason.invalidAmountOrDate);
      expect(output.rows[1].isSelectable, isFalse);
    });
  });
}
