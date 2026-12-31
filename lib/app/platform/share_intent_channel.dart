import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Single file received from Android `ACTION_SEND` / `ACTION_SEND_MULTIPLE`.
@immutable
final class SharedAttachmentFile {
  const SharedAttachmentFile({
    required this.path,
    required this.mimeType,
    required this.originalName,
  });

  factory SharedAttachmentFile.fromMap(Map<Object?, Object?> map) {
    return SharedAttachmentFile(
      path: (map['path'] as String?) ?? '',
      mimeType: (map['mimeType'] as String?) ?? 'application/octet-stream',
      originalName: (map['originalName'] as String?) ?? '',
    );
  }

  final String path;
  final String mimeType;
  final String originalName;

  static const Set<String> _csvMimeTypes = <String>{
    'text/csv',
    'text/comma-separated-values',
    'application/csv',
    'application/x-csv',
    'text/x-csv',
    'text/x-comma-separated-values',
  };

  static const Set<String> _spreadsheetMimeTypes = <String>{
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'application/vnd.ms-excel',
  };

  static const Set<String> _zipMimeTypes = <String>{
    'application/zip',
    'application/x-zip-compressed',
  };

  String get _normalizedMime => mimeType.split(';').first.trim().toLowerCase();

  bool _hasAnyExtension(List<String> extensions) {
    final lowerPath = path.toLowerCase();
    final lowerName = originalName.toLowerCase();
    for (final ext in extensions) {
      if (lowerPath.endsWith(ext) || lowerName.endsWith(ext)) {
        return true;
      }
    }
    return false;
  }

  bool get isPdf =>
      _normalizedMime == 'application/pdf' || _hasAnyExtension(const ['.pdf']);

  bool get isImage => _normalizedMime.startsWith('image/');

  bool get isCsv =>
      _csvMimeTypes.contains(_normalizedMime) ||
      _hasAnyExtension(const ['.csv', '.tsv']);

  bool get isXlsx =>
      _spreadsheetMimeTypes.contains(_normalizedMime) ||
      _hasAnyExtension(const ['.xlsx', '.xls']);

  static const List<String> _billPdfCjkKeywords = <String>[
    '账单',
    '明细',
    '流水',
    '对账单',
    '银行',
    '信用卡',
    '工行',
    '招行',
    '建行',
    '中行',
    '农行',
    '交行',
  ];

  static final RegExp _billPdfAsciiRegex = RegExp(
    r'(?<![a-z0-9])(?:statement|bill|icbc|cmb|ccb|boc|abc|bocom|cdbank|chengdu|alipay|wechat)(?![a-z0-9])',
    caseSensitive: false,
  );

  bool get isZipArchive =>
      _zipMimeTypes.contains(_normalizedMime) ||
      _hasAnyExtension(const ['.zip']);

  /// True when the shared attachment is a PDF whose filename indicates a bank
  /// or payment statement (routed to `/bill-import`), while leaving invoice /
  /// receipt PDFs (e.g. `电子发票.pdf`, `dzfp_2026.pdf`) routed to
  /// `/receipt/capture`.
  bool get isBillPdf {
    if (!isPdf) {
      return false;
    }
    final pathBasename = path.split(RegExp(r'[/\\]')).last;
    final candidate = '$originalName $pathBasename'.toLowerCase();
    for (final keyword in _billPdfCjkKeywords) {
      if (candidate.contains(keyword)) {
        return true;
      }
    }
    return _billPdfAsciiRegex.hasMatch(candidate);
  }

  /// True when the shared attachment is a bill statement (`.csv` / `.tsv` /
  /// `.xlsx` / bank-statement `.pdf`) or a legacy/unextracted archive
  /// (`.xls` / `.zip`) routed to the Bill Import screen for parsing or
  /// friendly extraction guidance.
  bool get isBillFile => isCsv || isXlsx || isZipArchive || isBillPdf;
}

/// Payload passed via `GoRouter` `extra` to `/receipt/capture` when files
/// arrive from Android System Share, camera capture, or file picker.
@immutable
final class SharedAttachmentPayload {
  const SharedAttachmentPayload({
    required this.files,
    this.preselectedProjectId,
    this.targetExpenseId,
  });

  final List<SharedAttachmentFile> files;
  final String? preselectedProjectId;
  final String? targetExpenseId;

  /// True when this share payload contains a CSV/XLSX/XLS/ZIP bill statement.
  bool get isBillFile => files.isNotEmpty && files.any((file) => file.isBillFile);

  /// Returns the first bill file in [files], or `null` if none match.
  SharedAttachmentFile? get firstBillFile {
    for (final file in files) {
      if (file.isBillFile) {
        return file;
      }
    }
    return null;
  }
}

/// Payload passed via `GoRouter` `extra` to `/ledger/import` when a bill
/// statement arrives from Android System Share (`ACTION_SEND`).
@immutable
final class SharedBillFilePayload {
  const SharedBillFilePayload({required this.file});

  final SharedAttachmentFile file;
}

/// Lightweight Android `MethodChannel` + `EventChannel` bridge for incoming
/// `ACTION_SEND` / `ACTION_SEND_MULTIPLE` images, PDFs, and bill files.
///
/// Replaces `receive_sharing_intent` to ensure zero AGP 9 / Flutter 3.50
/// native plugin conflicts while supporting cold-start and warm-resume shares.
class ShareIntentChannel {
  ShareIntentChannel({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  }) : _methodChannel = methodChannel ?? const MethodChannel(methodChannelName),
       _eventChannel = eventChannel ?? const EventChannel(eventChannelName);

  static const String methodChannelName = 'com.hueylorishi.coinpouch/share_intent';
  static const String eventChannelName = 'com.hueylorishi.coinpouch/share_intent_events';

  final MethodChannel _methodChannel;
  final EventChannel _eventChannel;

  /// Consumes files delivered when launching the app cold from Android Share.
  Future<List<SharedAttachmentFile>> getInitialSharedFiles() async {
    try {
      final raw = await _methodChannel.invokeMethod<List<Object?>>(
        'getInitialSharedFiles',
      );
      return _parsePayloadList(raw);
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  /// Emits file batches received via `onNewIntent` while the app is running.
  Stream<List<SharedAttachmentFile>> watchSharedFiles() {
    return _eventChannel.receiveBroadcastStream().map((event) {
      if (event is List<Object?>) {
        return _parsePayloadList(event);
      }
      return const <SharedAttachmentFile>[];
    });
  }

  List<SharedAttachmentFile> _parsePayloadList(List<Object?>? raw) {
    if (raw == null || raw.isEmpty) {
      return const [];
    }
    return raw
        .whereType<Map<Object?, Object?>>()
        .map(SharedAttachmentFile.fromMap)
        .where((file) => file.path.isNotEmpty)
        .toList(growable: false);
  }
}

final shareIntentChannelProvider = Provider<ShareIntentChannel>(
  (ref) => ShareIntentChannel(),
);
