import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/app_localizations.dart';
import '../../../app/l10n/l10n_extensions.dart';
import '../../../app/theme/leakguard_theme.dart';
import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';
import '../domain/category_catalog.dart';

/// Localized label for every canonical [LedgerCategory] (23 expense + 6 income).
String ledgerCategoryLabel(AppLocalizations l10n, LedgerCategory category) =>
    switch (category) {
      LedgerCategory.food => l10n.ledgerCatFood,
      LedgerCategory.transport => l10n.ledgerCatTransport,
      LedgerCategory.shopping => l10n.ledgerCatShopping,
      LedgerCategory.housing => l10n.ledgerCatHousing,
      LedgerCategory.utilities => l10n.ledgerCatUtilities,
      LedgerCategory.entertainment => l10n.ledgerCatEntertainment,
      LedgerCategory.health => l10n.ledgerCatHealth,
      LedgerCategory.education => l10n.ledgerCatEducation,
      LedgerCategory.travel => l10n.ledgerCatTravel,
      LedgerCategory.subscription => l10n.ledgerCatSubscription,
      LedgerCategory.social => l10n.ledgerCatSocial,
      LedgerCategory.otherExpense => l10n.ledgerCatOtherExpense,
      LedgerCategory.transfer => l10n.ledgerCatTransfer,
      LedgerCategory.daily => l10n.ledgerCatDaily,
      LedgerCategory.service => l10n.ledgerCatService,
      LedgerCategory.consumption => l10n.ledgerCatConsumption,
      LedgerCategory.telecom => l10n.ledgerCatTelecom,
      LedgerCategory.redPacket => l10n.ledgerCatRedPacket,
      LedgerCategory.investExpense => l10n.ledgerCatInvestExpense,
      LedgerCategory.repayment => l10n.ledgerCatRepayment,
      LedgerCategory.beauty => l10n.ledgerCatBeauty,
      LedgerCategory.parenting => l10n.ledgerCatParenting,
      LedgerCategory.pets => l10n.ledgerCatPets,
      LedgerCategory.salary => l10n.ledgerCatSalary,
      LedgerCategory.bonus => l10n.ledgerCatBonus,
      LedgerCategory.reimbursementIn => l10n.ledgerCatReimbursementIn,
      LedgerCategory.investment => l10n.ledgerCatInvestment,
      LedgerCategory.sideIncome => l10n.ledgerCatSideIncome,
      LedgerCategory.otherIncome => l10n.ledgerCatOtherIncome,
    };

/// Localized display label for a [subCategory] string (translating built-in
/// sub-categories in English locales while keeping custom names verbatim).
String ledgerSubCategoryDisplay(BuildContext context, String subCategory) {
  final locale = Localizations.maybeLocaleOf(context);
  final isEnglish = (locale?.languageCode ?? 'zh') != 'zh';
  return CategoryCatalog.localizedSubCategoryLabel(
    subCategory,
    isEnglish: isEnglish,
  );
}

/// Resolves the WCAG-verified [CategoryStyleToken] for [category] from the
/// active theme's [LeakGuardCategoryColors] extension.
CategoryStyleToken ledgerCategoryStyle(
  BuildContext context,
  LedgerCategory category,
) {
  return Theme.of(context).categoryColors.forDbValue(category.dbValue);
}

/// Localized label for every [PaymentAccount].
String paymentAccountLabel(AppLocalizations l10n, PaymentAccount account) =>
    switch (account) {
      PaymentAccount.wechat => l10n.ledgerAccountWechat,
      PaymentAccount.alipay => l10n.ledgerAccountAlipay,
      PaymentAccount.bankCard => l10n.ledgerAccountBankCard,
      PaymentAccount.creditCard => l10n.ledgerAccountCreditCard,
      PaymentAccount.cash => l10n.ledgerAccountCash,
      PaymentAccount.other => l10n.ledgerAccountOther,
    };

/// Pure Material Rounded vector icon for every [PaymentAccount].
IconData paymentAccountIcon(PaymentAccount account) => switch (account) {
  PaymentAccount.wechat => Icons.chat_bubble_rounded,
  PaymentAccount.alipay => Icons.account_balance_wallet_rounded,
  PaymentAccount.bankCard => Icons.account_balance_rounded,
  PaymentAccount.creditCard => Icons.credit_card_rounded,
  PaymentAccount.cash => Icons.payments_rounded,
  PaymentAccount.other => Icons.wallet_rounded,
};

/// Localized label for [LedgerTransactionType] (`Expense` / `Income`).
String ledgerTransactionTypeLabel(
  AppLocalizations l10n,
  LedgerTransactionType type,
) => switch (type) {
  LedgerTransactionType.expense => l10n.ledgerTypeExpense,
  LedgerTransactionType.income => l10n.ledgerTypeIncome,
};

/// One-tap bookkeeping scenario preset pairing a localized tag label, target
/// [LedgerCategory], and Material Rounded vector icon.
@immutable
final class LedgerQuickScenario {
  const LedgerQuickScenario({
    required this.id,
    required this.label,
    required this.category,
    required this.icon,
  });

  final String id;
  final String label;
  final LedgerCategory category;
  final IconData icon;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LedgerQuickScenario &&
          other.id == id &&
          other.label == label &&
          other.category == category &&
          other.icon == icon;

  @override
  int get hashCode => Object.hash(id, label, category, icon);
}

/// Returns the 7 quick-entry scenario presets (`早餐/午餐/咖啡/打车/地铁/外卖/超市`)
/// localized via [AppLocalizations].
List<LedgerQuickScenario> ledgerQuickScenarios(AppLocalizations l10n) =>
    <LedgerQuickScenario>[
      LedgerQuickScenario(
        id: 'breakfast',
        label: l10n.ledgerScenarioBreakfast,
        category: LedgerCategory.food,
        icon: Icons.bakery_dining_rounded,
      ),
      LedgerQuickScenario(
        id: 'lunch',
        label: l10n.ledgerScenarioLunch,
        category: LedgerCategory.food,
        icon: Icons.ramen_dining_rounded,
      ),
      LedgerQuickScenario(
        id: 'coffee',
        label: l10n.ledgerScenarioCoffee,
        category: LedgerCategory.food,
        icon: Icons.local_cafe_rounded,
      ),
      LedgerQuickScenario(
        id: 'taxi',
        label: l10n.ledgerScenarioTaxi,
        category: LedgerCategory.transport,
        icon: Icons.local_taxi_rounded,
      ),
      LedgerQuickScenario(
        id: 'subway',
        label: l10n.ledgerScenarioSubway,
        category: LedgerCategory.transport,
        icon: Icons.subway_rounded,
      ),
      LedgerQuickScenario(
        id: 'delivery',
        label: l10n.ledgerScenarioDelivery,
        category: LedgerCategory.food,
        icon: Icons.delivery_dining_rounded,
      ),
      LedgerQuickScenario(
        id: 'grocery',
        label: l10n.ledgerScenarioGrocery,
        category: LedgerCategory.shopping,
        icon: Icons.local_grocery_store_rounded,
      ),
    ];

/// Formats integer basis points (`0..10000+`) into an exact numeric percentage
/// string WITHOUT a trailing `%` (for ARB placeholders that already include `%`).
/// Uses strictly integer division and modulo (zero floating-point math).
String formatBasisPointsNumber(
  int bps, {
  bool omitZeroDecimal = false,
}) {
  final safeBps = bps < 0 ? 0 : bps;
  final tenths = (safeBps + 5) ~/ 10;
  final whole = tenths ~/ 10;
  final frac = tenths % 10;
  if (omitZeroDecimal && frac == 0) {
    return '$whole';
  }
  return '$whole.$frac';
}

/// Formats a currency picker label using the active locale (e.g. `CNY · ¥ 人民币`).
String formatLedgerCurrencyOption(BuildContext context, CurrencyInfo info) {
  final locale = Localizations.maybeLocaleOf(context);
  final name = locale?.languageCode == 'zh' ? info.chineseName : info.englishName;
  return '${info.code} · ${info.symbol} $name';
}

/// Formats `(year, month)` according to the active locale (`2026年12月` / `Dec 2026`).
String formatLedgerYearMonth(BuildContext context, int year, int month) {
  final locale = Localizations.maybeLocaleOf(context)?.toLanguageTag();
  final date = DateTime.utc(year, month, 1);
  try {
    return DateFormat.yMMM(locale).format(date);
  } catch (_) {
    return MonthlyBudget.formatYearMonth(year, month);
  }
}

/// Formats a day section header with localized month/day + weekday
/// (e.g., `12月28日 · 周一` / `Dec 28 · Mon`).
String formatLedgerDayHeader(BuildContext context, DateTime dateUtc) {
  final locale = Localizations.maybeLocaleOf(context)?.toLanguageTag();
  final normalized = toUtcCalendarDate(dateUtc);
  try {
    final md = DateFormat.MMMd(locale).format(normalized);
    final weekday = DateFormat.E(locale).format(normalized);
    return '$md · $weekday';
  } catch (_) {
    return formatLedgerMonthDay(normalized);
  }
}

/// Formats a compact month/day string (`MM/DD` or localized `Md`).
String formatLedgerShortDate(BuildContext context, DateTime dateUtc) {
  final locale = Localizations.maybeLocaleOf(context)?.toLanguageTag();
  final normalized = toUtcCalendarDate(dateUtc);
  try {
    return DateFormat.Md(locale).format(normalized);
  } catch (_) {
    return formatLedgerMonthDay(normalized);
  }
}

/// Formats `MM/DD` deterministically without locale dependencies.
String formatLedgerMonthDay(DateTime dateUtc) {
  final normalized = toUtcCalendarDate(dateUtc);
  final m = normalized.month.toString().padLeft(2, '0');
  final d = normalized.day.toString().padLeft(2, '0');
  return '$m/$d';
}

/// Formats a date chip label as `Today`, `Yesterday`, or localized short date.
String formatRelativeLedgerDate(
  BuildContext context,
  DateTime dateUtc,
  DateTime todayUtc,
) {
  final l10n = context.l10n;
  final date = toUtcCalendarDate(dateUtc);
  final today = toUtcCalendarDate(todayUtc);
  final yesterday = DateTime.utc(today.year, today.month, today.day - 1);
  if (date == today) {
    return l10n.commonToday;
  }
  if (date == yesterday) {
    return l10n.commonYesterday;
  }
  return formatLedgerShortDate(context, date);
}

/// Pure-integer quick budget presets scaled to [currencyCode]'s `minorUnits`.
List<Money> ledgerBudgetPresets(String currencyCode) {
  final info = CurrencyRegistry.of(currencyCode);
  final wholePresets = switch (info.code) {
    'JPY' || 'KRW' => const <int>[50000, 100000, 150000, 200000, 300000],
    'VND' => const <int>[3000000, 5000000, 10000000, 15000000],
    'USD' || 'EUR' || 'GBP' || 'CHF' || 'SGD' || 'AUD' || 'CAD' => const <int>[
      500,
      1000,
      1500,
      2000,
      3000,
    ],
    _ => const <int>[2000, 3000, 5000, 8000, 10000],
  };

  return List<Money>.unmodifiable(
    wholePresets.map(
      (whole) => Money(
        amountMinor: whole * info.scaleFactor,
        currencyCode: info.code,
      ),
    ),
  );
}

/// Formats an arithmetic expression with subtle spacing around `+` and `-`
/// operators for high-legibility display (`'18.5+12'` -> `'18.5 + 12'`).
String formatExpressionForDisplay(String rawExpression) {
  if (rawExpression.isEmpty) {
    return '';
  }
  final buffer = StringBuffer();
  for (var i = 0; i < rawExpression.length; i++) {
    final ch = rawExpression[i];
    if (ch == '+' || ch == '-') {
      buffer.write(' $ch ');
    } else {
      buffer.write(ch);
    }
  }
  return buffer.toString().trimRight();
}
