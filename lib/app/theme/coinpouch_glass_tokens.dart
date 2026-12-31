import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

/// iOS Liquid Glass translucent surface, specular rim, and Impeller-safe blur
/// tokens for Light & Dark modes (`docs/UI_V3_SPEC.md` §2.1).
///
/// Impeller 120fps Guardrail: apply blur ONLY to floating navigation docks,
/// modal bottom sheets, and hero metric pills / overlays (max 3 simultaneous
/// blur regions on screen; NEVER inside scrolling list items).
@immutable
final class CoinPouchGlassTokens extends ThemeExtension<CoinPouchGlassTokens> {
  const CoinPouchGlassTokens({
    required this.navBarFill,
    required this.navBarBlurSigma,
    required this.sheetFill,
    required this.sheetBlurSigma,
    required this.pillFill,
    required this.pillBlurSigma,
    required this.heroPillFill,
    required this.heroPillBlurSigma,
    required this.specularRimTop,
    required this.specularRimAll,
    required this.innerGlow,
    required this.glassShadows,
    this.cardGlassFill = const Color(0x6EFFFFFF),
    this.cardGlassFillBottom = const Color(0x4DEAF4FF),
    this.cardGlassBlurSigma = 14.0,
    this.cardGlassBorderTop = const Color(0xFAFFFFFF),
    this.cardGlassBorderBottom = const Color(0x7893C5FD),
    this.auroraBaseTop = const Color(0xFFE8F2FF),
    this.auroraBaseBottom = const Color(0xFFF3F6FF),
    this.auroraColors = _defaultLightAuroraColors,
  });

  static const List<Color> _defaultLightAuroraColors = <Color>[
    Color(0x7A38BDF8), // Clear sky-blue refraction ribbon
    Color(0x6B2DD4BF), // Fresh mint-cyan glow
    Color(0x52FCD34D), // Soft warm golden sunlight shimmer
    Color(0x61A78BFA), // Delicate lavender-mist veil
  ];

  static const List<Color> _defaultDarkAuroraColors = <Color>[
    Color(0x8A1D4ED8), // Deep-sea indigo refraction
    Color(0x7306B6D4), // Aurora cyan luminance
    Color(0x707C3AED), // Twilight-violet glow
    Color(0x6638BDF8), // Ice-blue prism refraction
  ];

  final Color navBarFill;
  final double navBarBlurSigma;
  final Color sheetFill;
  final double sheetBlurSigma;
  final Color pillFill;
  final double pillBlurSigma;
  final Color heroPillFill;
  final double heroPillBlurSigma;
  final Color specularRimTop;
  final Color specularRimAll;
  final Color innerGlow;
  final List<BoxShadow> glassShadows;

  /// Translucent frosted glass fill for surface cards (top-left gradient start).
  final Color cardGlassFill;

  /// Translucent frosted glass fill for surface cards (bottom-right gradient end).
  final Color cardGlassFillBottom;

  /// Impeller-safe blur sigma for opt-in blurred glass cards (`<= 24.0`).
  final double cardGlassBlurSigma;

  /// Luminous top-left specular glass rim highlight for translucent cards.
  final Color cardGlassBorderTop;

  /// Soft bottom-right ambient glass edge for translucent cards.
  final Color cardGlassBorderBottom;

  /// Base vertical canvas gradient start color for [DynamicGlassBackdrop].
  final Color auroraBaseTop;

  /// Base vertical canvas gradient end color for [DynamicGlassBackdrop].
  final Color auroraBaseBottom;

  /// Luminous drifting orb colors rendered by [DynamicGlassBackdrop].
  final List<Color> auroraColors;

  /// Secondary translucent surface fill alias matching [pillFill].
  Color get secondaryGlassFill => pillFill;

  static const CoinPouchGlassTokens light = CoinPouchGlassTokens(
    navBarFill: Color(0x38FFFFFF), // Crystal-clear translucent liquid glass dock
    navBarBlurSigma: 18.0,
    sheetFill: Color(0xCCFFFFFF), // Airy frosted crystal sheet
    sheetBlurSigma: 16.0,
    pillFill: Color(0x47FFFFFF), // Transparent floating liquid pill
    pillBlurSigma: 12.0,
    heroPillFill: Color(0x28FFFFFF), // Luminous frost (>= 4.5:1 over hero gradient)
    heroPillBlurSigma: 12.0,
    specularRimTop: Color(0xFAFFFFFF), // High-contrast white specular refraction edge
    specularRimAll: Color(0x7893C5FD), // Soft sky-blue secondary reflection rim
    innerGlow: Color(0x52FFFFFF), // Crisp top-edge inner caustic sheen
    glassShadows: <BoxShadow>[
      BoxShadow(color: Color(0x140F172A), blurRadius: 22, offset: Offset(0, 8)),
      BoxShadow(color: Color(0x0A1E3A8A), blurRadius: 6, offset: Offset(0, 1)),
    ],
    cardGlassFill: Color(0x6EFFFFFF), // 43% silky frosted pearl white top
    cardGlassFillBottom: Color(0x4DEAF4FF), // 30% frosted mist-sky bottom
    cardGlassBlurSigma: 14.0,
    cardGlassBorderTop: Color(0xFAFFFFFF), // High-contrast specular refraction rim
    cardGlassBorderBottom: Color(0x7893C5FD), // Soft sky-blue ambient bounce edge
    auroraBaseTop: Color(0xFFE8F2FF),
    auroraBaseBottom: Color(0xFFF3F6FF),
    auroraColors: _defaultLightAuroraColors,
  );

  static const CoinPouchGlassTokens dark = CoinPouchGlassTokens(
    navBarFill: Color(0x380A1428), // Crystal-clear midnight liquid glass dock
    navBarBlurSigma: 18.0,
    sheetFill: Color(0xC80D172B), // Translucent obsidian-slate glass sheet
    sheetBlurSigma: 16.0,
    pillFill: Color(0x4018294A), // Translucent sapphire-glass pill
    pillBlurSigma: 12.0,
    heroPillFill: Color(0x26FFFFFF), // Luminous frost over Midnight/Cobalt hero
    heroPillBlurSigma: 12.0,
    specularRimTop: Color(0x9CE0F2FE), // Crisp ice-blue specular refraction rim
    specularRimAll: Color(0x5960A5FA), // Cobalt secondary reflection edge
    innerGlow: Color(0x2EE0F2FE), // Subtle top inner caustic sheen
    glassShadows: <BoxShadow>[
      BoxShadow(color: Color(0x6B000000), blurRadius: 24, offset: Offset(0, 10)),
      BoxShadow(color: Color(0x1F38BDF8), blurRadius: 10, offset: Offset(0, 1)),
    ],
    cardGlassFill: Color(0x5E1C2F52), // 37% frosted sapphire slate top
    cardGlassFillBottom: Color(0x450E1B34), // 27% frosted deep navy bottom
    cardGlassBlurSigma: 14.0,
    cardGlassBorderTop: Color(0x9CE0F2FE), // Ice-blue specular refraction rim
    cardGlassBorderBottom: Color(0x5960A5FA), // Cobalt secondary reflection edge
    auroraBaseTop: Color(0xFF040914),
    auroraBaseBottom: Color(0xFF081226),
    auroraColors: _defaultDarkAuroraColors,
  );

  @override
  CoinPouchGlassTokens copyWith({
    Color? navBarFill,
    double? navBarBlurSigma,
    Color? sheetFill,
    double? sheetBlurSigma,
    Color? pillFill,
    double? pillBlurSigma,
    Color? heroPillFill,
    double? heroPillBlurSigma,
    Color? specularRimTop,
    Color? specularRimAll,
    Color? innerGlow,
    List<BoxShadow>? glassShadows,
    Color? cardGlassFill,
    Color? cardGlassFillBottom,
    double? cardGlassBlurSigma,
    Color? cardGlassBorderTop,
    Color? cardGlassBorderBottom,
    Color? auroraBaseTop,
    Color? auroraBaseBottom,
    List<Color>? auroraColors,
  }) {
    return CoinPouchGlassTokens(
      navBarFill: navBarFill ?? this.navBarFill,
      navBarBlurSigma: navBarBlurSigma ?? this.navBarBlurSigma,
      sheetFill: sheetFill ?? this.sheetFill,
      sheetBlurSigma: sheetBlurSigma ?? this.sheetBlurSigma,
      pillFill: pillFill ?? this.pillFill,
      pillBlurSigma: pillBlurSigma ?? this.pillBlurSigma,
      heroPillFill: heroPillFill ?? this.heroPillFill,
      heroPillBlurSigma: heroPillBlurSigma ?? this.heroPillBlurSigma,
      specularRimTop: specularRimTop ?? this.specularRimTop,
      specularRimAll: specularRimAll ?? this.specularRimAll,
      innerGlow: innerGlow ?? this.innerGlow,
      glassShadows: glassShadows ?? this.glassShadows,
      cardGlassFill: cardGlassFill ?? this.cardGlassFill,
      cardGlassFillBottom: cardGlassFillBottom ?? this.cardGlassFillBottom,
      cardGlassBlurSigma: cardGlassBlurSigma ?? this.cardGlassBlurSigma,
      cardGlassBorderTop: cardGlassBorderTop ?? this.cardGlassBorderTop,
      cardGlassBorderBottom:
          cardGlassBorderBottom ?? this.cardGlassBorderBottom,
      auroraBaseTop: auroraBaseTop ?? this.auroraBaseTop,
      auroraBaseBottom: auroraBaseBottom ?? this.auroraBaseBottom,
      auroraColors: auroraColors ?? this.auroraColors,
    );
  }

  @override
  CoinPouchGlassTokens lerp(
    covariant ThemeExtension<CoinPouchGlassTokens>? other,
    double t,
  ) {
    if (other is! CoinPouchGlassTokens) {
      return this;
    }
    return CoinPouchGlassTokens(
      navBarFill: Color.lerp(navBarFill, other.navBarFill, t)!,
      navBarBlurSigma: lerpDouble(navBarBlurSigma, other.navBarBlurSigma, t)!,
      sheetFill: Color.lerp(sheetFill, other.sheetFill, t)!,
      sheetBlurSigma: lerpDouble(sheetBlurSigma, other.sheetBlurSigma, t)!,
      pillFill: Color.lerp(pillFill, other.pillFill, t)!,
      pillBlurSigma: lerpDouble(pillBlurSigma, other.pillBlurSigma, t)!,
      heroPillFill: Color.lerp(heroPillFill, other.heroPillFill, t)!,
      heroPillBlurSigma: lerpDouble(heroPillBlurSigma, other.heroPillBlurSigma, t)!,
      specularRimTop: Color.lerp(specularRimTop, other.specularRimTop, t)!,
      specularRimAll: Color.lerp(specularRimAll, other.specularRimAll, t)!,
      innerGlow: Color.lerp(innerGlow, other.innerGlow, t)!,
      glassShadows: BoxShadow.lerpList(glassShadows, other.glassShadows, t) ?? glassShadows,
      cardGlassFill: Color.lerp(cardGlassFill, other.cardGlassFill, t)!,
      cardGlassFillBottom:
          Color.lerp(cardGlassFillBottom, other.cardGlassFillBottom, t)!,
      cardGlassBlurSigma:
          lerpDouble(cardGlassBlurSigma, other.cardGlassBlurSigma, t)!,
      cardGlassBorderTop:
          Color.lerp(cardGlassBorderTop, other.cardGlassBorderTop, t)!,
      cardGlassBorderBottom:
          Color.lerp(cardGlassBorderBottom, other.cardGlassBorderBottom, t)!,
      auroraBaseTop: Color.lerp(auroraBaseTop, other.auroraBaseTop, t)!,
      auroraBaseBottom:
          Color.lerp(auroraBaseBottom, other.auroraBaseBottom, t)!,
      auroraColors: _lerpColorList(auroraColors, other.auroraColors, t),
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

/// Convenience accessor for [CoinPouchGlassTokens] on [ThemeData].
extension CoinPouchGlassTokensThemeX on ThemeData {
  CoinPouchGlassTokens get glassTokens =>
      extension<CoinPouchGlassTokens>() ??
      (brightness == Brightness.dark
          ? CoinPouchGlassTokens.dark
          : CoinPouchGlassTokens.light);
}
