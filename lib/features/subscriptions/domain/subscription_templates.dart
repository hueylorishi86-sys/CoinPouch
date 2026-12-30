import 'package:flutter/foundation.dart' show immutable, listEquals;

import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';

/// Market/region grouping for curated subscription templates.
enum SubscriptionTemplateRegion { global, china }

/// Curated recurring subscription preset with integer-minor suggested pricing
/// and bilingual EN/ZH cancellation-path hints.
@immutable
final class SubscriptionTemplate {
  const SubscriptionTemplate({
    required this.key,
    required this.region,
    required this.nameEn,
    required this.nameZh,
    required this.defaultCurrency,
    required this.suggestedAmountMinor,
    required this.defaultBillingCycle,
    required this.category,
    required this.defaultChannel,
    required this.cancelGuideEn,
    required this.cancelGuideZh,
    this.searchAliases = const [],
  });

  final String key;
  final SubscriptionTemplateRegion region;
  final String nameEn;
  final String nameZh;
  final String defaultCurrency;

  /// Strictly integer minor units (e.g. `2000` for `$20.00`, `1900` for `¥19.00`).
  final int suggestedAmountMinor;
  final BillingCycle defaultBillingCycle;
  final SubscriptionCategory category;
  final BillingChannel defaultChannel;
  final String cancelGuideEn;
  final String cancelGuideZh;
  final List<String> searchAliases;

  Money get suggestedAmount => Money(
    amountMinor: suggestedAmountMinor,
    currencyCode: defaultCurrency,
  );

  String localizedName(String localeCode) =>
      localeCode.toLowerCase().startsWith('zh') ? nameZh : nameEn;

  String localizedCancelGuide(String localeCode) =>
      localeCode.toLowerCase().startsWith('zh') ? cancelGuideZh : cancelGuideEn;

  bool matchesQuery(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) {
      return true;
    }
    if (key.toLowerCase().contains(normalized) ||
        nameEn.toLowerCase().contains(normalized) ||
        nameZh.toLowerCase().contains(normalized)) {
      return true;
    }
    for (final alias in searchAliases) {
      if (alias.toLowerCase().contains(normalized)) {
        return true;
      }
    }
    return false;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SubscriptionTemplate &&
          other.key == key &&
          other.region == region &&
          other.nameEn == nameEn &&
          other.nameZh == nameZh &&
          other.defaultCurrency == defaultCurrency &&
          other.suggestedAmountMinor == suggestedAmountMinor &&
          other.defaultBillingCycle == defaultBillingCycle &&
          other.category == category &&
          other.defaultChannel == defaultChannel &&
          other.cancelGuideEn == cancelGuideEn &&
          other.cancelGuideZh == cancelGuideZh &&
          listEquals(other.searchAliases, searchAliases);

  @override
  int get hashCode => Object.hash(
    key,
    region,
    nameEn,
    nameZh,
    defaultCurrency,
    suggestedAmountMinor,
    defaultBillingCycle,
    category,
    defaultChannel,
    cancelGuideEn,
    cancelGuideZh,
    Object.hashAll(searchAliases),
  );

  @override
  String toString() => 'SubscriptionTemplate($key, $defaultCurrency $suggestedAmountMinor)';
}

/// Built-in curated catalog of popular overseas (Global) and Mainland China
/// recurring subscriptions for sub-10-second onboarding.
abstract final class SubscriptionTemplates {
  static const List<SubscriptionTemplate> all = [
    // -------------------------------------------------------------------------
    // Overseas / Global (10)
    // -------------------------------------------------------------------------
    SubscriptionTemplate(
      key: 'chatgpt_plus',
      region: SubscriptionTemplateRegion.global,
      nameEn: 'ChatGPT Plus',
      nameZh: 'ChatGPT Plus',
      defaultCurrency: 'USD',
      suggestedAmountMinor: 2000,
      defaultBillingCycle: BillingCycle.monthly,
      category: SubscriptionCategory.ai,
      defaultChannel: BillingChannel.webStripe,
      cancelGuideEn: 'chatgpt.com -> Settings -> Subscription -> Manage -> Cancel plan',
      cancelGuideZh: '登录 chatgpt.com -> 设置 -> 订阅 -> 管理 -> 取消订阅（如通过 Apple/Google 扣款请前往对应商店订阅页取消）',
      searchAliases: ['openai', 'gpt', 'gpt-4', 'ai'],
    ),
    SubscriptionTemplate(
      key: 'claude_pro',
      region: SubscriptionTemplateRegion.global,
      nameEn: 'Claude Pro',
      nameZh: 'Claude Pro',
      defaultCurrency: 'USD',
      suggestedAmountMinor: 2000,
      defaultBillingCycle: BillingCycle.monthly,
      category: SubscriptionCategory.ai,
      defaultChannel: BillingChannel.webStripe,
      cancelGuideEn: 'claude.ai -> Settings -> Billing -> Cancel subscription',
      cancelGuideZh:
          '登录 claude.ai -> Settings -> Billing -> Cancel subscription（或于 Apple/Google 订阅页取消）',
      searchAliases: ['anthropic', 'claude', 'ai'],
    ),
    SubscriptionTemplate(
      key: 'cursor_pro',
      region: SubscriptionTemplateRegion.global,
      nameEn: 'Cursor Pro',
      nameZh: 'Cursor Pro',
      defaultCurrency: 'USD',
      suggestedAmountMinor: 2000,
      defaultBillingCycle: BillingCycle.monthly,
      category: SubscriptionCategory.ai,
      defaultChannel: BillingChannel.webStripe,
      cancelGuideEn: 'cursor.com/settings -> Manage Subscription (Stripe) -> Cancel plan',
      cancelGuideZh: '登录 cursor.com/settings -> Manage Subscription -> 在 Stripe 页面取消续费',
      searchAliases: ['cursor', 'ide', 'coding', 'ai'],
    ),
    SubscriptionTemplate(
      key: 'netflix',
      region: SubscriptionTemplateRegion.global,
      nameEn: 'Netflix',
      nameZh: 'Netflix 奈飞',
      defaultCurrency: 'USD',
      suggestedAmountMinor: 1549,
      defaultBillingCycle: BillingCycle.monthly,
      category: SubscriptionCategory.streaming,
      defaultChannel: BillingChannel.creditCard,
      cancelGuideEn: 'netflix.com/account -> Membership -> Cancel Membership',
      cancelGuideZh: '登录 netflix.com/account -> 会员资格 -> 取消会员资格',
      searchAliases: ['奈飞', '网飞', 'video', 'streaming'],
    ),
    SubscriptionTemplate(
      key: 'spotify',
      region: SubscriptionTemplateRegion.global,
      nameEn: 'Spotify Premium',
      nameZh: 'Spotify 会员',
      defaultCurrency: 'USD',
      suggestedAmountMinor: 1199,
      defaultBillingCycle: BillingCycle.monthly,
      category: SubscriptionCategory.music,
      defaultChannel: BillingChannel.googlePlay,
      cancelGuideEn: 'spotify.com/account -> Your plan -> Change plan -> Cancel Premium',
      cancelGuideZh: '登录 spotify.com/account -> 你的套餐 -> 更改套餐 -> 取消 Premium（或于 Google Play 订阅页取消）',
      searchAliases: ['声田', 'music', 'audio'],
    ),
    SubscriptionTemplate(
      key: 'youtube_premium',
      region: SubscriptionTemplateRegion.global,
      nameEn: 'YouTube Premium',
      nameZh: 'YouTube Premium',
      defaultCurrency: 'USD',
      suggestedAmountMinor: 1399,
      defaultBillingCycle: BillingCycle.monthly,
      category: SubscriptionCategory.streaming,
      defaultChannel: BillingChannel.googlePlay,
      cancelGuideEn: 'YouTube -> Profile -> Purchases and memberships -> Deactivate / Cancel',
      cancelGuideZh: 'YouTube -> 头像 -> 购买内容和会员资格 -> 管理会员 -> 取消自动续费',
      searchAliases: ['yt', '油管', 'google', 'video'],
    ),
    SubscriptionTemplate(
      key: 'icloud_plus',
      region: SubscriptionTemplateRegion.global,
      nameEn: 'iCloud+',
      nameZh: 'iCloud+ 云存储',
      defaultCurrency: 'USD',
      suggestedAmountMinor: 299,
      defaultBillingCycle: BillingCycle.monthly,
      category: SubscriptionCategory.cloud,
      defaultChannel: BillingChannel.appleIap,
      cancelGuideEn: 'iPhone Settings -> Apple Account -> iCloud -> Manage Account Storage -> Downgrade Options',
      cancelGuideZh: 'iPhone 设置 -> Apple 账户 -> iCloud -> 管理账户储存空间 -> 更改储存空间方案 -> 降级选项',
      searchAliases: ['apple', 'icloud', 'cloud', 'storage'],
    ),
    SubscriptionTemplate(
      key: 'google_one',
      region: SubscriptionTemplateRegion.global,
      nameEn: 'Google One',
      nameZh: 'Google One 云存储',
      defaultCurrency: 'USD',
      suggestedAmountMinor: 199,
      defaultBillingCycle: BillingCycle.monthly,
      category: SubscriptionCategory.cloud,
      defaultChannel: BillingChannel.googlePlay,
      cancelGuideEn: 'one.google.com/settings -> Cancel membership (or Google Play -> Payments & subscriptions)',
      cancelGuideZh: '打开 one.google.com/settings -> 取消会员资格（或前往 Google Play -> 付款和订阅 -> 订阅）',
      searchAliases: ['google drive', 'gdrive', 'cloud', 'storage'],
    ),
    SubscriptionTemplate(
      key: 'notion_plus',
      region: SubscriptionTemplateRegion.global,
      nameEn: 'Notion Plus',
      nameZh: 'Notion Plus',
      defaultCurrency: 'USD',
      suggestedAmountMinor: 1000,
      defaultBillingCycle: BillingCycle.monthly,
      category: SubscriptionCategory.productivity,
      defaultChannel: BillingChannel.webStripe,
      cancelGuideEn: 'Notion -> Settings -> Billing -> Change plan -> Downgrade to Free',
      cancelGuideZh: 'Notion -> Settings -> Billing -> Change plan -> 降级为 Free 免费版',
      searchAliases: ['notion', 'notes', 'workspace', 'productivity'],
    ),
    SubscriptionTemplate(
      key: 'apple_music',
      region: SubscriptionTemplateRegion.global,
      nameEn: 'Apple Music',
      nameZh: 'Apple Music',
      defaultCurrency: 'USD',
      suggestedAmountMinor: 1099,
      defaultBillingCycle: BillingCycle.monthly,
      category: SubscriptionCategory.music,
      defaultChannel: BillingChannel.appleIap,
      cancelGuideEn:
          'Settings -> Apple Account -> Subscriptions -> Apple Music -> Cancel Subscription',
      cancelGuideZh: '系统设置 -> Apple 账户 -> 订阅 -> Apple Music -> 取消订阅（安卓端可在 Apple Music 账户设置中管理）',
      searchAliases: ['apple', 'music', 'itunes'],
    ),

    // -------------------------------------------------------------------------
    // Mainland China (8)
    // -------------------------------------------------------------------------
    SubscriptionTemplate(
      key: 'weread',
      region: SubscriptionTemplateRegion.china,
      nameEn: 'WeRead Unlimited',
      nameZh: '微信读书',
      defaultCurrency: 'CNY',
      suggestedAmountMinor: 1900,
      defaultBillingCycle: BillingCycle.monthly,
      category: SubscriptionCategory.reading,
      defaultChannel: BillingChannel.wechatPay,
      cancelGuideEn:
          'WeChat -> Me -> Services -> Wallet -> Payment Settings -> Auto-Deduction -> WeRead',
      cancelGuideZh: '微信 -> 我 -> 服务 -> 钱包 -> 支付设置 -> 自动续费 -> 微信读书 -> 关闭扣费服务',
      searchAliases: ['微信读书无限卡', 'wechat reading', 'reading', 'book'],
    ),
    SubscriptionTemplate(
      key: 'bilibili_vip',
      region: SubscriptionTemplateRegion.china,
      nameEn: 'Bilibili Big Member',
      nameZh: 'B站大会员',
      defaultCurrency: 'CNY',
      suggestedAmountMinor: 2500,
      defaultBillingCycle: BillingCycle.monthly,
      category: SubscriptionCategory.streaming,
      defaultChannel: BillingChannel.alipay,
      cancelGuideEn: 'Alipay -> Settings -> Payment Settings -> Auto-Debit -> Bilibili (or WeChat Auto-Deduction)',
      cancelGuideZh: '支付宝 -> 设置 -> 支付设置 -> 免密支付/自动扣款 -> 哔哩哔哩 -> 关闭服务（微信渠道在微信支付自动续费关闭）',
      searchAliases: ['哔哩哔哩', 'b站', '大会员', 'bilibili'],
    ),
    SubscriptionTemplate(
      key: 'netease_music_vip',
      region: SubscriptionTemplateRegion.china,
      nameEn: 'NetEase Cloud Music VIP',
      nameZh: '网易云音乐黑胶VIP',
      defaultCurrency: 'CNY',
      suggestedAmountMinor: 1500,
      defaultBillingCycle: BillingCycle.monthly,
      category: SubscriptionCategory.music,
      defaultChannel: BillingChannel.alipay,
      cancelGuideEn: 'Alipay -> Settings -> Payment Settings -> Auto-Debit -> NetEase Cloud Music',
      cancelGuideZh: '网易云音乐 -> 会员中心 -> 管理自动续费；并同步检查支付宝/微信「自动扣款」中是否已关闭',
      searchAliases: ['网易云', '黑胶vip', '云音乐', 'music'],
    ),
    SubscriptionTemplate(
      key: 'baidu_netdisk',
      region: SubscriptionTemplateRegion.china,
      nameEn: 'Baidu Netdisk SVIP',
      nameZh: '百度网盘',
      defaultCurrency: 'CNY',
      suggestedAmountMinor: 2500,
      defaultBillingCycle: BillingCycle.monthly,
      category: SubscriptionCategory.cloud,
      defaultChannel: BillingChannel.alipay,
      cancelGuideEn: 'Alipay -> Settings -> Payment Settings -> Auto-Debit -> Baidu Netdisk',
      cancelGuideZh: '百度网盘 App -> 我的 -> 会员中心 -> 管理自动续费；同时在支付宝/微信「免密支付/自动扣款」确认解约',
      searchAliases: ['百度云', '网盘', 'svip', 'baidu', 'cloud'],
    ),
    SubscriptionTemplate(
      key: 'tencent_video',
      region: SubscriptionTemplateRegion.china,
      nameEn: 'Tencent Video VIP',
      nameZh: '腾讯视频',
      defaultCurrency: 'CNY',
      suggestedAmountMinor: 2500,
      defaultBillingCycle: BillingCycle.monthly,
      category: SubscriptionCategory.streaming,
      defaultChannel: BillingChannel.wechatPay,
      cancelGuideEn: 'WeChat -> Me -> Services -> Wallet -> Payment Settings -> Auto-Deduction -> Tencent Video',
      cancelGuideZh: '微信 -> 我 -> 服务 -> 钱包 -> 支付设置 -> 自动续费 -> 腾讯视频 VIP -> 关闭扣费服务',
      searchAliases: ['腾讯视频vip', 'qq video', 'video', 'streaming'],
    ),
    SubscriptionTemplate(
      key: 'iqiyi',
      region: SubscriptionTemplateRegion.china,
      nameEn: 'iQIYI Gold VIP',
      nameZh: '爱奇艺',
      defaultCurrency: 'CNY',
      suggestedAmountMinor: 2500,
      defaultBillingCycle: BillingCycle.monthly,
      category: SubscriptionCategory.streaming,
      defaultChannel: BillingChannel.alipay,
      cancelGuideEn:
          'iQIYI -> My VIP -> Manage Auto-Renewal, and verify in Alipay/WeChat Auto-Debit',
      cancelGuideZh: '爱奇艺 -> 我的 -> 我的VIP会员 -> 管理自动续费 -> 取消自动续费，并在支付宝/微信自动扣款中核验',
      searchAliases: ['爱奇艺黄金vip', 'qiyi', 'video', 'streaming'],
    ),
    SubscriptionTemplate(
      key: 'quark_netdisk',
      region: SubscriptionTemplateRegion.china,
      nameEn: 'Quark Netdisk SVIP',
      nameZh: '夸克网盘',
      defaultCurrency: 'CNY',
      suggestedAmountMinor: 1990,
      defaultBillingCycle: BillingCycle.monthly,
      category: SubscriptionCategory.cloud,
      defaultChannel: BillingChannel.alipay,
      cancelGuideEn: 'Alipay -> Settings -> Payment Settings -> Auto-Debit -> Quark Netdisk',
      cancelGuideZh: '支付宝 -> 设置 -> 支付设置 -> 免密支付/自动扣款 -> 夸克网盘 -> 关闭服务',
      searchAliases: ['夸克', '网盘', 'quark', 'cloud'],
    ),
    SubscriptionTemplate(
      key: 'broadband_mobile',
      region: SubscriptionTemplateRegion.china,
      nameEn: 'Broadband / Mobile Plan',
      nameZh: '宽带/手机套餐',
      defaultCurrency: 'CNY',
      suggestedAmountMinor: 9900,
      defaultBillingCycle: BillingCycle.monthly,
      category: SubscriptionCategory.telecom,
      defaultChannel: BillingChannel.bankDebit,
      cancelGuideEn: 'Carrier App (China Mobile/Unicom/Telecom) -> My Plan -> Cancel add-on / Call 10086/10010/10000',
      cancelGuideZh: '运营商 App（移动/联通/电信）-> 我的套餐/已订业务 -> 退订增值包，或拨打 10086/10010/10000 人工变更',
      searchAliases: ['宽带', '手机套餐', '话费', '移动', '联通', '电信', 'telecom', 'mobile'],
    ),
  ];

  static final Map<String, SubscriptionTemplate> _byKeyMap = {
    for (final template in all) template.key: template,
  };

  static SubscriptionTemplate? byKey(String key) => _byKeyMap[key];

  static List<SubscriptionTemplate> forRegion(SubscriptionTemplateRegion region) =>
      List<SubscriptionTemplate>.unmodifiable(
        all.where((t) => t.region == region),
      );

  static List<SubscriptionTemplate> search(
    String query, {
    SubscriptionTemplateRegion? region,
    SubscriptionCategory? category,
  }) {
    return List<SubscriptionTemplate>.unmodifiable(
      all.where((t) {
        if (region != null && t.region != region) {
          return false;
        }
        if (category != null && t.category != category) {
          return false;
        }
        return t.matchesQuery(query);
      }),
    );
  }
}
