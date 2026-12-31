import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:flutter/foundation.dart' show immutable, listEquals;

export 'chinese_amount_parser.dart' show parseChineseUppercaseAmountMinor;

enum OcrSourceHint { auto, image, pdfText }

enum ReceiptDocumentType {
  chinaVatInvoice,
  didiItinerary,
  englishReceipt,
  generic,
}

/// Normalized bounding box in image space `[0.0..1.0]` (geometry only, never money).
@immutable
final class OcrRect {
  const OcrRect({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  final double left;
  final double top;
  final double right;
  final double bottom;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OcrRect &&
          other.left == left &&
          other.top == top &&
          other.right == right &&
          other.bottom == bottom;

  @override
  int get hashCode => Object.hash(left, top, right, bottom);

  @override
  String toString() => 'OcrRect($left, $top, $right, $bottom)';
}

@immutable
final class OcrTextBlock {
  const OcrTextBlock({
    required this.text,
    this.lines = const [],
    this.boundingBox,
  });

  final String text;
  final List<String> lines;
  final OcrRect? boundingBox;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OcrTextBlock &&
          other.text == text &&
          listEquals(other.lines, lines) &&
          other.boundingBox == boundingBox;

  @override
  int get hashCode => Object.hash(text, Object.hashAll(lines), boundingBox);
}

@immutable
final class OcrDocument {
  const OcrDocument({
    required this.fullText,
    this.blocks = const [],
    this.sourceHint = OcrSourceHint.auto,
  });

  factory OcrDocument.fromRawText(
    String rawText, {
    OcrSourceHint sourceHint = OcrSourceHint.auto,
  }) {
    final normalizedLineEndings = rawText.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final lines = normalizedLineEndings
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);

    return OcrDocument(
      fullText: rawText,
      blocks: lines.isEmpty ? const [] : [OcrTextBlock(text: rawText, lines: lines)],
      sourceHint: sourceHint,
    );
  }

  final String fullText;
  final List<OcrTextBlock> blocks;
  final OcrSourceHint sourceHint;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OcrDocument &&
          other.fullText == fullText &&
          listEquals(other.blocks, blocks) &&
          other.sourceHint == sourceHint;

  @override
  int get hashCode => Object.hash(fullText, Object.hashAll(blocks), sourceHint);
}

@immutable
final class ParsedField<T> {
  const ParsedField({
    required this.value,
    required this.confidence,
    this.matchedSnippet,
    this.ruleId,
  });

  const ParsedField.empty() : value = null, confidence = 0.0, matchedSnippet = null, ruleId = null;

  final T? value;

  /// Statistical confidence in `[0.0, 1.0]`. Fields `< 0.75` highlight amber in UI.
  final double confidence;
  final String? matchedSnippet;
  final String? ruleId;

  bool get needsReview => value == null || confidence < ReceiptParser.reviewThreshold;

  ParsedField<T> copyWith({
    T? value,
    double? confidence,
    String? matchedSnippet,
    String? ruleId,
  }) {
    return ParsedField<T>(
      value: value ?? this.value,
      confidence: confidence ?? this.confidence,
      matchedSnippet: matchedSnippet ?? this.matchedSnippet,
      ruleId: ruleId ?? this.ruleId,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ParsedField<T> &&
          other.value == value &&
          other.confidence == confidence &&
          other.matchedSnippet == matchedSnippet &&
          other.ruleId == ruleId;

  @override
  int get hashCode => Object.hash(value, confidence, matchedSnippet, ruleId);

  @override
  String toString() => 'ParsedField(value: $value, confidence: $confidence, ruleId: $ruleId)';
}

@immutable
final class ParsedReceipt {
  const ParsedReceipt({
    required this.documentType,
    required this.amount,
    required this.incurredDate,
    required this.merchant,
    required this.category,
    required this.invoiceNumber,
    required this.invoiceCode,
    required this.rawText,
    this.warnings = const [],
  });

  final ReceiptDocumentType documentType;
  final ParsedField<Money> amount;

  /// Normalized to UTC midnight `DateTime.utc(y, m, d)`.
  final ParsedField<DateTime> incurredDate;
  final ParsedField<String> merchant;
  final ParsedField<ExpenseCategory> category;
  final ParsedField<String> invoiceNumber;
  final ParsedField<String> invoiceCode;
  final String rawText;

  /// Stable warning codes:
  /// - `'chinese_uppercase_mismatch'`
  /// - `'multiple_candidate_amounts'`
  /// - `'ambiguous_date_order'`
  /// - `'date_in_future'`
  /// - `'date_too_old'`
  /// - `'empty_ocr_text'`
  final List<String> warnings;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ParsedReceipt &&
          other.documentType == documentType &&
          other.amount == amount &&
          other.incurredDate == incurredDate &&
          other.merchant == merchant &&
          other.category == category &&
          other.invoiceNumber == invoiceNumber &&
          other.invoiceCode == invoiceCode &&
          other.rawText == rawText &&
          listEquals(other.warnings, warnings);

  @override
  int get hashCode => Object.hash(
    documentType,
    amount,
    incurredDate,
    merchant,
    category,
    invoiceNumber,
    invoiceCode,
    rawText,
    Object.hashAll(warnings),
  );
}

abstract interface class ReceiptParser {
  static const double reviewThreshold = 0.75;

  /// Never throws on malformed/empty OCR text; degrades gracefully to empty fields + warnings.
  ParsedReceipt parse(
    OcrDocument document, {
    String defaultCurrency = 'CNY',
    DateTime? clockNowUtc,
  });
}
