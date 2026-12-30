/// Pure Dart latent recurring subscription discovery engine
/// (`docs/BILL_IMPORT_SPEC.md` §3.5).
///
/// Strictly zero floating-point arithmetic: all amount consistency checks use
/// exact [BigInt] cross-multiplication (`abs(a - b) * 10000 <= max(a, b) * bps`).
library;

import 'dart:math' as math;

import '../../../core/domain/domain.dart';
import '../../ledger/domain/ledger_subscription_bridge.dart'
    show mapLedgerCategoryToSubscriptionCategory, mapPaymentAccountToBillingChannel;
import '../../subscriptions/domain/renewal_scheduler.dart';
import '../../subscriptions/domain/subscription_templates.dart';
import 'bill_import_models.dart';

/// Default pure-Dart implementation of [LatentSubscriptionDetector].
final class DefaultLatentSubscriptionDetector
    implements LatentSubscriptionDetector {
  const DefaultLatentSubscriptionDetector({
    this.scheduler = const DefaultRenewalScheduler(),
    this.maxAmountVarianceBasisPoints = 500,
  });

  final RenewalScheduler scheduler;

  /// Maximum allowed relative price spread inside a recurring charge cluster,
  /// expressed in integer basis points (`500` = `5%`).
  final int maxAmountVarianceBasisPoints;

  static final BigInt _bpsScale = BigInt.from(10000);
  static final BigInt _existingSubMatchVarianceBps = BigInt.from(1500); // 15%

  static final RegExp _parenthesizedSegment = RegExp(r'[(（][^()（）]*[)）]');
  static final RegExp _longDigits = RegExp(r'\d{6,}');
  static final RegExp _clearingPrefixPattern = RegExp(
    r'^(?:财付通支付|财付通|微信支付|微信零钱|支付宝|网联消费|网联|银联代扣|银联|快捷支付|tenpay|wechat\s*pay|wechat|wxpay|alipay)[\s\-_:：/·・]+',
    caseSensitive: false,
  );
  static final RegExp _englishNoiseTokens = RegExp(
    r'(?:^|[\s\*\-.,_]+)(?:co\.?\s*,?\s*ltd\.?|pte\.?\s*ltd\.?|ltd\.?|inc\.?|llc\.?|corp\.?|gmbh|auto[\-\s]?renew(?:al)?|subscription|subscr|recurring|monthly|billing)(?=$|[\s\*\-.,_]+)',
    caseSensitive: false,
  );
  static final RegExp _stripPunctuationAndSpace = RegExp(
    r'''[\s\u00A0\u3000\.,\-_\/\\()（）\[\]【】·・&*`'"!?:;+]+''',
  );
  static final RegExp _displayCleanupNoise = RegExp(
    r'(?:[\s\*·・\-]*(?:自动续费|连续包月|连续包季|连续包年|免密扣款|有限责任公司|股份有限公司|有限公司))+$',
  );
  static final RegExp _collapseSpaces = RegExp(r'\s+');

  static const List<String> _chineseGroupStripMarkers = [
    '有限责任公司',
    '股份有限公司',
    '有限公司',
    '自动续费',
    '连续包月',
    '连续包季',
    '连续包年',
    '免密扣款',
    '自动扣款',
    '代扣服务',
    '代扣',
  ];

  static const List<String> _chinesePeriodCardSuffixes = [
    '月卡',
    '季卡',
    '年卡',
  ];

  static const List<String> _strongSubscriptionChineseKeywords = [
    '自动续费',
    '连续包月',
    '连续包季',
    '连续包年',
    '会员',
    '大会员',
    '月卡',
    '季卡',
    '年卡',
    '订阅',
    '免密',
    '套餐',
    '月租',
    '网盘',
    '云存储',
    '云空间',
    '无限卡',
    '黑胶',
    '绿钻',
    '超级影视',
    '超级会员',
  ];

  static final List<RegExp> _strongSubscriptionEnglishPatterns = [
    RegExp(r'(?:^|[^a-z0-9])s?vip(?:$|[^a-z0-9])', caseSensitive: false),
    RegExp(r'88vip', caseSensitive: false),
    RegExp(r'(?:^|[^a-z0-9])plus(?:$|[^a-z0-9])', caseSensitive: false),
    RegExp(r'(?:^|[^a-z0-9])pro(?:$|[^a-z0-9])', caseSensitive: false),
    RegExp(r'(?:^|[^a-z0-9])premium(?:$|[^a-z0-9])', caseSensitive: false),
    RegExp(r'icloud', caseSensitive: false),
    RegExp(r'apple\.com/bill', caseSensitive: false),
    RegExp(r'subscr(?:iption)?', caseSensitive: false),
    RegExp(r'auto[\-\s]?renew', caseSensitive: false),
    RegExp(r'membership', caseSensitive: false),
    RegExp(r'copilot', caseSensitive: false),
  ];

  static const List<String> _noisyRetailKeywords = [
    '美团',
    '饿了么',
    '滴滴',
    'didi',
    '高德打车',
    '曹操出行',
    't3出行',
    '享道',
    '哈啰',
    '青桔',
    '瑞幸',
    'luckin',
    '星巴克',
    'starbucks',
    '库迪',
    '喜茶',
    '奈雪',
    '霸王茶姬',
    '蜜雪冰城',
    '肯德基',
    'kfc',
    '麦当劳',
    'mcdonald',
    '必胜客',
    '海底捞',
    '全家',
    'familymart',
    '罗森',
    'lawson',
    '7-11',
    '711',
    '7eleven',
    '便利蜂',
    '盒马',
    '山姆',
    '叮咚买菜',
    '朴朴',
    '永辉',
    '大润发',
    '沃尔玛',
    'walmart',
    'costco',
    '开市客',
    '淘宝',
    '天猫',
    '拼多多',
    '京东',
    '唯品会',
    '抖音',
    '小红书',
    'amazon',
    'target',
    '地铁',
    '公交',
    '乘车码',
    '通卡',
    '羊城通',
    '一卡通',
    '停车',
    '高速',
    '中石化',
    '中石油',
    '加油',
    '超市',
    '便利店',
    '菜市场',
    '食堂',
    '餐饮',
    '咖啡',
    'coffee',
    'cafe',
    '奶茶',
    '烘焙',
    '面包',
    '外卖',
    'uber',
    'lyft',
    'grab',
    'doordash',
    'deliveroo',
    'subway',
    'metro',
    'grocery',
    'supermarket',
    'convenience',
    'pharmacy',
    '药房',
    '药店',
    '医院',
    '红包',
    '转账',
  ];

  static const Set<LedgerCategory> _noisyCategories = {
    LedgerCategory.food,
    LedgerCategory.transport,
    LedgerCategory.shopping,
    LedgerCategory.social,
  };

  /// Precision brand-specific template match rules ordered most-specific first
  /// so generic aliases (e.g. `ai`, `apple`, `video`) never trigger false hits.
  static final List<_TemplateMatchRule> _templateMatchRules = [
    const _TemplateMatchRule(
      templateKey: 'apple_music',
      substrings: ['apple music', 'applemusic'],
    ),
    const _TemplateMatchRule(
      templateKey: 'icloud_plus',
      substrings: ['icloud'],
    ),
    const _TemplateMatchRule(
      templateKey: 'chatgpt_plus',
      substrings: ['chatgpt', 'openai'],
    ),
    const _TemplateMatchRule(
      templateKey: 'claude_pro',
      substrings: ['claude', 'anthropic'],
    ),
    _TemplateMatchRule(
      templateKey: 'cursor_pro',
      substrings: const ['cursor.sh', 'cursor.com', 'cursor pro', 'cursor ide'],
      patterns: [
        RegExp(r'(?:^|[^a-z0-9])cursor(?:$|[^a-z0-9])', caseSensitive: false),
      ],
    ),
    const _TemplateMatchRule(
      templateKey: 'netflix',
      substrings: ['netflix', '奈飞', '网飞'],
    ),
    const _TemplateMatchRule(
      templateKey: 'spotify',
      substrings: ['spotify', '声田'],
    ),
    const _TemplateMatchRule(
      templateKey: 'youtube_premium',
      substrings: ['youtube', '油管'],
    ),
    const _TemplateMatchRule(
      templateKey: 'google_one',
      substrings: [
        'google one',
        'googleone',
        'google drive',
        'gdrive',
        'google storage',
      ],
    ),
    _TemplateMatchRule(
      templateKey: 'notion_plus',
      patterns: [
        RegExp(r'(?:^|[^a-z0-9])notion(?:$|[^a-z0-9])', caseSensitive: false),
      ],
    ),
    const _TemplateMatchRule(
      templateKey: 'weread',
      substrings: ['微信读书', 'weread', 'wechat reading'],
    ),
    const _TemplateMatchRule(
      templateKey: 'bilibili_vip',
      substrings: ['哔哩哔哩', 'bilibili', 'b站大会员', 'b站'],
    ),
    const _TemplateMatchRule(
      templateKey: 'netease_music_vip',
      substrings: [
        '网易云音乐',
        '黑胶vip',
        'netease cloud music',
        'netease music',
        '网易云',
      ],
    ),
    const _TemplateMatchRule(
      templateKey: 'baidu_netdisk',
      substrings: [
        '百度网盘',
        '百度云盘',
        '百度云svip',
        '百度云会员',
        'baidu netdisk',
      ],
    ),
    const _TemplateMatchRule(
      templateKey: 'tencent_video',
      substrings: ['腾讯视频', 'tencent video'],
    ),
    const _TemplateMatchRule(
      templateKey: 'iqiyi',
      substrings: ['爱奇艺', 'iqiyi'],
    ),
    const _TemplateMatchRule(
      templateKey: 'quark_netdisk',
      substrings: ['夸克网盘', '夸克会员', 'quark netdisk'],
    ),
    const _TemplateMatchRule(
      templateKey: 'broadband_mobile',
      substrings: [
        '中国移动',
        '中国联通',
        '中国电信',
        '手机套餐',
        '宽带月租',
        '宽带费',
        '宽带套餐',
        '移动话费',
        '联通话费',
        '电信话费',
      ],
    ),
  ];

  /// Normalizes a merchant name into a canonical grouping key by stripping
  /// clearing prefixes, branch parentheses, long order digits, corporate &
  /// auto-renewal suffixes, `*`, punctuation, and spaces.
  static String normalizeMerchantKey(String raw) {
    var s = _toHalfWidthAscii(raw).trim().toLowerCase();
    if (s.isEmpty) {
      return '';
    }

    s = _stripClearingPrefix(s);
    s = s.replaceAll(_parenthesizedSegment, ' ');
    s = s.replaceAll(_longDigits, ' ');
    s = s.replaceAll(_englishNoiseTokens, ' ');
    s = s.replaceAll(_stripPunctuationAndSpace, '');

    for (final marker in _chineseGroupStripMarkers) {
      if (s.length > marker.length && s.contains(marker)) {
        s = s.replaceAll(marker, '');
      }
    }

    // Strip redundant period-card suffix (`月卡`/`季卡`/`年卡`) only when the
    // remaining key still carries an explicit membership qualifier (e.g.
    // `京东plus会员月卡` -> `京东plus会员`, while keeping `美团月卡` distinct
    // from regular `美团` orders).
    for (final suffix in _chinesePeriodCardSuffixes) {
      if (s.endsWith(suffix) && s.length > suffix.length) {
        final stem = s.substring(0, s.length - suffix.length);
        if (_containsAny(stem, const ['会员', 'vip', 'plus', 'pro', 'svip'])) {
          s = stem;
          break;
        }
      }
    }
    return s;
  }

  /// Exact integer relative spread check via [BigInt] cross-multiplication:
  /// `abs(a - b) * 10000 <= max(a, b) * maxVarianceBasisPoints`.
  static bool isWithinVarianceBps(
    int aMinor,
    int bMinor, {
    int maxVarianceBasisPoints = 500,
  }) {
    if (aMinor <= 0 || bMinor <= 0) {
      return false;
    }
    final maxMinor = math.max(aMinor, bMinor);
    final diffMinor = (aMinor - bMinor).abs();
    return BigInt.from(diffMinor) * _bpsScale <=
        BigInt.from(maxMinor) * BigInt.from(maxVarianceBasisPoints);
  }

  @override
  List<LatentSubscriptionCandidate> detect({
    required Iterable<LedgerTransaction> transactions,
    required Iterable<Subscription> existingSubscriptions,
    required DateTime todayUtc,
    String localeCode = 'zh',
    int lookbackMonths = 12,
  }) {
    if (lookbackMonths <= 0) {
      return const <LatentSubscriptionCandidate>[];
    }

    final today = toUtcCalendarDate(todayUtc);
    final windowStart = _subtractCalendarMonths(today, lookbackMonths);

    // Pre-index non-cancelled existing subscriptions for exclusion.
    final activeExisting = <_TrackedSubscriptionSignature>[];
    for (final sub in existingSubscriptions) {
      if (sub.status == SubscriptionStatus.cancelled) {
        continue;
      }
      final inferredTemplate = sub.templateKey != null
          ? SubscriptionTemplates.byKey(sub.templateKey!)
          : _matchTemplate(sub.name);
      activeExisting.add(
        _TrackedSubscriptionSignature(
          templateKey: sub.templateKey ?? inferredTemplate?.key,
          normalizedName: normalizeMerchantKey(sub.name),
          currencyCode: sub.amount.currencyCode,
          amountMinor: sub.amount.amountMinor,
        ),
      );
    }

    // Group eligible expense transactions by (templateKey or normalizedMerchantKey, currency).
    final buckets = <String, _MerchantBucket>{};

    for (final tx in transactions) {
      if (tx.type != LedgerTransactionType.expense) {
        continue;
      }
      if (tx.linkedSubscriptionId != null) {
        continue;
      }
      if (!tx.amount.isPositive) {
        continue;
      }
      final txDate = toUtcCalendarDate(tx.occurredAtUtc);
      if (txDate.isBefore(windowStart)) {
        continue;
      }

      final combinedText = '${tx.merchant} ${tx.notes}';
      final template = _matchTemplate(combinedText);
      final normMerchant = normalizeMerchantKey(tx.merchant);
      if (template == null && normMerchant.isEmpty) {
        continue;
      }

      final currency = tx.amount.currencyCode;
      final groupKey = template != null
          ? 'tpl:${template.key}|$currency'
          : 'raw:$normMerchant|$currency';

      final bucket = buckets.putIfAbsent(
        groupKey,
        () => _MerchantBucket(
          template: template,
          normalizedMerchant: template?.key ?? normMerchant,
          currencyCode: currency,
        ),
      );
      bucket.transactions.add(tx);
    }

    final candidates = <LatentSubscriptionCandidate>[];

    for (final bucket in buckets.values) {
      if (bucket.transactions.length < 2) {
        continue;
      }

      final hasStrongSignal = _bucketHasStrongSubscriptionSignal(bucket);

      // Suppress noisy retail, food, ride-hailing, and transit merchants unless
      // they carry an explicit subscription signal or match a curated template.
      if (!hasStrongSignal && _isNoisyRetailBucket(bucket)) {
        continue;
      }

      // Select the largest consistent-amount cluster (strictly within ±5% via BigInt).
      final cluster = _selectBestConsistentCluster(bucket.transactions);
      if (cluster.length < 2) {
        continue;
      }

      final sortedCluster = List<LedgerTransaction>.of(cluster)
        ..sort((a, b) {
          final byDate = toUtcCalendarDate(
            a.occurredAtUtc,
          ).compareTo(toUtcCalendarDate(b.occurredAtUtc));
          if (byDate != 0) return byDate;
          return a.id.compareTo(b.id);
        });

      final uniqueDates = <DateTime>[];
      for (final tx in sortedCluster) {
        final d = toUtcCalendarDate(tx.occurredAtUtc);
        if (uniqueDates.isEmpty || uniqueDates.last != d) {
          uniqueDates.add(d);
        }
      }

      final distinctMonthCount = uniqueDates
          .map((d) => d.year * 12 + d.month)
          .toSet()
          .length;
      if (distinctMonthCount < 2) {
        continue;
      }

      final billingCycle = _detectBillingCycle(
        occurrenceDatesUtc: uniqueDates,
        hasStrongSignal: hasStrongSignal,
      );
      if (billingCycle == null) {
        continue;
      }

      final latestTx = sortedCluster.last;
      final candidateAmount = latestTx.amount;

      // Exclude merchants already covered by a non-cancelled subscription.
      if (_isCoveredByExisting(
        templateKey: bucket.template?.key,
        normalizedMerchant: bucket.normalizedMerchant,
        currencyCode: bucket.currencyCode,
        amountMinor: candidateAmount.amountMinor,
        activeExisting: activeExisting,
      )) {
        continue;
      }

      final anchorDay = _computeAnchorDayOfMonth(uniqueDates);
      final lastDateUtc = uniqueDates.last;
      final firstNextUtc = scheduler.calculateNextBillingDate(
        currentBillingDateUtc: lastDateUtc,
        cycle: billingCycle,
        anchorDayOfMonth: anchorDay,
      );
      final nextBillingAtUtc = scheduler.rollForwardToOnOrAfter(
        nextBillingDateUtc: firstNextUtc,
        todayUtc: today,
        cycle: billingCycle,
        anchorDayOfMonth: anchorDay,
      );

      final template = bucket.template;
      final displayName = template != null
          ? template.localizedName(localeCode)
          : _cleanDisplayName(sortedCluster);
      final category = template != null
          ? template.category
          : _inferSubscriptionCategory(sortedCluster);
      final providerChannel = template != null
          ? template.defaultChannel
          : _inferBillingChannel(sortedCluster);
      final cancelGuideNote = template != null
          ? template.localizedCancelGuide(localeCode)
          : '';
      final candidateKey =
          '${bucket.normalizedMerchant}_${bucket.currencyCode.toLowerCase()}';
      final confidenceHigh = distinctMonthCount >= 3 || template != null;

      candidates.add(
        LatentSubscriptionCandidate(
          candidateKey: candidateKey,
          displayName: displayName,
          amount: candidateAmount,
          billingCycle: billingCycle,
          anchorDayOfMonth: anchorDay,
          nextBillingAtUtc: nextBillingAtUtc,
          category: category,
          providerChannel: providerChannel,
          occurrenceDatesUtc: List<DateTime>.unmodifiable(uniqueDates),
          matchedLedgerTxIds: List<String>.unmodifiable(
            sortedCluster.map((tx) => tx.id),
          ),
          confidenceHigh: confidenceHigh,
          templateKey: template?.key,
          cancelGuideNote: cancelGuideNote,
        ),
      );
    }

    candidates.sort((a, b) {
      if (a.confidenceHigh != b.confidenceHigh) {
        return a.confidenceHigh ? -1 : 1;
      }
      final byOccurrences = b.occurrenceDatesUtc.length.compareTo(
        a.occurrenceDatesUtc.length,
      );
      if (byOccurrences != 0) return byOccurrences;
      final byAmount = b.amount.amountMinor.compareTo(a.amount.amountMinor);
      if (byAmount != 0) return byAmount;
      return a.candidateKey.compareTo(b.candidateKey);
    });

    return List<LatentSubscriptionCandidate>.unmodifiable(candidates);
  }

  /// Finds the globally optimal contiguous amount band `[left..right]` whose
  /// `(maxMinor - minMinor)` satisfies [isWithinVarianceBps], maximizing
  /// distinct calendar months (then transaction count, then latest date).
  List<LedgerTransaction> _selectBestConsistentCluster(
    List<LedgerTransaction> transactions,
  ) {
    final byAmount = List<LedgerTransaction>.of(transactions)
      ..sort((a, b) {
        final byAmt = a.amount.amountMinor.compareTo(b.amount.amountMinor);
        if (byAmt != 0) return byAmt;
        return a.occurredAtUtc.compareTo(b.occurredAtUtc);
      });

    var bestStart = 0;
    var bestEnd = -1;
    var bestDistinctMonths = 0;
    var bestCount = 0;
    DateTime? bestLatestDate;

    var left = 0;
    for (var right = 0; right < byAmount.length; right++) {
      final maxMinor = byAmount[right].amount.amountMinor;
      while (left < right &&
          !isWithinVarianceBps(
            byAmount[left].amount.amountMinor,
            maxMinor,
            maxVarianceBasisPoints: maxAmountVarianceBasisPoints,
          )) {
        left++;
      }

      final count = right - left + 1;
      if (count < 2) {
        continue;
      }

      final months = <int>{};
      DateTime? latest;
      for (var k = left; k <= right; k++) {
        final d = toUtcCalendarDate(byAmount[k].occurredAtUtc);
        months.add(d.year * 12 + d.month);
        if (latest == null || d.isAfter(latest)) {
          latest = d;
        }
      }

      final distinctMonths = months.length;
      final isBetter =
          distinctMonths > bestDistinctMonths ||
          (distinctMonths == bestDistinctMonths && count > bestCount) ||
          (distinctMonths == bestDistinctMonths &&
              count == bestCount &&
              latest != null &&
              (bestLatestDate == null || latest.isAfter(bestLatestDate)));

      if (isBetter) {
        bestStart = left;
        bestEnd = right;
        bestDistinctMonths = distinctMonths;
        bestCount = count;
        bestLatestDate = latest;
      }
    }

    if (bestEnd < bestStart || bestDistinctMonths < 2) {
      return const <LedgerTransaction>[];
    }
    return byAmount.sublist(bestStart, bestEnd + 1);
  }

  BillingCycle? _detectBillingCycle({
    required List<DateTime> occurrenceDatesUtc,
    required bool hasStrongSignal,
  }) {
    if (occurrenceDatesUtc.length < 2) {
      return null;
    }

    final gaps = <int>[
      for (var i = 1; i < occurrenceDatesUtc.length; i++)
        occurrenceDatesUtc[i].difference(occurrenceDatesUtc[i - 1]).inDays,
    ];

    // 1. Monthly cadence: >=70% of gaps in 25..36 days (pure integer check),
    //    or tight median day-of-month clustering across adjacent months.
    final monthlyGaps = gaps.where((g) => g >= 25 && g <= 36).length;
    if (monthlyGaps >= 1 && monthlyGaps * 10 >= gaps.length * 7) {
      return BillingCycle.monthly;
    }

    if (_matchesDayOfMonthClustering(occurrenceDatesUtc, gaps)) {
      return BillingCycle.monthly;
    }

    // 2. Quarterly cadence: >=70% of gaps in 85..96 days.
    final quarterlyGaps = gaps.where((g) => g >= 85 && g <= 96).length;
    if (quarterlyGaps >= 1 && quarterlyGaps * 10 >= gaps.length * 7) {
      return BillingCycle.quarterly;
    }

    // 3. Weekly cadence: >=3 occurrences, strong subscription signal, 6..8d gaps.
    if (hasStrongSignal &&
        occurrenceDatesUtc.length >= 3 &&
        gaps.every((g) => g >= 6 && g <= 8)) {
      return BillingCycle.weekly;
    }

    return null;
  }

  bool _matchesDayOfMonthClustering(
    List<DateTime> dates,
    List<int> gaps,
  ) {
    if (dates.length < 2) {
      return false;
    }
    // Reject short bursts (e.g. 5 days apart across month boundary) or huge gaps.
    if (gaps.any((g) => g < 20 || g > 65)) {
      return false;
    }
    final sortedDays = dates.map((d) => d.day).toList()..sort();
    final medianDay = sortedDays[sortedDays.length ~/ 2];

    var clusteredCount = 0;
    for (final d in dates) {
      final diff = (d.day - medianDay).abs();
      final isMonthEndClamped =
          medianDay >= 29 && d.day == scheduler.daysInMonth(d.year, d.month);
      if (diff <= 3 || isMonthEndClamped) {
        clusteredCount++;
      }
    }
    // At least 70% of occurrences cluster around the same day-of-month.
    return clusteredCount * 10 >= dates.length * 7;
  }

  int _computeAnchorDayOfMonth(List<DateTime> occurrenceDatesUtc) {
    final lastDate = occurrenceDatesUtc.last;
    final lastMonthMaxDay = scheduler.daysInMonth(
      lastDate.year,
      lastDate.month,
    );
    if (lastDate.day == lastMonthMaxDay) {
      var maxObservedDay = lastDate.day;
      for (final d in occurrenceDatesUtc) {
        if (d.day > maxObservedDay) {
          maxObservedDay = d.day;
        }
      }
      return maxObservedDay;
    }
    return lastDate.day;
  }

  DateTime _subtractCalendarMonths(DateTime dateUtc, int months) {
    final zeroBasedMonth = (dateUtc.year * 12 + (dateUtc.month - 1)) - months;
    final targetYear = zeroBasedMonth ~/ 12;
    final targetMonth = (zeroBasedMonth % 12) + 1;
    final maxDay = scheduler.daysInMonth(targetYear, targetMonth);
    final clampedDay = dateUtc.day <= maxDay ? dateUtc.day : maxDay;
    return DateTime.utc(targetYear, targetMonth, clampedDay);
  }

  bool _bucketHasStrongSubscriptionSignal(_MerchantBucket bucket) {
    if (bucket.template != null) {
      return true;
    }
    for (final tx in bucket.transactions) {
      if (tx.category == LedgerCategory.subscription) {
        return true;
      }
      final textLower = _toHalfWidthAscii(
        '${tx.merchant} ${tx.notes}',
      ).toLowerCase();
      for (final kw in _strongSubscriptionChineseKeywords) {
        if (textLower.contains(kw)) {
          return true;
        }
      }
      for (final pattern in _strongSubscriptionEnglishPatterns) {
        if (pattern.hasMatch(textLower)) {
          return true;
        }
      }
    }
    return false;
  }

  bool _isNoisyRetailBucket(_MerchantBucket bucket) {
    var noisyCategoryCount = 0;
    for (final tx in bucket.transactions) {
      if (_noisyCategories.contains(tx.category)) {
        noisyCategoryCount++;
      }
      final merchantLower = _toHalfWidthAscii(tx.merchant).toLowerCase();
      for (final kw in _noisyRetailKeywords) {
        if (merchantLower.contains(kw)) {
          return true;
        }
      }
    }
    // Majority of transactions belong to noisy everyday categories (integer math).
    return noisyCategoryCount * 2 >= bucket.transactions.length;
  }

  bool _isCoveredByExisting({
    required String? templateKey,
    required String normalizedMerchant,
    required String currencyCode,
    required int amountMinor,
    required List<_TrackedSubscriptionSignature> activeExisting,
  }) {
    for (final existing in activeExisting) {
      if (templateKey != null && existing.templateKey == templateKey) {
        return true;
      }
      if (normalizedMerchant.isEmpty || existing.normalizedName.isEmpty) {
        continue;
      }
      if (existing.normalizedName == normalizedMerchant) {
        return true;
      }
      final minLen = math.min(
        existing.normalizedName.runes.length,
        normalizedMerchant.runes.length,
      );
      if (minLen >= 2 &&
          (existing.normalizedName.contains(normalizedMerchant) ||
              normalizedMerchant.contains(existing.normalizedName)) &&
          existing.currencyCode == currencyCode &&
          BigInt.from((existing.amountMinor - amountMinor).abs()) * _bpsScale <=
              BigInt.from(math.max(existing.amountMinor, amountMinor)) *
                  _existingSubMatchVarianceBps) {
        return true;
      }
    }
    return false;
  }

  static SubscriptionTemplate? _matchTemplate(String text) {
    final lower = _toHalfWidthAscii(text).toLowerCase();
    if (lower.isEmpty) {
      return null;
    }
    for (final rule in _templateMatchRules) {
      if (rule.matches(lower)) {
        return SubscriptionTemplates.byKey(rule.templateKey);
      }
    }
    return null;
  }

  static String _cleanDisplayName(List<LedgerTransaction> sortedCluster) {
    final raw = sortedCluster.last.merchant.trim();
    if (raw.isEmpty) {
      return sortedCluster.last.notes.trim();
    }
    var cleaned = _stripClearingPrefix(_toHalfWidthAscii(raw));
    cleaned = cleaned.replaceAll(_displayCleanupNoise, '').trim();
    cleaned = cleaned.replaceAll(_collapseSpaces, ' ').trim();
    return cleaned.isNotEmpty ? cleaned : raw;
  }

  static SubscriptionCategory _inferSubscriptionCategory(
    List<LedgerTransaction> cluster,
  ) {
    final combined = _toHalfWidthAscii(
      cluster.map((tx) => '${tx.merchant} ${tx.notes}').join(' '),
    ).toLowerCase();

    if (_containsAny(combined, const ['gpt', 'openai', 'claude', 'copilot', 'midjourney', 'cursor'])) {
      return SubscriptionCategory.ai;
    }
    if (_containsAny(combined, const ['音乐', 'music', 'spotify', '绿钻', '黑胶'])) {
      return SubscriptionCategory.music;
    }
    if (_containsAny(combined, const ['视频', '影视', 'video', 'tv', '优酷', '芒果', 'netflix', 'youtube'])) {
      return SubscriptionCategory.streaming;
    }
    if (_containsAny(combined, const ['网盘', '云盘', '云存储', 'icloud', 'dropbox', 'onedrive', 'cloud'])) {
      return SubscriptionCategory.cloud;
    }
    if (_containsAny(combined, const ['wps', 'office', 'adobe', 'notion', '1password', '办公', '效率'])) {
      return SubscriptionCategory.productivity;
    }
    if (_containsAny(combined, const ['读书', '阅读', 'kindle', '得到', '知乎盐选', 'reading'])) {
      return SubscriptionCategory.reading;
    }
    if (_containsAny(combined, const ['健身', 'keep', '乐刻', 'gym', 'fitness'])) {
      return SubscriptionCategory.fitness;
    }
    if (_containsAny(combined, const ['宽带', '话费', '移动', '联通', '电信', 'telecom'])) {
      return SubscriptionCategory.telecom;
    }

    final counts = <LedgerCategory, int>{};
    for (final tx in cluster) {
      counts[tx.category] = (counts[tx.category] ?? 0) + 1;
    }
    var majority = cluster.last.category;
    var maxCount = -1;
    for (final entry in counts.entries) {
      if (entry.value > maxCount) {
        maxCount = entry.value;
        majority = entry.key;
      }
    }
    return mapLedgerCategoryToSubscriptionCategory(majority);
  }

  static BillingChannel _inferBillingChannel(List<LedgerTransaction> cluster) {
    final combined = _toHalfWidthAscii(
      cluster.map((tx) => '${tx.merchant} ${tx.notes}').join(' '),
    ).toLowerCase();

    if (combined.contains('apple.com/bill') || combined.contains('app store')) {
      return BillingChannel.appleIap;
    }
    if (combined.contains('google play') || combined.contains('googleplay')) {
      return BillingChannel.googlePlay;
    }
    if (combined.contains('paypal')) {
      return BillingChannel.paypal;
    }
    if (combined.contains('stripe')) {
      return BillingChannel.webStripe;
    }

    final counts = <PaymentAccount, int>{};
    for (final tx in cluster) {
      counts[tx.account] = (counts[tx.account] ?? 0) + 1;
    }
    var majority = cluster.last.account;
    var maxCount = -1;
    for (final entry in counts.entries) {
      if (entry.value > maxCount) {
        maxCount = entry.value;
        majority = entry.key;
      }
    }
    return mapPaymentAccountToBillingChannel(majority);
  }

  static String _stripClearingPrefix(String raw) {
    var s = raw.trim();
    while (true) {
      final updated = s.replaceFirst(_clearingPrefixPattern, '').trim();
      if (updated == s) {
        return s;
      }
      s = updated;
    }
  }

  static bool _containsAny(String haystack, List<String> needles) {
    for (final needle in needles) {
      if (haystack.contains(needle)) {
        return true;
      }
    }
    return false;
  }

  static String _toHalfWidthAscii(String input) {
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      if (rune == 0x3000) {
        buffer.write(' ');
      } else if (rune >= 0xFF01 && rune <= 0xFF5E) {
        buffer.writeCharCode(rune - 0xFEE0);
      } else {
        buffer.writeCharCode(rune);
      }
    }
    return buffer.toString();
  }
}

final class _MerchantBucket {
  _MerchantBucket({
    required this.template,
    required this.normalizedMerchant,
    required this.currencyCode,
  });

  final SubscriptionTemplate? template;
  final String normalizedMerchant;
  final String currencyCode;
  final List<LedgerTransaction> transactions = <LedgerTransaction>[];
}

final class _TrackedSubscriptionSignature {
  const _TrackedSubscriptionSignature({
    required this.templateKey,
    required this.normalizedName,
    required this.currencyCode,
    required this.amountMinor,
  });

  final String? templateKey;
  final String normalizedName;
  final String currencyCode;
  final int amountMinor;
}

final class _TemplateMatchRule {
  const _TemplateMatchRule({
    required this.templateKey,
    this.substrings = const <String>[],
    this.patterns = const <RegExp>[],
  });

  final String templateKey;
  final List<String> substrings;
  final List<RegExp> patterns;

  bool matches(String lowerText) {
    for (final s in substrings) {
      if (lowerText.contains(s)) {
        return true;
      }
    }
    for (final p in patterns) {
      if (p.hasMatch(lowerText)) {
        return true;
      }
    }
    return false;
  }
}
