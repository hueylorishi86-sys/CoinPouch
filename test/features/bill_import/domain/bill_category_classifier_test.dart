import 'package:flutter_test/flutter_test.dart';

import 'package:leakguard/core/domain/domain.dart';
import 'package:leakguard/features/bill_import/domain/bill_category_classifier.dart';

void main() {
  const classifier = DefaultBillCategoryClassifier();

  group('IMP-13 (part 2): DefaultBillCategoryClassifier full 18-category & payment account coverage', () {
    test('maps 25+ native Alipay categories accurately for expenses', () {
      final alipayCases = <String, LedgerCategory>{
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
        '住房物业': LedgerCategory.housing,
        '充值缴费': LedgerCategory.utilities,
        '生活服务': LedgerCategory.utilities,
        '文化休闲': LedgerCategory.entertainment,
        '运动户外': LedgerCategory.entertainment,
        '医疗健康': LedgerCategory.health,
        '教育培训': LedgerCategory.education,
        '酒店旅游': LedgerCategory.travel,
        '转账红包': LedgerCategory.social,
        '亲友代付': LedgerCategory.social,
        '公益捐赠': LedgerCategory.social,
        '人情往来': LedgerCategory.social,
      };

      for (final entry in alipayCases.entries) {
        final result = classifier.classify(
          type: LedgerTransactionType.expense,
          rawCategory: entry.key,
          merchant: '未知商户',
        );
        expect(result, entry.value, reason: 'Alipay rawCategory=${entry.key}');
        expect(result.isExpense, isTrue);
      }

      // 商业服务 / 保险 / 其他 fall through to keyword classifier
      expect(
        classifier.classify(
          type: LedgerTransactionType.expense,
          rawCategory: '商业服务',
          merchant: 'OpenAI ChatGPT Plus',
        ),
        LedgerCategory.subscription,
      );
      expect(
        classifier.classify(
          type: LedgerTransactionType.expense,
          rawCategory: '其他',
          merchant: '完全未知小店',
        ),
        LedgerCategory.otherExpense,
      );
    });

    test('covers all 12 expense categories via CN/EN merchant & product keywords', () {
      final expenseKeywordCases = <({String merchant, String notes, LedgerCategory expected})>[
        (merchant: '哔哩哔哩', notes: '大会员连续包月', expected: LedgerCategory.subscription),
        (merchant: 'Apple.com/bill', notes: 'iCloud+ 200GB', expected: LedgerCategory.subscription),
        (merchant: 'Anthropic', notes: 'Claude Pro', expected: LedgerCategory.subscription),
        (merchant: '腾讯视频', notes: 'VIP自动续费', expected: LedgerCategory.subscription),
        (merchant: '百度网盘', notes: '超级会员', expected: LedgerCategory.subscription),
        (merchant: '瑞幸咖啡', notes: '生椰拿铁', expected: LedgerCategory.food),
        (merchant: 'Starbucks', notes: 'Iced Latte', expected: LedgerCategory.food),
        (merchant: '美团外卖', notes: '午餐', expected: LedgerCategory.food),
        (merchant: '滴滴出行', notes: '快车', expected: LedgerCategory.transport),
        (merchant: '中石化', notes: '95号汽油加油', expected: LedgerCategory.transport),
        (merchant: '美团单车', notes: '骑行', expected: LedgerCategory.transport),
        (merchant: '携程旅行', notes: '机票订单', expected: LedgerCategory.travel),
        (merchant: '铁路12306', notes: '高铁二等座', expected: LedgerCategory.travel),
        (merchant: '亚朵酒店', notes: '入住两晚', expected: LedgerCategory.travel),
        (merchant: '盒马鲜生', notes: '生鲜水果', expected: LedgerCategory.shopping),
        (merchant: '山姆会员商店', notes: '日用品采购', expected: LedgerCategory.shopping),
        (merchant: '京东自营', notes: '键盘', expected: LedgerCategory.shopping),
        (merchant: '链家自如', notes: '12月房租', expected: LedgerCategory.housing),
        (merchant: '国家电网', notes: '电费缴纳', expected: LedgerCategory.utilities),
        (merchant: '中国移动', notes: '话费充值', expected: LedgerCategory.utilities),
        (merchant: '老百姓大药房', notes: '感冒药', expected: LedgerCategory.health),
        (merchant: 'CVS Pharmacy', notes: 'Prescription', expected: LedgerCategory.health),
        (merchant: '极客时间', notes: '专栏课程', expected: LedgerCategory.education),
        (merchant: '万达电影', notes: '电影票', expected: LedgerCategory.entertainment),
        (merchant: 'Steam', notes: 'Game purchase', expected: LedgerCategory.entertainment),
        (merchant: '微信红包', notes: '生日礼金', expected: LedgerCategory.social),
        (merchant: '不知名小摊', notes: '杂项', expected: LedgerCategory.otherExpense),
      ];

      final seen = <LedgerCategory>{};
      for (final c in expenseKeywordCases) {
        final actual = classifier.classify(
          type: LedgerTransactionType.expense,
          merchant: c.merchant,
          notes: c.notes,
        );
        expect(actual, c.expected, reason: '${c.merchant} / ${c.notes}');
        expect(actual.isExpense, isTrue);
        seen.add(actual);
      }
      expect(seen.length, 12);
    });

    test('covers all 6 income categories via CN/EN keywords and NEVER returns an expense category', () {
      final incomeCases = <({String merchant, String notes, String rawCategory, LedgerCategory expected})>[
        (merchant: '某科技公司', notes: '12月代发工资', rawCategory: '工资', expected: LedgerCategory.salary),
        (merchant: 'ACME Corp', notes: 'Monthly Payroll', rawCategory: '', expected: LedgerCategory.salary),
        (merchant: '财务部', notes: '季度绩效奖金', rawCategory: '', expected: LedgerCategory.bonus),
        (merchant: '财务部', notes: '出差费用报销回款', rawCategory: '', expected: LedgerCategory.reimbursementIn),
        (merchant: '余额宝', notes: '理财收益结息', rawCategory: '投资理财', expected: LedgerCategory.investment),
        (merchant: '闲鱼二手', notes: '出售闲置耳机', rawCategory: '', expected: LedgerCategory.sideIncome),
        (merchant: '张三', notes: 'AA回款', rawCategory: '餐饮美食', expected: LedgerCategory.otherIncome),
      ];

      final seen = <LedgerCategory>{};
      for (final c in incomeCases) {
        final actual = classifier.classify(
          type: LedgerTransactionType.income,
          merchant: c.merchant,
          notes: c.notes,
          rawCategory: c.rawCategory,
        );
        expect(actual, c.expected, reason: '${c.merchant} / ${c.notes} / ${c.rawCategory}');
        expect(actual.isIncome, isTrue);
        seen.add(actual);
      }
      expect(seen.length, LedgerCategory.incomeCategories.length);
    });

    test('avoids false-positive English substring hits (e.g. current != rent, sketch != etc)', () {
      expect(
        classifier.classify(
          type: LedgerTransactionType.expense,
          merchant: 'Current Sketch Studio',
          notes: 'General service',
        ),
        LedgerCategory.otherExpense,
      );
    });

    test('maps WeChat/Alipay/Bank raw payment method strings to PaymentAccount accurately', () {
      expect(
        DefaultBillCategoryClassifier.classifyPaymentAccount('零钱'),
        PaymentAccount.wechat,
      );
      expect(
        DefaultBillCategoryClassifier.classifyPaymentAccount('零钱通'),
        PaymentAccount.wechat,
      );
      expect(
        DefaultBillCategoryClassifier.classifyPaymentAccount('余额宝'),
        PaymentAccount.alipay,
      );
      expect(
        DefaultBillCategoryClassifier.classifyPaymentAccount('花呗'),
        PaymentAccount.alipay,
      );
      expect(
        DefaultBillCategoryClassifier.classifyPaymentAccount('招商银行信用卡(5678)'),
        PaymentAccount.creditCard,
      );
      expect(
        DefaultBillCategoryClassifier.classifyPaymentAccount('工商银行储蓄卡(8888)'),
        PaymentAccount.bankCard,
      );
      expect(
        DefaultBillCategoryClassifier.classifyPaymentAccount('现金支付'),
        PaymentAccount.cash,
      );
      expect(
        DefaultBillCategoryClassifier.classifyPaymentAccount(
          '/',
          fallback: PaymentAccount.wechat,
        ),
        PaymentAccount.wechat,
      );
    });
  });
}
