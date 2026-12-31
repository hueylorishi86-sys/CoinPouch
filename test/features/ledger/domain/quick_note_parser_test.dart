import 'package:coinpouch/core/domain/enums.dart';
import 'package:coinpouch/features/ledger/domain/category_catalog.dart';
import 'package:coinpouch/features/ledger/domain/quick_note_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const parser = QuickNoteParser();

  group('QuickNoteParser — Arabic & Standard Inputs', () {
    test('parses coffee with exact sub-category, merchant, and notes', () {
      final res = parser.parse('咖啡 18.5');
      expect(res, isNotNull);
      expect(res!.amountMinor, equals(1850));
      expect(res.currencyCode, equals('CNY'));
      expect(res.type, equals(LedgerTransactionType.expense));
      expect(res.category, equals(LedgerCategory.food));
      expect(res.subCategory, equals('咖啡奶茶'));
      expect(res.merchant, equals('咖啡'));
      expect(res.notes, equals('咖啡'));
    });

    test('falls back to major category + empty subCategory + notes when no sub-category matches', () {
      final res = parser.parse('烧烤 88');
      expect(res, isNotNull);
      expect(res!.amountMinor, equals(8800));
      expect(res.type, equals(LedgerTransactionType.expense));
      expect(res.category, equals(LedgerCategory.food));
      expect(res.subCategory, isEmpty);
      expect(res.merchant, equals('烧烤'));
      expect(res.notes, equals('烧烤'));

      final hotpot = parser.parse('火锅 260');
      expect(hotpot!.category, equals(LedgerCategory.food));
      expect(hotpot.subCategory, isEmpty);
      expect(hotpot.notes, equals('火锅'));
    });

    test('parses direction, payment account, and reversed order', () {
      final taxi = parser.parse('打车 14.8 微信');
      expect(taxi!.amountMinor, equals(1480));
      expect(taxi.category, equals(LedgerCategory.transport));
      expect(taxi.subCategory, equals('打车租车'));
      expect(taxi.account, equals(PaymentAccount.wechat));
      expect(taxi.merchant, equals('打车'));

      final salary = parser.parse('收入 工资 8500');
      expect(salary!.amountMinor, equals(850000));
      expect(salary.type, equals(LedgerTransactionType.income));
      expect(salary.category, equals(LedgerCategory.salary));
      expect(salary.subCategory, isEmpty);

      final bonusRedPacket = parser.parse('+200 红包');
      expect(bonusRedPacket!.amountMinor, equals(20000));
      expect(bonusRedPacket.type, equals(LedgerTransactionType.income));

      final numberOnly = parser.parse('28.5');
      expect(numberOnly!.amountMinor, equals(2850));
      expect(numberOnly.category, equals(LedgerCategory.otherExpense));
      expect(numberOnly.merchant, isEmpty);
      expect(numberOnly.notes, isEmpty);

      expect(parser.parse('   '), isNull);
      expect(parser.parse('没有数字'), isNull);
      expect(parser.parse('0'), isNull);
    });

    test('handles ambiguous Huabei token cleanly (solo repayment vs payment account)', () {
      final repay = parser.parse('花呗 500');
      expect(repay!.amountMinor, equals(50000));
      expect(repay.category, equals(LedgerCategory.repayment));
      expect(repay.subCategory, equals('花呗'));
      expect(repay.account, isNull);

      final lunchWithHuabei = parser.parse('午饭 25 花呗');
      expect(lunchWithHuabei!.amountMinor, equals(2500));
      expect(lunchWithHuabei.category, equals(LedgerCategory.food));
      expect(lunchWithHuabei.subCategory, equals('早午晚餐'));
      expect(lunchWithHuabei.account, equals(PaymentAccount.alipay));
    });
  });

  group('QuickNoteParser — Spoken Chinese Numbers (Voice-to-Text)', () {
    test('normalizes spoken yuan/jiao/fen and colloquial shorthand cleanly', () {
      final cases = <String, ({int minor, LedgerCategory cat, String sub})>{
        '咖啡 十八块五': (
          minor: 1850,
          cat: LedgerCategory.food,
          sub: '咖啡奶茶',
        ),
        '打车 二十五元': (
          minor: 2500,
          cat: LedgerCategory.transport,
          sub: '打车租车',
        ),
        '买菜 一百二': (
          minor: 12000,
          cat: LedgerCategory.food,
          sub: '烹饪食材',
        ),
        '零食 五块': (
          minor: 500,
          cat: LedgerCategory.food,
          sub: '水果零食',
        ),
        '奶茶 三块八毛': (
          minor: 380,
          cat: LedgerCategory.food,
          sub: '咖啡奶茶',
        ),
        '房租 一千五': (
          minor: 150000,
          cat: LedgerCategory.housing,
          sub: '房租物业',
        ),
        '买菜 一百零五块五': (
          minor: 10550,
          cat: LedgerCategory.food,
          sub: '烹饪食材',
        ),
        '咖啡 三块八毛五': (
          minor: 385,
          cat: LedgerCategory.food,
          sub: '咖啡奶茶',
        ),
        '水果 五毛': (
          minor: 50,
          cat: LedgerCategory.food,
          sub: '水果零食',
        ),
        '咖啡 18块5': (
          minor: 1850,
          cat: LedgerCategory.food,
          sub: '咖啡奶茶',
        ),
      };

      for (final entry in cases.entries) {
        final result = parser.parse(entry.key);
        expect(result, isNotNull, reason: 'Expected match for "${entry.key}"');
        expect(
          result!.amountMinor,
          equals(entry.value.minor),
          reason: 'Amount mismatch for "${entry.key}"',
        );
        expect(
          result.category,
          equals(entry.value.cat),
          reason: 'Category mismatch for "${entry.key}"',
        );
        expect(
          result.subCategory,
          equals(entry.value.sub),
          reason: 'Sub-category mismatch for "${entry.key}"',
        );
      }
    });

    test('does not corrupt brand names containing Chinese digits when Arabic amount is present', () {
      final milkTea = parser.parse('一点点 18');
      expect(milkTea!.amountMinor, equals(1800));
      expect(milkTea.category, equals(LedgerCategory.food));
      expect(milkTea.subCategory, equals('咖啡奶茶'));
      expect(milkTea.merchant, equals('一点点'));

      final movie = parser.parse('万达电影 55');
      expect(movie!.amountMinor, equals(5500));
      expect(movie.category, equals(LedgerCategory.entertainment));
      expect(movie.subCategory, equals('电影'));
      expect(movie.merchant, equals('万达电影'));
    });
  });

  group('QuickNoteParser — All 21 v3 Expense Categories Coverage', () {
    test('classifies representative phrases across every single v3 category', () {
      final samples = <String, (LedgerCategory, String)>{
        '亲友转账 500': (LedgerCategory.transfer, '亲友转账'),
        '顺丰快递 15': (LedgerCategory.daily, '快递邮寄'),
        '上门保洁 120': (LedgerCategory.service, '家政保洁'),
        '全家便利店 19.8': (LedgerCategory.consumption, '便利店'),
        '瑞幸咖啡 9.9': (LedgerCategory.food, '咖啡奶茶'),
        '优衣库外套 299': (LedgerCategory.shopping, '穿搭'),
        '水电费 180': (LedgerCategory.housing, '水电燃气'),
        '地铁 6': (LedgerCategory.transport, '公交地铁'),
        '充话费 100': (LedgerCategory.telecom, '手机话费'),
        '健身房 199': (LedgerCategory.entertainment, '运动健身'),
        '洗牙 260': (LedgerCategory.health, '体检牙科'),
        '考研培训 1200': (LedgerCategory.education, '培训考试'),
        '发红包 200': (LedgerCategory.redPacket, '微信红包'),
        '全季酒店 420': (LedgerCategory.travel, '酒店住宿'),
        '基金定投 1000': (LedgerCategory.investExpense, '基金'),
        '京东白条 350': (LedgerCategory.repayment, '京东白条'),
        '理发 68': (LedgerCategory.beauty, '美发造型'),
        '奶粉 298': (LedgerCategory.parenting, '奶粉尿布'),
        '份子钱 600': (LedgerCategory.social, '份子钱'),
        '猫粮 188': (LedgerCategory.pets, '宠物主粮'),
        '随机开销 42': (LedgerCategory.otherExpense, ''),
      };

      expect(samples.length, equals(21));
      final coveredCategories = <LedgerCategory>{};
      for (final entry in samples.entries) {
        final parsed = parser.parse(entry.key);
        expect(parsed, isNotNull, reason: 'Failed to parse "${entry.key}"');
        expect(
          parsed!.category,
          equals(entry.value.$1),
          reason: 'Category mismatch for "${entry.key}"',
        );
        expect(
          parsed.subCategory,
          equals(entry.value.$2),
          reason: 'Sub-category mismatch for "${entry.key}"',
        );
        coveredCategories.add(parsed.category);
      }
      expect(
        coveredCategories,
        equals(LedgerCategory.calculatorExpenseCategories.toSet()),
      );
    });
  });

  group('CategoryCatalog', () {
    test('provides non-empty built-in sub-categories and English labels for all 21 calculator categories', () {
      expect(LedgerCategory.calculatorExpenseCategories, hasLength(21));
      for (final category in LedgerCategory.calculatorExpenseCategories) {
        final subCats = CategoryCatalog.defaultSubCategoriesFor(category);
        expect(
          subCats,
          isNotEmpty,
          reason: 'Missing default sub-categories for ${category.dbValue}',
        );
        for (final sub in subCats) {
          expect(
            CategoryCatalog.localizedSubCategoryLabel(sub, isEnglish: false),
            equals(sub),
          );
          final en = CategoryCatalog.localizedSubCategoryLabel(
            sub,
            isEnglish: true,
          );
          expect(
            en,
            isNot(equals(sub)),
            reason: 'Missing English translation for built-in "$sub"',
          );
        }
      }

      // Custom sub-category name passes through verbatim in English mode.
      expect(
        CategoryCatalog.localizedSubCategoryLabel('自定义夜宵', isEnglish: true),
        equals('自定义夜宵'),
      );
    });
  });
}
