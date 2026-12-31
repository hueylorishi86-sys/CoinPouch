import 'dart:convert';
import 'dart:typed_data';

import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/features/bill_import/bill_import.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const parser = PdfBankStatementParser();

  group('ICBC PDF bank statement parser (中国工商银行借记账户历史明细)', () {
    test('parses spatial multi-page ICBC OCR lines with wrapped cells, watermarks, footers, and merchant rules', () {
      // Simulate real ICBC 13-column layout (1000 x 1400 page coordinates).
      List<PdfBillTextLine> icbcHeader(double y) => <PdfBillTextLine>[
        PdfBillTextLine(text: '交易日期', left: 20, top: y, right: 90, bottom: y + 16),
        PdfBillTextLine(text: '账号', left: 95, top: y, right: 175, bottom: y + 16),
        PdfBillTextLine(text: '储种', left: 180, top: y, right: 215, bottom: y + 16),
        PdfBillTextLine(text: '序号', left: 220, top: y, right: 260, bottom: y + 16),
        PdfBillTextLine(text: '币种', left: 265, top: y, right: 315, bottom: y + 16),
        PdfBillTextLine(text: '钞汇', left: 320, top: y, right: 350, bottom: y + 16),
        PdfBillTextLine(text: '摘要', left: 355, top: y, right: 445, bottom: y + 16),
        PdfBillTextLine(text: '地区', left: 450, top: y, right: 490, bottom: y + 16),
        PdfBillTextLine(text: '收入/支出金额', left: 495, top: y, right: 585, bottom: y + 16),
        PdfBillTextLine(text: '余额', left: 590, top: y, right: 655, bottom: y + 16),
        PdfBillTextLine(text: '对方户名', left: 660, top: y, right: 810, bottom: y + 16),
        PdfBillTextLine(text: '对方账号', left: 815, top: y, right: 910, bottom: y + 16),
        PdfBillTextLine(text: '渠道', left: 915, top: y, right: 985, bottom: y + 16),
      ];

      final page1Lines = <PdfBillTextLine>[
        const PdfBillTextLine(
          text: '中国工商银行借记账户历史明细（电子版）',
          left: 250,
          top: 30,
          right: 750,
          bottom: 54,
        ),
        const PdfBillTextLine(
          text: '卡号 6217000000000001234 户名：测试用户 起止日期：2026-09-29 — 2026-12-29',
          left: 20,
          top: 62,
          right: 820,
          bottom: 78,
        ),
        ...icbcHeader(100),

        // Diagonal watermark rotated -35 deg (MUST be ignored!)
        const PdfBillTextLine(
          text: '中国工商银行 00000001 2026-12-29 18:45:56 000000000000',
          left: 200,
          top: 220,
          right: 780,
          bottom: 245,
          angle: -35.0,
        ),

        // Row 1: wrapped date/time + wrapped company name `支付宝支付科技有` / `限公司` + generic `银联入账`
        const PdfBillTextLine(text: '2026-09-29', left: 20, top: 130, right: 90, bottom: 146),
        const PdfBillTextLine(text: '00:00:36', left: 20, top: 148, right: 85, bottom: 162),
        const PdfBillTextLine(text: '4402000000000000001', left: 95, top: 130, right: 175, bottom: 146),
        const PdfBillTextLine(text: '活期', left: 180, top: 130, right: 215, bottom: 146),
        const PdfBillTextLine(text: '00000', left: 220, top: 130, right: 260, bottom: 146),
        const PdfBillTextLine(text: '人民币', left: 265, top: 130, right: 315, bottom: 146),
        const PdfBillTextLine(text: '钞', left: 320, top: 130, right: 350, bottom: 146),
        const PdfBillTextLine(text: '银联入账', left: 355, top: 130, right: 445, bottom: 146),
        const PdfBillTextLine(text: '4402', left: 450, top: 130, right: 490, bottom: 146),
        const PdfBillTextLine(text: '+30.00', left: 495, top: 130, right: 585, bottom: 146),
        const PdfBillTextLine(text: '30.59', left: 590, top: 130, right: 655, bottom: 146),
        const PdfBillTextLine(text: '支付宝支付科技有', left: 660, top: 130, right: 810, bottom: 146),
        const PdfBillTextLine(text: '限公司', left: 660, top: 148, right: 720, bottom: 162),
        const PdfBillTextLine(text: '2088****0156', left: 815, top: 130, right: 910, bottom: 146),
        const PdfBillTextLine(text: '网上银行', left: 915, top: 130, right: 985, bottom: 146),

        // Row 2: ATM存款 with （空） counterparty -> merchant must stay `ATM存款`!
        const PdfBillTextLine(text: '2026-09-29', left: 20, top: 185, right: 90, bottom: 201),
        const PdfBillTextLine(text: '10:56:45', left: 20, top: 203, right: 85, bottom: 217),
        const PdfBillTextLine(text: '人民币', left: 265, top: 185, right: 315, bottom: 201),
        const PdfBillTextLine(text: 'ATM存款', left: 355, top: 185, right: 445, bottom: 201),
        const PdfBillTextLine(text: '+100.00', left: 495, top: 185, right: 585, bottom: 201),
        const PdfBillTextLine(text: '117.00', left: 590, top: 185, right: 655, bottom: 201),
        const PdfBillTextLine(text: '（空）', left: 660, top: 185, right: 710, bottom: 201),
        const PdfBillTextLine(text: '（空）', left: 815, top: 185, right: 865, bottom: 201),
        const PdfBillTextLine(text: 'ATM交易', left: 915, top: 185, right: 985, bottom: 201),

        // Row 3: 无卡支付 + wrapped `（特约）滴滴出行` / `科技有限公司`
        const PdfBillTextLine(text: '2026-09-29', left: 20, top: 240, right: 90, bottom: 256),
        const PdfBillTextLine(text: '16:43:30', left: 20, top: 258, right: 85, bottom: 272),
        const PdfBillTextLine(text: '人民币', left: 265, top: 240, right: 315, bottom: 256),
        const PdfBillTextLine(text: '无卡支付', left: 355, top: 240, right: 445, bottom: 256),
        const PdfBillTextLine(text: '-1.90', left: 495, top: 240, right: 585, bottom: 256),
        const PdfBillTextLine(text: '92.45', left: 590, top: 240, right: 655, bottom: 256),
        const PdfBillTextLine(text: '（特约）滴滴出行', left: 660, top: 240, right: 810, bottom: 256),
        const PdfBillTextLine(text: '科技有限公司', left: 660, top: 258, right: 760, bottom: 272),
        const PdfBillTextLine(text: '8592****0002', left: 815, top: 240, right: 910, bottom: 256),
        const PdfBillTextLine(text: '网上银行', left: 915, top: 240, right: 985, bottom: 256),

        // Footers (MUST be ignored!)
        const PdfBillTextLine(text: '本页支出算术合计：170.29', left: 20, top: 1320, right: 260, bottom: 1336),
        const PdfBillTextLine(text: '第 1 页', left: 450, top: 1350, right: 510, bottom: 1366),
        const PdfBillTextLine(text: '共 4 页', left: 520, top: 1350, right: 580, bottom: 1366),
      ];

      // Page 2 inherits column layout without repeating table header!
      final page2Lines = <PdfBillTextLine>[
        // Row 4: 消费 + Steam
        const PdfBillTextLine(text: '2026-11-21', left: 20, top: 100, right: 90, bottom: 116),
        const PdfBillTextLine(text: '11:12:06', left: 20, top: 118, right: 85, bottom: 132),
        const PdfBillTextLine(text: '人民币', left: 265, top: 100, right: 315, bottom: 116),
        const PdfBillTextLine(text: '消费', left: 355, top: 100, right: 445, bottom: 116),
        const PdfBillTextLine(text: '-56.70', left: 495, top: 100, right: 585, bottom: 116),
        const PdfBillTextLine(text: '7.56', left: 590, top: 100, right: 655, bottom: 116),
        const PdfBillTextLine(text: 'Steam', left: 660, top: 100, right: 720, bottom: 116),
        const PdfBillTextLine(text: '2088****7517', left: 815, top: 100, right: 910, bottom: 116),
        const PdfBillTextLine(text: '快捷支付', left: 915, top: 100, right: 985, bottom: 116),

        // Row 5: 消费 + 杭州深度求索
        const PdfBillTextLine(text: '2026-10-21', left: 20, top: 160, right: 90, bottom: 176),
        const PdfBillTextLine(text: '00:01:46', left: 20, top: 178, right: 85, bottom: 192),
        const PdfBillTextLine(text: '人民币', left: 265, top: 160, right: 315, bottom: 176),
        const PdfBillTextLine(text: '消费', left: 355, top: 160, right: 445, bottom: 176),
        const PdfBillTextLine(text: '-20.00', left: 495, top: 160, right: 585, bottom: 176),
        const PdfBillTextLine(text: '1.65', left: 590, top: 160, right: 655, bottom: 176),
        const PdfBillTextLine(text: '杭州深度求索', left: 660, top: 160, right: 760, bottom: 176),
        const PdfBillTextLine(text: '8091****0444', left: 815, top: 160, right: 910, bottom: 176),
        const PdfBillTextLine(text: '快捷支付', left: 915, top: 160, right: 985, bottom: 176),

        const PdfBillTextLine(text: '第 2 页', left: 450, top: 1350, right: 510, bottom: 1366),
      ];

      final output = parser.parse(
        <PdfBillPage>[
          PdfBillPage(pageNumber: 1, pageWidth: 1000, pageHeight: 1400, lines: page1Lines),
          PdfBillPage(pageNumber: 2, pageWidth: 1000, pageHeight: 1400, lines: page2Lines),
        ],
        filename: '中国工商银行借记账户历史明细.pdf',
        defaultCurrency: 'CNY',
      );

      expect(output.detectedSource, BillSource.icbc);
      expect(output.requiresManualMapping, isFalse);
      expect(output.rows, hasLength(5));

      // Row 0: 银联入账 (generic) -> 支付宝支付科技有限公司 (CJK wrap space cleaned!)
      expect(output.rows[0].occurredAtUtc, DateTime.utc(2026, 9, 29));
      expect(output.rows[0].type, LedgerTransactionType.income);
      expect(output.rows[0].amount, Money(amountMinor: 3000, currencyCode: 'CNY'));
      expect(output.rows[0].merchant, '支付宝支付科技有限公司');
      expect(output.rows[0].status, BillRowStatus.ready);

      // Row 1: ATM存款 (descriptive) with （空） -> ATM存款, notes empty!
      expect(output.rows[1].type, LedgerTransactionType.income);
      expect(output.rows[1].amount, Money(amountMinor: 10000, currencyCode: 'CNY'));
      expect(output.rows[1].merchant, 'ATM存款');
      expect(output.rows[1].notes, isEmpty);

      // Row 2: 无卡支付 (generic) -> （特约）滴滴出行科技有限公司 -> transport
      expect(output.rows[2].type, LedgerTransactionType.expense);
      expect(output.rows[2].amount, Money(amountMinor: 190, currencyCode: 'CNY'));
      expect(output.rows[2].merchant, '（特约）滴滴出行科技有限公司');
      expect(output.rows[2].category, LedgerCategory.transport);

      // Row 3 (page 2 inherited columns): Steam -> entertainment
      expect(output.rows[3].occurredAtUtc, DateTime.utc(2026, 11, 21));
      expect(output.rows[3].type, LedgerTransactionType.expense);
      expect(output.rows[3].amount, Money(amountMinor: 5670, currencyCode: 'CNY'));
      expect(output.rows[3].merchant, 'Steam');
      expect(output.rows[3].category, LedgerCategory.entertainment);

      // Row 4 (page 2): 杭州深度求索
      expect(output.rows[4].occurredAtUtc, DateTime.utc(2026, 10, 21));
      expect(output.rows[4].type, LedgerTransactionType.expense);
      expect(output.rows[4].amount, Money(amountMinor: 2000, currencyCode: 'CNY'));
      expect(output.rows[4].merchant, '杭州深度求索');
    });

    test('parses plain-text ICBC rows (all 10 real sample rows, watermark & footer filtering)', () {
      const rawText = '''
中国工商银行借记账户历史明细（电子版）
卡号 6217000000000001234 户名：测试用户 起止日期：2026-09-29 — 2026-12-29
交易日期 | 账号 | 储种 | 序号 | 币种 | 钞汇 | 摘要 | 地区 | 收入/支出金额 | 余额 | 对方户名 | 对方账号 | 渠道
中国工商银行 00000001 2026-12-29 18:45:56 000000000000
2026-09-29 00:00:36 | 4402000000000000001 | 活期 | 00000 | 人民币 | 钞 | 银联入账 | 4402 | +30.00 | 30.59 | 支付宝支付科技有 限公司 | 2088****0156 | 网上银行
2026-09-29 10:11:54 | 4402000000000000001 | 活期 | 00001 | 人民币 | 钞 | 消费 | 4402 | -5.59 | 17.00 | 乘车码服务 | 6171****0005 | 快捷支付
2026-09-29 10:56:45 | 4402000000000000001 | 活期 | 00002 | 人民币 | 钞 | ATM存款 | 4402 | +100.00 | 117.00 | （空） | （空） | ATM交易
2026-09-29 11:58:50 | 4402000000000000001 | 活期 | 00003 | 人民币 | 钞 | 消费 | 4402 | -5.10 | 111.90 | 成都天府通 | 6176****0001 | 快捷支付
2026-09-29 16:43:30 | 4402000000000000001 | 活期 | 00004 | 人民币 | 钞 | 无卡支付 | 3301 | -1.90 | 92.45 | （特约）滴滴出行 科技有限公司 | 8592****0002 | 网上银行
2026-10-15 23:01:15 | 4402000000000000001 | 活期 | 00005 | 人民币 | 钞 | 退款 | 4402 | +11.90 | 12.20 | 抖音生活服务/所 见所得 | 6176****0014 | 快捷支付
2026-10-20 18:29:06 | 4402000000000000001 | 活期 | 00006 | 人民币 | 钞 | 微信零钱提现 | 4402 | +170.26 | 170.67 | 测试用户 | 1100****0001 | 快捷支付
2026-10-21 00:01:46 | 4402000000000000001 | 活期 | 00007 | 人民币 | 钞 | 消费 | 4402 | -20.00 | 1.65 | 杭州深度求索 | 8091****0444 | 快捷支付
2026-11-21 11:12:06 | 4402000000000000001 | 活期 | 00008 | 人民币 | 钞 | 消费 | 4402 | -56.70 | 7.56 | Steam | 2088****7517 | 快捷支付
2026-12-24 21:48:43 | 4402000000000000001 | 活期 | 00009 | 人民币 | 钞 | 消费 | 4402 | -170.95 | 73.29 | 去哪儿网（天津）国际旅行社有限公司 | 1100****9388 | 快捷支付
本页支出算术合计：170.29
第 1 页
共 4 页
''';

      final output = parser.parse(
        const <PdfBillPage>[PdfBillPage(pageNumber: 1, rawText: rawText)],
        filename: 'icbc_4pages.pdf',
        defaultCurrency: 'CNY',
      );

      expect(output.detectedSource, BillSource.icbc);
      expect(output.rows, hasLength(10));

      expect(output.rows[0].merchant, '支付宝支付科技有限公司');
      expect(output.rows[0].amount, Money(amountMinor: 3000, currencyCode: 'CNY'));
      expect(output.rows[0].type, LedgerTransactionType.income);

      expect(output.rows[1].merchant, '乘车码服务');
      expect(output.rows[1].amount, Money(amountMinor: 559, currencyCode: 'CNY'));
      expect(output.rows[1].category, LedgerCategory.transport);

      expect(output.rows[2].merchant, 'ATM存款');
      expect(output.rows[2].amount, Money(amountMinor: 10000, currencyCode: 'CNY'));
      expect(output.rows[2].type, LedgerTransactionType.income);

      expect(output.rows[3].merchant, '成都天府通');
      expect(output.rows[3].amount, Money(amountMinor: 510, currencyCode: 'CNY'));
      expect(output.rows[3].category, LedgerCategory.transport);

      expect(output.rows[4].merchant, '（特约）滴滴出行科技有限公司');
      expect(output.rows[4].amount, Money(amountMinor: 190, currencyCode: 'CNY'));
      expect(output.rows[4].category, LedgerCategory.transport);

      expect(output.rows[5].merchant, '抖音生活服务/所见所得');
      expect(output.rows[5].amount, Money(amountMinor: 1190, currencyCode: 'CNY'));
      expect(output.rows[5].type, LedgerTransactionType.income);

      // Descriptive summary `微信零钱提现` is kept as merchant & flagged as internal transfer!
      expect(output.rows[6].merchant, '微信零钱提现');
      expect(output.rows[6].amount, Money(amountMinor: 17026, currencyCode: 'CNY'));
      expect(output.rows[6].status, BillRowStatus.skipped);
      expect(output.rows[6].skipReason, BillSkipReason.internalTransferOrRepayment);

      expect(output.rows[7].merchant, '杭州深度求索');
      expect(output.rows[7].amount, Money(amountMinor: 2000, currencyCode: 'CNY'));

      expect(output.rows[8].merchant, 'Steam');
      expect(output.rows[8].amount, Money(amountMinor: 5670, currencyCode: 'CNY'));
      expect(output.rows[8].category, LedgerCategory.entertainment);

      expect(output.rows[9].merchant, '去哪儿网（天津）国际旅行社有限公司');
      expect(output.rows[9].amount, Money(amountMinor: 17095, currencyCode: 'CNY'));
      expect(output.rows[9].category, LedgerCategory.travel);
      expect(output.rows[9].occurredAtUtc, DateTime.utc(2026, 12, 24));
    });
  });

  group('Bank of Chengdu PDF parser (成都银行交易明细)', () {
    test('parses spatial bilingual multi-page Chengdu Bank PDF with wrapped 摘要, ALWAYS preferring 摘要 over 渠道', () {
      List<PdfBillTextLine> chengduHeader(double y) => <PdfBillTextLine>[
        PdfBillTextLine(text: '交易日期', left: 20, top: y, right: 110, bottom: y + 14),
        PdfBillTextLine(text: 'Transaction Date', left: 20, top: y + 15, right: 110, bottom: y + 29),
        PdfBillTextLine(text: '渠道', left: 115, top: y, right: 205, bottom: y + 14),
        PdfBillTextLine(text: 'Transaction Channel', left: 115, top: y + 15, right: 205, bottom: y + 29),
        PdfBillTextLine(text: '交易类型', left: 210, top: y, right: 310, bottom: y + 14),
        PdfBillTextLine(text: 'Transaction Type', left: 210, top: y + 15, right: 310, bottom: y + 29),
        PdfBillTextLine(text: '交易金额', left: 315, top: y, right: 415, bottom: y + 14),
        PdfBillTextLine(text: 'Transaction Amount', left: 315, top: y + 15, right: 415, bottom: y + 29),
        PdfBillTextLine(text: '余额', left: 420, top: y, right: 500, bottom: y + 14),
        PdfBillTextLine(text: 'Account Balance', left: 420, top: y + 15, right: 500, bottom: y + 29),
        PdfBillTextLine(text: '对方账号', left: 505, top: y, right: 645, bottom: y + 14),
        PdfBillTextLine(text: 'Counterparty Account', left: 505, top: y + 15, right: 645, bottom: y + 29),
        PdfBillTextLine(text: '对方名称', left: 650, top: y, right: 795, bottom: y + 14),
        PdfBillTextLine(text: 'Counterparty Account Name', left: 650, top: y + 15, right: 795, bottom: y + 29),
        PdfBillTextLine(text: '摘要', left: 800, top: y, right: 980, bottom: y + 14),
        PdfBillTextLine(text: 'Business Summary', left: 800, top: y + 15, right: 980, bottom: y + 29),
      ];

      final page1 = PdfBillPage(
        pageNumber: 1,
        pageWidth: 1000,
        pageHeight: 1400,
        lines: <PdfBillTextLine>[
          const PdfBillTextLine(text: '成都银行交易明细', left: 380, top: 24, right: 620, bottom: 44),
          const PdfBillTextLine(text: 'Transaction Statement of Bank of Chengdu', left: 300, top: 46, right: 700, bottom: 62),
          ...chengduHeader(90),

          // Row 1: vertically centered 8-digit date while 摘要 wraps 2 lines (above and below center!)
          const PdfBillTextLine(text: '20261225', left: 20, top: 150, right: 105, bottom: 166),
          const PdfBillTextLine(text: '内部业务', left: 115, top: 150, right: 200, bottom: 166),
          const PdfBillTextLine(text: '费用支取', left: 210, top: 150, right: 300, bottom: 166),
          const PdfBillTextLine(text: '-2.00', left: 315, top: 150, right: 400, bottom: 166),
          const PdfBillTextLine(text: '0.09', left: 420, top: 150, right: 490, bottom: 166),
          const PdfBillTextLine(text: '收取2026年12月', left: 800, top: 140, right: 970, bottom: 156),
          const PdfBillTextLine(text: '短信通费用', left: 800, top: 158, right: 920, bottom: 174),

          // Row 2: 3-line wrapped 摘要 + counterparty
          const PdfBillTextLine(text: '20261223', left: 20, top: 225, right: 105, bottom: 241),
          const PdfBillTextLine(text: '网联前置', left: 115, top: 225, right: 200, bottom: 241),
          const PdfBillTextLine(text: '支付宝支付', left: 210, top: 225, right: 300, bottom: 241),
          const PdfBillTextLine(text: '-2.00', left: 315, top: 225, right: 400, bottom: 241),
          const PdfBillTextLine(text: '2.09', left: 420, top: 225, right: 490, bottom: 241),
          const PdfBillTextLine(text: '2088000000000001', left: 505, top: 225, right: 640, bottom: 241),
          const PdfBillTextLine(text: '测试用户', left: 650, top: 225, right: 730, bottom: 241),
          const PdfBillTextLine(text: '支付宝-', left: 800, top: 208, right: 920, bottom: 224),
          const PdfBillTextLine(text: '支付宝小荷包-', left: 800, top: 225, right: 960, bottom: 241),
          const PdfBillTextLine(text: '自动攒', left: 800, top: 242, right: 900, bottom: 258),

          const PdfBillTextLine(text: '第1页/共 13页', left: 440, top: 1350, right: 560, bottom: 1366),
        ],
      );

      final page2 = PdfBillPage(
        pageNumber: 2,
        pageWidth: 1000,
        pageHeight: 1400,
        lines: <PdfBillTextLine>[
          ...chengduHeader(60),

          // Row 3: 成都天府通
          const PdfBillTextLine(text: '20261222', left: 20, top: 120, right: 105, bottom: 136),
          const PdfBillTextLine(text: '网联前置', left: 115, top: 120, right: 200, bottom: 136),
          const PdfBillTextLine(text: '抖音支付', left: 210, top: 120, right: 300, bottom: 136),
          const PdfBillTextLine(text: '-5.94', left: 315, top: 120, right: 400, bottom: 136),
          const PdfBillTextLine(text: '11.59', left: 420, top: 120, right: 490, bottom: 136),
          const PdfBillTextLine(text: '6000000000000001', left: 505, top: 120, right: 640, bottom: 136),
          const PdfBillTextLine(text: '成都天府通数字科技', left: 650, top: 112, right: 790, bottom: 128),
          const PdfBillTextLine(text: '有限公司', left: 650, top: 129, right: 740, bottom: 145),
          const PdfBillTextLine(text: '成都天府通-', left: 800, top: 112, right: 950, bottom: 128),
          const PdfBillTextLine(text: '成都天府通', left: 800, top: 129, right: 950, bottom: 145),

          // Final summary footer (MUST be ignored!)
          const PdfBillTextLine(
            text: '支出交易总额：3168.78 收入交易总额：3167.85 合计笔数：139',
            left: 20,
            top: 1310,
            right: 780,
            bottom: 1326,
          ),
          const PdfBillTextLine(text: '第13页/共 13页', left: 440, top: 1350, right: 560, bottom: 1366),
        ],
      );

      final output = parser.parse(
        <PdfBillPage>[page1, page2],
        filename: '成都银行交易明细.pdf',
        defaultCurrency: 'CNY',
      );

      expect(output.detectedSource, BillSource.bankGeneric);
      expect(output.rows, hasLength(3));

      for (final row in output.rows) {
        expect(row.merchant, isNot(contains('网联前置')));
        expect(row.merchant, isNot(contains('内部业务')));
      }

      expect(output.rows[0].occurredAtUtc, DateTime.utc(2026, 12, 25));
      expect(output.rows[0].type, LedgerTransactionType.expense);
      expect(output.rows[0].amount, Money(amountMinor: 200, currencyCode: 'CNY'));
      expect(output.rows[0].merchant, '收取2026年12月短信通费用');
      expect(output.rows[0].notes, '费用支取');

      expect(output.rows[1].occurredAtUtc, DateTime.utc(2026, 12, 23));
      expect(output.rows[1].amount, Money(amountMinor: 200, currencyCode: 'CNY'));
      expect(output.rows[1].merchant, '支付宝-支付宝小荷包-自动攒');

      expect(output.rows[2].occurredAtUtc, DateTime.utc(2026, 12, 22));
      expect(output.rows[2].amount, Money(amountMinor: 594, currencyCode: 'CNY'));
      expect(output.rows[2].merchant, '成都天府通-成都天府通');
      expect(output.rows[2].notes, '成都天府通数字科技有限公司 · 抖音支付');
      expect(output.rows[2].category, LedgerCategory.transport);
    });

    test('parses plain-text Chengdu Bank statement (all 7 real sample rows)', () {
      const rawText = '''
成都银行交易明细
Transaction Statement of Bank of Chengdu
交易日期 / Transaction Date | 渠道 / Transaction Channel | 交易类型 / Transaction Type | 交易金额 / Transaction Amount | 余额 / Account Balance | 对方账号 / Counterparty Account | 对方名称 / Counterparty Account Name | 摘要 / Business Summary
20261225 | 内部业务 | 费用支取 | -2.00 | 0.09 | | | 收取2026年12月短信通费用
20261223 | 网联前置 | 支付宝支付 | -2.00 | 2.09 | 2088000000000001 | 测试用户 | 支付宝-支付宝小荷包-自动攒
20261222 | 网联前置 | 财付通支付 | -2.50 | 9.09 | 1000000001 | 氢马儿 | 3-氢马儿
20261222 | 网联前置 | 抖音支付 | -5.94 | 11.59 | 6000000000000001 | 成都天府通数字科技有限公司 | 成都天府通-成都天府通
20261221 | 内部业务 | 利息收入 | +0.01 | 44.95 | | | 利息收入
20261220 | 网联前置 | 支付机构转入 | +110.45 | 244.24 | 11000000001 | 测试用户 | 财付通-微信零钱提现
20261207 | 网联前置 | 京东支付 | -334.53 | 467.68 | 11000000000000000001 | 宿迁钧腾信息科技有限公司 | 京东白条
支出交易总额：3168.78 收入交易总额：3167.85 合计笔数：139
第13页/共 13页
''';

      final output = parser.parse(
        const <PdfBillPage>[PdfBillPage(pageNumber: 1, rawText: rawText)],
        filename: 'cdbank_statement.pdf',
        defaultCurrency: 'CNY',
      );

      expect(output.rows, hasLength(7));
      for (final row in output.rows) {
        expect(row.merchant, isNot(contains('网联前置')));
        expect(row.merchant, isNot(contains('内部业务')));
      }

      expect(output.rows[0].merchant, '收取2026年12月短信通费用');
      expect(output.rows[0].amount, Money(amountMinor: 200, currencyCode: 'CNY'));

      expect(output.rows[1].merchant, '支付宝-支付宝小荷包-自动攒');
      expect(output.rows[2].merchant, '3-氢马儿');
      expect(output.rows[2].amount, Money(amountMinor: 250, currencyCode: 'CNY'));

      expect(output.rows[3].merchant, '成都天府通-成都天府通');
      expect(output.rows[3].category, LedgerCategory.transport);

      expect(output.rows[4].merchant, '利息收入');
      expect(output.rows[4].type, LedgerTransactionType.income);
      expect(output.rows[4].amount, Money(amountMinor: 1, currencyCode: 'CNY'));
      expect(output.rows[4].category, LedgerCategory.investment);

      expect(output.rows[5].merchant, '财付通-微信零钱提现');
      expect(output.rows[5].type, LedgerTransactionType.income);
      expect(output.rows[5].amount, Money(amountMinor: 11045, currencyCode: 'CNY'));
      expect(output.rows[5].status, BillRowStatus.skipped);
      expect(output.rows[5].skipReason, BillSkipReason.internalTransferOrRepayment);

      expect(output.rows[6].merchant, '京东白条');
      expect(output.rows[6].amount, Money(amountMinor: 33453, currencyCode: 'CNY'));
      expect(output.rows[6].category, LedgerCategory.shopping);
    });
  });

  group('Generic CN/EN Bank PDF parser & error guards', () {
    test('parses CMB CN bank PDF and English USD bank PDF statements', () {
      const cmbText = '''
招商银行一卡通交易明细
交易日期 | 交易金额 | 联机余额 | 交易摘要 | 对方户名
2026-12-04 | -38.00 | 15200.00 | 快捷支付 | 瑞幸咖啡
2026-12-15 | +25000.00 | 40200.00 | 代发工资 | 某某科技有限公司
''';
      final cmbOut = parser.parse(
        const <PdfBillPage>[PdfBillPage(pageNumber: 1, rawText: cmbText)],
        filename: 'cmb_statement.pdf',
        defaultCurrency: 'CNY',
      );
      expect(cmbOut.detectedSource, BillSource.cmb);
      expect(cmbOut.rows, hasLength(2));
      expect(cmbOut.rows[0].amount, Money(amountMinor: 3800, currencyCode: 'CNY'));
      expect(cmbOut.rows[0].type, LedgerTransactionType.expense);
      expect(cmbOut.rows[0].merchant, '瑞幸咖啡');
      expect(cmbOut.rows[0].category, LedgerCategory.food);
      expect(cmbOut.rows[1].amount, Money(amountMinor: 2500000, currencyCode: 'CNY'));
      expect(cmbOut.rows[1].type, LedgerTransactionType.income);
      expect(cmbOut.rows[1].category, LedgerCategory.salary);

      const enText = '''
Chase Checking Account Statement
12/04/2026 Starbucks Coffee -6.75 1200.00 USD
12/15/2026 ACME Payroll +4500.00 5700.00 USD
''';
      final enOut = parser.parse(
        const <PdfBillPage>[PdfBillPage(pageNumber: 1, rawText: enText)],
        filename: 'chase_statement.pdf',
        defaultCurrency: 'USD',
      );
      expect(enOut.detectedSource, BillSource.bankGeneric);
      expect(enOut.rows, hasLength(2));
      expect(enOut.rows[0].occurredAtUtc, DateTime.utc(2026, 12, 4));
      expect(enOut.rows[0].amount, Money(amountMinor: 675, currencyCode: 'USD'));
      expect(enOut.rows[0].type, LedgerTransactionType.expense);
      expect(enOut.rows[0].category, LedgerCategory.food);
      expect(enOut.rows[1].amount, Money(amountMinor: 450000, currencyCode: 'USD'));
      expect(enOut.rows[1].type, LedgerTransactionType.income);
      expect(enOut.rows[1].category, LedgerCategory.salary);
    });

    test('throws BillImportException(emptyFile) on empty pages or non-statement PDF text', () {
      expect(
        () => parser.parse(
          const <PdfBillPage>[],
          filename: 'empty.pdf',
          defaultCurrency: 'CNY',
        ),
        throwsA(
          isA<BillImportException>().having(
            (e) => e.code,
            'code',
            BillImportErrorCode.emptyFile,
          ),
        ),
      );

      expect(
        () => parser.parse(
          const <PdfBillPage>[
            PdfBillPage(pageNumber: 1, rawText: 'Hello world, not a bank statement.'),
          ],
          filename: 'random.pdf',
          defaultCurrency: 'CNY',
        ),
        throwsA(
          isA<BillImportException>().having(
            (e) => e.code,
            'code',
            BillImportErrorCode.emptyFile,
          ),
        ),
      );
    });

    test('MlKitPdfBillExtractor validates magic header, empty bytes, and estimates page count', () async {
      const extractor = MlKitPdfBillExtractor();

      await expectLater(
        () => extractor.extractPages(Uint8List(0)),
        throwsA(
          isA<BillImportException>().having(
            (e) => e.code,
            'code',
            BillImportErrorCode.emptyFile,
          ),
        ),
      );

      await expectLater(
        () => extractor.extractPages(Uint8List.fromList(utf8.encode('NOT A PDF'))),
        throwsA(
          isA<BillImportException>().having(
            (e) => e.code,
            'code',
            BillImportErrorCode.corruptedSpreadsheet,
          ),
        ),
      );

      final fakePdfBytes = Uint8List.fromList(
        utf8.encode(
          '%PDF-1.7\n1 0 obj << /Type /Pages /Count 3 >> endobj\n'
          '2 0 obj << /Type /Page >> endobj\n'
          '3 0 obj << /Type /Page >> endobj\n'
          '4 0 obj << /Type /Page >> endobj\n',
        ),
      );
      expect(MlKitPdfBillExtractor.hasPdfMagicHeader(fakePdfBytes), isTrue);
      expect(MlKitPdfBillExtractor.estimatePageCount(fakePdfBytes), 3);
    });
  });
}
