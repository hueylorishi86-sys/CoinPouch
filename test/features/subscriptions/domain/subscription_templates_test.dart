import 'package:flutter_test/flutter_test.dart';
import 'package:leakguard/core/domain/domain.dart';
import 'package:leakguard/core/money/money.dart';
import 'package:leakguard/features/subscriptions/domain/subscription_templates.dart';

void main() {
  group('SubscriptionTemplates catalog', () {
    test('contains all 18 curated overseas and China templates with unique keys', () {
      expect(SubscriptionTemplates.all, hasLength(18));

      final keys = SubscriptionTemplates.all.map((t) => t.key).toSet();
      expect(keys, hasLength(SubscriptionTemplates.all.length));

      const requiredKeys = [
        // Overseas (10)
        'chatgpt_plus',
        'claude_pro',
        'cursor_pro',
        'netflix',
        'spotify',
        'youtube_premium',
        'icloud_plus',
        'google_one',
        'notion_plus',
        'apple_music',
        // China (8)
        'weread',
        'bilibili_vip',
        'netease_music_vip',
        'baidu_netdisk',
        'tencent_video',
        'iqiyi',
        'quark_netdisk',
        'broadband_mobile',
      ];
      for (final key in requiredKeys) {
        expect(
          SubscriptionTemplates.byKey(key),
          isNotNull,
          reason: 'Expected curated template "$key" to exist.',
        );
      }
    });

    test(
      'every template has valid ISO 4217 currency, integer minor amount, and bilingual EN/ZH copy',
      () {
        for (final template in SubscriptionTemplates.all) {
          expect(CurrencyRegistry.isSupported(template.defaultCurrency), isTrue);
          expect(template.suggestedAmountMinor, greaterThan(0));
          expect(
            template.suggestedAmount,
            equals(
              Money(
                amountMinor: template.suggestedAmountMinor,
                currencyCode: template.defaultCurrency,
              ),
            ),
          );
          expect(template.nameEn.trim(), isNotEmpty);
          expect(template.nameZh.trim(), isNotEmpty);
          expect(template.cancelGuideEn.trim(), isNotEmpty);
          expect(template.cancelGuideZh.trim(), isNotEmpty);
          expect(template.localizedName('zh_CN'), equals(template.nameZh));
          expect(template.localizedName('en_US'), equals(template.nameEn));
          expect(template.localizedCancelGuide('zh'), equals(template.cancelGuideZh));
          expect(template.localizedCancelGuide('en'), equals(template.cancelGuideEn));
        }
      },
    );

    test('forRegion partitions global (10) and china (8) templates cleanly', () {
      final global = SubscriptionTemplates.forRegion(SubscriptionTemplateRegion.global);
      final china = SubscriptionTemplates.forRegion(SubscriptionTemplateRegion.china);

      expect(global, hasLength(10));
      expect(china, hasLength(8));
      expect(global.every((t) => t.defaultCurrency == 'USD'), isTrue);
      expect(china.every((t) => t.defaultCurrency == 'CNY'), isTrue);
    });

    test('search matches English, Chinese, key, and alias queries case-insensitively', () {
      final chatgptMatches = SubscriptionTemplates.search('chatgpt');
      expect(chatgptMatches.map((t) => t.key), contains('chatgpt_plus'));

      final bilibiliMatches = SubscriptionTemplates.search('大会员');
      expect(bilibiliMatches.map((t) => t.key), contains('bilibili_vip'));

      final neteaseMatches = SubscriptionTemplates.search('黑胶');
      expect(neteaseMatches.map((t) => t.key), contains('netease_music_vip'));

      final broadbandMatches = SubscriptionTemplates.search('宽带');
      expect(broadbandMatches.map((t) => t.key), contains('broadband_mobile'));

      final aiTemplates = SubscriptionTemplates.search(
        '',
        category: SubscriptionCategory.ai,
      );
      expect(
        aiTemplates.map((t) => t.key).toSet(),
        equals({'chatgpt_plus', 'claude_pro', 'cursor_pro'}),
      );

      expect(SubscriptionTemplates.byKey('does_not_exist'), isNull);
    });
  });
}
