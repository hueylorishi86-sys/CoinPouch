import 'package:flutter/foundation.dart';

/// Describes platform-specific runtime capabilities for CoinPouch.
///
/// Centralizes Android vs. iOS vs. desktop capability flags so presentation
/// widgets can gracefully adapt without scattering raw `Platform.isIOS` checks.
@immutable
final class PlatformCapabilities {
  const PlatformCapabilities({
    required this.isIOS,
    required this.isAndroid,
    required this.supportsOfflineSherpaVoice,
    required this.supportsSystemShareIntent,
    required this.supportsExactAlarmSetting,
    required this.supportsSqlCipher,
    required this.supportsInAppFileImportAndShare,
    required this.supportsLocalNotifications,
    required this.supportsBiometricLock,
  });

  /// Returns the capability matrix for the given [TargetPlatform].
  factory PlatformCapabilities.forPlatform(TargetPlatform platform) {
    return switch (platform) {
      TargetPlatform.iOS => const PlatformCapabilities(
        isIOS: true,
        isAndroid: false,
        supportsOfflineSherpaVoice: false,
        supportsSystemShareIntent: false,
        supportsExactAlarmSetting: false,
        supportsSqlCipher: true,
        supportsInAppFileImportAndShare: true,
        supportsLocalNotifications: true,
        supportsBiometricLock: true,
      ),
      TargetPlatform.android => const PlatformCapabilities(
        isIOS: false,
        isAndroid: true,
        supportsOfflineSherpaVoice: true,
        supportsSystemShareIntent: true,
        supportsExactAlarmSetting: true,
        supportsSqlCipher: true,
        supportsInAppFileImportAndShare: true,
        supportsLocalNotifications: true,
        supportsBiometricLock: true,
      ),
      TargetPlatform.macOS ||
      TargetPlatform.windows ||
      TargetPlatform.linux ||
      TargetPlatform.fuchsia => const PlatformCapabilities(
        isIOS: false,
        isAndroid: false,
        supportsOfflineSherpaVoice: false,
        supportsSystemShareIntent: false,
        supportsExactAlarmSetting: false,
        supportsSqlCipher: true,
        supportsInAppFileImportAndShare: true,
        supportsLocalNotifications: true,
        supportsBiometricLock: true,
      ),
    };
  }

  /// Capabilities for the current [defaultTargetPlatform] (honors
  /// `debugDefaultTargetPlatformOverride` in widget tests).
  static PlatformCapabilities get current =>
      PlatformCapabilities.forPlatform(defaultTargetPlatform);

  final bool isIOS;
  final bool isAndroid;
  final bool supportsOfflineSherpaVoice;
  final bool supportsSystemShareIntent;
  final bool supportsExactAlarmSetting;
  final bool supportsSqlCipher;
  final bool supportsInAppFileImportAndShare;
  final bool supportsLocalNotifications;
  final bool supportsBiometricLock;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is PlatformCapabilities &&
        other.isIOS == isIOS &&
        other.isAndroid == isAndroid &&
        other.supportsOfflineSherpaVoice == supportsOfflineSherpaVoice &&
        other.supportsSystemShareIntent == supportsSystemShareIntent &&
        other.supportsExactAlarmSetting == supportsExactAlarmSetting &&
        other.supportsSqlCipher == supportsSqlCipher &&
        other.supportsInAppFileImportAndShare ==
            supportsInAppFileImportAndShare &&
        other.supportsLocalNotifications == supportsLocalNotifications &&
        other.supportsBiometricLock == supportsBiometricLock;
  }

  @override
  int get hashCode => Object.hash(
    isIOS,
    isAndroid,
    supportsOfflineSherpaVoice,
    supportsSystemShareIntent,
    supportsExactAlarmSetting,
    supportsSqlCipher,
    supportsInAppFileImportAndShare,
    supportsLocalNotifications,
    supportsBiometricLock,
  );
}
