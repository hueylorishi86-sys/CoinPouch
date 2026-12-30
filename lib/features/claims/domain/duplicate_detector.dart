import 'dart:math' as math;

import 'package:flutter/foundation.dart' show immutable, listEquals;

enum DuplicateSeverity {
  /// Identical SHA-256 binary attachment already exists.
  exactFileHash,

  /// Identical normalized invoice number (and matching `invoiceCode` when both present).
  exactInvoiceNumber,

  /// Same `incurredDate` + same `amountMinor` + same `currency` + similar/blank merchant.
  probableSameExpense,
}

@immutable
final class DuplicateMatch {
  const DuplicateMatch({
    required this.existingExpenseId,
    required this.existingProjectId,
    required this.existingProjectTitle,
    required this.severity,
    required this.similarityScore,
    required this.reasonCode,
  });

  final String existingExpenseId;
  final String existingProjectId;
  final String existingProjectTitle;
  final DuplicateSeverity severity;

  /// `1.0` for exact matches; `[0.75, 1.0]` for [DuplicateSeverity.probableSameExpense].
  final double similarityScore;

  /// `'duplicate_sha256'` | `'duplicate_invoice_no'` | `'duplicate_date_amount_merchant'`
  final String reasonCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DuplicateMatch &&
          other.existingExpenseId == existingExpenseId &&
          other.existingProjectId == existingProjectId &&
          other.existingProjectTitle == existingProjectTitle &&
          other.severity == severity &&
          other.similarityScore == similarityScore &&
          other.reasonCode == reasonCode;

  @override
  int get hashCode => Object.hash(
    existingExpenseId,
    existingProjectId,
    existingProjectTitle,
    severity,
    similarityScore,
    reasonCode,
  );

  @override
  String toString() =>
      'DuplicateMatch(expenseId: $existingExpenseId, severity: ${severity.name}, score: $similarityScore)';
}

@immutable
final class DuplicateCandidate {
  const DuplicateCandidate({
    required this.expenseId,
    required this.projectId,
    required this.projectTitle,
    required this.incurredAtUtcMs,
    required this.amountMinor,
    required this.currency,
    required this.merchantNormalized,
    this.invoiceCode,
    this.invoiceNumberNormalized,
    this.attachmentSha256Hashes = const [],
  });

  final String expenseId;
  final String projectId;
  final String projectTitle;
  final int incurredAtUtcMs;
  final int amountMinor;
  final String currency;
  final String merchantNormalized;
  final String? invoiceCode;
  final String? invoiceNumberNormalized;
  final List<String> attachmentSha256Hashes;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DuplicateCandidate &&
          other.expenseId == expenseId &&
          other.projectId == projectId &&
          other.projectTitle == projectTitle &&
          other.incurredAtUtcMs == incurredAtUtcMs &&
          other.amountMinor == amountMinor &&
          other.currency == currency &&
          other.merchantNormalized == merchantNormalized &&
          other.invoiceCode == invoiceCode &&
          other.invoiceNumberNormalized == invoiceNumberNormalized &&
          listEquals(other.attachmentSha256Hashes, attachmentSha256Hashes);

  @override
  int get hashCode => Object.hash(
    expenseId,
    projectId,
    projectTitle,
    incurredAtUtcMs,
    amountMinor,
    currency,
    merchantNormalized,
    invoiceCode,
    invoiceNumberNormalized,
    Object.hashAll(attachmentSha256Hashes),
  );
}

/// Pure Dart duplicate receipt & expense detection engine implementing
/// `docs/DOMAIN_CONTRACTS.md` §3.3.
final class DuplicateDetector {
  const DuplicateDetector();

  static const double probableMerchantThreshold = 0.75;

  static final RegExp _nonAlnum = RegExp(r'[^A-Z0-9]');
  static final RegExp _englishCorporateSuffix = RegExp(
    r'(?:[\s,.\-]+(?:co\.?\s*,?\s*ltd\.?|pte\.?\s*ltd\.?|ltd\.?|inc\.?|llc\.?|gmbh|corp\.?|s\.a\.|plc))+$',
    caseSensitive: false,
  );
  static final RegExp _stripPunctuationAndSpace = RegExp(
    r'[\s\u00A0\u3000\.,\-_\/\\()（）\[\]【】·・&]+',
  );
  static const List<String> _chineseCorporateSuffixes = [
    '有限责任公司',
    '股份有限公司',
    '有限公司',
  ];

  /// Uppercase alphanumeric-only canonical invoice number; returns `null` if length `< 4`.
  static String? normalizeInvoiceNumber(String? raw) {
    if (raw == null) {
      return null;
    }
    final halfWidth = _toHalfWidthAscii(raw).toUpperCase();
    final cleaned = halfWidth.replaceAll(_nonAlnum, '');
    if (cleaned.length < 4) {
      return null;
    }
    return cleaned;
  }

  /// Canonical trimmed uppercase invoice code; returns `null` if empty.
  static String? normalizeInvoiceCode(String? raw) {
    if (raw == null) {
      return null;
    }
    final cleaned = _toHalfWidthAscii(raw).toUpperCase().replaceAll(_nonAlnum, '');
    return cleaned.isEmpty ? null : cleaned;
  }

  /// Lowercase, strip whitespace/punctuation and corporate suffixes
  /// (`有限责任公司`, `有限公司`, `股份有限公司`, `co. ltd.`, `ltd.`, `inc.`, `llc`, `gmbh`).
  static String normalizeMerchant(String raw) {
    var s = _toHalfWidthAscii(raw).trim().toLowerCase();
    if (s.isEmpty) {
      return '';
    }

    // Strip trailing English corporate suffixes while word boundaries still exist.
    s = s.replaceAll(_englishCorporateSuffix, '').trim();

    // Remove whitespace and punctuation.
    s = s.replaceAll(_stripPunctuationAndSpace, '');

    // Iteratively strip trailing Chinese corporate suffixes.
    var stripped = true;
    while (stripped && s.isNotEmpty) {
      stripped = false;
      for (final suffix in _chineseCorporateSuffixes) {
        if (s.endsWith(suffix) && s.length > suffix.length) {
          s = s.substring(0, s.length - suffix.length);
          stripped = true;
          break;
        }
      }
    }

    return s;
  }

  /// Evaluates incoming expense attributes against pre-queried [candidates]
  /// (excluding [excludeExpenseId] during edits). Returns matches sorted by severity desc.
  static List<DuplicateMatch> detect({
    required int incurredAtUtcMs,
    required int amountMinor,
    required String currency,
    required String merchant,
    String? invoiceCode,
    String? invoiceNumber,
    List<String> incomingSha256Hashes = const [],
    String? excludeExpenseId,
    required Iterable<DuplicateCandidate> candidates,
  }) {
    final normalizedHashes = incomingSha256Hashes
        .map((h) => h.trim().toLowerCase())
        .where((h) => h.isNotEmpty)
        .toSet();
    final incomingInvNorm = normalizeInvoiceNumber(invoiceNumber);
    final incomingCodeNorm = normalizeInvoiceCode(invoiceCode);
    final incomingMerchantNorm = normalizeMerchant(merchant);
    final incomingCurrency = currency.trim().toUpperCase();

    final matches = <DuplicateMatch>[];

    for (final candidate in candidates) {
      if (excludeExpenseId != null && candidate.expenseId == excludeExpenseId) {
        continue;
      }

      // 1. Exact binary SHA-256 hash match.
      if (normalizedHashes.isNotEmpty &&
          candidate.attachmentSha256Hashes.any(
            (h) => normalizedHashes.contains(h.trim().toLowerCase()),
          )) {
        matches.add(
          DuplicateMatch(
            existingExpenseId: candidate.expenseId,
            existingProjectId: candidate.projectId,
            existingProjectTitle: candidate.projectTitle,
            severity: DuplicateSeverity.exactFileHash,
            similarityScore: 1.0,
            reasonCode: 'duplicate_sha256',
          ),
        );
        continue;
      }

      // 2. Exact normalized invoice number match (disambiguated by invoiceCode if both present).
      if (incomingInvNorm != null) {
        final candInvNorm = normalizeInvoiceNumber(candidate.invoiceNumberNormalized);
        if (candInvNorm != null && candInvNorm == incomingInvNorm) {
          final candCodeNorm = normalizeInvoiceCode(candidate.invoiceCode);
          final invoiceCodeConflict =
              incomingCodeNorm != null && candCodeNorm != null && incomingCodeNorm != candCodeNorm;
          if (!invoiceCodeConflict) {
            matches.add(
              DuplicateMatch(
                existingExpenseId: candidate.expenseId,
                existingProjectId: candidate.projectId,
                existingProjectTitle: candidate.projectTitle,
                severity: DuplicateSeverity.exactInvoiceNumber,
                similarityScore: 1.0,
                reasonCode: 'duplicate_invoice_no',
              ),
            );
            continue;
          }
        }
      }

      // 3. Probable same expense (same day + same amountMinor + same currency + similar/blank merchant).
      if (candidate.incurredAtUtcMs == incurredAtUtcMs &&
          candidate.amountMinor == amountMinor &&
          candidate.currency.trim().toUpperCase() == incomingCurrency) {
        final candMerchantNorm = normalizeMerchant(candidate.merchantNormalized);
        final similarity = _merchantSimilarity(incomingMerchantNorm, candMerchantNorm);
        if (similarity >= probableMerchantThreshold) {
          matches.add(
            DuplicateMatch(
              existingExpenseId: candidate.expenseId,
              existingProjectId: candidate.projectId,
              existingProjectTitle: candidate.projectTitle,
              severity: DuplicateSeverity.probableSameExpense,
              similarityScore: similarity,
              reasonCode: 'duplicate_date_amount_merchant',
            ),
          );
        }
      }
    }

    matches.sort((a, b) {
      final sevCmp = _severityOrder(a.severity).compareTo(_severityOrder(b.severity));
      if (sevCmp != 0) {
        return sevCmp;
      }
      final scoreCmp = b.similarityScore.compareTo(a.similarityScore);
      if (scoreCmp != 0) {
        return scoreCmp;
      }
      return a.existingExpenseId.compareTo(b.existingExpenseId);
    });

    return List<DuplicateMatch>.unmodifiable(matches);
  }

  /// Instance convenience delegate for Riverpod consumers injecting `DuplicateDetector`.
  List<DuplicateMatch> check({
    required int incurredAtUtcMs,
    required int amountMinor,
    required String currency,
    required String merchant,
    String? invoiceCode,
    String? invoiceNumber,
    List<String> incomingSha256Hashes = const [],
    String? excludeExpenseId,
    required Iterable<DuplicateCandidate> candidates,
  }) {
    return DuplicateDetector.detect(
      incurredAtUtcMs: incurredAtUtcMs,
      amountMinor: amountMinor,
      currency: currency,
      merchant: merchant,
      invoiceCode: invoiceCode,
      invoiceNumber: invoiceNumber,
      incomingSha256Hashes: incomingSha256Hashes,
      excludeExpenseId: excludeExpenseId,
      candidates: candidates,
    );
  }

  static int _severityOrder(DuplicateSeverity severity) => switch (severity) {
    DuplicateSeverity.exactFileHash => 0,
    DuplicateSeverity.exactInvoiceNumber => 1,
    DuplicateSeverity.probableSameExpense => 2,
  };

  static double _merchantSimilarity(String a, String b) {
    if (a.isEmpty || b.isEmpty) {
      return 0.80;
    }
    if (a == b) {
      return 1.0;
    }
    if (a.contains(b) || b.contains(a)) {
      return 0.90;
    }

    final runesA = a.runes.toList(growable: false);
    final runesB = b.runes.toList(growable: false);
    final maxLen = math.max(runesA.length, runesB.length);
    if (maxLen == 0) {
      return 0.80;
    }
    final dist = _levenshteinDistance(runesA, runesB);
    return 1.0 - (dist / maxLen);
  }

  static int _levenshteinDistance(List<int> a, List<int> b) {
    final n = a.length;
    final m = b.length;
    if (n == 0) return m;
    if (m == 0) return n;

    var prev = List<int>.generate(m + 1, (j) => j);
    var curr = List<int>.filled(m + 1, 0);

    for (var i = 1; i <= n; i++) {
      curr[0] = i;
      final ai = a[i - 1];
      for (var j = 1; j <= m; j++) {
        final cost = ai == b[j - 1] ? 0 : 1;
        final deletion = prev[j] + 1;
        final insertion = curr[j - 1] + 1;
        final substitution = prev[j - 1] + cost;
        curr[j] = math.min(math.min(deletion, insertion), substitution);
      }
      final swap = prev;
      prev = curr;
      curr = swap;
    }
    return prev[m];
  }

  static String _toHalfWidthAscii(String input) {
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      if (rune == 0x3000) {
        buffer.write(' ');
      } else if (rune >= 0xFF01 && rune <= 0xFF5E) {
        buffer.writeCharCode(rune - 0xFEE0);
      } else {
        buffer.writeCharCode(rune);
      }
    }
    return buffer.toString();
  }
}
