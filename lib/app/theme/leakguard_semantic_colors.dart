import 'package:material_ui/material_ui.dart';

/// Semantic status and OCR confidence color tokens beyond standard Material 3
/// [ColorScheme], matching `docs/UI_SPECS.md` §2.2.
@immutable
final class LeakGuardSemanticColors extends ThemeExtension<LeakGuardSemanticColors> {
  const LeakGuardSemanticColors({
    required this.warning,
    required this.onWarning,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.warningBorder,
    required this.success,
    required this.onSuccess,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.successBorder,
    required this.danger,
    required this.onDanger,
    required this.dangerContainer,
    required this.onDangerContainer,
    required this.dangerBorder,
    required this.info,
    required this.onInfo,
    required this.infoContainer,
    required this.onInfoContainer,
    required this.infoBorder,
    required this.neutral,
    required this.onNeutral,
    required this.neutralContainer,
    required this.onNeutralContainer,
    required this.neutralBorder,
    required this.ocrLowConfidenceFill,
    required this.ocrLowConfidenceBorder,
    required this.ocrLowConfidenceText,
  });

  final Color warning;
  final Color onWarning;
  final Color warningContainer;
  final Color onWarningContainer;
  final Color warningBorder;

  final Color success;
  final Color onSuccess;
  final Color successContainer;
  final Color onSuccessContainer;
  final Color successBorder;

  final Color danger;
  final Color onDanger;
  final Color dangerContainer;
  final Color onDangerContainer;
  final Color dangerBorder;

  final Color info;
  final Color onInfo;
  final Color infoContainer;
  final Color onInfoContainer;
  final Color infoBorder;

  final Color neutral;
  final Color onNeutral;
  final Color neutralContainer;
  final Color onNeutralContainer;
  final Color neutralBorder;

  final Color ocrLowConfidenceFill;
  final Color ocrLowConfidenceBorder;
  final Color ocrLowConfidenceText;

  static const LeakGuardSemanticColors light = LeakGuardSemanticColors(
    warning: Color(0xFFB45309),
    onWarning: Color(0xFFFFFFFF),
    warningContainer: Color(0xFFFEF3C7),
    onWarningContainer: Color(0xFF78350F),
    warningBorder: Color(0xFFD97706),
    success: Color(0xFF047857),
    onSuccess: Color(0xFFFFFFFF),
    successContainer: Color(0xFFD1FAE5),
    onSuccessContainer: Color(0xFF064E3B),
    successBorder: Color(0xFF059669),
    danger: Color(0xFFB91C1C),
    onDanger: Color(0xFFFFFFFF),
    dangerContainer: Color(0xFFFEE2E2),
    onDangerContainer: Color(0xFF7F1D1D),
    dangerBorder: Color(0xFFDC2626),
    info: Color(0xFF1D4ED8),
    onInfo: Color(0xFFFFFFFF),
    infoContainer: Color(0xFFDBEAFE),
    onInfoContainer: Color(0xFF1E3A8A),
    infoBorder: Color(0xFF2563EB),
    neutral: Color(0xFF475569),
    onNeutral: Color(0xFFFFFFFF),
    neutralContainer: Color(0xFFE2E8F0),
    onNeutralContainer: Color(0xFF1E293B),
    neutralBorder: Color(0xFF64748B),
    ocrLowConfidenceFill: Color(0xFFFFFBEB),
    ocrLowConfidenceBorder: Color(0xFFD97706),
    ocrLowConfidenceText: Color(0xFF92400E),
  );

  static const LeakGuardSemanticColors dark = LeakGuardSemanticColors(
    warning: Color(0xFFFBBF24),
    onWarning: Color(0xFF451A03),
    warningContainer: Color(0xFF5C2804),
    onWarningContainer: Color(0xFFFEF3C7),
    warningBorder: Color(0xFFF59E0B),
    success: Color(0xFF34D399),
    onSuccess: Color(0xFF022C22),
    successContainer: Color(0xFF064E3B),
    onSuccessContainer: Color(0xFFD1FAE5),
    successBorder: Color(0xFF10B981),
    danger: Color(0xFFFC8B8B),
    onDanger: Color(0xFF450A0A),
    dangerContainer: Color(0xFF7F1D1D),
    onDangerContainer: Color(0xFFFEE2E2),
    dangerBorder: Color(0xFFEF4444),
    info: Color(0xFF60A5FA),
    onInfo: Color(0xFF0B1120),
    infoContainer: Color(0xFF1E3A8A),
    onInfoContainer: Color(0xFFDBEAFE),
    infoBorder: Color(0xFF3B82F6),
    neutral: Color(0xFFCBD5E1),
    onNeutral: Color(0xFF0F172A),
    neutralContainer: Color(0xFF334155),
    onNeutralContainer: Color(0xFFF1F5F9),
    neutralBorder: Color(0xFF64748B),
    ocrLowConfidenceFill: Color(0xFF2E1F05),
    ocrLowConfidenceBorder: Color(0xFFF59E0B),
    ocrLowConfidenceText: Color(0xFFFDE68A),
  );

  @override
  LeakGuardSemanticColors copyWith({
    Color? warning,
    Color? onWarning,
    Color? warningContainer,
    Color? onWarningContainer,
    Color? warningBorder,
    Color? success,
    Color? onSuccess,
    Color? successContainer,
    Color? onSuccessContainer,
    Color? successBorder,
    Color? danger,
    Color? onDanger,
    Color? dangerContainer,
    Color? onDangerContainer,
    Color? dangerBorder,
    Color? info,
    Color? onInfo,
    Color? infoContainer,
    Color? onInfoContainer,
    Color? infoBorder,
    Color? neutral,
    Color? onNeutral,
    Color? neutralContainer,
    Color? onNeutralContainer,
    Color? neutralBorder,
    Color? ocrLowConfidenceFill,
    Color? ocrLowConfidenceBorder,
    Color? ocrLowConfidenceText,
  }) {
    return LeakGuardSemanticColors(
      warning: warning ?? this.warning,
      onWarning: onWarning ?? this.onWarning,
      warningContainer: warningContainer ?? this.warningContainer,
      onWarningContainer: onWarningContainer ?? this.onWarningContainer,
      warningBorder: warningBorder ?? this.warningBorder,
      success: success ?? this.success,
      onSuccess: onSuccess ?? this.onSuccess,
      successContainer: successContainer ?? this.successContainer,
      onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
      successBorder: successBorder ?? this.successBorder,
      danger: danger ?? this.danger,
      onDanger: onDanger ?? this.onDanger,
      dangerContainer: dangerContainer ?? this.dangerContainer,
      onDangerContainer: onDangerContainer ?? this.onDangerContainer,
      dangerBorder: dangerBorder ?? this.dangerBorder,
      info: info ?? this.info,
      onInfo: onInfo ?? this.onInfo,
      infoContainer: infoContainer ?? this.infoContainer,
      onInfoContainer: onInfoContainer ?? this.onInfoContainer,
      infoBorder: infoBorder ?? this.infoBorder,
      neutral: neutral ?? this.neutral,
      onNeutral: onNeutral ?? this.onNeutral,
      neutralContainer: neutralContainer ?? this.neutralContainer,
      onNeutralContainer: onNeutralContainer ?? this.onNeutralContainer,
      neutralBorder: neutralBorder ?? this.neutralBorder,
      ocrLowConfidenceFill: ocrLowConfidenceFill ?? this.ocrLowConfidenceFill,
      ocrLowConfidenceBorder: ocrLowConfidenceBorder ?? this.ocrLowConfidenceBorder,
      ocrLowConfidenceText: ocrLowConfidenceText ?? this.ocrLowConfidenceText,
    );
  }

  @override
  LeakGuardSemanticColors lerp(
    covariant ThemeExtension<LeakGuardSemanticColors>? other,
    double t,
  ) {
    if (other is! LeakGuardSemanticColors) {
      return this;
    }
    return LeakGuardSemanticColors(
      warning: Color.lerp(warning, other.warning, t)!,
      onWarning: Color.lerp(onWarning, other.onWarning, t)!,
      warningContainer: Color.lerp(warningContainer, other.warningContainer, t)!,
      onWarningContainer: Color.lerp(onWarningContainer, other.onWarningContainer, t)!,
      warningBorder: Color.lerp(warningBorder, other.warningBorder, t)!,
      success: Color.lerp(success, other.success, t)!,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t)!,
      successContainer: Color.lerp(successContainer, other.successContainer, t)!,
      onSuccessContainer: Color.lerp(onSuccessContainer, other.onSuccessContainer, t)!,
      successBorder: Color.lerp(successBorder, other.successBorder, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      onDanger: Color.lerp(onDanger, other.onDanger, t)!,
      dangerContainer: Color.lerp(dangerContainer, other.dangerContainer, t)!,
      onDangerContainer: Color.lerp(onDangerContainer, other.onDangerContainer, t)!,
      dangerBorder: Color.lerp(dangerBorder, other.dangerBorder, t)!,
      info: Color.lerp(info, other.info, t)!,
      onInfo: Color.lerp(onInfo, other.onInfo, t)!,
      infoContainer: Color.lerp(infoContainer, other.infoContainer, t)!,
      onInfoContainer: Color.lerp(onInfoContainer, other.onInfoContainer, t)!,
      infoBorder: Color.lerp(infoBorder, other.infoBorder, t)!,
      neutral: Color.lerp(neutral, other.neutral, t)!,
      onNeutral: Color.lerp(onNeutral, other.onNeutral, t)!,
      neutralContainer: Color.lerp(neutralContainer, other.neutralContainer, t)!,
      onNeutralContainer: Color.lerp(onNeutralContainer, other.onNeutralContainer, t)!,
      neutralBorder: Color.lerp(neutralBorder, other.neutralBorder, t)!,
      ocrLowConfidenceFill: Color.lerp(ocrLowConfidenceFill, other.ocrLowConfidenceFill, t)!,
      ocrLowConfidenceBorder: Color.lerp(ocrLowConfidenceBorder, other.ocrLowConfidenceBorder, t)!,
      ocrLowConfidenceText: Color.lerp(ocrLowConfidenceText, other.ocrLowConfidenceText, t)!,
    );
  }
}

/// Convenience accessor for [LeakGuardSemanticColors] on [ThemeData].
extension LeakGuardSemanticColorsThemeX on ThemeData {
  LeakGuardSemanticColors get semanticColors =>
      extension<LeakGuardSemanticColors>() ??
      (brightness == Brightness.dark
          ? LeakGuardSemanticColors.dark
          : LeakGuardSemanticColors.light);
}
