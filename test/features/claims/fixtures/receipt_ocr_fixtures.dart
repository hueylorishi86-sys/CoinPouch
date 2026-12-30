/// Standard OCR test fixtures from `docs/DOMAIN_CONTRACTS.md` §3.2.3.
/// Used across `ReceiptParser` unit tests (`OCR-01..OCR-12`).
library;

/// Fixture 1: 中国全电（数电）电子普通发票（住宿）
const kFixtureCnEInvoiceLodging = '''
电子发票(普通发票)
发票号码: 26312000000188219402
开票日期: 2026年12月23日
购买方信息
名称: 上海星辰科技有限公司
统一社会信用代码/纳税人识别号: 91310000MA1K99887X
销售方信息
名称: 上海全季虹桥酒店管理有限公司
统一社会信用代码/纳税人识别号: 91310112MA1G66554Y
项目名称 规格型号 单位 数量 单价 金额 税率 税额
*住宿服务*住宿费 间夜 2 433.96 867.92 6% 52.08
合计 ¥867.92 ¥52.08
价税合计(大写) 玖佰贰拾圆整 (小写) ¥920.00
备注: 入住2026-12-21至2026-12-23
''';

/// Fixture 2: 中国传统增值税电子普通发票（餐饮，含全角符号与噪声空格）
const kFixtureCnLegacyVatMeal = '''
上海增值税电子普通发票
发票代码：031002300211
发票号码：88219405
开票日期：2026 年 12 月 23 日
购 买 方
名 称：上海星辰科技有限公司
纳税人识别号：91310000MA1K99887X
货物或应税劳务、服务名称
*餐饮服务*餐费 388.68 6% 23.32
价税合计（大写）肆佰壹拾贰圆整 （小写）￥ 412 . 00
销 售 方
名 称：上海外滩味觉餐饮有限公司 纳税人识别号：91310101MA1F123456
''';

/// Fixture 3: 滴滴出行电子行程单（多笔汇总）
const kFixtureDidiItinerary = '''
滴滴出行-电子行程单
申请日期: 2026-12-24
行程起止日期: 2026-12-20 至 2026-12-24
行程人手机号: 138****8888
共2笔行程，合计126.80元
序号 车型 上车时间 城市 起点 终点 里程(公里) 金额(元)
1 快车 12-20 08:30 上海市 虹桥国际机场 静安寺 14.2 58.30
2 专车 12-22 19:15 上海市 陆家嘴 虹桥火车站 21.5 68.50
''';

/// Fixture 4: 美国英文收据（含 Subtotal / Tax / Tip / Grand Total / 信用卡尾号陷阱）
const kFixtureUsEnglishReceipt = '''
BLUE BOTTLE COFFEE & BISTRO
768 Harrison St, San Francisco, CA
Receipt #: BBC-2026-99412
Date: Dec 24, 2026 09:42 AM
2x Latte                 11.00
2x Breakfast Sandwich    27.00
SUBTOTAL                 \$38.00
SALES TAX (8.55%)         \$3.25
TIP                       \$7.50
GRAND TOTAL              \$48.75
VISA CARD ENDING **** 4242
AMOUNT TENDERED          \$50.00
CHANGE                    \$1.25
THANK YOU!
''';

/// Fixture 5: 欧洲欧元收据（欧式逗号小数 + DD/MM/YYYY）
const kFixtureEuReceiptCommaDecimal = '''
HOTEL ADLON BERLIN GMBH
TAX INVOICE
Invoice No: BER-884120
Date: 24/12/2026
Room Charge 3 Nights    1.153,74 €
VAT 7%                     80,76 €
TOTAL DUE               1.234,50 €
''';

/// Fixture 6: 日本零小数币种收据（JPY）
const kFixtureJpReceiptZeroMinor = '''
JR EAST TRAVEL SERVICE
領収書 / RECEIPT
2026/12/24
Ref: JP-44109
Shinkansen Ticket        ¥3,500
TOTAL                    ¥3,500
''';

/// Fixture 7: 冲突/残缺 OCR（大小写金额不一致 + 模糊日期）
const kFixtureCnUppercaseMismatch = '''
电子发票(普通发票)
发票号码: 26312000000188219999
开票日期: 2026年12月24日
价税合计(大写) 壹佰贰拾捌元伍角整 (小写) ¥123.50
销售方信息
名称: 深圳测试科技有限公司
''';
