/// Pure-Dart catalog of built-in sub-categories for all 21 v3 calculator
/// expense categories (plus legacy `utilities` / `subscription`) and bilingual
/// English/Chinese display labels.
///
/// Strictly zero Flutter UI imports.
library;

import '../../../core/domain/enums.dart';

/// Stateless catalog providing default sub-categories and bilingual display
/// labels for [LedgerCategory].
abstract final class CategoryCatalog {
  static const Map<LedgerCategory, List<String>> _defaultSubCategories =
      <LedgerCategory, List<String>>{
        LedgerCategory.transfer: <String>[
          '亲友转账',
          '银行转账',
          '零钱转出',
          '生活费',
        ],
        LedgerCategory.daily: <String>[
          '日用百货',
          '清洁洗护',
          '家居耗材',
          '快递邮寄',
        ],
        LedgerCategory.service: <String>[
          '家政保洁',
          '洗衣护理',
          '维修服务',
          '跑腿代办',
          '会员服务',
        ],
        LedgerCategory.consumption: <String>[
          '商超购物',
          '便利店',
          '自动售货',
          '日常零花',
        ],
        LedgerCategory.food: <String>[
          '早午晚餐',
          '烟酒茶叶',
          '水果零食',
          '咖啡奶茶',
          '烹饪食材',
        ],
        LedgerCategory.shopping: <String>[
          '穿搭',
          '美妆',
          '手机数码',
          '母婴玩具',
          '家居家电',
          '图书文具',
        ],
        LedgerCategory.housing: <String>[
          '房租物业',
          '水电燃气',
          '维修清洁',
          '家具软装',
        ],
        LedgerCategory.transport: <String>[
          '公交地铁',
          '打车租车',
          '火车飞机',
          '保养修车',
          '加油充电',
          '停车费',
        ],
        LedgerCategory.telecom: <String>[
          '手机话费',
          '宽带网费',
          '流量包',
          '云存储',
        ],
        LedgerCategory.entertainment: <String>[
          '约会',
          '电影',
          '运动健身',
          '足浴按摩',
          '歌舞演出',
          '游戏影音',
        ],
        LedgerCategory.health: <String>[
          '看病就医',
          '买药保健',
          '体检牙科',
          '医疗保险',
        ],
        LedgerCategory.education: <String>[
          '学费',
          '培训考试',
          '家教补习',
          '书报杂志',
        ],
        LedgerCategory.redPacket: <String>[
          '微信红包',
          '节日红包',
          '喜事红包',
          '群红包',
        ],
        LedgerCategory.travel: <String>[
          '旅行交通',
          '酒店住宿',
          '美食特产',
          '景点门票',
        ],
        LedgerCategory.investExpense: <String>[
          '基金',
          '股票',
          '黄金',
          '保险',
        ],
        LedgerCategory.repayment: <String>[
          '抖音月付',
          '京东白条',
          '车贷',
          '房贷',
          '消费还款',
          '花呗',
        ],
        LedgerCategory.beauty: <String>[
          '美发造型',
          '护肤护理',
          '美甲美睫',
          '医美SPA',
        ],
        LedgerCategory.parenting: <String>[
          '奶粉尿布',
          '绘本玩具',
          '早教托管',
          '童装用品',
        ],
        LedgerCategory.social: <String>[
          '请客送礼',
          '慈善捐款',
          '孝敬长辈',
          '份子钱',
        ],
        LedgerCategory.pets: <String>[
          '宠物主粮',
          '宠物零食',
          '宠物医疗',
          '洗护用品',
        ],
        LedgerCategory.otherExpense: <String>[
          '杂项支出',
          '临时开销',
          '补差价',
          '其他',
        ],
        // Legacy categories retained for backward compatibility.
        LedgerCategory.utilities: <String>[
          '水电燃气',
          '手机话费',
          '宽带网费',
        ],
        LedgerCategory.subscription: <String>[
          '会员服务',
          'AI工具',
          '影音订阅',
          '云存储',
        ],
      };

  static const Map<String, String> _englishLabels = <String, String>{
    // transfer
    '亲友转账': 'Family & Friends',
    '银行转账': 'Bank Transfer',
    '零钱转出': 'Wallet Transfer',
    '生活费': 'Allowance',
    // daily
    '日用百货': 'Daily Goods',
    '清洁洗护': 'Cleaning & Care',
    '家居耗材': 'Home Supplies',
    '快递邮寄': 'Courier & Post',
    // service
    '家政保洁': 'Housekeeping',
    '洗衣护理': 'Laundry',
    '维修服务': 'Repair Service',
    '跑腿代办': 'Errands',
    '会员服务': 'Membership',
    // consumption
    '商超购物': 'Supermarket',
    '便利店': 'Convenience Store',
    '自动售货': 'Vending',
    '日常零花': 'Pocket Spend',
    // food
    '早午晚餐': 'Meals',
    '烟酒茶叶': 'Drinks & Tea',
    '水果零食': 'Fruit & Snacks',
    '咖啡奶茶': 'Coffee & Tea',
    '烹饪食材': 'Groceries',
    // shopping
    '穿搭': 'Apparel',
    '美妆': 'Cosmetics',
    '手机数码': 'Electronics',
    '母婴玩具': 'Baby & Toys',
    '家居家电': 'Home & Appliances',
    '图书文具': 'Books & Stationery',
    // housing
    '房租物业': 'Rent & HOA',
    '水电燃气': 'Utilities',
    '维修清洁': 'Maintenance',
    '家具软装': 'Furniture & Decor',
    // transport
    '公交地铁': 'Transit',
    '打车租车': 'Taxi & Ride',
    '火车飞机': 'Rail & Flight',
    '保养修车': 'Car Service',
    '加油充电': 'Fuel & EV Charge',
    '停车费': 'Parking',
    // telecom
    '手机话费': 'Mobile Plan',
    '宽带网费': 'Broadband',
    '流量包': 'Data Pack',
    '云存储': 'Cloud Storage',
    // entertainment
    '约会': 'Dating',
    '电影': 'Movies',
    '运动健身': 'Sports & Gym',
    '足浴按摩': 'Massage & Spa',
    '歌舞演出': 'Concerts & Shows',
    '游戏影音': 'Games & Media',
    // health
    '看病就医': 'Doctor Visit',
    '买药保健': 'Medicine',
    '体检牙科': 'Checkup & Dental',
    '医疗保险': 'Health Insurance',
    // education
    '学费': 'Tuition',
    '培训考试': 'Courses & Exams',
    '家教补习': 'Tutoring',
    '书报杂志': 'Books & Press',
    // redPacket
    '微信红包': 'WeChat Red Packet',
    '节日红包': 'Holiday Gift',
    '喜事红包': 'Celebration Gift',
    '群红包': 'Group Red Packet',
    // travel
    '旅行交通': 'Trip Transport',
    '酒店住宿': 'Hotels',
    '美食特产': 'Local Food',
    '景点门票': 'Attractions',
    // investExpense
    '基金': 'Mutual Funds',
    '股票': 'Stocks',
    '黄金': 'Gold',
    '保险': 'Insurance',
    // repayment
    '抖音月付': 'Douyin Pay Later',
    '京东白条': 'JD Baitiao',
    '车贷': 'Auto Loan',
    '房贷': 'Mortgage',
    '消费还款': 'Credit Repayment',
    '花呗': 'Huabei',
    // beauty
    '美发造型': 'Hair Styling',
    '护肤护理': 'Skincare',
    '美甲美睫': 'Nails & Lashes',
    '医美SPA': 'Beauty & SPA',
    // parenting
    '奶粉尿布': 'Formula & Diapers',
    '绘本玩具': 'Books & Toys',
    '早教托管': 'Early Learning',
    '童装用品': 'Kids Gear',
    // social
    '请客送礼': 'Gifts & Hosting',
    '慈善捐款': 'Charity',
    '孝敬长辈': 'Family Support',
    '份子钱': 'Wedding Gift',
    // pets
    '宠物主粮': 'Pet Food',
    '宠物零食': 'Pet Treats',
    '宠物医疗': 'Vet & Care',
    '洗护用品': 'Grooming & Gear',
    // otherExpense & legacy
    '杂项支出': 'Miscellaneous',
    '临时开销': 'Ad-hoc Spend',
    '补差价': 'Price Difference',
    '其他': 'Other',
    'AI工具': 'AI Tools',
    '影音订阅': 'Streaming',
  };

  /// Returns the canonical built-in sub-category list for [category]
  /// (empty for income categories).
  static List<String> defaultSubCategoriesFor(LedgerCategory category) {
    return _defaultSubCategories[category] ?? const <String>[];
  }

  /// Returns an English label for built-in sub-categories when [isEnglish] is
  /// true, or returns custom user-created names verbatim.
  static String localizedSubCategoryLabel(
    String subCat, {
    required bool isEnglish,
  }) {
    final trimmed = subCat.trim();
    if (!isEnglish || trimmed.isEmpty) {
      return trimmed;
    }
    return _englishLabels[trimmed] ?? trimmed;
  }
}
