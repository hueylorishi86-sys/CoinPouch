import 'package:material_ui/material_ui.dart';

/// Mandatory tabular numerals helper (`docs/UI_SPECS.md` §3.3 & `AGENTS.md` #1).
///
/// Every monetary amount, budget fraction, percentage, exchange rate, invoice
/// number, and day countdown MUST enable [FontFeature.tabularFigures] and bind
/// to the bundled offline [LeakGuardTypography.primaryFontFamily] so Android
/// OEM handwritten system fonts never hijack currency figures.
extension TabularTextStyleX on TextStyle {
  TextStyle get tabular => copyWith(
    fontFamily: fontFamily ?? LeakGuardTypography.primaryFontFamily,
    fontFamilyFallback: fontFamilyFallback ?? LeakGuardTypography.cjkFallback,
    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
  );
}

/// Offline-first bilingual Material 3 typography scale (`docs/UI_V3_SPEC.md` §1).
abstract final class LeakGuardTypography {
  /// Primary offline geometric sans + tabular numeral family (Inter, 4 weights).
  static const String primaryFontFamily = 'LeakGuardNum';

  /// Offline-first CJK fallback chain: bundled Noto Sans SC (`LeakGuardSans`)
  /// resolves BEFORE any OEM system font, eliminating handwritten OEM font
  /// hijack completely.
  static const List<String> cjkFallback = <String>[
    'LeakGuardSans',
    'Noto Sans CJK SC',
    'PingFang SC',
    'Roboto',
    'sans-serif',
  ];

  static const List<String> monoFallback = <String>[
    'LeakGuardNum',
    'LeakGuardSans',
    'Roboto Mono',
    'monospace',
  ];

  static TextTheme buildTextTheme(ColorScheme colorScheme) {
    final onSurface = colorScheme.onSurface;
    final onSurfaceVariant = colorScheme.onSurfaceVariant;

    return TextTheme(
      displaySmall: TextStyle(
        fontFamily: primaryFontFamily,
        fontFamilyFallback: cjkFallback,
        fontSize: 32,
        height: 1.20,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.5,
        color: onSurface,
      ),
      headlineMedium: TextStyle(
        fontFamily: primaryFontFamily,
        fontFamilyFallback: cjkFallback,
        fontSize: 24,
        height: 1.25,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.25,
        color: onSurface,
      ),
      headlineSmall: TextStyle(
        fontFamily: primaryFontFamily,
        fontFamilyFallback: cjkFallback,
        fontSize: 20,
        height: 1.30,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.0,
        color: onSurface,
      ),
      titleLarge: TextStyle(
        fontFamily: primaryFontFamily,
        fontFamilyFallback: cjkFallback,
        fontSize: 18,
        height: 1.35,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.0,
        color: onSurface,
      ),
      titleMedium: TextStyle(
        fontFamily: primaryFontFamily,
        fontFamilyFallback: cjkFallback,
        fontSize: 16,
        height: 1.40,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.0,
        color: onSurface,
      ),
      titleSmall: TextStyle(
        fontFamily: primaryFontFamily,
        fontFamilyFallback: cjkFallback,
        fontSize: 14,
        height: 1.40,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        color: onSurface,
      ),
      bodyLarge: TextStyle(
        fontFamily: primaryFontFamily,
        fontFamilyFallback: cjkFallback,
        fontSize: 16,
        height: 1.50,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.0,
        color: onSurface,
      ),
      bodyMedium: TextStyle(
        fontFamily: primaryFontFamily,
        fontFamilyFallback: cjkFallback,
        fontSize: 14,
        height: 1.50,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.1,
        color: onSurfaceVariant,
      ),
      bodySmall: TextStyle(
        fontFamily: primaryFontFamily,
        fontFamilyFallback: cjkFallback,
        fontSize: 12,
        height: 1.45,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.2,
        color: onSurfaceVariant,
      ),
      labelLarge: TextStyle(
        fontFamily: primaryFontFamily,
        fontFamilyFallback: cjkFallback,
        fontSize: 14,
        height: 1.30,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.1,
        color: onSurface,
      ),
      labelMedium: TextStyle(
        fontFamily: primaryFontFamily,
        fontFamilyFallback: cjkFallback,
        fontSize: 12,
        height: 1.30,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.25,
        color: onSurface,
      ),
      labelSmall: TextStyle(
        fontFamily: primaryFontFamily,
        fontFamilyFallback: cjkFallback,
        fontSize: 11,
        height: 1.30,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.3,
        color: onSurfaceVariant,
      ),
    );
  }

  /// Hero financial total style (Claim Detail header, Spend Health).
  static TextStyle heroMoney(BuildContext context, {Color? color}) {
    final base = Theme.of(context).textTheme.displaySmall!;
    return base.tabular.copyWith(color: color ?? base.color);
  }

  /// KPI card & receipt amount input style (`24sp` SemiBold tabular).
  static TextStyle kpiMoney(BuildContext context, {Color? color}) {
    final base = Theme.of(context).textTheme.headlineMedium!;
    return base.tabular.copyWith(color: color ?? base.color);
  }

  /// Ledger line-item & subscription price style (`16sp` SemiBold tabular).
  static TextStyle ledgerMoney(BuildContext context, {Color? color}) {
    final base = Theme.of(context).textTheme.titleMedium!;
    return base.tabular.copyWith(color: color ?? base.color);
  }

  /// Tabular numeric style for 20-digit Chinese e-invoice numbers, hashes,
  /// and thermal receipt lines (immune to OEM handwritten fonts).
  static TextStyle invoiceCode(BuildContext context, {Color? color}) {
    final base = Theme.of(context).textTheme.bodyMedium!;
    return base.tabular.copyWith(
      fontFamily: primaryFontFamily,
      fontFamilyFallback: monoFallback,
      letterSpacing: 0.6,
      color: color ?? Theme.of(context).colorScheme.onSurface,
    );
  }
}
