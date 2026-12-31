import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Outcome status of a single on-device speech recognition invocation.
enum SpeechInputStatus {
  ok,
  cancelled,
  permissionDenied,
  unavailable,
  oemRestricted,
}

/// Lifecycle and streaming transcript event types emitted by an active
/// speech recognition session.
enum SpeechSessionEventType {
  initializing,
  listening,
  partial,
  finalResult,
  error,
}

/// Streaming event emitted by the native speech recognition engine.
@immutable
final class SpeechSessionEvent {
  const SpeechSessionEvent({
    required this.type,
    this.text = '',
    this.level = 0.0,
    this.errorCode,
    this.errorDetail,
  });

  final SpeechSessionEventType type;
  final String text;
  final double level;
  final String? errorCode;
  final String? errorDetail;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is SpeechSessionEvent &&
            other.type == type &&
            other.text == text &&
            other.level == level &&
            other.errorCode == errorCode &&
            other.errorDetail == errorDetail;
  }

  @override
  int get hashCode => Object.hash(type, text, level, errorCode, errorDetail);

  @override
  String toString() =>
      'SpeechSessionEvent(type: $type, text: $text, level: $level, '
      'errorCode: $errorCode, errorDetail: $errorDetail)';
}

/// Snapshot of on-device speech recognition capabilities and permission state.
@immutable
final class SpeechAvailability {
  const SpeechAvailability({
    required this.available,
    required this.hasPermission,
    this.hasRecognitionService = false,
    this.hasRecognizerActivity = false,
    this.isOfflineEngine = false,
  });

  final bool available;
  final bool hasPermission;
  final bool hasRecognitionService;
  final bool hasRecognizerActivity;
  final bool isOfflineEngine;

  bool get isReady => available && hasPermission;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is SpeechAvailability &&
            other.available == available &&
            other.hasPermission == hasPermission &&
            other.hasRecognitionService == hasRecognitionService &&
            other.hasRecognizerActivity == hasRecognizerActivity &&
            other.isOfflineEngine == isOfflineEngine;
  }

  @override
  int get hashCode => Object.hash(
    available,
    hasPermission,
    hasRecognitionService,
    hasRecognizerActivity,
    isOfflineEngine,
  );

  @override
  String toString() =>
      'SpeechAvailability(available: $available, '
      'hasPermission: $hasPermission, '
      'hasRecognitionService: $hasRecognitionService, '
      'hasRecognizerActivity: $hasRecognizerActivity, '
      'isOfflineEngine: $isOfflineEngine)';
}

/// Result returned by a single on-device speech recognition invocation.
@immutable
final class SpeechInputResult {
  const SpeechInputResult({
    this.text,
    this.status = SpeechInputStatus.ok,
    this.errorDetail,
  });

  const SpeechInputResult.ok(String recognizedText)
    : text = recognizedText,
      status = SpeechInputStatus.ok,
      errorDetail = null;

  const SpeechInputResult.unavailable([this.errorDetail])
    : text = null,
      status = SpeechInputStatus.unavailable;

  const SpeechInputResult.cancelled()
    : text = null,
      status = SpeechInputStatus.cancelled,
      errorDetail = null;

  const SpeechInputResult.permissionDenied([this.errorDetail])
    : text = null,
      status = SpeechInputStatus.permissionDenied;

  const SpeechInputResult.oemRestricted([this.errorDetail])
    : text = null,
      status = SpeechInputStatus.oemRestricted;

  final String? text;
  final SpeechInputStatus status;
  final String? errorDetail;

  bool get unavailable =>
      status == SpeechInputStatus.unavailable ||
      status == SpeechInputStatus.oemRestricted;

  bool get permissionDenied => status == SpeechInputStatus.permissionDenied;

  bool get hasText => text != null && text!.trim().isNotEmpty;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is SpeechInputResult &&
            other.text == text &&
            other.status == status &&
            other.errorDetail == errorDetail;
  }

  @override
  int get hashCode => Object.hash(text, status, errorDetail);

  @override
  String toString() =>
      'SpeechInputResult(text: $text, status: $status, '
      'errorDetail: $errorDetail)';
}

/// Interface for triggering system voice-to-text capture.
abstract class SpeechInputChannel {
  Future<SpeechInputResult> listen({
    String locale = 'zh-CN',
    String? prompt,
  });

  Future<SpeechAvailability> checkAvailability() async =>
      const SpeechAvailability(available: false, hasPermission: false);

  Future<void> cancelListen() async {}

  Future<bool> openVoiceSettings() async => false;

  Stream<SpeechSessionEvent> watchEvents() =>
      const Stream<SpeechSessionEvent>.empty();

  Future<SpeechInputStatus> startSession({String locale = 'zh-CN'}) async =>
      SpeechInputStatus.unavailable;

  Future<void> restartSession() async {}

  Future<String?> finishSession() async => null;
}

/// Platform `MethodChannel` + `EventChannel` implementation talking to
/// Android's offline ASR / speech recognition bridge in `MainActivity.kt`.
class MethodChannelSpeechInputChannel implements SpeechInputChannel {
  MethodChannelSpeechInputChannel({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  }) : _methodChannel = methodChannel ?? const MethodChannel(channelName),
       _eventChannel = eventChannel ?? const EventChannel(eventChannelName);

  static const String channelName = 'com.hueylorishi.coinpouch/speech_input';
  static const String eventChannelName = 'com.hueylorishi.coinpouch/speech_input_events';
  static const String unavailableErrorCode = 'UNAVAILABLE';
  static const String permissionDeniedErrorCode = 'PERMISSION_DENIED';
  static const String oemRestrictedErrorCode = 'OEM_RESTRICTED';

  final MethodChannel _methodChannel;
  final EventChannel _eventChannel;

  @override
  Future<SpeechAvailability> checkAvailability() async {
    try {
      final raw = await _methodChannel.invokeMapMethod<String, dynamic>(
        'checkAvailability',
      );
      if (raw == null) {
        return const SpeechAvailability(
          available: false,
          hasPermission: false,
        );
      }
      return SpeechAvailability(
        available: raw['available'] == true,
        hasPermission: raw['hasPermission'] == true,
        hasRecognitionService: raw['hasRecognitionService'] == true,
        hasRecognizerActivity: raw['hasRecognizerActivity'] == true,
        isOfflineEngine: raw['isOfflineEngine'] == true,
      );
    } on MissingPluginException {
      return const SpeechAvailability(
        available: false,
        hasPermission: false,
      );
    } on PlatformException {
      return const SpeechAvailability(
        available: false,
        hasPermission: false,
      );
    }
  }

  @override
  Future<void> cancelListen() async {
    try {
      await _methodChannel.invokeMethod<void>('cancelListen');
    } on MissingPluginException {
      // No-op when running on platforms without a native speech bridge.
    } on PlatformException {
      // Ignore cancellation errors so callers can clean up safely.
    }
  }

  @override
  Future<bool> openVoiceSettings() async {
    try {
      final opened = await _methodChannel.invokeMethod<bool>(
        'openVoiceSettings',
      );
      return opened ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Stream<SpeechSessionEvent> watchEvents() async* {
    try {
      await for (final dynamic raw in _eventChannel.receiveBroadcastStream()) {
        final event = _parseSessionEvent(raw);
        if (event != null) {
          yield event;
        }
      }
    } on MissingPluginException {
      // No-op when running on platforms without a native speech bridge.
    } on PlatformException catch (error) {
      yield SpeechSessionEvent(
        type: SpeechSessionEventType.error,
        errorCode: error.code,
        errorDetail: error.message,
      );
    }
  }

  @override
  Future<SpeechInputStatus> startSession({String locale = 'zh-CN'}) async {
    try {
      final dynamic result = await _methodChannel.invokeMethod<dynamic>(
        'startSession',
        <String, Object?>{'locale': locale},
      );
      return _parseSessionStatus(result);
    } on MissingPluginException {
      return SpeechInputStatus.unavailable;
    } on PlatformException catch (error) {
      return _mapPlatformErrorToStatus(error.code);
    }
  }

  @override
  Future<void> restartSession() async {
    try {
      await _methodChannel.invokeMethod<void>('restartSession');
    } on MissingPluginException {
      // No-op when running on platforms without a native speech bridge.
    } on PlatformException {
      // Ignore restart errors so callers can recover cleanly via events.
    }
  }

  @override
  Future<String?> finishSession() async {
    try {
      final rawText = await _methodChannel.invokeMethod<String>(
        'finishSession',
      );
      final trimmed = rawText?.trim();
      if (trimmed == null || trimmed.isEmpty) {
        return null;
      }
      return trimmed;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<SpeechInputResult> listen({
    String locale = 'zh-CN',
    String? prompt,
  }) async {
    try {
      final rawText = await _methodChannel.invokeMethod<String>(
        'listen',
        <String, Object?>{
          'locale': locale,
          if (prompt != null && prompt.isNotEmpty) 'prompt': prompt,
        },
      );
      final trimmed = rawText?.trim();
      if (trimmed == null || trimmed.isEmpty) {
        return const SpeechInputResult.cancelled();
      }
      return SpeechInputResult.ok(trimmed);
    } on MissingPluginException {
      return const SpeechInputResult.unavailable();
    } on PlatformException catch (error) {
      return switch (error.code) {
        permissionDeniedErrorCode => SpeechInputResult.permissionDenied(
          error.message,
        ),
        oemRestrictedErrorCode => SpeechInputResult.oemRestricted(
          error.message,
        ),
        unavailableErrorCode => SpeechInputResult.unavailable(error.message),
        _ => const SpeechInputResult.cancelled(),
      };
    }
  }

  static SpeechSessionEvent? _parseSessionEvent(dynamic raw) {
    if (raw is! Map) {
      return null;
    }
    final typeName = raw['type']?.toString();
    final type = switch (typeName) {
      'initializing' => SpeechSessionEventType.initializing,
      'listening' => SpeechSessionEventType.listening,
      'partial' => SpeechSessionEventType.partial,
      'final' => SpeechSessionEventType.finalResult,
      'error' => SpeechSessionEventType.error,
      _ => null,
    };
    if (type == null) {
      return null;
    }

    final rawText = raw['text'];
    final text = rawText is String ? rawText : (rawText?.toString() ?? '');
    final rawLevel = raw['level'];
    final level = rawLevel is num && rawLevel.isFinite
        ? rawLevel.toDouble()
        : 0.0;
    final errorCode = raw['errorCode']?.toString();
    final errorDetail = raw['errorDetail']?.toString();

    return SpeechSessionEvent(
      type: type,
      text: text,
      level: level,
      errorCode: errorCode,
      errorDetail: errorDetail,
    );
  }

  static SpeechInputStatus _parseSessionStatus(dynamic raw) {
    if (raw == null || raw == true) {
      return SpeechInputStatus.ok;
    }
    if (raw == false) {
      return SpeechInputStatus.unavailable;
    }
    if (raw is String) {
      return switch (raw.trim().toLowerCase()) {
        'ok' => SpeechInputStatus.ok,
        'cancelled' || 'canceled' => SpeechInputStatus.cancelled,
        'permission_denied' || 'permissiondenied' =>
          SpeechInputStatus.permissionDenied,
        'oem_restricted' || 'oemrestricted' => SpeechInputStatus.oemRestricted,
        'unavailable' => SpeechInputStatus.unavailable,
        _ => SpeechInputStatus.unavailable,
      };
    }
    return SpeechInputStatus.unavailable;
  }

  static SpeechInputStatus _mapPlatformErrorToStatus(String code) {
    return switch (code) {
      permissionDeniedErrorCode => SpeechInputStatus.permissionDenied,
      oemRestrictedErrorCode => SpeechInputStatus.oemRestricted,
      unavailableErrorCode => SpeechInputStatus.unavailable,
      'CANCELLED' || 'CANCELED' => SpeechInputStatus.cancelled,
      _ => SpeechInputStatus.unavailable,
    };
  }
}

final speechInputChannelProvider = Provider<SpeechInputChannel>(
  (ref) => MethodChannelSpeechInputChannel(),
);
