import 'package:material_ui/material_ui.dart';

/// WCAG-verified visual style token for a category squircle and chart segment
/// (`docs/UI_V2_UPGRADE_SPEC.md` §1.4).
///
/// - [background] (`bg`): Soft pastel squircle well (Light) or deep tinted dark
///   well (Dark).
/// - [foreground] (`fg`): Vibrant Material Rounded icon foreground (`>= 4.5:1`
///   contrast against [background]).
/// - [chart]: Crisp Donut/Bar chart hue (`>= 3.0:1` contrast against Light and
///   Dark card surfaces).
/// - [icon]: Pure Material Rounded vector icon (`Icons.*_rounded`).
@immutable
final class CategoryStyleToken {
  const CategoryStyleToken({
    required this.background,
    required this.foreground,
    required this.chart,
    required this.icon,
  });

  final Color background;
  final Color foreground;
  final Color chart;
  final IconData icon;

  /// Shorthand aliases matching `docs/UI_V2_UPGRADE_SPEC.md` §1.4 notation.
  Color get bg => background;
  Color get fg => foreground;

  CategoryStyleToken copyWith({
    Color? background,
    Color? foreground,
    Color? chart,
    IconData? icon,
  }) {
    return CategoryStyleToken(
      background: background ?? this.background,
      foreground: foreground ?? this.foreground,
      chart: chart ?? this.chart,
      icon: icon ?? this.icon,
    );
  }

  static CategoryStyleToken lerp(
    CategoryStyleToken a,
    CategoryStyleToken b,
    double t,
  ) {
    return CategoryStyleToken(
      background: Color.lerp(a.background, b.background, t)!,
      foreground: Color.lerp(a.foreground, b.foreground, t)!,
      chart: Color.lerp(a.chart, b.chart, t)!,
      icon: t < 0.5 ? a.icon : b.icon,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is CategoryStyleToken &&
            other.background == background &&
            other.foreground == foreground &&
            other.chart == chart &&
            other.icon == icon;
  }

  @override
  int get hashCode => Object.hash(background, foreground, chart, icon);
}

/// Alias matching `CategorySwatch` terminology in `docs/UI_V2_UPGRADE_SPEC.md` §1.4.
typedef CategorySwatch = CategoryStyleToken;

/// 29 WCAG-verified category squircle palettes (23 expense + 6 income) plus
/// string-key lookup helpers supporting Ledger (`dbValue`), Claims
/// (`ExpenseCategory.dbValue`), and Subscriptions (`SubscriptionCategory.dbValue`)
/// without coupling the theme layer to domain enum definitions.
@immutable
final class CoinPouchCategoryColors extends ThemeExtension<CoinPouchCategoryColors> {
  const CoinPouchCategoryColors({
    required this.food,
    required this.transport,
    required this.shopping,
    required this.housing,
    required this.utilities,
    required this.entertainment,
    required this.health,
    required this.education,
    required this.travel,
    required this.subscription,
    required this.social,
    required this.transfer,
    required this.daily,
    required this.service,
    required this.consumption,
    required this.telecom,
    required this.redPacket,
    required this.investExpense,
    required this.repayment,
    required this.beauty,
    required this.parenting,
    required this.pets,
    required this.otherExpense,
    required this.salary,
    required this.bonus,
    required this.reimbursementIn,
    required this.investment,
    required this.sideIncome,
    required this.otherIncome,
  });

  // ---- 23 Expense categories ----
  final CategoryStyleToken food;
  final CategoryStyleToken transport;
  final CategoryStyleToken shopping;
  final CategoryStyleToken housing;
  final CategoryStyleToken utilities;
  final CategoryStyleToken entertainment;
  final CategoryStyleToken health;
  final CategoryStyleToken education;
  final CategoryStyleToken travel;
  final CategoryStyleToken subscription;
  final CategoryStyleToken social;
  final CategoryStyleToken transfer;
  final CategoryStyleToken daily;
  final CategoryStyleToken service;
  final CategoryStyleToken consumption;
  final CategoryStyleToken telecom;
  final CategoryStyleToken redPacket;
  final CategoryStyleToken investExpense;
  final CategoryStyleToken repayment;
  final CategoryStyleToken beauty;
  final CategoryStyleToken parenting;
  final CategoryStyleToken pets;
  final CategoryStyleToken otherExpense;

  // ---- 6 Income categories ----
  final CategoryStyleToken salary;
  final CategoryStyleToken bonus;
  final CategoryStyleToken reimbursementIn;
  final CategoryStyleToken investment;
  final CategoryStyleToken sideIncome;
  final CategoryStyleToken otherIncome;

  /// Canonical 23 expense `dbValue` keys.
  static const List<String> expenseCategoryKeys = <String>[
    'food',
    'transport',
    'shopping',
    'housing',
    'utilities',
    'entertainment',
    'health',
    'education',
    'travel',
    'subscription',
    'social',
    'transfer',
    'daily',
    'service',
    'consumption',
    'telecom',
    'red_packet',
    'invest_expense',
    'repayment',
    'beauty',
    'parenting',
    'pets',
    'other_expense',
  ];

  /// Canonical 6 income `dbValue` keys (`docs/LEDGER_AND_UI_V2_SPEC.md` §2.2).
  static const List<String> incomeCategoryKeys = <String>[
    'salary',
    'bonus',
    'reimbursement_in',
    'investment',
    'side_income',
    'other_income',
  ];

  /// All 29 canonical ledger category `dbValue` keys.
  static const List<String> allCategoryKeys = <String>[
    ...expenseCategoryKeys,
    ...incomeCategoryKeys,
  ];

  /// Spec aliases for `UI_V2_UPGRADE_SPEC.md` §1.4 naming.
  CategoryStyleToken get clothing => travel.copyWith(icon: Icons.checkroom_rounded);
  CategoryStyleToken get reimbursement => reimbursementIn;
  CategoryStyleToken get partTime => sideIncome;

  /// All 29 Light-mode WCAG-verified category style tokens (`>= 4.5:1` fg/bg,
  /// `>= 3.0:1` chart/card).
  static const CoinPouchCategoryColors light = CoinPouchCategoryColors(
    food: CategoryStyleToken(
      background: Color(0xFFFFFBEB),
      foreground: Color(0xFFB45309),
      chart: Color(0xFFD97706),
      icon: Icons.restaurant_rounded,
    ),
    transport: CategoryStyleToken(
      background: Color(0xFFDBEAFE),
      foreground: Color(0xFF1D4ED8),
      chart: Color(0xFF2563EB),
      icon: Icons.directions_car_rounded,
    ),
    shopping: CategoryStyleToken(
      background: Color(0xFFFFE4E6),
      foreground: Color(0xFFBE123C),
      chart: Color(0xFFE11D48),
      icon: Icons.shopping_bag_rounded,
    ),
    housing: CategoryStyleToken(
      background: Color(0xFFCCFBF1),
      foreground: Color(0xFF0F766E),
      chart: Color(0xFF0D9488),
      icon: Icons.home_rounded,
    ),
    utilities: CategoryStyleToken(
      background: Color(0xFFCFFAFE),
      foreground: Color(0xFF0E7490),
      chart: Color(0xFF0891B2),
      icon: Icons.bolt_rounded,
    ),
    entertainment: CategoryStyleToken(
      background: Color(0xFFE0E7FF),
      foreground: Color(0xFF4338CA),
      chart: Color(0xFF4F46E5),
      icon: Icons.sports_esports_rounded,
    ),
    health: CategoryStyleToken(
      background: Color(0xFFD1FAE5),
      foreground: Color(0xFF047857),
      chart: Color(0xFF059669),
      icon: Icons.medical_services_rounded,
    ),
    education: CategoryStyleToken(
      background: Color(0xFFE0F2FE),
      foreground: Color(0xFF0369A1),
      chart: Color(0xFF0284C7),
      icon: Icons.school_rounded,
    ),
    travel: CategoryStyleToken(
      background: Color(0xFFEDE9FE),
      foreground: Color(0xFF6D28D9),
      chart: Color(0xFF7C3AED),
      icon: Icons.flight_takeoff_rounded,
    ),
    subscription: CategoryStyleToken(
      background: Color(0xFFF3E8FF),
      foreground: Color(0xFF7E22CE),
      chart: Color(0xFF9333EA),
      icon: Icons.autorenew_rounded,
    ),
    social: CategoryStyleToken(
      background: Color(0xFFFCE7F3),
      foreground: Color(0xFFBE185D),
      chart: Color(0xFFDB2777),
      icon: Icons.card_giftcard_rounded,
    ),
    transfer: CategoryStyleToken(
      background: Color(0xFFE0E7FF),
      foreground: Color(0xFF3730A3),
      chart: Color(0xFF4338CA),
      icon: Icons.swap_horiz_rounded,
    ),
    daily: CategoryStyleToken(
      background: Color(0xFFECFCCB),
      foreground: Color(0xFF3F6212),
      chart: Color(0xFF4D7C0F),
      icon: Icons.shopping_basket_rounded,
    ),
    service: CategoryStyleToken(
      background: Color(0xFFCCFBF1),
      foreground: Color(0xFF115E59),
      chart: Color(0xFF0F766E),
      icon: Icons.handyman_rounded,
    ),
    consumption: CategoryStyleToken(
      background: Color(0xFFFFEDD5),
      foreground: Color(0xFF9A3412),
      chart: Color(0xFFC2410C),
      icon: Icons.storefront_rounded,
    ),
    telecom: CategoryStyleToken(
      background: Color(0xFFCFFAFE),
      foreground: Color(0xFF0E7490),
      chart: Color(0xFF0891B2),
      icon: Icons.wifi_rounded,
    ),
    redPacket: CategoryStyleToken(
      background: Color(0xFFFEE2E2),
      foreground: Color(0xFFB91C1C),
      chart: Color(0xFFDC2626),
      icon: Icons.redeem_rounded,
    ),
    investExpense: CategoryStyleToken(
      background: Color(0xFFDBEAFE),
      foreground: Color(0xFF1E3A8A),
      chart: Color(0xFF1D4ED8),
      icon: Icons.candlestick_chart_rounded,
    ),
    repayment: CategoryStyleToken(
      background: Color(0xFFEDE9FE),
      foreground: Color(0xFF5B21B6),
      chart: Color(0xFF6D28D9),
      icon: Icons.credit_score_rounded,
    ),
    beauty: CategoryStyleToken(
      background: Color(0xFFFAE8FF),
      foreground: Color(0xFF86198F),
      chart: Color(0xFFA21CAF),
      icon: Icons.spa_rounded,
    ),
    parenting: CategoryStyleToken(
      background: Color(0xFFFEF3C7),
      foreground: Color(0xFF92400E),
      chart: Color(0xFFB45309),
      icon: Icons.child_care_rounded,
    ),
    pets: CategoryStyleToken(
      background: Color(0xFFDCFCE7),
      foreground: Color(0xFF166534),
      chart: Color(0xFF15803D),
      icon: Icons.pets_rounded,
    ),
    otherExpense: CategoryStyleToken(
      background: Color(0xFFE2E8F0),
      foreground: Color(0xFF334155),
      chart: Color(0xFF475569),
      icon: Icons.category_rounded,
    ),
    salary: CategoryStyleToken(
      background: Color(0xFFD1FAE5),
      foreground: Color(0xFF047857),
      chart: Color(0xFF059669),
      icon: Icons.account_balance_wallet_rounded,
    ),
    bonus: CategoryStyleToken(
      background: Color(0xFFFEF3C7),
      foreground: Color(0xFF854D0E),
      chart: Color(0xFFA16207),
      icon: Icons.workspace_premium_rounded,
    ),
    reimbursementIn: CategoryStyleToken(
      background: Color(0xFFCCFBF1),
      foreground: Color(0xFF0F766E),
      chart: Color(0xFF0D9488),
      icon: Icons.receipt_long_rounded,
    ),
    investment: CategoryStyleToken(
      background: Color(0xFFDBEAFE),
      foreground: Color(0xFF1E40AF),
      chart: Color(0xFF2563EB),
      icon: Icons.trending_up_rounded,
    ),
    sideIncome: CategoryStyleToken(
      background: Color(0xFFFFF7ED),
      foreground: Color(0xFFC2410C),
      chart: Color(0xFFEA580C),
      icon: Icons.work_rounded,
    ),
    otherIncome: CategoryStyleToken(
      background: Color(0xFFE2E8F0),
      foreground: Color(0xFF334155),
      chart: Color(0xFF64748B),
      icon: Icons.savings_rounded,
    ),
  );

  /// All 29 Dark-mode WCAG-verified category style tokens (`>= 5.0:1` fg/bg,
  /// `>= 5.0:1` chart/card).
  static const CoinPouchCategoryColors dark = CoinPouchCategoryColors(
    food: CategoryStyleToken(
      background: Color(0xFF33240C),
      foreground: Color(0xFFFBBF24),
      chart: Color(0xFFFBBF24),
      icon: Icons.restaurant_rounded,
    ),
    transport: CategoryStyleToken(
      background: Color(0xFF152748),
      foreground: Color(0xFF60A5FA),
      chart: Color(0xFF60A5FA),
      icon: Icons.directions_car_rounded,
    ),
    shopping: CategoryStyleToken(
      background: Color(0xFF381523),
      foreground: Color(0xFFFB7185),
      chart: Color(0xFFFB7185),
      icon: Icons.shopping_bag_rounded,
    ),
    housing: CategoryStyleToken(
      background: Color(0xFF0F2E2E),
      foreground: Color(0xFF2DD4BF),
      chart: Color(0xFF2DD4BF),
      icon: Icons.home_rounded,
    ),
    utilities: CategoryStyleToken(
      background: Color(0xFF0E2C38),
      foreground: Color(0xFF22D3EE),
      chart: Color(0xFF22D3EE),
      icon: Icons.bolt_rounded,
    ),
    entertainment: CategoryStyleToken(
      background: Color(0xFF1E224A),
      foreground: Color(0xFF818CF8),
      chart: Color(0xFF818CF8),
      icon: Icons.sports_esports_rounded,
    ),
    health: CategoryStyleToken(
      background: Color(0xFF0E2D24),
      foreground: Color(0xFF34D399),
      chart: Color(0xFF34D399),
      icon: Icons.medical_services_rounded,
    ),
    education: CategoryStyleToken(
      background: Color(0xFF102A40),
      foreground: Color(0xFF38BDF8),
      chart: Color(0xFF38BDF8),
      icon: Icons.school_rounded,
    ),
    travel: CategoryStyleToken(
      background: Color(0xFF271C45),
      foreground: Color(0xFFA78BFA),
      chart: Color(0xFFA78BFA),
      icon: Icons.flight_takeoff_rounded,
    ),
    subscription: CategoryStyleToken(
      background: Color(0xFF2C1A45),
      foreground: Color(0xFFC084FC),
      chart: Color(0xFFC084FC),
      icon: Icons.autorenew_rounded,
    ),
    social: CategoryStyleToken(
      background: Color(0xFF38162B),
      foreground: Color(0xFFF472B6),
      chart: Color(0xFFF472B6),
      icon: Icons.card_giftcard_rounded,
    ),
    transfer: CategoryStyleToken(
      background: Color(0xFF1E2347),
      foreground: Color(0xFFA5B4FC),
      chart: Color(0xFF818CF8),
      icon: Icons.swap_horiz_rounded,
    ),
    daily: CategoryStyleToken(
      background: Color(0xFF1F2E12),
      foreground: Color(0xFFA3E635),
      chart: Color(0xFFA3E635),
      icon: Icons.shopping_basket_rounded,
    ),
    service: CategoryStyleToken(
      background: Color(0xFF102E2C),
      foreground: Color(0xFF5EEAD4),
      chart: Color(0xFF2DD4BF),
      icon: Icons.handyman_rounded,
    ),
    consumption: CategoryStyleToken(
      background: Color(0xFF381E0E),
      foreground: Color(0xFFFB923C),
      chart: Color(0xFFFB923C),
      icon: Icons.storefront_rounded,
    ),
    telecom: CategoryStyleToken(
      background: Color(0xFF0E2C38),
      foreground: Color(0xFF22D3EE),
      chart: Color(0xFF22D3EE),
      icon: Icons.wifi_rounded,
    ),
    redPacket: CategoryStyleToken(
      background: Color(0xFF3D1414),
      foreground: Color(0xFFF87171),
      chart: Color(0xFFF87171),
      icon: Icons.redeem_rounded,
    ),
    investExpense: CategoryStyleToken(
      background: Color(0xFF14244A),
      foreground: Color(0xFF93C5FD),
      chart: Color(0xFF60A5FA),
      icon: Icons.candlestick_chart_rounded,
    ),
    repayment: CategoryStyleToken(
      background: Color(0xFF261845),
      foreground: Color(0xFFC4B5FD),
      chart: Color(0xFFA78BFA),
      icon: Icons.credit_score_rounded,
    ),
    beauty: CategoryStyleToken(
      background: Color(0xFF35143B),
      foreground: Color(0xFFE879F9),
      chart: Color(0xFFE879F9),
      icon: Icons.spa_rounded,
    ),
    parenting: CategoryStyleToken(
      background: Color(0xFF36230B),
      foreground: Color(0xFFFCD34D),
      chart: Color(0xFFFBBF24),
      icon: Icons.child_care_rounded,
    ),
    pets: CategoryStyleToken(
      background: Color(0xFF102E1C),
      foreground: Color(0xFF4ADE80),
      chart: Color(0xFF4ADE80),
      icon: Icons.pets_rounded,
    ),
    otherExpense: CategoryStyleToken(
      background: Color(0xFF222D40),
      foreground: Color(0xFFCBD5E1),
      chart: Color(0xFF94A3B8),
      icon: Icons.category_rounded,
    ),
    salary: CategoryStyleToken(
      background: Color(0xFF0E2D24),
      foreground: Color(0xFF34D399),
      chart: Color(0xFF34D399),
      icon: Icons.account_balance_wallet_rounded,
    ),
    bonus: CategoryStyleToken(
      background: Color(0xFF33260C),
      foreground: Color(0xFFFACC15),
      chart: Color(0xFFFACC15),
      icon: Icons.workspace_premium_rounded,
    ),
    reimbursementIn: CategoryStyleToken(
      background: Color(0xFF0F2E2E),
      foreground: Color(0xFF2DD4BF),
      chart: Color(0xFF2DD4BF),
      icon: Icons.receipt_long_rounded,
    ),
    investment: CategoryStyleToken(
      background: Color(0xFF152748),
      foreground: Color(0xFF60A5FA),
      chart: Color(0xFF60A5FA),
      icon: Icons.trending_up_rounded,
    ),
    sideIncome: CategoryStyleToken(
      background: Color(0xFF38200E),
      foreground: Color(0xFFFB923C),
      chart: Color(0xFFFB923C),
      icon: Icons.work_rounded,
    ),
    otherIncome: CategoryStyleToken(
      background: Color(0xFF222D40),
      foreground: Color(0xFFCBD5E1),
      chart: Color(0xFF94A3B8),
      icon: Icons.savings_rounded,
    ),
  );

  /// Resolves a [CategoryStyleToken] for any `LedgerCategory.dbValue`,
  /// `ExpenseCategory.dbValue`, `SubscriptionCategory.dbValue`, or spec alias.
  /// Never returns `null`; unknown keys gracefully fall back to [otherExpense].
  CategoryStyleToken forDbValue(String categoryDbValue) {
    final normalized = categoryDbValue.trim();
    return switch (normalized) {
      // ---- 23 canonical Ledger Expense categories ----
      'food' || 'meal' => food,
      'transport' => transport,
      'shopping' => shopping,
      'housing' || 'lodging' => housing,
      'utilities' => utilities,
      'telecom' => telecom,
      'entertainment' => entertainment,
      'office' => entertainment.copyWith(icon: Icons.business_center_rounded),
      'health' => health,
      'education' => education,
      'travel' => travel,
      'clothing' => clothing,
      'subscription' => subscription,
      'social' => social,
      'transfer' => transfer,
      'daily' => daily,
      'service' => service,
      'consumption' => consumption,
      'red_packet' || 'redPacket' => redPacket,
      'invest_expense' || 'investExpense' => investExpense,
      'repayment' => repayment,
      'beauty' => beauty,
      'parenting' => parenting,
      'pets' => pets,
      'other_expense' || 'otherExpense' || 'other' => otherExpense,

      // ---- 6 canonical Ledger Income categories ----
      'salary' => salary,
      'bonus' => bonus,
      'reimbursement_in' || 'reimbursementIn' || 'reimbursement' => reimbursementIn,
      'investment' => investment,
      'side_income' || 'sideIncome' || 'part_time' || 'partTime' => sideIncome,
      'other_income' || 'otherIncome' => otherIncome,

      // ---- Existing SubscriptionCategory mappings (`UI_V2_UPGRADE_SPEC.md` §1.4) ----
      'ai' => subscription.copyWith(icon: Icons.auto_awesome_rounded),
      'streaming' => shopping.copyWith(icon: Icons.live_tv_rounded),
      'cloud' => education.copyWith(icon: Icons.cloud_rounded),
      'productivity' => entertainment.copyWith(icon: Icons.rocket_launch_rounded),
      'music' => social.copyWith(icon: Icons.music_note_rounded),
      'fitness' => health.copyWith(icon: Icons.fitness_center_rounded),
      'reading' => food.copyWith(icon: Icons.menu_book_rounded),

      _ => otherExpense,
    };
  }

  /// Alias for [forDbValue] for call sites passing general category keys.
  CategoryStyleToken forKey(String categoryKey) => forDbValue(categoryKey);

  /// Dedicated Claims (`ExpenseCategory.dbValue`) style resolver.
  CategoryStyleToken forExpenseCategoryDbValue(String dbValue) {
    return switch (dbValue.trim()) {
      'transport' => transport,
      'meal' => food,
      'lodging' => housing.copyWith(icon: Icons.hotel_rounded),
      'office' => entertainment.copyWith(icon: Icons.business_center_rounded),
      'telecom' => telecom,
      _ => otherExpense,
    };
  }

  /// Dedicated Subscriptions (`SubscriptionCategory.dbValue`) style resolver.
  CategoryStyleToken forSubscriptionCategoryDbValue(String dbValue) {
    return switch (dbValue.trim()) {
      'ai' => subscription.copyWith(icon: Icons.auto_awesome_rounded),
      'streaming' => shopping.copyWith(icon: Icons.live_tv_rounded),
      'cloud' => education.copyWith(icon: Icons.cloud_rounded),
      'productivity' => entertainment.copyWith(icon: Icons.rocket_launch_rounded),
      'music' => social.copyWith(icon: Icons.music_note_rounded),
      'telecom' => telecom,
      'fitness' => health.copyWith(icon: Icons.fitness_center_rounded),
      'reading' => food.copyWith(icon: Icons.menu_book_rounded),
      _ => otherExpense,
    };
  }

  /// Pure static vector icon helper by `categoryDbValue` string (theme-agnostic).
  static IconData iconForDbValue(String categoryDbValue) =>
      light.forDbValue(categoryDbValue).icon;

  /// Unmodifiable map of all 29 canonical ledger category keys to tokens.
  Map<String, CategoryStyleToken> get asCanonicalMap =>
      Map<String, CategoryStyleToken>.unmodifiable(<String, CategoryStyleToken>{
        'food': food,
        'transport': transport,
        'shopping': shopping,
        'housing': housing,
        'utilities': utilities,
        'entertainment': entertainment,
        'health': health,
        'education': education,
        'travel': travel,
        'subscription': subscription,
        'social': social,
        'transfer': transfer,
        'daily': daily,
        'service': service,
        'consumption': consumption,
        'telecom': telecom,
        'red_packet': redPacket,
        'invest_expense': investExpense,
        'repayment': repayment,
        'beauty': beauty,
        'parenting': parenting,
        'pets': pets,
        'other_expense': otherExpense,
        'salary': salary,
        'bonus': bonus,
        'reimbursement_in': reimbursementIn,
        'investment': investment,
        'side_income': sideIncome,
        'other_income': otherIncome,
      });

  @override
  CoinPouchCategoryColors copyWith({
    CategoryStyleToken? food,
    CategoryStyleToken? transport,
    CategoryStyleToken? shopping,
    CategoryStyleToken? housing,
    CategoryStyleToken? utilities,
    CategoryStyleToken? entertainment,
    CategoryStyleToken? health,
    CategoryStyleToken? education,
    CategoryStyleToken? travel,
    CategoryStyleToken? subscription,
    CategoryStyleToken? social,
    CategoryStyleToken? transfer,
    CategoryStyleToken? daily,
    CategoryStyleToken? service,
    CategoryStyleToken? consumption,
    CategoryStyleToken? telecom,
    CategoryStyleToken? redPacket,
    CategoryStyleToken? investExpense,
    CategoryStyleToken? repayment,
    CategoryStyleToken? beauty,
    CategoryStyleToken? parenting,
    CategoryStyleToken? pets,
    CategoryStyleToken? otherExpense,
    CategoryStyleToken? salary,
    CategoryStyleToken? bonus,
    CategoryStyleToken? reimbursementIn,
    CategoryStyleToken? investment,
    CategoryStyleToken? sideIncome,
    CategoryStyleToken? otherIncome,
  }) {
    return CoinPouchCategoryColors(
      food: food ?? this.food,
      transport: transport ?? this.transport,
      shopping: shopping ?? this.shopping,
      housing: housing ?? this.housing,
      utilities: utilities ?? this.utilities,
      entertainment: entertainment ?? this.entertainment,
      health: health ?? this.health,
      education: education ?? this.education,
      travel: travel ?? this.travel,
      subscription: subscription ?? this.subscription,
      social: social ?? this.social,
      transfer: transfer ?? this.transfer,
      daily: daily ?? this.daily,
      service: service ?? this.service,
      consumption: consumption ?? this.consumption,
      telecom: telecom ?? this.telecom,
      redPacket: redPacket ?? this.redPacket,
      investExpense: investExpense ?? this.investExpense,
      repayment: repayment ?? this.repayment,
      beauty: beauty ?? this.beauty,
      parenting: parenting ?? this.parenting,
      pets: pets ?? this.pets,
      otherExpense: otherExpense ?? this.otherExpense,
      salary: salary ?? this.salary,
      bonus: bonus ?? this.bonus,
      reimbursementIn: reimbursementIn ?? this.reimbursementIn,
      investment: investment ?? this.investment,
      sideIncome: sideIncome ?? this.sideIncome,
      otherIncome: otherIncome ?? this.otherIncome,
    );
  }

  @override
  CoinPouchCategoryColors lerp(
    covariant ThemeExtension<CoinPouchCategoryColors>? other,
    double t,
  ) {
    if (other is! CoinPouchCategoryColors) {
      return this;
    }
    return CoinPouchCategoryColors(
      food: CategoryStyleToken.lerp(food, other.food, t),
      transport: CategoryStyleToken.lerp(transport, other.transport, t),
      shopping: CategoryStyleToken.lerp(shopping, other.shopping, t),
      housing: CategoryStyleToken.lerp(housing, other.housing, t),
      utilities: CategoryStyleToken.lerp(utilities, other.utilities, t),
      entertainment: CategoryStyleToken.lerp(entertainment, other.entertainment, t),
      health: CategoryStyleToken.lerp(health, other.health, t),
      education: CategoryStyleToken.lerp(education, other.education, t),
      travel: CategoryStyleToken.lerp(travel, other.travel, t),
      subscription: CategoryStyleToken.lerp(subscription, other.subscription, t),
      social: CategoryStyleToken.lerp(social, other.social, t),
      transfer: CategoryStyleToken.lerp(transfer, other.transfer, t),
      daily: CategoryStyleToken.lerp(daily, other.daily, t),
      service: CategoryStyleToken.lerp(service, other.service, t),
      consumption: CategoryStyleToken.lerp(consumption, other.consumption, t),
      telecom: CategoryStyleToken.lerp(telecom, other.telecom, t),
      redPacket: CategoryStyleToken.lerp(redPacket, other.redPacket, t),
      investExpense: CategoryStyleToken.lerp(investExpense, other.investExpense, t),
      repayment: CategoryStyleToken.lerp(repayment, other.repayment, t),
      beauty: CategoryStyleToken.lerp(beauty, other.beauty, t),
      parenting: CategoryStyleToken.lerp(parenting, other.parenting, t),
      pets: CategoryStyleToken.lerp(pets, other.pets, t),
      otherExpense: CategoryStyleToken.lerp(otherExpense, other.otherExpense, t),
      salary: CategoryStyleToken.lerp(salary, other.salary, t),
      bonus: CategoryStyleToken.lerp(bonus, other.bonus, t),
      reimbursementIn: CategoryStyleToken.lerp(reimbursementIn, other.reimbursementIn, t),
      investment: CategoryStyleToken.lerp(investment, other.investment, t),
      sideIncome: CategoryStyleToken.lerp(sideIncome, other.sideIncome, t),
      otherIncome: CategoryStyleToken.lerp(otherIncome, other.otherIncome, t),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is CoinPouchCategoryColors &&
            other.food == food &&
            other.transport == transport &&
            other.shopping == shopping &&
            other.housing == housing &&
            other.utilities == utilities &&
            other.entertainment == entertainment &&
            other.health == health &&
            other.education == education &&
            other.travel == travel &&
            other.subscription == subscription &&
            other.social == social &&
            other.transfer == transfer &&
            other.daily == daily &&
            other.service == service &&
            other.consumption == consumption &&
            other.telecom == telecom &&
            other.redPacket == redPacket &&
            other.investExpense == investExpense &&
            other.repayment == repayment &&
            other.beauty == beauty &&
            other.parenting == parenting &&
            other.pets == pets &&
            other.otherExpense == otherExpense &&
            other.salary == salary &&
            other.bonus == bonus &&
            other.reimbursementIn == reimbursementIn &&
            other.investment == investment &&
            other.sideIncome == sideIncome &&
            other.otherIncome == otherIncome;
  }

  @override
  int get hashCode => Object.hashAll([
    food,
    transport,
    shopping,
    housing,
    utilities,
    entertainment,
    health,
    education,
    travel,
    subscription,
    social,
    transfer,
    daily,
    service,
    consumption,
    telecom,
    redPacket,
    investExpense,
    repayment,
    beauty,
    parenting,
    pets,
    otherExpense,
    salary,
    bonus,
    reimbursementIn,
    investment,
    sideIncome,
    otherIncome,
  ]);
}

/// Convenience accessor for [CoinPouchCategoryColors] on [ThemeData].
extension CoinPouchCategoryColorsThemeX on ThemeData {
  CoinPouchCategoryColors get categoryColors =>
      extension<CoinPouchCategoryColors>() ??
      (brightness == Brightness.dark
          ? CoinPouchCategoryColors.dark
          : CoinPouchCategoryColors.light);
}
