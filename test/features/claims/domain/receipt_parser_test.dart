import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/features/claims/domain/default_receipt_parser.dart';
import 'package:coinpouch/features/claims/domain/receipt_parser.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fixtures/receipt_ocr_fixtures.dart';

void main() {
  final referenceNowUtc = DateTime.utc(2026, 12, 24, 12, 0);

  group('parseChineseUppercaseAmountMinor (OCR-04)', () {
    test('OCR-04: parses standard formal Chinese uppercase amounts to exact integer fen', () {
      expect(parseChineseUppercaseAmountMinor('玖佰贰拾圆整'), equals(92000));
      expect(parseChineseUppercaseAmountMinor('壹佰贰拾捌元伍角整'), equals(12850));
      expect(parseChineseUppercaseAmountMinor('零元伍角捌分'), equals(58));
      expect(parseChineseUppercaseAmountMinor('壹仟零伍元零陆分'), equals(100506));
      expect(parseChineseUppercaseAmountMinor('贰万零叁拾元整'), equals(2003000));
    });

    test('handles implicit leading 拾, 亿/万 sections, traditional variants, and 正 suffix', () {
      expect(parseChineseUppercaseAmountMinor('拾元整'), equals(1000));
      expect(parseChineseUppercaseAmountMinor('壹拾贰圆正'), equals(1200));
      expect(parseChineseUppercaseAmountMinor('肆佰壹拾贰圆整'), equals(41200));
      expect(parseChineseUppercaseAmountMinor('零元整'), equals(0));
      expect(parseChineseUppercaseAmountMinor('伍角整'), equals(50));
      expect(parseChineseUppercaseAmountMinor('捌分'), equals(8));
      expect(parseChineseUppercaseAmountMinor('贰万零参拾元整'), equals(2003000));
      expect(parseChineseUppercaseAmountMinor('壹亿零贰佰万零叁拾元伍角陆分'), equals(10200003056));
      expect(parseChineseUppercaseAmountMinor('人民币玖佰贰拾圆整'), equals(92000));
    });

    test('returns null for empty, malformed, or non-currency strings', () {
      expect(parseChineseUppercaseAmountMinor(''), isNull);
      expect(parseChineseUppercaseAmountMinor('   '), isNull);
      expect(parseChineseUppercaseAmountMinor('整'), isNull);
      expect(parseChineseUppercaseAmountMinor('元'), isNull);
      expect(parseChineseUppercaseAmountMinor('123.45元'), isNull);
      expect(parseChineseUppercaseAmountMinor('壹佰贰拾'), isNull);
      expect(parseChineseUppercaseAmountMinor('壹贰元整'), isNull);
      expect(parseChineseUppercaseAmountMinor('壹佰元伍'), isNull);
      expect(parseChineseUppercaseAmountMinor('佰元整'), isNull);
    });
  });

  group('DefaultReceiptParser (OCR-01..OCR-12)', () {
    const parser = DefaultReceiptParser();

    test('OCR-01: parses China full e-invoice (lodging), distinguishing seller vs buyer and total vs net', () {
      final result = parser.parse(
        OcrDocument.fromRawText(kFixtureCnEInvoiceLodging),
        clockNowUtc: referenceNowUtc,
      );

      expect(result.documentType, equals(ReceiptDocumentType.chinaVatInvoice));
      expect(result.amount.value, equals(Money(amountMinor: 92000, currencyCode: 'CNY')));
      expect(result.amount.confidence, greaterThanOrEqualTo(0.96));
      expect(result.amount.needsReview, isFalse);
      expect(result.incurredDate.value, equals(DateTime.utc(2026, 12, 23)));
      expect(result.invoiceNumber.value, equals('26312000000188219402'));
      expect(result.merchant.value, equals('上海全季虹桥酒店管理有限公司'));
      expect(result.category.value, equals(ExpenseCategory.lodging));
      expect(result.warnings, isEmpty);
    });

    test('OCR-02: parses China legacy VAT invoice with full-width punctuation, spaced decimals, and glued tax ID', () {
      final result = parser.parse(
        OcrDocument.fromRawText(kFixtureCnLegacyVatMeal),
        clockNowUtc: referenceNowUtc,
      );

      expect(result.documentType, equals(ReceiptDocumentType.chinaVatInvoice));
      expect(result.amount.value, equals(Money(amountMinor: 41200, currencyCode: 'CNY')));
      expect(result.amount.confidence, greaterThanOrEqualTo(0.96));
      expect(result.invoiceCode.value, equals('031002300211'));
      expect(result.invoiceNumber.value, equals('88219405'));
      expect(result.incurredDate.value, equals(DateTime.utc(2026, 12, 23)));
      expect(result.merchant.value, equals('上海外滩味觉餐饮有限公司'));
      expect(result.category.value, equals(ExpenseCategory.meal));
    });

    test('OCR-03: flags chinese_uppercase_mismatch and lowers confidence below reviewThreshold when upper != lower', () {
      final result = parser.parse(
        OcrDocument.fromRawText(kFixtureCnUppercaseMismatch),
        clockNowUtc: referenceNowUtc,
      );

      expect(result.documentType, equals(ReceiptDocumentType.chinaVatInvoice));
      expect(result.warnings, contains('chinese_uppercase_mismatch'));
      expect(result.amount.needsReview, isTrue);
      expect(result.amount.confidence, lessThan(ReceiptParser.reviewThreshold));
      expect(result.invoiceNumber.value, equals('26312000000188219999'));
      expect(result.merchant.value, equals('深圳测试科技有限公司'));
    });

    test('OCR-05: parses Didi itinerary total, date, merchant, and transport category without confusing mileage', () {
      final result = parser.parse(
        OcrDocument.fromRawText(kFixtureDidiItinerary),
        clockNowUtc: referenceNowUtc,
      );

      expect(result.documentType, equals(ReceiptDocumentType.didiItinerary));
      expect(result.amount.value, equals(Money(amountMinor: 12680, currencyCode: 'CNY')));
      expect(result.amount.confidence, greaterThanOrEqualTo(0.95));
      expect(result.incurredDate.value, equals(DateTime.utc(2026, 12, 24)));
      expect(result.merchant.value, equals('滴滴出行'));
      expect(result.category.value, equals(ExpenseCategory.transport));
    });

    test(
      'OCR-06: falls back to exact integer line-sum when Didi itinerary total line is cropped',
      () {
        const croppedDidi = '''
滴滴出行-电子行程单
申请日期: 2026-12-24
序号 车型 上车时间 城市 起点 终点 里程(公里) 金额(元)
1 快车 12-20 08:30 上海市 虹桥国际机场 静安寺 14.2 58.30
2 专车 12-22 19:15 上海市 陆家嘴 虹桥火车站 21.5 68.50
''';

        final result = parser.parse(
          OcrDocument.fromRawText(croppedDidi),
          clockNowUtc: referenceNowUtc,
        );

        expect(result.documentType, equals(ReceiptDocumentType.didiItinerary));
        expect(result.amount.value, equals(Money(amountMinor: 12680, currencyCode: 'CNY')));
        expect(result.amount.confidence, greaterThanOrEqualTo(0.80));
        expect(result.category.value, equals(ExpenseCategory.transport));
      },
    );

    test('OCR-07: parses US English receipt GRAND TOTAL while ignoring SUBTOTAL, TAX, TIP, TENDERED, CHANGE, and card digits', () {
      final result = parser.parse(
        OcrDocument.fromRawText(kFixtureUsEnglishReceipt),
        clockNowUtc: referenceNowUtc,
      );

      expect(result.documentType, equals(ReceiptDocumentType.englishReceipt));
      expect(result.amount.value, equals(Money(amountMinor: 4875, currencyCode: 'USD')));
      expect(result.amount.needsReview, isFalse);
      expect(result.incurredDate.value, equals(DateTime.utc(2026, 12, 24)));
      expect(result.invoiceNumber.value, equals('BBC-2026-99412'));
      expect(result.merchant.value, contains('BLUE BOTTLE'));
      expect(result.category.value, equals(ExpenseCategory.meal));
    });

    test('OCR-08: parses European comma-decimal EUR receipt (1.234,50 €) and DD/MM/YYYY date', () {
      final result = parser.parse(
        OcrDocument.fromRawText(kFixtureEuReceiptCommaDecimal),
        clockNowUtc: referenceNowUtc,
      );

      expect(result.documentType, equals(ReceiptDocumentType.englishReceipt));
      expect(result.amount.value, equals(Money(amountMinor: 123450, currencyCode: 'EUR')));
      expect(result.incurredDate.value, equals(DateTime.utc(2026, 12, 24)));
      expect(result.incurredDate.needsReview, isFalse);
      expect(result.invoiceNumber.value, equals('BER-884120'));
      expect(result.category.value, equals(ExpenseCategory.lodging));
    });

    test('OCR-09: parses Japanese zero-minor JPY receipt (¥3,500 -> amountMinor 3500 JPY)', () {
      final result = parser.parse(
        OcrDocument.fromRawText(kFixtureJpReceiptZeroMinor),
        clockNowUtc: referenceNowUtc,
      );

      expect(result.amount.value, equals(Money(amountMinor: 3500, currencyCode: 'JPY')));
      expect(result.amount.value?.amountMinor, equals(3500));
      expect(result.incurredDate.value, equals(DateTime.utc(2026, 12, 24)));
      expect(result.invoiceNumber.value, equals('JP-44109'));
      expect(result.category.value, equals(ExpenseCategory.transport));
    });

    test('OCR-10: disambiguates 04/05/2026 by currency (USD=MM/DD, GBP=DD/MM) and flags ambiguous_date_order', () {
      const usReceipt = '''
STARBUCKS SEATTLE
Date: 04/05/2026
TOTAL \$12.50
''';
      const ukReceipt = '''
PRET A MANGER LONDON
Date: 04/05/2026
TOTAL £12.50
''';

      final usResult = parser.parse(
        OcrDocument.fromRawText(usReceipt),
        clockNowUtc: referenceNowUtc,
      );
      final ukResult = parser.parse(
        OcrDocument.fromRawText(ukReceipt),
        clockNowUtc: referenceNowUtc,
      );

      expect(usResult.incurredDate.value, equals(DateTime.utc(2026, 4, 5)));
      expect(usResult.warnings, contains('ambiguous_date_order'));
      expect(usResult.incurredDate.needsReview, isTrue);

      expect(ukResult.incurredDate.value, equals(DateTime.utc(2026, 5, 4)));
      expect(ukResult.warnings, contains('ambiguous_date_order'));
      expect(ukResult.incurredDate.needsReview, isTrue);
    });

    test('OCR-11: flags date_in_future and lowers confidence below 0.75 when date exceeds clockNowUtc + 7d', () {
      const futureInvoice = '''
电子发票(普通发票)
发票号码: 26312000000188219402
开票日期: 2027年03月01日
销售方信息
名称: 上海测试酒店有限公司
价税合计(大写) 壹佰圆整 (小写) ¥100.00
''';

      final result = parser.parse(
        OcrDocument.fromRawText(futureInvoice),
        clockNowUtc: referenceNowUtc,
      );

      expect(result.incurredDate.value, equals(DateTime.utc(2027, 3, 1)));
      expect(result.warnings, contains('date_in_future'));
      expect(result.incurredDate.confidence, lessThan(ReceiptParser.reviewThreshold));
      expect(result.incurredDate.needsReview, isTrue);
    });

    test('OCR-12: safely handles empty and pure-garbage OCR text without throwing', () {
      for (final input in ['', '   \n\t  ', '!@#\$%^&*()_+-=[]{}|;:\'",.<>?/']) {
        final result = parser.parse(
          OcrDocument.fromRawText(input),
          clockNowUtc: referenceNowUtc,
        );

        expect(result.warnings, contains('empty_ocr_text'));
        expect(result.amount.needsReview, isTrue);
        expect(result.incurredDate.needsReview, isTrue);
        expect(result.merchant.needsReview, isTrue);
        expect(result.category.needsReview, isTrue);
        expect(result.invoiceNumber.needsReview, isTrue);
        expect(result.invoiceCode.needsReview, isTrue);
      }
    });

    test('dual-column China VAT fallback picks 2nd 名称 when seller header is missing', () {
      const dualColumnText = '''
电子发票(普通发票)
发票号码: 26312000000188219555
开票日期: 2026年12月20日
名称: 我的购买方公司
名称: 真正的销售方餐厅有限公司
价税合计(大写) 贰佰圆整 (小写) ¥200.00
''';

      final result = parser.parse(
        OcrDocument.fromRawText(dualColumnText),
        clockNowUtc: referenceNowUtc,
      );

      expect(result.merchant.value, equals('真正的销售方餐厅有限公司'));
      expect(result.amount.value, equals(Money(amountMinor: 20000, currencyCode: 'CNY')));
    });

    test('Regression (Bug 2A): parses decoupled block-ordered China 全电发票 (成品油/汽油) OCR text accurately', () {
      const decoupledFuelInvoice = '''
电子发票（普通发票） 发票号码：
开票日期：
购
买
方
信
息
统一社会信用代码/纳税人识别号：
销
售
方
信
息
统一社会信用代码/纳税人识别号：
名称： 名称：
项目名称 规格型号 单 位 数 量 单 价 金 额 税率/征收率 税 额
合 计
价税合计（大写） （小写）
备
注
开票人：
成品油
26512000004789536526
2026年10月27日
四川省鼎富建筑劳务有限公司
915105215582466320
成都市新都区开源加油站
915101147203191165
¥360.18 ¥46.82
肆佰零柒圆整 ¥407.00
芶丹
*汽油*汽油92# 92# 升 50.8045977011494 7.6991150442478 391.15 13% 50.85
*汽油*汽油92# -30.97 13% -4.03
''';

      final result = parser.parse(
        OcrDocument.fromRawText(decoupledFuelInvoice),
        clockNowUtc: referenceNowUtc,
      );

      expect(result.documentType, equals(ReceiptDocumentType.chinaVatInvoice));
      expect(result.amount.value, equals(Money(amountMinor: 40700, currencyCode: 'CNY')));
      expect(result.amount.needsReview, isFalse);
      expect(result.incurredDate.value, equals(DateTime.utc(2026, 10, 27)));
      expect(result.incurredDate.needsReview, isFalse);
      expect(result.merchant.value, equals('成都市新都区开源加油站'));
      expect(result.merchant.needsReview, isFalse);
      expect(result.invoiceNumber.value, equals('26512000004789536526'));
      expect(result.invoiceNumber.needsReview, isFalse);
      expect(result.category.value, equals(ExpenseCategory.transport));
      expect(result.warnings, isEmpty);
    });

    test('Regression (Bug 2B): parses inline-row China 全电发票 (成品油/汽油) OCR text accurately', () {
      const inlineFuelInvoice = '''
电子发票（普通发票） 成品油
发票号码：26512000004789536526
开票日期：2026年10月27日
购买方信息
名称：四川省鼎富建筑劳务有限公司
统一社会信用代码/纳税人识别号：915105215582466320
销售方信息
名称：成都市新都区开源加油站
统一社会信用代码/纳税人识别号：915101147203191165
项目名称 规格型号 单位 数量 单价 金额 税率/征收率 税额
*汽油*汽油92# 92# 升 50.8045977011494 7.6991150442478 391.15 13% 50.85
*汽油*汽油92# -30.97 13% -4.03
合 计 ¥360.18 ¥46.82
价税合计（大写） ⊗肆佰零柒圆整 （小写）¥407.00
''';

      final result = parser.parse(
        OcrDocument.fromRawText(inlineFuelInvoice),
        clockNowUtc: referenceNowUtc,
      );

      expect(result.documentType, equals(ReceiptDocumentType.chinaVatInvoice));
      expect(result.amount.value, equals(Money(amountMinor: 40700, currencyCode: 'CNY')));
      expect(result.amount.needsReview, isFalse);
      expect(result.incurredDate.value, equals(DateTime.utc(2026, 10, 27)));
      expect(result.incurredDate.needsReview, isFalse);
      expect(result.merchant.value, equals('成都市新都区开源加油站'));
      expect(result.merchant.needsReview, isFalse);
      expect(result.invoiceNumber.value, equals('26512000004789536526'));
      expect(result.invoiceNumber.needsReview, isFalse);
      expect(result.category.value, equals(ExpenseCategory.transport));
      expect(result.warnings, isEmpty);
    });
  });
}
