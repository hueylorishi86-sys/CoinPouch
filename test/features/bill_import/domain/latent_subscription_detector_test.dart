import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/features/bill_import/domain/latent_subscription_detector.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const detector = DefaultLatentSubscriptionDetector();
  final todayUtc = DateTime.utc(2026, 12, 28);
  final fixedCreatedAt = DateTime.utc(2026, 12, 28, 8, 0);

  LedgerTransaction makeTx({
    required String id,
    required DateTime dateUtc,
    required int amountMinor,
    String currency = 'CNY',
    required String merchant,
    String notes = '',
    LedgerTransactionType type = LedgerTransactionType.expense,
    LedgerCategory category = LedgerCategory.subscription,
    PaymentAccount account = PaymentAccount.alipay,
    String? linkedSubscriptionId,
  }) {
    final money = Money(amountMinor: amountMinor, currencyCode: currency);
    return LedgerTransaction(
      id: id,
      type: type,
      category: category,
      amount: money,
      exchangeRate: ExchangeRate.identity(currency),
      convertedAmount: money,
      account: account,
      occurredAtUtc: dateUtc,
      merchant: merchant,
      notes: notes,
      linkedSubscriptionId: linkedSubscriptionId,
      importSource: LedgerImportSource.alipay,
      createdAtUtc: fixedCreatedAt,
      updatedAtUtc: fixedCreatedAt,
    );
  }

  Subscription makeSubscription({
    required String id,
    required String name,
    String? templateKey,
    int amountMinor = 2500,
    String currency = 'CNY',
    SubscriptionStatus status = SubscriptionStatus.active,
  }) {
    return Subscription(
      id: id,
      name: name,
      templateKey: templateKey,
      providerChannel: BillingChannel.alipay,
      category: SubscriptionCategory.streaming,
      amount: Money(amountMinor: amountMinor, currencyCode: currency),
      billingCycle: BillingCycle.monthly,
      anchorDayOfMonth: 15,
      nextBillingAtUtc: DateTime.utc(2027, 1, 15),
      status: status,
      createdAtUtc: fixedCreatedAt,
      updatedAtUtc: fixedCreatedAt,
    );
  }

  group('IMP-17: Latent subscription discovery (positive detection & template enrichment)', () {
    test('detects Bilibili, ChatGPT Plus, iCloud+, and Baidu Netdisk with <=5% price variance', () {
      final txs = [
        // 1. Bilibili Big Member: 3 months, exact ¥25.00 on 15th
        makeTx(
          id: 'bili-1',
          dateUtc: DateTime.utc(2026, 10, 15),
          amountMinor: 2500,
          merchant: '哔哩哔哩大会员自动续费',
        ),
        makeTx(
          id: 'bili-2',
          dateUtc: DateTime.utc(2026, 11, 15),
          amountMinor: 2500,
          merchant: '哔哩哔哩大会员',
        ),
        makeTx(
          id: 'bili-3',
          dateUtc: DateTime.utc(2026, 12, 15),
          amountMinor: 2500,
          merchant: '哔哩哔哩有限公司',
          notes: '大会员连续包月',
        ),
        // 2. ChatGPT Plus: 2 months, USD $20.00 on 28th
        makeTx(
          id: 'gpt-1',
          dateUtc: DateTime.utc(2026, 11, 28),
          amountMinor: 2000,
          currency: 'USD',
          merchant: 'OPENAI *CHATGPT SUBSCR',
          account: PaymentAccount.creditCard,
        ),
        makeTx(
          id: 'gpt-2',
          dateUtc: DateTime.utc(2026, 12, 28),
          amountMinor: 2000,
          currency: 'USD',
          merchant: 'OpenAI ChatGPT Plus',
          account: PaymentAccount.creditCard,
        ),
        // 3. iCloud+: 3 months, ¥21.00 on 10th
        makeTx(
          id: 'icloud-1',
          dateUtc: DateTime.utc(2026, 10, 10),
          amountMinor: 2100,
          merchant: 'Apple iCloud+ 云存储',
        ),
        makeTx(
          id: 'icloud-2',
          dateUtc: DateTime.utc(2026, 11, 10),
          amountMinor: 2100,
          merchant: 'iCloud+',
        ),
        makeTx(
          id: 'icloud-3',
          dateUtc: DateTime.utc(2026, 12, 10),
          amountMinor: 2100,
          merchant: 'APPLE.COM/BILL iCloud',
        ),
        // 4. Baidu Netdisk: 3 months with <=5% price variance (¥25.00, ¥25.00, ¥26.00 -> 3.85%)
        makeTx(
          id: 'baidu-1',
          dateUtc: DateTime.utc(2026, 10, 3),
          amountMinor: 2500,
          merchant: '百度网盘自动续费',
        ),
        makeTx(
          id: 'baidu-2',
          dateUtc: DateTime.utc(2026, 11, 3),
          amountMinor: 2500,
          merchant: '百度网盘 SVIP',
        ),
        makeTx(
          id: 'baidu-3',
          dateUtc: DateTime.utc(2026, 12, 3),
          amountMinor: 2600,
          merchant: '百度网盘自动续费',
        ),
      ];

      final candidates = detector.detect(
        transactions: txs,
        existingSubscriptions: const [],
        todayUtc: todayUtc,
        localeCode: 'zh',
      );

      expect(candidates, hasLength(4));
      final byTemplate = {
        for (final c in candidates) c.templateKey: c,
      };

      // Bilibili
      final bili = byTemplate['bilibili_vip']!;
      expect(bili.displayName, 'B站大会员');
      expect(bili.amount, Money(amountMinor: 2500, currencyCode: 'CNY'));
      expect(bili.billingCycle, BillingCycle.monthly);
      expect(bili.anchorDayOfMonth, 15);
      expect(bili.nextBillingAtUtc, DateTime.utc(2027, 1, 15));
      expect(bili.category, SubscriptionCategory.streaming);
      expect(bili.providerChannel, BillingChannel.alipay);
      expect(bili.cancelGuideNote, contains('支付宝'));
      expect(bili.confidenceHigh, isTrue);
      expect(bili.matchedLedgerTxIds, ['bili-1', 'bili-2', 'bili-3']);

      // ChatGPT Plus
      final gpt = byTemplate['chatgpt_plus']!;
      expect(gpt.displayName, 'ChatGPT Plus');
      expect(gpt.amount, Money(amountMinor: 2000, currencyCode: 'USD'));
      expect(gpt.anchorDayOfMonth, 28);
      expect(gpt.nextBillingAtUtc, DateTime.utc(2027, 1, 28));
      expect(gpt.category, SubscriptionCategory.ai);
      expect(gpt.providerChannel, BillingChannel.webStripe);
      expect(gpt.confidenceHigh, isTrue);
      expect(gpt.matchedLedgerTxIds, ['gpt-1', 'gpt-2']);

      // iCloud+
      final icloud = byTemplate['icloud_plus']!;
      expect(icloud.displayName, 'iCloud+ 云存储');
      expect(icloud.amount, Money(amountMinor: 2100, currencyCode: 'CNY'));
      expect(icloud.anchorDayOfMonth, 10);
      expect(icloud.nextBillingAtUtc, DateTime.utc(2027, 1, 10));
      expect(icloud.category, SubscriptionCategory.cloud);
      expect(icloud.providerChannel, BillingChannel.appleIap);
      expect(icloud.matchedLedgerTxIds, ['icloud-1', 'icloud-2', 'icloud-3']);

      // Baidu Netdisk (latest price ¥26.00 within 5% of ¥25.00)
      final baidu = byTemplate['baidu_netdisk']!;
      expect(baidu.displayName, '百度网盘');
      expect(baidu.amount, Money(amountMinor: 2600, currencyCode: 'CNY'));
      expect(baidu.anchorDayOfMonth, 3);
      expect(baidu.nextBillingAtUtc, DateTime.utc(2027, 1, 3));
      expect(baidu.category, SubscriptionCategory.cloud);
      expect(baidu.matchedLedgerTxIds, ['baidu-1', 'baidu-2', 'baidu-3']);

      // Check English localization too
      final enCandidates = detector.detect(
        transactions: txs,
        existingSubscriptions: const [],
        todayUtc: todayUtc,
        localeCode: 'en',
      );
      final enBili = enCandidates.firstWhere((c) => c.templateKey == 'bilibili_vip');
      expect(enBili.displayName, 'Bilibili Big Member');
      expect(enBili.cancelGuideNote, contains('Alipay'));
    });

    test('tolerates <=5% FX variance via exact integer BigInt check and rejects >5% variance', () {
      final txs = [
        // FX variance 2.7% (¥144.00, ¥145.50, ¥148.00) -> PASS
        makeTx(
          id: 'fx-1',
          dateUtc: DateTime.utc(2026, 10, 20),
          amountMinor: 14400,
          merchant: 'Cursor Pro',
          account: PaymentAccount.creditCard,
        ),
        makeTx(
          id: 'fx-2',
          dateUtc: DateTime.utc(2026, 11, 20),
          amountMinor: 14550,
          merchant: 'Cursor Pro',
          account: PaymentAccount.creditCard,
        ),
        makeTx(
          id: 'fx-3',
          dateUtc: DateTime.utc(2026, 12, 20),
          amountMinor: 14800,
          merchant: 'Cursor Pro',
          account: PaymentAccount.creditCard,
        ),
        // Variance 7.5% (¥20.00 vs ¥21.50 across only 2 months) -> REJECT
        makeTx(
          id: 'var-1',
          dateUtc: DateTime.utc(2026, 11, 5),
          amountMinor: 2000,
          merchant: 'Acme Cloud Service',
          category: LedgerCategory.otherExpense,
        ),
        makeTx(
          id: 'var-2',
          dateUtc: DateTime.utc(2026, 12, 5),
          amountMinor: 2150,
          merchant: 'Acme Cloud Service',
          category: LedgerCategory.otherExpense,
        ),
      ];

      final candidates = detector.detect(
        transactions: txs,
        existingSubscriptions: const [],
        todayUtc: todayUtc,
      );

      expect(candidates, hasLength(1));
      expect(candidates.single.templateKey, 'cursor_pro');
      expect(candidates.single.matchedLedgerTxIds, ['fx-1', 'fx-2', 'fx-3']);
    });

    test('detects custom non-template subscription with suffix normalization and month-end clamping', () {
      final txs = [
        makeTx(
          id: 'wps-1',
          dateUtc: DateTime.utc(2026, 1, 31),
          amountMinor: 1500,
          merchant: '金山办公软件有限公司 *自动续费',
          notes: 'WPS超级会员连续包月',
          account: PaymentAccount.wechat,
          category: LedgerCategory.otherExpense,
        ),
        makeTx(
          id: 'wps-2',
          dateUtc: DateTime.utc(2026, 2, 28),
          amountMinor: 1500,
          merchant: '金山办公软件 自动续费',
          notes: 'WPS超级会员连续包月',
          account: PaymentAccount.wechat,
          category: LedgerCategory.otherExpense,
        ),
        makeTx(
          id: 'wps-3',
          dateUtc: DateTime.utc(2026, 3, 31),
          amountMinor: 1500,
          merchant: '金山办公软件有限公司',
          notes: 'WPS超级会员',
          account: PaymentAccount.wechat,
          category: LedgerCategory.otherExpense,
        ),
      ];

      final candidates = detector.detect(
        transactions: txs,
        existingSubscriptions: const [],
        todayUtc: DateTime.utc(2026, 4, 1),
      );

      expect(candidates, hasLength(1));
      final wps = candidates.single;
      expect(wps.templateKey, isNull);
      expect(wps.anchorDayOfMonth, 31);
      expect(wps.nextBillingAtUtc, DateTime.utc(2026, 4, 30));
      expect(wps.providerChannel, BillingChannel.wechatPay);
      expect(wps.confidenceHigh, isTrue);
      expect(wps.matchedLedgerTxIds, ['wps-1', 'wps-2', 'wps-3']);
    });

    test('respects lookbackMonths window and ignores income transactions', () {
      final txs = [
        // Old transactions outside 6-month lookback
        makeTx(
          id: 'old-1',
          dateUtc: DateTime.utc(2025, 10, 10),
          amountMinor: 1900,
          merchant: '微信读书',
        ),
        makeTx(
          id: 'old-2',
          dateUtc: DateTime.utc(2025, 11, 10),
          amountMinor: 1900,
          merchant: '微信读书',
        ),
        // Monthly salary income should never be treated as a subscription
        makeTx(
          id: 'sal-1',
          dateUtc: DateTime.utc(2026, 10, 10),
          amountMinor: 1500000,
          merchant: '科技公司工资',
          type: LedgerTransactionType.income,
          category: LedgerCategory.salary,
        ),
        makeTx(
          id: 'sal-2',
          dateUtc: DateTime.utc(2026, 11, 10),
          amountMinor: 1500000,
          merchant: '科技公司工资',
          type: LedgerTransactionType.income,
          category: LedgerCategory.salary,
        ),
      ];

      final candidates = detector.detect(
        transactions: txs,
        existingSubscriptions: const [],
        todayUtc: todayUtc,
        lookbackMonths: 6,
      );

      expect(candidates, isEmpty);
    });
  });

  group('IMP-18: Retail noise suppression & already-tracked subscription exclusion', () {
    test('suppresses noisy retail, food, coffee, and ride-hailing merchants even with monthly cadence', () {
      final txs = [
        // Luckin Coffee ¥9.90 on 5th of 3 months
        makeTx(
          id: 'luckin-1',
          dateUtc: DateTime.utc(2026, 10, 5),
          amountMinor: 990,
          merchant: '瑞幸咖啡(中关村店)',
          category: LedgerCategory.food,
        ),
        makeTx(
          id: 'luckin-2',
          dateUtc: DateTime.utc(2026, 11, 5),
          amountMinor: 990,
          merchant: '瑞幸咖啡(中关村店)',
          category: LedgerCategory.food,
        ),
        makeTx(
          id: 'luckin-3',
          dateUtc: DateTime.utc(2026, 12, 5),
          amountMinor: 990,
          merchant: '瑞幸咖啡(中关村店)',
          category: LedgerCategory.food,
        ),
        // Starbucks ¥32.00 on 8th of 3 months
        makeTx(
          id: 'sbux-1',
          dateUtc: DateTime.utc(2026, 10, 8),
          amountMinor: 3200,
          merchant: '星巴克',
          category: LedgerCategory.food,
        ),
        makeTx(
          id: 'sbux-2',
          dateUtc: DateTime.utc(2026, 11, 8),
          amountMinor: 3200,
          merchant: '星巴克',
          category: LedgerCategory.food,
        ),
        makeTx(
          id: 'sbux-3',
          dateUtc: DateTime.utc(2026, 12, 8),
          amountMinor: 3200,
          merchant: '星巴克',
          category: LedgerCategory.food,
        ),
        // Didi ride-hailing ¥18.00 on 12th of 3 months
        makeTx(
          id: 'didi-1',
          dateUtc: DateTime.utc(2026, 10, 12),
          amountMinor: 1800,
          merchant: '滴滴出行',
          category: LedgerCategory.transport,
        ),
        makeTx(
          id: 'didi-2',
          dateUtc: DateTime.utc(2026, 11, 12),
          amountMinor: 1800,
          merchant: '滴滴出行',
          category: LedgerCategory.transport,
        ),
        makeTx(
          id: 'didi-3',
          dateUtc: DateTime.utc(2026, 12, 12),
          amountMinor: 1800,
          merchant: '滴滴出行',
          category: LedgerCategory.transport,
        ),
        // FamilyMart convenience store, Meituan food, Taobao, Subway
        makeTx(
          id: 'fm-1',
          dateUtc: DateTime.utc(2026, 10, 2),
          amountMinor: 1200,
          merchant: '全家便利店',
          category: LedgerCategory.shopping,
        ),
        makeTx(
          id: 'fm-2',
          dateUtc: DateTime.utc(2026, 11, 2),
          amountMinor: 1200,
          merchant: '全家便利店',
          category: LedgerCategory.shopping,
        ),
        makeTx(
          id: 'mt-1',
          dateUtc: DateTime.utc(2026, 10, 6),
          amountMinor: 2800,
          merchant: '美团外卖',
          category: LedgerCategory.food,
        ),
        makeTx(
          id: 'mt-2',
          dateUtc: DateTime.utc(2026, 11, 6),
          amountMinor: 2800,
          merchant: '美团外卖',
          category: LedgerCategory.food,
        ),
        // Daily Coffee must NOT match ChatGPT Plus via substring 'ai'!
        makeTx(
          id: 'daily-1',
          dateUtc: DateTime.utc(2026, 10, 14),
          amountMinor: 2200,
          merchant: 'Daily Coffee',
          category: LedgerCategory.food,
        ),
        makeTx(
          id: 'daily-2',
          dateUtc: DateTime.utc(2026, 11, 14),
          amountMinor: 2200,
          merchant: 'Daily Coffee',
          category: LedgerCategory.food,
        ),
      ];

      final candidates = detector.detect(
        transactions: txs,
        existingSubscriptions: const [],
        todayUtc: todayUtc,
      );

      expect(candidates, isEmpty);
    });

    test('still detects retail platform memberships carrying explicit subscription keywords', () {
      final txs = [
        makeTx(
          id: 'jd-1',
          dateUtc: DateTime.utc(2026, 10, 18),
          amountMinor: 1500,
          merchant: '京东PLUS会员月卡',
          category: LedgerCategory.shopping,
        ),
        makeTx(
          id: 'jd-2',
          dateUtc: DateTime.utc(2026, 11, 18),
          amountMinor: 1500,
          merchant: '京东PLUS会员自动续费',
          category: LedgerCategory.shopping,
        ),
      ];

      final candidates = detector.detect(
        transactions: txs,
        existingSubscriptions: const [],
        todayUtc: todayUtc,
      );

      expect(candidates, hasLength(1));
      expect(candidates.single.amount, Money(amountMinor: 1500, currencyCode: 'CNY'));
      expect(candidates.single.anchorDayOfMonth, 18);
    });

    test('excludes merchants covered by non-cancelled existing subscriptions and linked transactions, but flags cancelled zombie charges', () {
      final txs = [
        // Covered by active template subscription (bilibili_vip) -> excluded
        makeTx(
          id: 'bili-1',
          dateUtc: DateTime.utc(2026, 10, 15),
          amountMinor: 2500,
          merchant: '哔哩哔哩大会员',
        ),
        makeTx(
          id: 'bili-2',
          dateUtc: DateTime.utc(2026, 11, 15),
          amountMinor: 2500,
          merchant: '哔哩哔哩大会员',
        ),
        // Covered by pendingCancel subscription matched by name (no templateKey) -> excluded
        makeTx(
          id: 'qqm-1',
          dateUtc: DateTime.utc(2026, 10, 11),
          amountMinor: 1500,
          merchant: 'QQ音乐豪华绿钻自动续费',
        ),
        makeTx(
          id: 'qqm-2',
          dateUtc: DateTime.utc(2026, 11, 11),
          amountMinor: 1500,
          merchant: 'QQ音乐豪华绿钻',
        ),
        // Already linked to a subscription -> excluded
        makeTx(
          id: 'linked-1',
          dateUtc: DateTime.utc(2026, 10, 9),
          amountMinor: 1900,
          merchant: '微信读书',
          linkedSubscriptionId: 'sub-weread',
        ),
        makeTx(
          id: 'linked-2',
          dateUtc: DateTime.utc(2026, 11, 9),
          amountMinor: 1900,
          merchant: '微信读书',
          linkedSubscriptionId: 'sub-weread',
        ),
        // Cancelled subscription that STILL billed -> SHOULD be detected!
        makeTx(
          id: 'zombie-1',
          dateUtc: DateTime.utc(2026, 10, 22),
          amountMinor: 2500,
          merchant: '爱奇艺黄金VIP自动续费',
        ),
        makeTx(
          id: 'zombie-2',
          dateUtc: DateTime.utc(2026, 11, 22),
          amountMinor: 2500,
          merchant: '爱奇艺黄金VIP自动续费',
        ),
      ];

      final existingSubs = [
        makeSubscription(
          id: 'sub-bili',
          name: 'B站大会员',
          templateKey: 'bilibili_vip',
          status: SubscriptionStatus.active,
        ),
        makeSubscription(
          id: 'sub-qqm',
          name: 'QQ音乐豪华绿钻',
          templateKey: null,
          amountMinor: 1500,
          status: SubscriptionStatus.pendingCancel,
        ),
        makeSubscription(
          id: 'sub-iqiyi-old',
          name: '爱奇艺',
          templateKey: 'iqiyi',
          status: SubscriptionStatus.cancelled,
        ),
      ];

      final candidates = detector.detect(
        transactions: txs,
        existingSubscriptions: existingSubs,
        todayUtc: todayUtc,
      );

      expect(candidates, hasLength(1));
      expect(candidates.single.templateKey, 'iqiyi');
      expect(candidates.single.matchedLedgerTxIds, ['zombie-1', 'zombie-2']);
    });

    test('rejects non-monthly sporadic dates across adjacent calendar months (e.g. 5 days apart)', () {
      final txs = [
        makeTx(
          id: 'sporadic-1',
          dateUtc: DateTime.utc(2026, 10, 29),
          amountMinor: 1990,
          merchant: '夸克网盘',
        ),
        makeTx(
          id: 'sporadic-2',
          dateUtc: DateTime.utc(2026, 11, 3),
          amountMinor: 1990,
          merchant: '夸克网盘',
        ),
      ];

      final candidates = detector.detect(
        transactions: txs,
        existingSubscriptions: const [],
        todayUtc: todayUtc,
      );

      expect(candidates, isEmpty);
    });

    test('BigInt variance check never overflows near Money.maxSafeMinor and handles outlier isolation + deterministic sorting', () {
      // Exact BigInt boundary test near Money.maxSafeMinor (9,999,999,999,999)
      expect(
        DefaultLatentSubscriptionDetector.isWithinVarianceBps(
          Money.maxSafeMinor,
          Money.maxSafeMinor - 100000000000, // ~1%
        ),
        isTrue,
      );
      expect(
        DefaultLatentSubscriptionDetector.isWithinVarianceBps(
          Money.maxSafeMinor,
          Money.maxSafeMinor - 600000000000, // ~6%
        ),
        isFalse,
      );

      // Mixed recurring ¥21 iCloud charges + 1 unrelated ¥680 outlier + lower-confidence 2-month custom sub
      final txs = [
        makeTx(
          id: 'ic-1',
          dateUtc: DateTime.utc(2026, 10, 10),
          amountMinor: 2100,
          merchant: 'iCloud+',
        ),
        makeTx(
          id: 'ic-2',
          dateUtc: DateTime.utc(2026, 11, 10),
          amountMinor: 2100,
          merchant: 'iCloud+',
        ),
        makeTx(
          id: 'ic-outlier',
          dateUtc: DateTime.utc(2026, 11, 12),
          amountMinor: 68000,
          merchant: 'iCloud+',
        ),
        makeTx(
          id: 'ic-3',
          dateUtc: DateTime.utc(2026, 12, 10),
          amountMinor: 2100,
          merchant: 'iCloud+',
        ),
        // Non-template 2-month custom sub (confidenceHigh == false) -> sorts after iCloud+
        makeTx(
          id: 'custom-1',
          dateUtc: DateTime.utc(2026, 11, 5),
          amountMinor: 9900,
          merchant: 'FitLab会员月卡',
          category: LedgerCategory.health,
        ),
        makeTx(
          id: 'custom-2',
          dateUtc: DateTime.utc(2026, 12, 5),
          amountMinor: 9900,
          merchant: 'FitLab会员自动续费',
          category: LedgerCategory.health,
        ),
      ];

      final candidates = detector.detect(
        transactions: txs,
        existingSubscriptions: const [],
        todayUtc: todayUtc,
      );

      expect(candidates, hasLength(2));
      // First: high-confidence template match with 3 occurrences (excluding outlier!)
      expect(candidates[0].templateKey, 'icloud_plus');
      expect(candidates[0].confidenceHigh, isTrue);
      expect(candidates[0].matchedLedgerTxIds, ['ic-1', 'ic-2', 'ic-3']);
      // Second: non-template 2-month custom sub (confidenceHigh == false)
      expect(candidates[1].templateKey, isNull);
      expect(candidates[1].confidenceHigh, isFalse);
      expect(candidates[1].matchedLedgerTxIds, ['custom-1', 'custom-2']);
    });
  });
}
