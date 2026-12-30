/// Deterministic rule-based category classifier and payment account mapper for
/// imported bill statements (`docs/BILL_IMPORT_SPEC.md` §3.3).
///
/// Guarantees that the returned [LedgerCategory] ALWAYS strictly matches the
/// requested [LedgerTransactionType] (12 expense categories vs 6 income
/// categories).
library;

import '../../../core/domain/domain.dart';
import 'bill_import_models.dart';

/// Default offline bilingual classifier implementing [BillCategoryClassifier].
final class DefaultBillCategoryClassifier implements BillCategoryClassifier {
  const DefaultBillCategoryClassifier();

  /// Priority 1: Native Alipay `交易分类` direct mappings for expenses.
  static const Map<String, LedgerCategory> _alipayExpenseCategories = <String, LedgerCategory>{
    '餐饮美食': LedgerCategory.food,
    '交通出行': LedgerCategory.transport,
    '爱车养车': LedgerCategory.transport,
    '日用百货': LedgerCategory.shopping,
    '服饰装扮': LedgerCategory.shopping,
    '数码电器': LedgerCategory.shopping,
    '家居家装': LedgerCategory.shopping,
    '美容美发': LedgerCategory.shopping,
    '母婴亲子': LedgerCategory.shopping,
    '宠物': LedgerCategory.shopping,
    '美妆个护': LedgerCategory.shopping,
    '家居生活': LedgerCategory.shopping,
    '住房物业': LedgerCategory.housing,
    '充值缴费': LedgerCategory.utilities,
    '生活服务': LedgerCategory.utilities,
    '通讯物流': LedgerCategory.utilities,
    '文化休闲': LedgerCategory.entertainment,
    '运动户外': LedgerCategory.entertainment,
    '游戏动漫': LedgerCategory.entertainment,
    '医疗健康': LedgerCategory.health,
    '教育培训': LedgerCategory.education,
    '酒店旅游': LedgerCategory.travel,
    '旅行出游': LedgerCategory.travel,
    '转账红包': LedgerCategory.social,
    '亲友代付': LedgerCategory.social,
    '公益捐赠': LedgerCategory.social,
    '人情往来': LedgerCategory.social,
    '社交红包': LedgerCategory.social,
    '订阅': LedgerCategory.subscription,
    '会员服务': LedgerCategory.subscription,
  };

  /// Native Alipay categories for income rows.
  static const Map<String, LedgerCategory> _alipayIncomeCategories = <String, LedgerCategory>{
    '工资': LedgerCategory.salary,
    '薪酬': LedgerCategory.salary,
    '奖金': LedgerCategory.bonus,
    '报销': LedgerCategory.reimbursementIn,
    '投资理财': LedgerCategory.investment,
    '理财收益': LedgerCategory.investment,
  };

  /// Warehouse membership clubs whose names contain `会员` but are retail
  /// shopping unless explicitly paired with a membership fee renewal term.
  static const List<String> _retailMembershipClubStores = <String>[
    '山姆会员商店',
    '山姆会员店',
    '开市客会员',
  ];

  static const List<String> _explicitMembershipFeeWords = <String>[
    '会籍',
    '年费',
    '会员费',
    '自动续费',
    '连续包',
  ];

  static const List<String> _subscriptionKeywords = <String>[
    '自动续费',
    '连续包月',
    '连续包季',
    '连续包年',
    '大会员',
    '黑胶vip',
    'svip',
    '88vip',
    '京东plus',
    'icloud',
    'apple.com/bill',
    'chatgpt',
    'openai',
    'claude',
    'anthropic',
    'cursor',
    'netflix',
    'spotify',
    'youtube premium',
    'google one',
    'notion',
    '微信读书',
    '百度网盘',
    '夸克网盘',
    '腾讯视频',
    '爱奇艺',
    '优酷',
    '芒果tv',
    'qq音乐',
    '网易云音乐',
    'wps会员',
    '超级会员',
    '订阅',
    '会员',
    'vip',
  ];

  static const List<String> _transportPriorityKeywords = <String>[
    '美团单车',
    '滴滴',
    'didi',
    '高德打车',
    '高德',
    '曹操出行',
    't3出行',
    '享道',
    '哈啰',
    '青桔',
    '地铁',
    '公交',
    '通卡',
    '天府通',
    '羊城通',
    '深圳通',
    '岭南通',
    '武汉通',
    '长安通',
    '交通联合',
    '一卡通',
    '乘车码',
    '停车',
    '高速',
    'etc',
    '中石化',
    '中石油',
    '加油',
    '充电桩',
    '特来电',
    '星星充电',
    'uber',
    'lyft',
    'grab',
    'subway',
    'metro',
    'parking',
    'shell',
    'bp',
  ];

  static const List<String> _travelKeywords = <String>[
    '携程',
    '去哪儿',
    '飞猪',
    '同程',
    '12306',
    '铁路',
    '国航',
    '东航',
    '南航',
    '海航',
    '春秋航空',
    '吉祥航空',
    '航空',
    '机票',
    '高铁',
    '动车',
    '火车票',
    '全季',
    '亚朵',
    '汉庭',
    '华住',
    '锦江',
    '如家',
    '万豪',
    '希尔顿',
    '洲际',
    '酒店',
    '民宿',
    'airbnb',
    'booking.com',
    'expedia',
    'agoda',
    'hotel',
    'airline',
  ];

  static const List<String> _foodKeywords = <String>[
    '美团外卖',
    '美团',
    '饿了么',
    '星巴克',
    'starbucks',
    '瑞幸',
    'luckin',
    '库迪',
    '霸王茶姬',
    '喜茶',
    '奈雪',
    '蜜雪冰城',
    '肯德基',
    'kfc',
    '麦当劳',
    'mcdonald',
    '必胜客',
    '海底捞',
    '餐饮',
    '饭店',
    '餐馆',
    '奶茶',
    '咖啡',
    '咖啡馆',
    '烧烤',
    '火锅',
    '烘焙',
    '面包',
    '食堂',
    '早餐',
    '午餐',
    '晚餐',
    'cafe',
    'coffee',
    'restaurant',
    'bakery',
    'uber eats',
    'doordash',
    'deliveroo',
  ];

  static const List<String> _housingKeywords = <String>[
    '房租',
    '租金',
    '自如',
    '链家',
    '贝壳',
    '我爱我家',
    '物业费',
    '物业管理',
    '房贷',
    '按揭',
    '公积金',
    'rent',
    'mortgage',
    'hoa',
    'property management',
  ];

  static const List<String> _utilitiesKeywords = <String>[
    '国家电网',
    '南方电网',
    '电费',
    '水费',
    '燃气',
    '煤气',
    '供暖',
    '暖气',
    '中国移动',
    '中国联通',
    '中国电信',
    '话费',
    '宽带',
    '流量',
    'comcast',
    'verizon',
    'at&t',
    'electric',
    'water bill',
    'internet',
  ];

  static const List<String> _healthKeywords = <String>[
    '医院',
    '诊所',
    '口腔',
    '牙科',
    '体检',
    '美年大健康',
    '爱康',
    '药房',
    '药店',
    '大药房',
    '海王星辰',
    '老百姓',
    '益丰',
    '叮当快药',
    '医保',
    '挂号',
    '健身',
    'keep',
    '乐刻',
    'pharmacy',
    'clinic',
    'hospital',
    'dental',
    'cvs',
    'walgreens',
    'gym',
  ];

  static const List<String> _educationKeywords = <String>[
    '学费',
    '培训',
    '课程',
    '书店',
    '当当',
    '得到',
    '极客时间',
    '慕课',
    '知乎盐选',
    'kindle',
    'coursera',
    'udemy',
    'oreilly',
    '考试',
    '报名费',
    '文具',
    'tuition',
    'bookstore',
  ];

  static const List<String> _entertainmentKeywords = <String>[
    '猫眼',
    '淘票票',
    '电影',
    '影城',
    '影院',
    '万达电影',
    'steam',
    'playstation',
    'nintendo',
    '任天堂',
    'switch',
    '腾讯游戏',
    '米哈游',
    '网易游戏',
    '暴雪',
    '大麦',
    '演出',
    '演唱会',
    '门票',
    '迪士尼',
    '环球影城',
    'ktv',
    '剧本杀',
    '密室',
    'cinema',
    'movie',
    'theater',
    'concert',
  ];

  static const List<String> _shoppingKeywords = <String>[
    '淘宝',
    '天猫',
    '京东',
    '拼多多',
    '唯品会',
    '得物',
    '抖音电商',
    '快手小店',
    '小红书',
    '山姆',
    '盒马',
    '叮咚买菜',
    '朴朴',
    '永辉',
    '大润发',
    '沃尔玛',
    'walmart',
    'costco',
    '开市客',
    '便利店',
    '全家',
    'familymart',
    '罗森',
    'lawson',
    '7-11',
    '7-eleven',
    '7eleven',
    '屈臣氏',
    '名创优品',
    '优衣库',
    'uniqlo',
    'zara',
    '宜家',
    'ikea',
    '苹果直营',
    'apple store',
    '小米',
    '华为商城',
    '超市',
    '百货',
    '免税店',
    'amazon',
    'target',
    'best buy',
  ];

  static const List<String> _socialKeywords = <String>[
    '红包',
    '转账',
    '发红包',
    '群收款',
    '礼金',
    '份子钱',
    '亲属卡',
    '代付',
    '礼物',
    '鲜花',
    'gift',
    'venmo',
    'zelle',
  ];

  // ---- Income 6-category keyword lists ----
  static const List<String> _salaryKeywords = <String>[
    '工资',
    '薪资',
    '发薪',
    '代发工资',
    '薪酬',
    'payroll',
    'salary',
    'wages',
  ];

  static const List<String> _bonusKeywords = <String>[
    '奖金',
    '年终奖',
    '绩效',
    '分红',
    '补贴',
    '津贴',
    'bonus',
    'stipend',
  ];

  static const List<String> _reimbursementInKeywords = <String>[
    '报销',
    '差旅费',
    '垫付回款',
    '费用报销',
    'reimbursement',
    'expense claim',
  ];

  static const List<String> _investmentKeywords = <String>[
    '利息',
    '结息',
    '理财',
    '基金',
    '股票',
    '股息',
    '红利',
    '余额宝收益',
    '零钱通收益',
    '国债',
    'dividend',
    'interest',
    'yield',
  ];

  static const List<String> _sideIncomeKeywords = <String>[
    '稿费',
    '咨询费',
    '兼职',
    '闲鱼',
    '转转',
    '二手',
    '打赏',
    '佣金',
    'freelance',
    'commission',
    'royalty',
  ];

  static final RegExp _pureAsciiWord = RegExp(r'^[a-z0-9]+$');

  @override
  LedgerCategory classify({
    required LedgerTransactionType type,
    String merchant = '',
    String notes = '',
    String rawCategory = '',
  }) {
    final normalizedRawCat = rawCategory.trim();
    final combined = '${merchant.trim()} ${notes.trim()}'.toLowerCase();

    if (type == LedgerTransactionType.income) {
      return _classifyIncome(normalizedRawCat, combined);
    }
    return _classifyExpense(normalizedRawCat, combined);
  }

  /// Maps raw payment method labels from WeChat (`支付方式`), Alipay
  /// (`收/付款方式`), or Bank headers onto [PaymentAccount].
  static PaymentAccount classifyPaymentAccount(
    String rawPaymentMethod, {
    PaymentAccount fallback = PaymentAccount.other,
  }) {
    final cleaned = rawPaymentMethod.trim();
    if (cleaned.isEmpty || cleaned == '/' || cleaned == '&' || cleaned == '-') {
      return fallback;
    }
    final lower = cleaned.toLowerCase();

    if (_containsAny(lower, const <String>[
      '信用卡',
      '贷记卡',
      'credit card',
      'creditcard',
      'credit',
      'visa',
      'mastercard',
      'amex',
      'jcb',
      '运通',
    ])) {
      return PaymentAccount.creditCard;
    }

    if (_containsAny(lower, const <String>[
      '储蓄卡',
      '借记卡',
      '银行',
      'debit',
      'checking',
      'savings',
      'bank',
    ])) {
      return PaymentAccount.bankCard;
    }

    if (_containsAny(lower, const <String>[
      '微信',
      '零钱通',
      '零钱',
      'wechat',
      'wxpay',
      'tenpay',
    ])) {
      return PaymentAccount.wechat;
    }

    if (_containsAny(lower, const <String>[
      '支付宝',
      '余额宝',
      '花呗',
      '余额',
      'alipay',
    ])) {
      return PaymentAccount.alipay;
    }

    if (_containsAny(lower, const <String>['现金', 'cash'])) {
      return PaymentAccount.cash;
    }

    return fallback;
  }

  static LedgerCategory _classifyExpense(String rawCategory, String combined) {
    // Priority 1: Native Alipay category exact match (except catch-alls like 商业服务/保险/其他)
    if (rawCategory.isNotEmpty) {
      final mapped = _alipayExpenseCategories[rawCategory];
      if (mapped != null) {
        return mapped;
      }
    }

    // Priority 2: Subscription keywords first (excluding physical warehouse club stores
    // like 山姆会员商店 unless paired with explicit membership fee words).
    final isRetailClubStore = _containsAny(combined, _retailMembershipClubStores) &&
        !_containsAny(combined, _explicitMembershipFeeWords);
    if (!isRetailClubStore && _containsAny(combined, _subscriptionKeywords)) {
      return LedgerCategory.subscription;
    }

    // Check `uber eats` (food) before `uber` (transport) and `美团单车` (transport) before `美团` (food).
    if (_containsAny(combined, const <String>['uber eats', '美团外卖'])) {
      return LedgerCategory.food;
    }
    if (_containsAny(combined, _transportPriorityKeywords)) {
      return LedgerCategory.transport;
    }
    if (_containsAny(combined, _travelKeywords)) {
      return LedgerCategory.travel;
    }
    if (_containsAny(combined, _foodKeywords)) {
      return LedgerCategory.food;
    }
    if (_containsAny(combined, _housingKeywords)) {
      return LedgerCategory.housing;
    }
    if (_containsAny(combined, _utilitiesKeywords)) {
      return LedgerCategory.utilities;
    }
    if (_containsAny(combined, _healthKeywords)) {
      return LedgerCategory.health;
    }
    if (_containsAny(combined, _educationKeywords)) {
      return LedgerCategory.education;
    }
    if (_containsAny(combined, _entertainmentKeywords)) {
      return LedgerCategory.entertainment;
    }
    if (_containsAny(combined, _shoppingKeywords)) {
      return LedgerCategory.shopping;
    }
    if (_containsAny(combined, _socialKeywords)) {
      return LedgerCategory.social;
    }

    return LedgerCategory.otherExpense;
  }

  static LedgerCategory _classifyIncome(String rawCategory, String combined) {
    if (rawCategory.isNotEmpty) {
      final mapped = _alipayIncomeCategories[rawCategory];
      if (mapped != null) {
        return mapped;
      }
    }

    if (_containsAny(combined, _salaryKeywords)) {
      return LedgerCategory.salary;
    }
    if (_containsAny(combined, _bonusKeywords)) {
      return LedgerCategory.bonus;
    }
    if (_containsAny(combined, _reimbursementInKeywords)) {
      return LedgerCategory.reimbursementIn;
    }
    if (_containsAny(combined, _investmentKeywords)) {
      return LedgerCategory.investment;
    }
    if (_containsAny(combined, _sideIncomeKeywords)) {
      return LedgerCategory.sideIncome;
    }

    return LedgerCategory.otherIncome;
  }

  static bool _containsAny(String haystack, List<String> keywords) {
    for (final keyword in keywords) {
      if (_matchesKeyword(haystack, keyword)) {
        return true;
      }
    }
    return false;
  }

  static bool _matchesKeyword(String haystack, String keyword) {
    if (keyword.isEmpty) {
      return false;
    }
    // Use ASCII word-boundary matching for pure alphanumeric English keywords
    // so short tokens like `rent`, `etc`, `bp`, `gift`, `gym` never falsely hit
    // inside unrelated words such as `current` or `sketch`.
    if (_pureAsciiWord.hasMatch(keyword)) {
      final pattern = RegExp('(?<![a-z0-9])${RegExp.escape(keyword)}(?![a-z0-9])');
      return pattern.hasMatch(haystack);
    }
    return haystack.contains(keyword);
  }
}
