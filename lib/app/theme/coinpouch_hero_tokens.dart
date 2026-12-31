import 'package:material_ui/material_ui.dart';

import 'app_tokens.dart';

/// Signature gradient hero card and elevated layered card visual tokens for
/// Light & Dark modes (`docs/UI_V2_UPGRADE_SPEC.md` §1.2 & §1.3).
@immutable
final class CoinPouchHeroTokens extends ThemeExtension<CoinPouchHeroTokens> {
  const CoinPouchHeroTokens({
    required this.cashflowGradientColors,
    required this.subscriptionGradientColors,
    required this.orbPrimaryColor,
    required this.orbSecondaryColor,
    required this.onHeroPrimary,
    required this.onHeroSecondary,
    required this.pillBackground,
    required this.pillBorder,
    required this.progressTrack,
    required this.progressSafe,
    required this.progressWarning,
    required this.progressOverBudget,
    required this.heroBorder,
    required this.heroShadowColor,
    required this.cardSurface,
    required this.cardBorder,
    required this.cardTopSheen,
    required this.cardShadows,
    required this.heroShadows,
  });

  final List<Color> cashflowGradientColors;
  final List<Color> subscriptionGradientColors;
  final Color orbPrimaryColor;
  final Color orbSecondaryColor;
  final Color onHeroPrimary;
  final Color onHeroSecondary;
  final Color pillBackground;
  final Color pillBorder;
  final Color progressTrack;
  final Color progressSafe;
  final Color progressWarning;
  final Color progressOverBudget;
  final Color heroBorder;
  final Color heroShadowColor;
  final Color cardSurface;
  final Color cardBorder;
  final Color cardTopSheen;
  final List<BoxShadow> cardShadows;
  final List<BoxShadow> heroShadows;

  /// Light mode: Smooth Cobalt -> Royal Sapphire -> Deep Emerald-Teal glass mesh.
  static const CoinPouchHeroTokens light = CoinPouchHeroTokens(
    cashflowGradientColors: <Color>[
      Color(0xFF1B3B96),
      Color(0xFF1D4ED8),
      Color(0xFF0D6E68),
    ],
    subscriptionGradientColors: <Color>[
      Color(0xFF0E5A58),
      Color(0xFF0F766E),
      Color(0xFF1D449B),
    ],
    orbPrimaryColor: Color(0x4CFFFFFF),
    orbSecondaryColor: Color(0x5234D399),
    onHeroPrimary: Color(0xFFFFFFFF),
    onHeroSecondary: Color(0xEBFFFFFF),
    pillBackground: Color(0x24FFFFFF),
    pillBorder: Color(0x5EFFFFFF),
    progressTrack: Color(0x42020617),
    progressSafe: Color(0xFF6EE7B7),
    progressWarning: Color(0xFFFDE047),
    progressOverBudget: Color(0xFFFECACA),
    heroBorder: Color(0x66FFFFFF),
    heroShadowColor: Color(0x331E3A8A),
    cardSurface: Color(0xFFFFFFFF),
    cardBorder: Color(0x99CBD5E1),
    cardTopSheen: Colors.transparent,
    cardShadows: CoinPouchElevation.lightCardShadows,
    heroShadows: CoinPouchElevation.lightHeroShadows,
  );

  /// Dark mode: Deep OLED Midnight Indigo -> Royal Cobalt -> Deep Pine Emerald.
  static const CoinPouchHeroTokens dark = CoinPouchHeroTokens(
    cashflowGradientColors: <Color>[
      Color(0xFF12204B),
      Color(0xFF1B3886),
      Color(0xFF0E5855),
    ],
    subscriptionGradientColors: <Color>[
      Color(0xFF062C2D),
      Color(0xFF0F5654),
      Color(0xFF162A63),
    ],
    orbPrimaryColor: Color(0x3D60A5FA),
    orbSecondaryColor: Color(0x422DD4BF),
    onHeroPrimary: Color(0xFFFFFFFF),
    onHeroSecondary: Color(0xEBF8FAFC),
    pillBackground: Color(0x22FFFFFF),
    pillBorder: Color(0x4DE0F2FE),
    progressTrack: Color(0x52020617),
    progressSafe: Color(0xFF6EE7B7),
    progressWarning: Color(0xFFFDE047),
    progressOverBudget: Color(0xFFFECACA),
    heroBorder: Color(0x667DD3FC),
    heroShadowColor: Color(0x66000000),
    cardSurface: Color(0xFF141E33),
    cardBorder: Color(0xCC283854),
    cardTopSheen: Color(0x664A638C),
    cardShadows: CoinPouchElevation.darkCardShadows,
    heroShadows: CoinPouchElevation.darkHeroShadows,
  );

  LinearGradient get cashflowGradient => LinearGradient(
    begin: const Alignment(-1.0, -0.85),
    end: const Alignment(1.0, 0.95),
    stops: const <double>[0.0, 0.46, 1.0],
    colors: cashflowGradientColors,
  );

  LinearGradient get subscriptionGradient => LinearGradient(
    begin: const Alignment(-1.0, -0.85),
    end: const Alignment(1.0, 0.95),
    stops: const <double>[0.0, 0.48, 1.0],
    colors: subscriptionGradientColors,
  );

  @override
  CoinPouchHeroTokens copyWith({
    List<Color>? cashflowGradientColors,
    List<Color>? subscriptionGradientColors,
    Color? orbPrimaryColor,
    Color? orbSecondaryColor,
    Color? onHeroPrimary,
    Color? onHeroSecondary,
    Color? pillBackground,
    Color? pillBorder,
    Color? progressTrack,
    Color? progressSafe,
    Color? progressWarning,
    Color? progressOverBudget,
    Color? heroBorder,
    Color? heroShadowColor,
    Color? cardSurface,
    Color? cardBorder,
    Color? cardTopSheen,
    List<BoxShadow>? cardShadows,
    List<BoxShadow>? heroShadows,
  }) {
    return CoinPouchHeroTokens(
      cashflowGradientColors: cashflowGradientColors ?? this.cashflowGradientColors,
      subscriptionGradientColors: subscriptionGradientColors ?? this.subscriptionGradientColors,
      orbPrimaryColor: orbPrimaryColor ?? this.orbPrimaryColor,
      orbSecondaryColor: orbSecondaryColor ?? this.orbSecondaryColor,
      onHeroPrimary: onHeroPrimary ?? this.onHeroPrimary,
      onHeroSecondary: onHeroSecondary ?? this.onHeroSecondary,
      pillBackground: pillBackground ?? this.pillBackground,
      pillBorder: pillBorder ?? this.pillBorder,
      progressTrack: progressTrack ?? this.progressTrack,
      progressSafe: progressSafe ?? this.progressSafe,
      progressWarning: progressWarning ?? this.progressWarning,
      progressOverBudget: progressOverBudget ?? this.progressOverBudget,
      heroBorder: heroBorder ?? this.heroBorder,
      heroShadowColor: heroShadowColor ?? this.heroShadowColor,
      cardSurface: cardSurface ?? this.cardSurface,
      cardBorder: cardBorder ?? this.cardBorder,
      cardTopSheen: cardTopSheen ?? this.cardTopSheen,
      cardShadows: cardShadows ?? this.cardShadows,
      heroShadows: heroShadows ?? this.heroShadows,
    );
  }

  @override
  CoinPouchHeroTokens lerp(
    covariant ThemeExtension<CoinPouchHeroTokens>? other,
    double t,
  ) {
    if (other is! CoinPouchHeroTokens) {
      return this;
    }
    return CoinPouchHeroTokens(
      cashflowGradientColors: _lerpColorList(
        cashflowGradientColors,
        other.cashflowGradientColors,
        t,
      ),
      subscriptionGradientColors: _lerpColorList(
        subscriptionGradientColors,
        other.subscriptionGradientColors,
        t,
      ),
      orbPrimaryColor: Color.lerp(orbPrimaryColor, other.orbPrimaryColor, t)!,
      orbSecondaryColor: Color.lerp(orbSecondaryColor, other.orbSecondaryColor, t)!,
      onHeroPrimary: Color.lerp(onHeroPrimary, other.onHeroPrimary, t)!,
      onHeroSecondary: Color.lerp(onHeroSecondary, other.onHeroSecondary, t)!,
      pillBackground: Color.lerp(pillBackground, other.pillBackground, t)!,
      pillBorder: Color.lerp(pillBorder, other.pillBorder, t)!,
      progressTrack: Color.lerp(progressTrack, other.progressTrack, t)!,
      progressSafe: Color.lerp(progressSafe, other.progressSafe, t)!,
      progressWarning: Color.lerp(progressWarning, other.progressWarning, t)!,
      progressOverBudget: Color.lerp(progressOverBudget, other.progressOverBudget, t)!,
      heroBorder: Color.lerp(heroBorder, other.heroBorder, t)!,
      heroShadowColor: Color.lerp(heroShadowColor, other.heroShadowColor, t)!,
      cardSurface: Color.lerp(cardSurface, other.cardSurface, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      cardTopSheen: Color.lerp(cardTopSheen, other.cardTopSheen, t)!,
      cardShadows: BoxShadow.lerpList(cardShadows, other.cardShadows, t) ?? cardShadows,
      heroShadows: BoxShadow.lerpList(heroShadows, other.heroShadows, t) ?? heroShadows,
    );
  }

  static List<Color> _lerpColorList(List<Color> a, List<Color> b, double t) {
    final len = a.length < b.length ? a.length : b.length;
    return List<Color>.generate(
      len,
      (index) => Color.lerp(a[index], b[index], t)!,
      growable: false,
    );
  }
}

/// Convenience accessor for [CoinPouchHeroTokens] on [ThemeData].
extension CoinPouchHeroTokensThemeX on ThemeData {
  CoinPouchHeroTokens get heroTokens =>
      extension<CoinPouchHeroTokens>() ??
      (brightness == Brightness.dark
          ? CoinPouchHeroTokens.dark
          : CoinPouchHeroTokens.light);
}
