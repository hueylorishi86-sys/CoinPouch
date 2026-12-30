/// Pure-Dart 1-line smart input parser for 「随心记」 quick bookkeeping and
/// voice-to-text input.
///
/// Parses concise natural-language inputs such as:
/// - `"午饭 25"` / `"25 午饭"`
/// - `"咖啡 18.5"` → `food` + `subCategory: '咖啡奶茶'`
/// - `"烧烤 88"` → `food` + `subCategory: ''`, `notes: '烧烤'`
/// - `"咖啡 十八块五"` / `"打车 二十五元"` / `"买菜 一百二"` / `"房租 一千五"`
/// - `"收入 工资 8500"` / `"+200 红包"`
/// - `"打车 14.8 微信"`
/// - `"28.5"`
///
/// Strictly zero floating-point monetary arithmetic (all parsing uses exact
/// integer [Money.tryParse] and string/integer Chinese numeral conversion)
/// and ZERO Flutter UI imports.
library;

import '../../../core/domain/enums.dart';
import '../../../core/money/money.dart';
import '../../bill_import/domain/bill_category_classifier.dart';
import '../../bill_import/domain/bill_import_models.dart'
    show BillCategoryClassifier;

/// Parsed result returned by [QuickNoteParser.parse].
final class QuickNoteParseResult {
  const QuickNoteParseResult({
    required this.amountMinor,
    required this.currencyCode,
    required this.type,
    required this.category,
    this.subCategory = '',
    required this.merchant,
    this.notes = '',
    this.account,
    this.rawInput = '',
  });

  final int amountMinor;
  final String currencyCode;
  final LedgerTransactionType type;
  final LedgerCategory category;
  final String subCategory;
  final String merchant;
  final String notes;
  final PaymentAccount? account;
  final String rawInput;

  Money get amount =>
      Money(amountMinor: amountMinor, currencyCode: currencyCode);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is QuickNoteParseResult &&
          other.amountMinor == amountMinor &&
          other.currencyCode == currencyCode &&
          other.type == type &&
          other.category == category &&
          other.subCategory == subCategory &&
          other.merchant == merchant &&
          other.notes == notes &&
          other.account == account &&
          other.rawInput == rawInput;

  @override
  int get hashCode => Object.hash(
    amountMinor,
    currencyCode,
    type,
    category,
    subCategory,
    merchant,
    notes,
    account,
    rawInput,
  );

  @override
  String toString() =>
      'QuickNoteParseResult(amount: $amountMinor $currencyCode, type: ${type.dbValue}, category: ${category.dbValue}, subCategory: "$subCategory", merchant: "$merchant", notes: "$notes", account: ${account?.dbValue})';
}

final class _CategorySubRule {
  const _CategorySubRule({
    required this.category,
    required this.subCategory,
    required this.keywords,
  });

  final LedgerCategory category;
  final String subCategory;
  final List<String> keywords;
}

/// Stateless pure-Dart parser for 1-line 「随心记」 and voice entries.
final class QuickNoteParser {
  const QuickNoteParser({
    this._classifier = const DefaultBillCategoryClassifier(),
  });

  final BillCategoryClassifier _classifier;

  static final RegExp _standaloneAmountRegex = RegExp(
    r'^([+-])?(?:[¥￥$€£])?(\d+(?:,\d{3})*(?:\.\d+)?)(?:块钱|元|块)?$',
  );

  static final RegExp _embeddedAmountRegex = RegExp(
    r'([+-])?(?:[¥￥$€£])?(\d+(?:,\d{3})*(?:\.\d+)?)(?:块钱|元|块)?',
  );

  /// Mixed Arabic + Chinese money forms like `"18块半"`, `"18块5"`, `"3块8毛"`, `"3块8毛5"`, `"5毛"`.
  static final RegExp _mixedArabicYuanHalfRegex = RegExp(
    r'([+-])?(\d+)(?:块|元)半',
  );
  static final RegExp _mixedArabicYuanMaoRegex = RegExp(
    r'([+-])?(\d+)(?:块|元)(?:(零)(\d)(?:分钱?)?|(\d)(?:(?:毛钱|毛|角)(?:(\d)(?:分钱?)?)?|(?:(\d)分钱?)?))',
  );
  static final RegExp _mixedArabicMaoOnlyRegex = RegExp(
    r'([+-])?(\d)(?:毛钱|毛|角)(?:(\d)(?:分钱?)?)?',
  );

  /// Spoken Chinese money forms with explicit currency unit (`块`/`元`/`毛`/`角`/`分`/`半`).
  static final RegExp _spokenChineseCurrencyRegex = RegExp(
    r'([+-])?([零〇一二两三四五六七八九十百千万]+(?:点[零〇一二两三四五六七八九]+)?)(?:块钱|块|元)(?:(半)|(零)([一二两三四五六七八九])(?:分钱?)?|([一二两三四五六七八九])分钱?|([一二两三四五六七八九])(?:(?:毛钱|毛|角)(?:([一二两三四五六七八九])(?:分钱?)?)?|(?:([一二两三四五六七八九])分钱?)?))?',
  );

  static final RegExp _spokenChineseSubUnitOnlyRegex = RegExp(
    r'([+-])?([一二两三四五六七八九])(?:毛钱|毛|角)(?:([一二两三四五六七八九])(?:分钱?)?)?',
  );

  /// Spoken Chinese decimal with `点`, e.g. `"十八点五"`.
  static final RegExp _spokenChineseDecimalRegex = RegExp(
    r'([+-])?([零〇一二两三四五六七八九十百千万]+)点([零〇一二两三四五六七八九]+)',
  );

  /// Spoken Chinese standalone integer token, e.g. `"午饭 二十五"`, `"买菜 一百二"`, `"房租 一千五"`.
  static final RegExp _spokenChineseStandaloneNumberRegex = RegExp(
    r'^([+-])?([零〇一二两三四五六七八九十百千万]+)$',
  );

  /// Spoken Chinese trailing integer at the end of a compact phrase without space,
  /// e.g. `"午饭二十五"`, `"买菜一百二"`, `"房租一千五"`.
  static final RegExp _spokenChineseTrailingCompoundRegex = RegExp(
    r'([+-])?([一二两三四五六七八九十百千万]*[十百千万][零〇一二两三四五六七八九十百千万]*)$',
  );

  static final RegExp _pureAsciiWord = RegExp(r'^[a-z0-9]+$');

  static const Set<String> _incomeDirectionTokens = <String>{
    '收入',
    '进账',
    '收款',
    '入账',
    '赚了',
    'income',
    'in',
  };

  static const Set<String> _expenseDirectionTokens = <String>{
    '支出',
    '花了',
    '消费',
    '买了',
    'expense',
    'out',
  };

  static const Map<String, PaymentAccount> _accountTokenMap =
      <String, PaymentAccount>{
        '微信': PaymentAccount.wechat,
        '微信支付': PaymentAccount.wechat,
        '零钱': PaymentAccount.wechat,
        'wechat': PaymentAccount.wechat,
        'wx': PaymentAccount.wechat,
        '支付宝': PaymentAccount.alipay,
        '花呗': PaymentAccount.alipay,
        '余额宝': PaymentAccount.alipay,
        'alipay': PaymentAccount.alipay,
        '银行卡': PaymentAccount.bankCard,
        '储蓄卡': PaymentAccount.bankCard,
        '借记卡': PaymentAccount.bankCard,
        'bank': PaymentAccount.bankCard,
        'debit': PaymentAccount.bankCard,
        '信用卡': PaymentAccount.creditCard,
        'credit': PaymentAccount.creditCard,
        '现金': PaymentAccount.cash,
        'cash': PaymentAccount.cash,
      };

  /// Tokens that can be EITHER a payment account (when paired with another
  /// merchant like `"午饭 25 花呗"`) OR a standalone repayment merchant
  /// (`"花呗 500"`).
  static const Set<String> _ambiguousAccountMerchantTokens = <String>{
    '花呗',
  };

  /// Ordered specific sub-category classification rules spanning all 21 v3
  /// expense categories. More specific rules appear earlier to avoid shadowing.
  static const List<_CategorySubRule> _expenseSubCategoryRules =
      <_CategorySubRule>[
        // ---- Repayment (check before shopping/housing so 房贷/车贷/白条/花呗 win) ----
        _CategorySubRule(
          category: LedgerCategory.repayment,
          subCategory: '抖音月付',
          keywords: ['抖音月付'],
        ),
        _CategorySubRule(
          category: LedgerCategory.repayment,
          subCategory: '京东白条',
          keywords: ['京东白条', '白条'],
        ),
        _CategorySubRule(
          category: LedgerCategory.repayment,
          subCategory: '花呗',
          keywords: ['还花呗', '花呗还款', '花呗'],
        ),
        _CategorySubRule(
          category: LedgerCategory.repayment,
          subCategory: '车贷',
          keywords: ['车贷', '还车贷', 'auto loan'],
        ),
        _CategorySubRule(
          category: LedgerCategory.repayment,
          subCategory: '房贷',
          keywords: ['房贷', '还房贷', '按揭', 'mortgage'],
        ),
        _CategorySubRule(
          category: LedgerCategory.repayment,
          subCategory: '消费还款',
          keywords: ['还信用卡', '信用卡还款', '消费贷', '借呗', '微粒贷', '分期还款'],
        ),

        // ---- Red Packet ----
        _CategorySubRule(
          category: LedgerCategory.redPacket,
          subCategory: '微信红包',
          keywords: ['微信红包', '发红包'],
        ),
        _CategorySubRule(
          category: LedgerCategory.redPacket,
          subCategory: '节日红包',
          keywords: ['压岁钱', '过年红包', '节日红包', '春节红包', '中秋红包'],
        ),
        _CategorySubRule(
          category: LedgerCategory.redPacket,
          subCategory: '喜事红包',
          keywords: ['结婚红包', '满月红包', '喜事红包', '生日红包'],
        ),
        _CategorySubRule(
          category: LedgerCategory.redPacket,
          subCategory: '群红包',
          keywords: ['群红包'],
        ),

        // ---- Transfer ----
        _CategorySubRule(
          category: LedgerCategory.transfer,
          subCategory: '亲友转账',
          keywords: ['亲友转账', '给朋友转账', '转给朋友', '转给家人'],
        ),
        _CategorySubRule(
          category: LedgerCategory.transfer,
          subCategory: '银行转账',
          keywords: ['银行转账', '跨行转账', '网银转账'],
        ),
        _CategorySubRule(
          category: LedgerCategory.transfer,
          subCategory: '零钱转出',
          keywords: ['零钱转出', '提现手续费'],
        ),
        _CategorySubRule(
          category: LedgerCategory.transfer,
          subCategory: '生活费',
          keywords: ['生活费', '家用'],
        ),

        // ---- Investment Expense ----
        _CategorySubRule(
          category: LedgerCategory.investExpense,
          subCategory: '基金',
          keywords: ['买基金', '基金定投', '基金', 'etf'],
        ),
        _CategorySubRule(
          category: LedgerCategory.investExpense,
          subCategory: '股票',
          keywords: ['买股票', '股票', '证券', 'stock'],
        ),
        _CategorySubRule(
          category: LedgerCategory.investExpense,
          subCategory: '黄金',
          keywords: ['买黄金', '黄金', '金条', '积存金', 'gold'],
        ),
        _CategorySubRule(
          category: LedgerCategory.investExpense,
          subCategory: '保险',
          keywords: ['重疾险', '意外险', '寿险', '车险', '商业保险', '保险'],
        ),

        // ---- Pets ----
        _CategorySubRule(
          category: LedgerCategory.pets,
          subCategory: '宠物主粮',
          keywords: ['猫粮', '狗粮', '宠物主粮', '宠粮', '罐头猫', '猫罐头'],
        ),
        _CategorySubRule(
          category: LedgerCategory.pets,
          subCategory: '宠物零食',
          keywords: ['猫条', '宠物零食', '冻干', '狗咬胶'],
        ),
        _CategorySubRule(
          category: LedgerCategory.pets,
          subCategory: '宠物医疗',
          keywords: ['宠物医院', '宠物疫苗', '驱虫', '宠物绝育', '宠物看病', 'vet'],
        ),
        _CategorySubRule(
          category: LedgerCategory.pets,
          subCategory: '洗护用品',
          keywords: ['猫砂', '宠物洗澡', '宠物美容', '宠物用品', '牵引绳'],
        ),

        // ---- Parenting ----
        _CategorySubRule(
          category: LedgerCategory.parenting,
          subCategory: '奶粉尿布',
          keywords: ['奶粉', '纸尿裤', '尿不湿', '拉拉裤', '辅食'],
        ),
        _CategorySubRule(
          category: LedgerCategory.parenting,
          subCategory: '绘本玩具',
          keywords: ['绘本', '儿童玩具', '乐高', '积木'],
        ),
        _CategorySubRule(
          category: LedgerCategory.parenting,
          subCategory: '早教托管',
          keywords: ['早教', '托育', '托管', '幼儿园'],
        ),
        _CategorySubRule(
          category: LedgerCategory.parenting,
          subCategory: '童装用品',
          keywords: ['童装', '婴儿车', '安全座椅', '奶瓶'],
        ),

        // ---- Beauty ----
        _CategorySubRule(
          category: LedgerCategory.beauty,
          subCategory: '美发造型',
          keywords: ['理发', '剪发', '剪头发', '烫发', '染发', '美发', '洗剪吹', 'haircut'],
        ),
        _CategorySubRule(
          category: LedgerCategory.beauty,
          subCategory: '美甲美睫',
          keywords: ['美甲', '美睫', '种睫毛', '修眉'],
        ),
        _CategorySubRule(
          category: LedgerCategory.beauty,
          subCategory: '医美SPA',
          keywords: ['医美', '光子嫩肤', '水光针', '美容院', '美容spa'],
        ),
        _CategorySubRule(
          category: LedgerCategory.beauty,
          subCategory: '护肤护理',
          keywords: ['护肤', '面膜', '面霜', '精华', '防晒霜', '洁面'],
        ),

        // ---- Food (exact 5 sub-categories) ----
        _CategorySubRule(
          category: LedgerCategory.food,
          subCategory: '咖啡奶茶',
          keywords: [
            '咖啡',
            '拿铁',
            '美式',
            '星巴克',
            '瑞幸',
            '库迪',
            '奶茶',
            '霸王茶姬',
            '喜茶',
            '奈雪',
            '蜜雪冰城',
            '茶百道',
            '古茗',
            '一点点',
            '果茶',
            'coffee',
            'cafe',
            'starbucks',
            'luckin',
            'latte',
            'milk tea',
          ],
        ),
        _CategorySubRule(
          category: LedgerCategory.food,
          subCategory: '早午晚餐',
          keywords: [
            '早饭',
            '早餐',
            '午饭',
            '午餐',
            '晚饭',
            '晚餐',
            '工作餐',
            '快餐',
            '盒饭',
            '盖浇饭',
            '外卖',
            '美团外卖',
            '饿了么',
            '食堂',
            '肯德基',
            '麦当劳',
            'breakfast',
            'lunch',
            'dinner',
            'kfc',
            'mcdonald',
          ],
        ),
        _CategorySubRule(
          category: LedgerCategory.food,
          subCategory: '烟酒茶叶',
          keywords: ['香烟', '买烟', '白酒', '红酒', '啤酒', '威士忌', '茶叶', '普洱', '龙井', '铁观音'],
        ),
        _CategorySubRule(
          category: LedgerCategory.food,
          subCategory: '水果零食',
          keywords: [
            '水果',
            '零食',
            '坚果',
            '薯片',
            '糖果',
            '巧克力',
            '草莓',
            '西瓜',
            '车厘子',
            '芒果',
            '百果园',
            '良品铺子',
            '三只松鼠',
            'snack',
            'fruit',
          ],
        ),
        _CategorySubRule(
          category: LedgerCategory.food,
          subCategory: '烹饪食材',
          keywords: [
            '买菜',
            '菜市场',
            '食材',
            '蔬菜',
            '猪肉',
            '牛肉',
            '羊肉',
            '鸡肉',
            '海鲜',
            '鸡蛋',
            '大米',
            '面粉',
            '食用油',
            '调味品',
            '调料',
            '叮咚买菜',
            '朴朴',
            '盒马',
            'groceries',
          ],
        ),

        // ---- Telecom ----
        _CategorySubRule(
          category: LedgerCategory.telecom,
          subCategory: '手机话费',
          keywords: ['话费', '充话费', '手机费', '中国移动', '中国联通', '中国电信', 'mobile bill'],
        ),
        _CategorySubRule(
          category: LedgerCategory.telecom,
          subCategory: '宽带网费',
          keywords: ['宽带', '网费', '光纤', 'wifi费', 'broadband', 'internet'],
        ),
        _CategorySubRule(
          category: LedgerCategory.telecom,
          subCategory: '流量包',
          keywords: ['流量包', '流量费', '漫游流量'],
        ),
        _CategorySubRule(
          category: LedgerCategory.telecom,
          subCategory: '云存储',
          keywords: ['icloud', '百度网盘', '夸克网盘', '云盘', '云存储'],
        ),

        // ---- Transport (exact 6 sub-categories) ----
        _CategorySubRule(
          category: LedgerCategory.transport,
          subCategory: '公交地铁',
          keywords: [
            '地铁',
            '公交',
            '公交卡',
            '乘车码',
            '一卡通',
            '交通卡',
            '地铁票',
            '美团单车',
            '哈啰单车',
            '青桔',
            '共享单车',
            'subway',
            'metro',
            'bus',
          ],
        ),
        _CategorySubRule(
          category: LedgerCategory.transport,
          subCategory: '打车租车',
          keywords: [
            '打车',
            '滴滴',
            '高德打车',
            '出租车',
            '网约车',
            '曹操出行',
            't3出行',
            '神州租车',
            '一嗨租车',
            '租车',
            'didi',
            'taxi',
            'uber',
            'lyft',
          ],
        ),
        _CategorySubRule(
          category: LedgerCategory.transport,
          subCategory: '火车飞机',
          keywords: [
            '高铁',
            '动车',
            '火车票',
            '12306',
            '机票',
            '飞机票',
            '国航',
            '东航',
            '南航',
            '海航',
            '航空',
            'flight',
            'train',
          ],
        ),
        _CategorySubRule(
          category: LedgerCategory.transport,
          subCategory: '保养修车',
          keywords: ['保养', '修车', '洗车', '换轮胎', '4s店', '年检'],
        ),
        _CategorySubRule(
          category: LedgerCategory.transport,
          subCategory: '加油充电',
          keywords: ['加油', '油费', '中石化', '中石油', '充电桩', '汽车充电', '特来电', '星星充电', 'gas', 'fuel'],
        ),
        _CategorySubRule(
          category: LedgerCategory.transport,
          subCategory: '停车费',
          keywords: ['停车费', '停车', '过路费', '高速费', 'etc', 'parking'],
        ),

        // ---- Housing (exact 4 sub-categories) ----
        _CategorySubRule(
          category: LedgerCategory.housing,
          subCategory: '房租物业',
          keywords: ['房租', '租金', '交房租', '物业费', '物业管理', '自如', '链家', 'rent', 'hoa'],
        ),
        _CategorySubRule(
          category: LedgerCategory.housing,
          subCategory: '水电燃气',
          keywords: ['水费', '电费', '水电费', '燃气费', '燃气', '煤气费', '煤气', '供暖费', '暖气费', '国家电网'],
        ),
        _CategorySubRule(
          category: LedgerCategory.housing,
          subCategory: '维修清洁',
          keywords: ['家电维修', '通下水道', '换锁', '开锁', '房屋维修', '室内清洁'],
        ),
        _CategorySubRule(
          category: LedgerCategory.housing,
          subCategory: '家具软装',
          keywords: ['家具', '宜家', '沙发', '床垫', '窗帘', '软装', 'ikea', 'furniture'],
        ),

        // ---- Travel (exact 4 sub-categories) ----
        _CategorySubRule(
          category: LedgerCategory.travel,
          subCategory: '酒店住宿',
          keywords: ['酒店', '民宿', '住宿', '全季', '亚朵', '汉庭', '如家', '万豪', '希尔顿', 'hotel', 'airbnb'],
        ),
        _CategorySubRule(
          category: LedgerCategory.travel,
          subCategory: '景点门票',
          keywords: ['门票', '景区', '景点', '迪士尼', '环球影城', '博物馆', '游乐园'],
        ),
        _CategorySubRule(
          category: LedgerCategory.travel,
          subCategory: '美食特产',
          keywords: ['特产', '伴手礼', '旅行美食'],
        ),
        _CategorySubRule(
          category: LedgerCategory.travel,
          subCategory: '旅行交通',
          keywords: ['携程', '去哪儿', '飞猪', '同程', '接机', '送机', '跟团游', '旅行交通'],
        ),

        // ---- Entertainment (exact 6 sub-categories) ----
        _CategorySubRule(
          category: LedgerCategory.entertainment,
          subCategory: '电影',
          keywords: ['电影', '电影票', '影院', '影城', '猫眼', '淘票票', '万达电影', 'movie', 'cinema'],
        ),
        _CategorySubRule(
          category: LedgerCategory.entertainment,
          subCategory: '运动健身',
          keywords: ['健身', '健身房', '游泳', '羽毛球', '篮球', '瑜伽', '普拉提', '乐刻', 'keep', 'gym'],
        ),
        _CategorySubRule(
          category: LedgerCategory.entertainment,
          subCategory: '足浴按摩',
          keywords: ['足浴', '按摩', '推拿', '采耳', '洗脚', '汗蒸', '洗浴', 'massage'],
        ),
        _CategorySubRule(
          category: LedgerCategory.entertainment,
          subCategory: '歌舞演出',
          keywords: ['演唱会', '话剧', '音乐会', '脱口秀', '演出', '大麦', 'ktv', 'concert'],
        ),
        _CategorySubRule(
          category: LedgerCategory.entertainment,
          subCategory: '游戏影音',
          keywords: [
            'steam',
            'switch',
            '任天堂',
            '游戏',
            '充值游戏',
            '王者荣耀',
            '米哈游',
            '腾讯视频',
            '爱奇艺',
            '优酷',
            'b站大会员',
            'netflix',
            'spotify',
          ],
        ),
        _CategorySubRule(
          category: LedgerCategory.entertainment,
          subCategory: '约会',
          keywords: ['约会', '密室', '剧本杀', '桌游'],
        ),

        // ---- Health ----
        _CategorySubRule(
          category: LedgerCategory.health,
          subCategory: '体检牙科',
          keywords: ['体检', '牙科', '口腔', '洗牙', '补牙', '正畸', '拔牙', '美年大健康', 'dental'],
        ),
        _CategorySubRule(
          category: LedgerCategory.health,
          subCategory: '看病就医',
          keywords: ['医院', '看病', '挂号', '诊所', '门诊', '急诊', '住院', 'hospital', 'clinic'],
        ),
        _CategorySubRule(
          category: LedgerCategory.health,
          subCategory: '买药保健',
          keywords: ['买药', '药店', '药房', '大药房', '感冒药', '维生素', '保健品', 'pharmacy'],
        ),
        _CategorySubRule(
          category: LedgerCategory.health,
          subCategory: '医疗保险',
          keywords: ['医疗保险', '百万医疗', '医保缴费'],
        ),

        // ---- Education (exact 4 sub-categories) ----
        _CategorySubRule(
          category: LedgerCategory.education,
          subCategory: '学费',
          keywords: ['学费', '学杂费', 'tuition'],
        ),
        _CategorySubRule(
          category: LedgerCategory.education,
          subCategory: '培训考试',
          keywords: ['培训', '网课', '课程', '考试', '报名费', '驾校', '雅思', '托福', '考研', '考公', 'coursera', 'udemy'],
        ),
        _CategorySubRule(
          category: LedgerCategory.education,
          subCategory: '家教补习',
          keywords: ['家教', '补习', '辅导班', '兴趣班'],
        ),
        _CategorySubRule(
          category: LedgerCategory.education,
          subCategory: '书报杂志',
          keywords: ['买书', '书店', '教材', '杂志', '报纸', '当当', '微信读书', '得到', 'kindle', 'bookstore'],
        ),

        // ---- Social (exact 4 sub-categories) ----
        _CategorySubRule(
          category: LedgerCategory.social,
          subCategory: '份子钱',
          keywords: ['份子钱', '随礼', '礼金'],
        ),
        _CategorySubRule(
          category: LedgerCategory.social,
          subCategory: '孝敬长辈',
          keywords: ['孝敬', '给爸妈', '给父母', '孝敬长辈', '给爷爷', '给奶奶'],
        ),
        _CategorySubRule(
          category: LedgerCategory.social,
          subCategory: '慈善捐款',
          keywords: ['捐款', '公益', '慈善', '水滴筹', '轻松筹'],
        ),
        _CategorySubRule(
          category: LedgerCategory.social,
          subCategory: '请客送礼',
          keywords: ['请客', '送礼', '礼物', '鲜花', '花束', 'gift'],
        ),

        // ---- Daily ----
        _CategorySubRule(
          category: LedgerCategory.daily,
          subCategory: '快递邮寄',
          keywords: ['快递', '寄快递', '顺丰', '圆通', '中通', '韵达', '邮政', '邮费', '菜鸟驿站'],
        ),
        _CategorySubRule(
          category: LedgerCategory.daily,
          subCategory: '清洁洗护',
          keywords: ['洗发水', '沐浴露', '牙膏', '牙刷', '洗衣液', '洗洁精', '洗手液', '卫生纸', '纸巾', '抽纸'],
        ),
        _CategorySubRule(
          category: LedgerCategory.daily,
          subCategory: '家居耗材',
          keywords: ['垃圾袋', '保鲜膜', '电池', '灯泡', '拖把', '扫把'],
        ),
        _CategorySubRule(
          category: LedgerCategory.daily,
          subCategory: '日用百货',
          keywords: ['日用品', '日用百货', '名创优品', '无印良品', '屈臣氏', '杂货'],
        ),

        // ---- Service ----
        _CategorySubRule(
          category: LedgerCategory.service,
          subCategory: '家政保洁',
          keywords: ['保洁', '家政', '钟点工', '阿姨', '擦玻璃'],
        ),
        _CategorySubRule(
          category: LedgerCategory.service,
          subCategory: '洗衣护理',
          keywords: ['干洗', '洗衣店', '洗鞋', '改衣服', '裁缝'],
        ),
        _CategorySubRule(
          category: LedgerCategory.service,
          subCategory: '维修服务',
          keywords: ['修手机', '修电脑', '维修服务', '上门维修'],
        ),
        _CategorySubRule(
          category: LedgerCategory.service,
          subCategory: '跑腿代办',
          keywords: ['跑腿', '闪送', '达达', '代办', '打印', '复印'],
        ),
        _CategorySubRule(
          category: LedgerCategory.service,
          subCategory: '会员服务',
          keywords: ['88vip', '京东plus', '山姆会员费', '会员费', '会员续费', 'chatgpt', 'openai', 'claude', 'cursor'],
        ),

        // ---- Consumption ----
        _CategorySubRule(
          category: LedgerCategory.consumption,
          subCategory: '便利店',
          keywords: ['便利店', '7-11', '7eleven', '全家', '罗森', '美宜佳', '喜士多', 'familymart', 'lawson'],
        ),
        _CategorySubRule(
          category: LedgerCategory.consumption,
          subCategory: '商超购物',
          keywords: ['超市', '沃尔玛', '永辉', '大润发', '山姆', '开市客', 'walmart', 'costco'],
        ),
        _CategorySubRule(
          category: LedgerCategory.consumption,
          subCategory: '自动售货',
          keywords: ['售货机', '自动售货', '扭蛋'],
        ),

        // ---- Shopping (exact 6 sub-categories) ----
        _CategorySubRule(
          category: LedgerCategory.shopping,
          subCategory: '穿搭',
          keywords: ['衣服', '外套', '裤子', '裙子', '鞋子', '运动鞋', '卫衣', '衬衫', '穿搭', '优衣库', 'zara', 'uniqlo', '得物'],
        ),
        _CategorySubRule(
          category: LedgerCategory.shopping,
          subCategory: '美妆',
          keywords: ['口红', '粉底', '眼影', '香水', '化妆品', '美妆', '彩妆', '卸妆'],
        ),
        _CategorySubRule(
          category: LedgerCategory.shopping,
          subCategory: '手机数码',
          keywords: ['手机', '耳机', '充电器', '数据线', '键盘', '鼠标', '平板', '电脑', '相机', '数码', 'iphone', 'ipad', 'macbook', '小米', '华为'],
        ),
        _CategorySubRule(
          category: LedgerCategory.shopping,
          subCategory: '母婴玩具',
          keywords: ['母婴', '玩偶', '手办', '盲盒', '泡泡玛特'],
        ),
        _CategorySubRule(
          category: LedgerCategory.shopping,
          subCategory: '家居家电',
          keywords: ['家电', '吹风机', '电饭煲', '空气炸锅', '加湿器', '台灯', '吸尘器', '冰箱', '洗衣机', '空调'],
        ),
        _CategorySubRule(
          category: LedgerCategory.shopping,
          subCategory: '图书文具',
          keywords: ['文具', '笔记本', '签字笔', '钢笔', '文件夹', '胶带', '便签'],
        ),
      ];

  /// Major-category-only fallback keywords (match major category cleanly while
  /// leaving `subCategory == ''` so item text becomes `notes`).
  static const Map<LedgerCategory, List<String>> _majorOnlyExpenseKeywords =
      <LedgerCategory, List<String>>{
        LedgerCategory.food: [
          '烧烤',
          '火锅',
          '聚餐',
          '夜宵',
          '宵夜',
          '吃饭',
          '点餐',
          '餐馆',
          '饭店',
          '餐厅',
          '海底捞',
          '麻辣烫',
          '面条',
          '拉面',
          '米线',
          '饺子',
          '包子',
          '烧麦',
          '汉堡',
          '披萨',
          '寿司',
          '料理',
          '面包',
          '蛋糕',
          '甜品',
          '烘焙',
          '饮料',
          '餐饮',
          'restaurant',
          'bbq',
          'hotpot',
          'bakery',
        ],
        LedgerCategory.transfer: ['转账', '转钱'],
        LedgerCategory.daily: ['日用', '生活日用'],
        LedgerCategory.service: ['服务费', '人工费'],
        LedgerCategory.consumption: ['小卖部', '零花', '消费'],
        LedgerCategory.shopping: ['淘宝', '天猫', '京东', '拼多多', '网购', '购物', '百货', 'amazon', 'shopping'],
        LedgerCategory.housing: ['住房', '装修', '五金'],
        LedgerCategory.transport: ['车费', '交通', '出行', '骑车', '单车'],
        LedgerCategory.telecom: ['通讯', '电信', '联通', '移动'],
        LedgerCategory.entertainment: ['娱乐', '玩乐', '桌球', '台球', '网吧', '游乐'],
        LedgerCategory.health: ['医疗', '看医生', '核酸', '理疗', '中医'],
        LedgerCategory.education: ['教育', '学习', '听课'],
        LedgerCategory.redPacket: ['红包'],
        LedgerCategory.travel: ['旅游', '旅行', '出游', '度假'],
        LedgerCategory.investExpense: ['投资', '理财', '定投'],
        LedgerCategory.repayment: ['还款', '还贷', '分期'],
        LedgerCategory.beauty: ['美容', '造型'],
        LedgerCategory.parenting: ['亲子', '宝宝', '育儿', '小孩'],
        LedgerCategory.social: ['人情', '社交', '聚会'],
        LedgerCategory.pets: ['宠物', '撸猫', '撸狗', '猫咪', '狗狗', 'pet'],
      };

  /// Parses [input] into an exact-integer [QuickNoteParseResult], or returns
  /// `null` if no valid positive amount can be extracted.
  QuickNoteParseResult? parse(
    String input, {
    String defaultCurrency = 'CNY',
  }) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      return null;
    }

    final currencyCode = CurrencyRegistry.of(defaultCurrency).code;
    final normalized = _normalizeSpokenNumbers(_normalizePunctuation(trimmed));
    final tokens = normalized
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList(growable: true);
    if (tokens.isEmpty) {
      return null;
    }

    // 1. Extract exact amount token (preferring standalone token).
    int? amountTokenIndex;
    String? signChar;
    String? rawNumeric;
    Money? parsedMoney;

    for (var i = 0; i < tokens.length; i++) {
      final m = _standaloneAmountRegex.firstMatch(tokens[i]);
      if (m == null) {
        continue;
      }
      final candidateMoney = Money.tryParse(
        m.group(2)!,
        currencyCode: currencyCode,
        allowTruncatingZeroFraction: true,
      );
      if (candidateMoney != null && candidateMoney.isPositive) {
        amountTokenIndex = i;
        signChar = m.group(1);
        rawNumeric = m.group(2);
        parsedMoney = candidateMoney;
      }
    }

    if (amountTokenIndex != null) {
      tokens.removeAt(amountTokenIndex);
    } else {
      // Fallback: extract embedded amount from a compact token (e.g. "午饭25", "咖啡18.5元").
      for (var i = 0; i < tokens.length; i++) {
        final token = tokens[i];
        final matches = _embeddedAmountRegex.allMatches(token).toList();
        if (matches.isEmpty) {
          continue;
        }
        final m = matches.last;
        final candidateMoney = Money.tryParse(
          m.group(2)!,
          currencyCode: currencyCode,
          allowTruncatingZeroFraction: true,
        );
        if (candidateMoney != null && candidateMoney.isPositive) {
          signChar = m.group(1);
          rawNumeric = m.group(2);
          parsedMoney = candidateMoney;
          final remainder =
              (token.substring(0, m.start) + token.substring(m.end)).trim();
          if (remainder.isEmpty) {
            tokens.removeAt(i);
          } else {
            tokens[i] = remainder;
          }
          break;
        }
      }
    }

    if (parsedMoney == null || rawNumeric == null || !parsedMoney.isPositive) {
      return null;
    }

    // 2. Determine transaction direction (income vs expense) & strip pure
    //    direction marker tokens.
    LedgerTransactionType? type;
    if (signChar == '+') {
      type = LedgerTransactionType.income;
    } else if (signChar == '-') {
      type = LedgerTransactionType.expense;
    }

    final remainingAfterDir = <String>[];
    for (final token in tokens) {
      final lower = token.toLowerCase();
      if (_incomeDirectionTokens.contains(lower)) {
        type ??= LedgerTransactionType.income;
        continue;
      }
      if (_expenseDirectionTokens.contains(lower)) {
        type ??= LedgerTransactionType.expense;
        continue;
      }
      remainingAfterDir.add(token);
    }
    type ??= LedgerTransactionType.expense;

    // 3. Extract optional payment account token (e.g. "微信", "支付宝", "银行卡").
    //    Keep ambiguous tokens like "花呗" as merchant when they are the only
    //    descriptive token (e.g. `"花呗 500"` -> repayment/花呗).
    PaymentAccount? account;
    final merchantTokens = <String>[];
    for (final token in remainingAfterDir) {
      final lower = token.toLowerCase();
      final matchedAccount = _accountTokenMap[lower];
      final isOnlyToken = remainingAfterDir.length == 1;
      final isAmbiguousSolo =
          isOnlyToken && _ambiguousAccountMerchantTokens.contains(lower);
      if (matchedAccount != null && account == null && !isAmbiguousSolo) {
        account = matchedAccount;
        continue;
      }
      merchantTokens.add(token);
    }

    final merchant = _truncate(merchantTokens.join(' ').trim(), 200);
    final notes = _truncate(merchant, 500);

    // 4. Classify major category + optional sub-category.
    final classification = _classify(
      type: type,
      merchant: merchant,
      rawInput: trimmed,
    );

    return QuickNoteParseResult(
      amountMinor: parsedMoney.amountMinor,
      currencyCode: currencyCode,
      type: type,
      category: classification.category,
      subCategory: classification.subCategory,
      merchant: merchant,
      notes: notes,
      account: account,
      rawInput: trimmed,
    );
  }

  ({LedgerCategory category, String subCategory}) _classify({
    required LedgerTransactionType type,
    required String merchant,
    required String rawInput,
  }) {
    if (type == LedgerTransactionType.income) {
      final incomeCategory = _classifier.classify(
        type: type,
        merchant: merchant,
        notes: merchant.isEmpty ? '' : rawInput,
      );
      return (category: incomeCategory, subCategory: '');
    }

    final lower = merchant.toLowerCase();
    if (lower.isEmpty) {
      return (category: LedgerCategory.otherExpense, subCategory: '');
    }

    // Priority 1: Exact sub-category match across all 21 categories.
    for (final rule in _expenseSubCategoryRules) {
      if (_containsAny(lower, rule.keywords)) {
        return (category: rule.category, subCategory: rule.subCategory);
      }
    }

    // Priority 2: Major-category-only match (subCategory intentionally empty
    // so item text stays in merchant/notes).
    for (final entry in _majorOnlyExpenseKeywords.entries) {
      if (_containsAny(lower, entry.value)) {
        return (category: entry.key, subCategory: '');
      }
    }

    // Priority 3: Fallback to DefaultBillCategoryClassifier with empty subCategory.
    final fallbackCategory = _classifier.classify(
      type: type,
      merchant: merchant,
      notes: rawInput,
    );
    return (category: fallbackCategory, subCategory: '');
  }

  static bool _containsAny(String haystack, List<String> keywords) {
    for (final keyword in keywords) {
      if (keyword.isEmpty) {
        continue;
      }
      if (_pureAsciiWord.hasMatch(keyword)) {
        final pattern = RegExp('(?<![a-z0-9])${RegExp.escape(keyword)}(?![a-z0-9])');
        if (pattern.hasMatch(haystack)) {
          return true;
        }
      } else if (haystack.contains(keyword)) {
        return true;
      }
    }
    return false;
  }

  static String _normalizePunctuation(String input) {
    return input
        .replaceAll('\u3000', ' ')
        .replaceAll('\u00A0', ' ')
        .replaceAll('＋', '+')
        .replaceAll('－', '-')
        .replaceAll('￥', '¥')
        .replaceAll('，', ' ')
        .replaceAll('。', ' ');
  }

  /// Normalizes spoken Chinese and mixed Chinese/Arabic monetary expressions
  /// into exact decimal strings (zero floating-point arithmetic):
  /// - `"十八块五"` → `"18.5"`
  /// - `"二十五元"` → `"25"`
  /// - `"一百二"` → `"120"`
  /// - `"五块"` → `"5"`
  /// - `"三块八毛"` → `"3.8"`
  /// - `"三块八毛五"` → `"3.85"`
  /// - `"一千五"` → `"1500"`
  /// - `"18块5"` → `"18.5"`
  static String _normalizeSpokenNumbers(String input) {
    // 1. Always normalize mixed Arabic + Chinese sub-unit forms like "18块半", "18块5", "3块8毛".
    var result = input.replaceAllMapped(_mixedArabicYuanHalfRegex, (m) {
      final sign = m.group(1) ?? '';
      final yuan = m.group(2)!;
      return ' $sign$yuan.5 ';
    });

    result = result.replaceAllMapped(_mixedArabicYuanMaoRegex, (m) {
      final sign = m.group(1) ?? '';
      final yuan = m.group(2)!;
      final zeroFen = m.group(4);
      if (zeroFen != null) {
        return ' $sign$yuan.0$zeroFen ';
      }
      final d1 = m.group(5)!;
      final d2 = m.group(6) ?? m.group(7);
      if (d2 != null) {
        return ' $sign$yuan.$d1$d2 ';
      }
      return ' $sign$yuan.$d1 ';
    });

    result = result.replaceAllMapped(_mixedArabicMaoOnlyRegex, (m) {
      final sign = m.group(1) ?? '';
      final jiao = m.group(2)!;
      final fen = m.group(3);
      return fen == null ? ' ${sign}0.$jiao ' : ' ${sign}0.$jiao$fen ';
    });

    // If an Arabic digit amount is already present, do NOT touch Chinese
    // characters (protects brand names like "一点点 18", "万达电影 55", "三明治 12").
    if (RegExp(r'\d').hasMatch(result)) {
      return result;
    }

    // 2. Spoken Chinese money with explicit currency units: "十八块五", "十八块半", "二十五元", "三块八毛", "五块".
    var replaced = false;
    result = result.replaceAllMapped(_spokenChineseCurrencyRegex, (m) {
      final sign = m.group(1) ?? '';
      final mainPart = m.group(2)!;
      final isHalf = m.group(3) != null;
      final zeroFenChar = m.group(5);
      final fenOnlyChar = m.group(6);
      final jiaoChar = m.group(7);
      final fenAfterJiao = m.group(8) ?? m.group(9);

      final parsedMain = _parseChineseNumberDecimal(mainPart);
      if (parsedMain == null) {
        return m.group(0)!;
      }

      if (parsedMain.contains('.')) {
        replaced = true;
        return ' $sign$parsedMain ';
      }

      final buf = StringBuffer()
        ..write(' ')
        ..write(sign)
        ..write(parsedMain);

      if (isHalf) {
        buf.write('.5');
      } else if (zeroFenChar != null) {
        final fenDigit = _chineseDigitValue(zeroFenChar);
        if (fenDigit != null) {
          buf
            ..write('.0')
            ..write(fenDigit);
        }
      } else if (fenOnlyChar != null) {
        final fenDigit = _chineseDigitValue(fenOnlyChar);
        if (fenDigit != null) {
          buf
            ..write('.0')
            ..write(fenDigit);
        }
      } else if (jiaoChar != null) {
        final jiaoDigit = _chineseDigitValue(jiaoChar);
        if (jiaoDigit != null) {
          buf
            ..write('.')
            ..write(jiaoDigit);
          if (fenAfterJiao != null) {
            final fenDigit = _chineseDigitValue(fenAfterJiao);
            if (fenDigit != null) {
              buf.write(fenDigit);
            }
          }
        }
      }

      buf.write(' ');
      replaced = true;
      return buf.toString();
    });

    if (replaced) {
      return result;
    }

    // 3. Spoken Chinese sub-unit only: "五毛", "八毛五", "三角".
    result = result.replaceAllMapped(_spokenChineseSubUnitOnlyRegex, (m) {
      final sign = m.group(1) ?? '';
      final jiao = _chineseDigitValue(m.group(2)!);
      final fen = m.group(3) == null ? null : _chineseDigitValue(m.group(3)!);
      if (jiao == null) {
        return m.group(0)!;
      }
      replaced = true;
      return fen == null ? ' ${sign}0.$jiao ' : ' ${sign}0.$jiao$fen ';
    });

    if (replaced) {
      return result;
    }

    // 4. Spoken Chinese decimal with 点 (e.g. "咖啡 十八点五"), skipping brand "一点点".
    result = result.replaceAllMapped(_spokenChineseDecimalRegex, (m) {
      final full = m.group(0)!;
      if (full == '一点点') {
        return full;
      }
      final sign = m.group(1) ?? '';
      final intPart = _parseChineseInteger(m.group(2)!);
      final fracPart = _parseChineseDigitsVerbatim(m.group(3)!);
      if (intPart == null || fracPart == null) {
        return full;
      }
      replaced = true;
      return ' $sign$intPart.$fracPart ';
    });

    if (replaced) {
      return result;
    }

    // 5. Standalone whitespace-separated Chinese integer token: "午饭 二十五", "买菜 一百二", "房租 一千五".
    final parts = result.split(RegExp(r'\s+'));
    for (var i = parts.length - 1; i >= 0; i--) {
      final token = parts[i];
      final m = _spokenChineseStandaloneNumberRegex.firstMatch(token);
      if (m != null) {
        final parsed = _parseChineseInteger(m.group(2)!);
        if (parsed != null && parsed > 0) {
          final sign = m.group(1) ?? '';
          parts[i] = '$sign$parsed';
          return parts.join(' ');
        }
      }
    }

    // 6. Compact trailing compound Chinese integer: "买菜一百二", "房租一千五", "午饭二十五".
    for (var i = parts.length - 1; i >= 0; i--) {
      final token = parts[i];
      final m = _spokenChineseTrailingCompoundRegex.firstMatch(token);
      if (m != null) {
        final rawNum = m.group(2)!;
        // Guard against single-char words like "十分" or "万" without digits.
        if (rawNum.length >= 2) {
          final parsed = _parseChineseInteger(rawNum);
          if (parsed != null && parsed > 0) {
            final sign = m.group(1) ?? '';
            final prefix = token.substring(0, m.start);
            parts[i] = prefix.isEmpty ? '$sign$parsed' : '$prefix $sign$parsed';
            return parts.join(' ');
          }
        }
      }
    }

    return result;
  }

  static String? _parseChineseNumberDecimal(String raw) {
    final dotIdx = raw.indexOf('点');
    if (dotIdx >= 0) {
      final left = raw.substring(0, dotIdx);
      final right = raw.substring(dotIdx + 1);
      final intVal = _parseChineseInteger(left);
      final fracStr = _parseChineseDigitsVerbatim(right);
      if (intVal == null || fracStr == null || fracStr.isEmpty) {
        return null;
      }
      return '$intVal.$fracStr';
    }
    final intVal = _parseChineseInteger(raw);
    return intVal?.toString();
  }

  static String? _parseChineseDigitsVerbatim(String raw) {
    if (raw.isEmpty) {
      return null;
    }
    final buf = StringBuffer();
    for (final rune in raw.runes) {
      final ch = String.fromCharCode(rune);
      final d = _chineseDigitValue(ch);
      if (d == null) {
        return null;
      }
      buf.write(d);
    }
    return buf.toString();
  }

  /// Parses Chinese integer numerals including colloquial shorthand:
  /// - `"十八"` -> `18`
  /// - `"二十五"` -> `25`
  /// - `"一百二"` -> `120`
  /// - `"一千五"` -> `1500`
  /// - `"一万二"` -> `12000`
  /// - `"一百零五"` -> `105`
  /// - `"两千零五"` -> `2005`
  static int? _parseChineseInteger(String raw) {
    if (raw.isEmpty) {
      return null;
    }
    if (raw.length == 1) {
      final d = _chineseDigitValue(raw);
      if (d != null) {
        return d;
      }
      if (raw == '十') {
        return 10;
      }
      return null;
    }

    var total = 0;
    var section = 0;
    var currentDigit = 0;
    var hasDigit = false;
    var lastUnit = 0;
    var sawZero = false;

    for (final rune in raw.runes) {
      final ch = String.fromCharCode(rune);
      final digit = _chineseDigitValue(ch);
      if (digit != null) {
        if (digit == 0) {
          sawZero = true;
          hasDigit = false;
          currentDigit = 0;
        } else {
          if (hasDigit) {
            // Consecutive digits without unit (e.g. "二五" -> 25).
            currentDigit = currentDigit * 10 + digit;
          } else {
            currentDigit = digit;
            hasDigit = true;
          }
        }
        continue;
      }

      final unit = _chineseUnitValue(ch);
      if (unit == null) {
        return null;
      }

      if (unit == 10000) {
        if (hasDigit) {
          section += currentDigit;
        }
        if (section == 0) {
          section = 1;
        }
        total += section * 10000;
        section = 0;
        currentDigit = 0;
        hasDigit = false;
        lastUnit = 10000;
        sawZero = false;
      } else {
        final factor = hasDigit ? currentDigit : 1;
        section += factor * unit;
        currentDigit = 0;
        hasDigit = false;
        lastUnit = unit;
        sawZero = false;
      }
    }

    if (hasDigit) {
      // Colloquial trailing shorthand:
      // "一百二" -> 120 (lastUnit 100, !sawZero, single digit -> * 10)
      // "一千五" -> 1500 (lastUnit 1000, !sawZero, single digit -> * 100)
      // "一万二" -> 12000 (lastUnit 10000, !sawZero, single digit -> * 1000)
      if (!sawZero && currentDigit > 0 && currentDigit < 10 && lastUnit >= 100) {
        section += currentDigit * (lastUnit ~/ 10);
      } else {
        section += currentDigit;
      }
    }

    return total + section;
  }

  static int? _chineseDigitValue(String ch) => switch (ch) {
    '零' || '〇' => 0,
    '一' => 1,
    '二' || '两' => 2,
    '三' => 3,
    '四' => 4,
    '五' => 5,
    '六' => 6,
    '七' => 7,
    '八' => 8,
    '九' => 9,
    _ => null,
  };

  static int? _chineseUnitValue(String ch) => switch (ch) {
    '十' => 10,
    '百' => 100,
    '千' => 1000,
    '万' => 10000,
    _ => null,
  };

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
