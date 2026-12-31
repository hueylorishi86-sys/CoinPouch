import 'dart:convert';
import 'dart:typed_data';

import 'package:charset/charset.dart';
import 'package:excel/excel.dart';

/// Realistic 2024–2026 Chinese & international bill statement fixtures used by
/// `IMP-01..IMP-13` parser and reader unit tests.
abstract final class BillTestFixtures {
  /// Realistic 17-line preamble + separator + 11-column WeChat Pay CSV
  /// (UTF-8 with BOM, `¥` amounts, trailing `\t` order IDs, `/` placeholders,
  /// neutral transfers, full refunds, standalone refund row, and partial refund).
  static Uint8List wechatCsvUtf8BomBytes() {
    const content = '''微信支付账单明细,,,,,,,,
微信昵称：[CoinPouch测试用户],,,,,,,,
起始时间：[2026-12-01 00:00:00] 终止时间：[2026-12-31 23:59:59],,,,,,,,
导出类型：[全部],,,,,,,,
导出时间：[2026-12-31 23:59:59],,,,,,,,
,,,,,,,,
共9笔记录,,,,,,,,
收入：2笔 1280.00元,,,,,,,,
支出：5笔 1518.30元,,,,,,,,
中性交易：2笔 500.00元,,,,,,,,
注：,,,,,,,,
1.充值/提现/理财通购买/零钱通存取/信用卡还款等交易，将计入中性交易,,,,,,,,
2.本明细仅展示当前账单中的交易，不包括已删除的记录,,,,,,,,
3.本明细仅供个人对账使用,,,,,,,,
,,,,,,,,
----------------------微信支付账单明细列表--------------------,,,,,,,,
交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注
2026-12-05 08:32:10,商户消费,瑞幸咖啡,生椰拿铁大杯,支出,¥35.80,零钱,支付成功,4200002310202612051111111111\t,M202612050001\t,/
2026-12-08 19:20:00,商户消费,苹果直营店,"AirPods, Pro 2",支出,"¥1,280.00",招商银行信用卡(5678),支付成功,4200002310202612082222222222\t,M202612080002\t,生日礼物
2026-12-10 12:00:00,微信红包,张三,/,收入,¥200.00,零钱,已存入零钱,4200002310202612103333333333\t,/\t,聚餐AA
2026-12-12 09:00:00,零钱提现,招商银行(1234),/,/,¥500.00,零钱,已到账,4200002310202612124444444444\t,/\t,/
2026-12-14 14:10:00,转入零钱通,零钱通,/,中性交易,¥300.00,工商银行储蓄卡(8888),支付成功,4200002310202612145555555555\t,/\t,/
2026-12-15 18:05:00,商户消费,优衣库官方旗舰店,羽绒服,支出,¥100.00,零钱通,已全额退款,4200002310202612156666666666\t,M202612150006\t,/
2026-12-16 10:00:00,商户消费退款,优衣库官方旗舰店,羽绒服退款,收入,¥100.00,零钱通,已退还,4200002310202612167777777777\t,M202612150006\t,/
2026-12-18 20:15:00,商户消费,美团外卖,双人烧烤套餐,支出,¥50.00,招商银行储蓄卡(1234),已退款(￥12.50),4200002310202612188888888888\t,M202612180008\t,少送一瓶饮料
2026-12-20 11:11:11,商户消费,美团外卖,已退完测试,支出,¥20.00,零钱,已退款(¥20.00),4200002310202612209999999999\t,M202612200009\t,/
''';
    final encoded = utf8.encode(content);
    return Uint8List.fromList(<int>[0xEF, 0xBB, 0xBF, ...encoded]);
  }

  /// Realistic WeChat Pay `.xlsx` workbook with 18 preamble rows + 11 columns
  /// including Excel [DateTimeCellValue], `¥` text cells, and [DoubleCellValue].
  static Uint8List wechatXlsxBytes() {
    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet() ?? 'Sheet1';
    final sheet = excel[defaultSheet];

    final preamble = <String>[
      '微信支付账单明细',
      '微信昵称：[CoinPouch测试用户]',
      '起始时间：[2026-12-01 00:00:00] 终止时间：[2026-12-31 23:59:59]',
      '导出类型：[全部]',
      '导出时间：[2026-12-31 23:59:59]',
      '',
      '共3笔记录',
      '收入：1笔 200.00元',
      '支出：2笔 1315.80元',
      '中性交易：0笔 0.00元',
      '注：',
      '1.充值/提现/理财通购买/零钱通存取/信用卡还款等交易，将计入中性交易',
      '2.本明细仅展示当前账单中的交易，不包括已删除的记录',
      '3.本明细仅供个人对账使用',
      '4.如有疑问请联系客服',
      '',
      '',
      '----------------------微信支付账单明细列表--------------------',
    ];

    for (var r = 0; r < preamble.length; r++) {
      if (preamble[r].isNotEmpty) {
        sheet.updateCell(
          CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: r),
          TextCellValue(preamble[r]),
        );
      }
    }

    const headers = <String>[
      '交易时间',
      '交易类型',
      '交易对方',
      '商品',
      '收/支',
      '金额(元)',
      '支付方式',
      '当前状态',
      '交易单号',
      '商户单号',
      '备注',
    ];
    final headerRow = preamble.length; // row 18
    for (var c = 0; c < headers.length; c++) {
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: c, rowIndex: headerRow),
        TextCellValue(headers[c]),
      );
    }

    void writeRow(int rowOffset, List<CellValue> values) {
      for (var c = 0; c < values.length; c++) {
        sheet.updateCell(
          CellIndex.indexByColumnRow(columnIndex: c, rowIndex: headerRow + rowOffset),
          values[c],
        );
      }
    }

    writeRow(1, <CellValue>[
      const DateTimeCellValue(
        year: 2026,
        month: 12,
        day: 5,
        hour: 8,
        minute: 32,
        second: 10,
      ),
      TextCellValue('商户消费'),
      TextCellValue('瑞幸咖啡'),
      TextCellValue('生椰拿铁大杯'),
      TextCellValue('支出'),
      TextCellValue('¥35.80'),
      TextCellValue('零钱'),
      TextCellValue('支付成功'),
      TextCellValue('4200002310202612051111111111\t'),
      TextCellValue('M202612050001\t'),
      TextCellValue('/'),
    ]);

    writeRow(2, <CellValue>[
      TextCellValue('2026-12-08 19:20:00'),
      TextCellValue('商户消费'),
      TextCellValue('苹果直营店'),
      TextCellValue('AirPods, Pro 2'),
      TextCellValue('支出'),
      const DoubleCellValue(1280.0),
      TextCellValue('招商银行信用卡(5678)'),
      TextCellValue('支付成功'),
      TextCellValue('4200002310202612082222222222\t'),
      TextCellValue('M202612080002\t'),
      TextCellValue('生日礼物'),
    ]);

    writeRow(3, <CellValue>[
      const DateCellValue(year: 2026, month: 12, day: 10),
      TextCellValue('微信红包'),
      TextCellValue('张三'),
      TextCellValue('/'),
      TextCellValue('收入'),
      const DoubleCellValue(200.0),
      TextCellValue('零钱'),
      TextCellValue('已存入零钱'),
      TextCellValue('4200002310202612103333333333\t'),
      TextCellValue('/'),
      TextCellValue('聚餐AA'),
    ]);

    return Uint8List.fromList(excel.encode()!);
  }

  /// Realistic 2024–2026 Alipay mobile GBK `.csv` with 24 preamble lines,
  /// 12 standard columns + trailing comma, `\t ` on 28-digit order IDs,
  /// `不计收支`, `交易关闭`, `退款成功`, and native `交易分类`.
  static Uint8List alipayGbkCsvBytes() {
    const content = '''------------------------------------------------------------------------------------
支付宝（中国）网络技术有限公司  电子客户回单
姓    名：测试用户
证件号码：310101********1234
支付宝账号：test@example.com
账单起始时间：[2026-12-01 00:00:00]
账单结束时间：[2026-12-31 23:59:59]
导出交易类型：[全部]
导出时间：[2026-12-31 23:59:59]
共7笔记录
已收入：1笔 8000.00元
已支出：3笔 359.50元
不计收支：3笔 1500.00元
特别提示：
1.本明细仅用于个人对账
2.不计收支包含余额宝转入转出、花呗还款等
3.如有疑问请致电95188
4.
5.
6.
7.
8.
---------------------------------支付宝交易明细列表------------------------------------
交易时间,交易分类,交易对方,对方账号,商品说明,收/支,金额,收/付款方式,交易状态,交易订单号,商家订单号,备注,
2026-12-02 12:15:00\t,餐饮美食,海底捞火锅,hdl@alipay.com,双人套餐,支出,268.50,余额宝,交易成功,2026120222001488881234567890\t ,S2026120201\t ,,
2026-12-03 08:40:12\t,交通出行,上海地铁,shmetro@alipay.com,地铁乘车,支出,5.00,花呗,交易成功,2026120322001488881234567891\t ,S2026120302\t ,通勤,
2026-12-05 10:00:00\t,收入,某某科技有限公司,hr@company.com,12月工资,收入,8000.00,招商银行储蓄卡(1234),交易成功,2026120522001488881234567892\t ,S2026120503\t ,,
2026-12-06 09:30:00\t,投资理财,天弘基金,th@alipay.com,余额宝-自动转入,不计收支,1000.00,余额,交易成功,2026120622001488881234567893\t ,S2026120604\t ,,
2026-12-07 14:00:00\t,日用百货,淘宝商家,tb@alipay.com,蓝牙键盘,支出,199.00,建设银行信用卡(4321),交易关闭,2026120722001488881234567894\t ,S2026120705\t ,,
2026-12-08 16:00:00\t,退款,淘宝商家,tb@alipay.com,退货退款,收入,86.00,&,退款成功,2026120822001488881234567895\t ,S2026120806\t ,,
2026-12-09 20:00:00\t,信用借还,花呗,hb@alipay.com,花呗主动还款,不计收支,500.00,余额,还款成功,2026120922001488881234567896\t ,S2026120907\t ,,
''';
    return Uint8List.fromList(gbk.encode(content));
  }

  /// Legacy Alipay web CSV with 4 preamble lines, `成功退款（元）` partial refund
  /// column, and trailing `--------` summary footer.
  static Uint8List alipayLegacyWebGbkCsvBytes() {
    const content = '''支付宝交易记录明细查询
账号:[test@example.com]
起始日期:[2026-12-01 00:00:00] 终止日期:[2026-12-31 23:59:59]
---------------------------------交易记录明细列表------------------------------------
交易号,商家订单号,交易创建时间,付款时间,最近修改时间,交易来源地,类型,交易对方,商品名称,金额（元）,收/支,交易状态,服务费（元）,成功退款（元）,备注,资金状态
2026121022001488880000000001\t ,M001\t ,2026-12-10 15:00:00 ,2026-12-10 15:01:00 ,2026-12-10 15:01:00 ,淘宝,即时到账,京东自营,办公文具套装,120.00,支出,交易成功,0.00,20.50,部分退货,已支出
2026121122001488880000000002\t ,M002\t ,2026-12-11 09:00:00 ,2026-12-11 09:00:10 ,2026-12-11 09:00:10 ,其他,即时到账,瑞幸咖啡,拿铁,18.00,支出,交易成功,0.00,0.00,,已支出
------------------------------------------------------------------------------------
共2笔记录
已收入:0笔 0.00元
已支出:2笔 138.00元
''';
    return Uint8List.fromList(gbk.encode(content));
  }

  /// Realistic Alipay `.xlsx` workbook.
  static Uint8List alipayXlsxBytes() {
    final excel = Excel.createExcel();
    final sheetName = excel.getDefaultSheet() ?? 'Sheet1';
    final sheet = excel[sheetName];

    sheet.updateCell(
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0),
      TextCellValue('支付宝（中国）网络技术有限公司 电子客户回单'),
    );
    sheet.updateCell(
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1),
      TextCellValue('---------------------------------支付宝交易明细列表------------------------------------'),
    );

    const headers = <String>[
      '交易时间',
      '交易分类',
      '交易对方',
      '对方账号',
      '商品说明',
      '收/支',
      '金额',
      '收/付款方式',
      '交易状态',
      '交易订单号',
      '商家订单号',
      '备注',
    ];
    for (var c = 0; c < headers.length; c++) {
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 2),
        TextCellValue(headers[c]),
      );
    }

    final row1 = <CellValue>[
      const DateTimeCellValue(year: 2026, month: 12, day: 15, hour: 10, minute: 30),
      TextCellValue('医疗健康'),
      TextCellValue('上海瑞金医院'),
      TextCellValue('rj@alipay.com'),
      TextCellValue('门诊挂号费'),
      TextCellValue('支出'),
      const DoubleCellValue(45.5),
      TextCellValue('余额'),
      TextCellValue('交易成功'),
      TextCellValue('2026121522001488881234567899\t'),
      TextCellValue('S999'),
      TextCellValue(''),
    ];
    for (var c = 0; c < row1.length; c++) {
      sheet.updateCell(
        CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 3),
        row1[c],
      );
    }

    return Uint8List.fromList(excel.encode()!);
  }

  /// CMB debit card CSV (signed single column: negative = expense, positive = income).
  static Uint8List cmbDebitCsvBytes() {
    const content = '''招商银行一卡通交易明细
卡号：621483******1234
起止日期：20261201-20261231
交易日期,交易时间,交易金额,联机余额,交易摘要,对方户名,交易备注,交易流水号
20261204,10:12:00,-38.00,15200.00,快捷支付,财付通-瑞幸咖啡,微信消费,CMB202612040001
20261215,17:30:00,25000.00,40200.00,代发工资,某某科技有限公司,12月薪资,CMB202612150002
20261220,09:00:00,-3000.00,37200.00,信用卡还款,招商银行信用卡,自动还款,CMB202612200003
''';
    return Uint8List.fromList(utf8.encode(content));
  }

  /// CMB credit card CSV (inverted sign: positive = expense, negative = refund/repayment).
  static Uint8List cmbCreditCardCsvBytes() {
    const content = '''招商银行信用卡账单明细
账户：招商银行信用卡(5678)
交易日,记账日,交易摘要,人民币金额,卡号末四位,交易地点
2026/12/06,2026/12/07,星巴克咖啡,42.50,5678,上海
2026/12/08,2026/12/09,Netflix.com,108.00,5678,US
2026/12/12,2026/12/13,支付宝-自动还款,-500.00,5678,上海
2026/12/18,2026/12/19,携程机票退款,-320.00,5678,上海
''';
    return Uint8List.fromList(utf8.encode(content));
  }

  /// ICBC GBK CSV with split debit/credit columns + multi-currency (`人民币`, `美元`).
  static Uint8List icbcMultiCurrencyGbkCsvBytes() {
    const content = '''中国工商银行历史明细清单
卡号：622202******8888
交易日期,摘要,交易场所,交易国家或地区简称,钞/汇,交易金额(支出),交易金额(收入),记账币种,对方户名,余额
20261201,消费,APPLE.COM/BILL,US,现汇,19.99,,美元,Apple Services,1000.00
20261205,网上消费,中石化加油站,CN,现钞,350.00,,人民币,中国石化,12450.00
20261210,转账存入,报销款,CN,现钞,,1200.50,人民币,公司财务部,13650.50
合计,,,,,369.99,1200.50,,,
''';
    return Uint8List.fromList(gbk.encode(content));
  }

  /// CCB CSV with split `支取金额` / `存入金额`.
  static Uint8List ccbCsvBytes() {
    const content = '''中国建设银行个人活期账户交易明细
交易日期,摘要,支取金额,存入金额,账户余额,对方单位名称/姓名,币别
20261203,消费,89.90,,9910.10,盒马鲜生,人民币
20261214,入账,,500.00,10410.10,稿费收入,人民币
''';
    return Uint8List.fromList(utf8.encode(content));
  }

  /// ABC CSV with signed single column.
  static Uint8List abcCsvBytes() {
    const content = '''中国农业银行借记卡交易明细
交易日期,交易时间,交易金额,本次余额,交易摘要,对方户名
2026-12-07,11:20:00,-128.00,8872.00,消费,国家电网电费
2026-12-15,08:00:00,6800.00,15672.00,工资,某某企业工资
''';
    return Uint8List.fromList(utf8.encode(content));
  }

  /// BOC CSV with `起息日`, `支出(借方)`, `收入(贷方)`, `币别`.
  static Uint8List bocCsvBytes() {
    const content = '''中国银行个人交易流水
交易日期,起息日,币别,钞/汇,支出(借方),收入(贷方),余额,交易摘要,对方名称
2026/12/09,2026/12/09,港币,汇,250.00,,5000.00,刷卡消费,香港机场免税店
2026/12/11,2026/12/11,日元,汇,3500,,100000,刷卡消费,7-Eleven Tokyo
''';
    return Uint8List.fromList(utf8.encode(content));
  }

  /// BoCom CSV with direction flag column `借贷标志` (`借`/`贷`) + unsigned `交易金额`.
  static Uint8List bocomCsvBytes() {
    const content = '''交通银行账户明细查询
交易日期,借贷标志,交易金额,账户余额,对方行名,对方户名,交易摘要
2026年12月8日,借,65.00,4935.00,招商银行,滴滴出行,网联快捷支付
2026年12月20日,贷,1500.00,6435.00,工商银行,项目奖金,奖金发放
''';
    return Uint8List.fromList(utf8.encode(content));
  }

  /// Generic English bank CSV (Chase/Wise style: `MM/DD/YYYY`, `Debit`/`Credit`, `USD`).
  static Uint8List englishBankCsvBytes() {
    const content = '''Transaction Date,Description,Debit,Credit,Currency,Reference
12/04/2026,STARBUCKS STORE 1234,6.75,,USD,REF-1001
12/15/2026,ACME CORP PAYROLL,,4500.00,USD,REF-1002
12/22/2026,OPENAI CHATGPT PLUS,20.00,,USD,REF-1003
''';
    return Uint8List.fromList(utf8.encode(content));
  }

  /// Non-standard custom-header bank CSV that triggers `requiresManualMapping == true`.
  static Uint8List unrecognizedCustomCsvBytes() {
    const content = '''ColA,ColB,ColC,ColD
2026-12-01,Coffee Shop,-24.50,CNY
2026-12-02,Client Bonus,800.00,CNY
''';
    return Uint8List.fromList(utf8.encode(content));
  }
}
