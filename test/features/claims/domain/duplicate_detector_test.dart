import 'package:coinpouch/features/claims/domain/duplicate_detector.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final dayMs = DateTime.utc(2026, 12, 24).millisecondsSinceEpoch;
  final otherDayMs = DateTime.utc(2026, 12, 20).millisecondsSinceEpoch;
  const sampleSha256 = 'a1b2c3d4e5f60718293a4b5c6d7e8f90a1b2c3d4e5f60718293a4b5c6d7e8f90';

  group('DuplicateDetector normalization', () {
    test('normalizeInvoiceNumber strips spaces/hyphens, uppercases, and rejects < 4 chars', () {
      expect(
        DuplicateDetector.normalizeInvoiceNumber(' 2631-2000 0001-8821 9402 '),
        equals('26312000000188219402'),
      );
      expect(
        DuplicateDetector.normalizeInvoiceNumber('bbc-2026-99412'),
        equals('BBC202699412'),
      );
      expect(DuplicateDetector.normalizeInvoiceNumber('123'), isNull);
      expect(DuplicateDetector.normalizeInvoiceNumber('  '), isNull);
      expect(DuplicateDetector.normalizeInvoiceNumber(null), isNull);
    });

    test('normalizeMerchant strips corporate suffixes, punctuation, and whitespace', () {
      expect(
        DuplicateDetector.normalizeMerchant('滴滴出行科技有限公司'),
        equals('滴滴出行科技'),
      );
      expect(
        DuplicateDetector.normalizeMerchant('上海星辰有限责任公司'),
        equals('上海星辰'),
      );
      expect(
        DuplicateDetector.normalizeMerchant('HOTEL ADLON BERLIN GMBH'),
        equals('hoteladlonberlin'),
      );
      expect(
        DuplicateDetector.normalizeMerchant('Blue Bottle Coffee, Inc.'),
        equals('bluebottlecoffee'),
      );
      expect(
        DuplicateDetector.normalizeMerchant('Acme Trading Co., Ltd.'),
        equals('acmetrading'),
      );
    });
  });

  group('DuplicateDetector.detect (DUP-01..DUP-06)', () {
    test('DUP-01: detects exact SHA-256 attachment hash match as exactFileHash', () {
      final matches = DuplicateDetector.detect(
        incurredAtUtcMs: dayMs,
        amountMinor: 92000,
        currency: 'CNY',
        merchant: '全季酒店',
        incomingSha256Hashes: const [sampleSha256],
        candidates: [
          DuplicateCandidate(
            expenseId: 'exp-1',
            projectId: 'proj-1',
            projectTitle: '上海差旅',
            incurredAtUtcMs: otherDayMs,
            amountMinor: 10000,
            currency: 'CNY',
            merchantNormalized: '其他商户',
            attachmentSha256Hashes: const [sampleSha256],
          ),
        ],
      );

      expect(matches, hasLength(1));
      expect(matches.single.existingExpenseId, equals('exp-1'));
      expect(matches.single.severity, equals(DuplicateSeverity.exactFileHash));
      expect(matches.single.similarityScore, equals(1.0));
      expect(matches.single.reasonCode, equals('duplicate_sha256'));
    });

    test('DUP-02: detects identical 20-digit invoice number despite spaces and hyphens', () {
      final matches = DuplicateDetector.detect(
        incurredAtUtcMs: dayMs,
        amountMinor: 92000,
        currency: 'CNY',
        merchant: '上海全季虹桥酒店',
        invoiceNumber: '2631 2000-0001-8821-9402',
        candidates: [
          DuplicateCandidate(
            expenseId: 'exp-2',
            projectId: 'proj-1',
            projectTitle: '上海差旅',
            incurredAtUtcMs: otherDayMs,
            amountMinor: 92000,
            currency: 'CNY',
            merchantNormalized: '上海全季虹桥酒店',
            invoiceNumberNormalized: '26312000000188219402',
          ),
        ],
      );

      expect(matches, hasLength(1));
      expect(matches.single.severity, equals(DuplicateSeverity.exactInvoiceNumber));
      expect(matches.single.similarityScore, equals(1.0));
      expect(matches.single.reasonCode, equals('duplicate_invoice_no'));
    });

    test('DUP-03: does NOT flag exactInvoiceNumber for same 8-digit legacy invoice number with different invoiceCode', () {
      final matches = DuplicateDetector.detect(
        incurredAtUtcMs: dayMs,
        amountMinor: 41200,
        currency: 'CNY',
        merchant: '外滩味觉餐饮',
        invoiceCode: '031002300211',
        invoiceNumber: '88219405',
        candidates: [
          DuplicateCandidate(
            expenseId: 'exp-3',
            projectId: 'proj-2',
            projectTitle: '北京差旅',
            incurredAtUtcMs: otherDayMs,
            amountMinor: 50000,
            currency: 'CNY',
            merchantNormalized: '其他餐厅',
            invoiceCode: '011002300999',
            invoiceNumberNormalized: '88219405',
          ),
        ],
      );

      expect(
        matches.where((m) => m.severity == DuplicateSeverity.exactInvoiceNumber),
        isEmpty,
      );
      expect(matches, isEmpty);
    });

    test('DUP-03b: DOES flag exactInvoiceNumber when 8-digit legacy invoice number AND invoiceCode both match', () {
      final matches = DuplicateDetector.detect(
        incurredAtUtcMs: dayMs,
        amountMinor: 41200,
        currency: 'CNY',
        merchant: '外滩味觉餐饮',
        invoiceCode: '031002300211',
        invoiceNumber: '88219405',
        candidates: [
          DuplicateCandidate(
            expenseId: 'exp-3b',
            projectId: 'proj-2',
            projectTitle: '北京差旅',
            incurredAtUtcMs: otherDayMs,
            amountMinor: 41200,
            currency: 'CNY',
            merchantNormalized: '外滩味觉餐饮',
            invoiceCode: '031002300211',
            invoiceNumberNormalized: '88219405',
          ),
        ],
      );

      expect(matches, hasLength(1));
      expect(matches.single.severity, equals(DuplicateSeverity.exactInvoiceNumber));
    });

    test('DUP-04: detects probableSameExpense for same day, amount, currency and full-vs-short merchant name', () {
      final matches = DuplicateDetector.detect(
        incurredAtUtcMs: dayMs,
        amountMinor: 12680,
        currency: 'CNY',
        merchant: '滴滴出行科技有限公司',
        candidates: [
          DuplicateCandidate(
            expenseId: 'exp-4',
            projectId: 'proj-1',
            projectTitle: '上海差旅',
            incurredAtUtcMs: dayMs,
            amountMinor: 12680,
            currency: 'CNY',
            merchantNormalized: DuplicateDetector.normalizeMerchant('滴滴出行'),
          ),
        ],
      );

      expect(matches, hasLength(1));
      expect(matches.single.severity, equals(DuplicateSeverity.probableSameExpense));
      expect(
        matches.single.similarityScore,
        greaterThanOrEqualTo(DuplicateDetector.probableMerchantThreshold),
      );
      expect(matches.single.reasonCode, equals('duplicate_date_amount_merchant'));
    });

    test('DUP-05: returns empty list when same day and same amountMinor differ in currency (CNY vs USD)', () {
      final matches = DuplicateDetector.detect(
        incurredAtUtcMs: dayMs,
        amountMinor: 10000,
        currency: 'CNY',
        merchant: 'Starbucks',
        candidates: [
          DuplicateCandidate(
            expenseId: 'exp-5',
            projectId: 'proj-1',
            projectTitle: '海外差旅',
            incurredAtUtcMs: dayMs,
            amountMinor: 10000,
            currency: 'USD',
            merchantNormalized: DuplicateDetector.normalizeMerchant('Starbucks'),
          ),
        ],
      );

      expect(matches, isEmpty);
    });

    test('DUP-06: excludes self via excludeExpenseId during expense edit', () {
      final matches = DuplicateDetector.detect(
        incurredAtUtcMs: dayMs,
        amountMinor: 92000,
        currency: 'CNY',
        merchant: '全季酒店',
        invoiceNumber: '26312000000188219402',
        incomingSha256Hashes: const [sampleSha256],
        excludeExpenseId: 'exp-self',
        candidates: [
          DuplicateCandidate(
            expenseId: 'exp-self',
            projectId: 'proj-1',
            projectTitle: '上海差旅',
            incurredAtUtcMs: dayMs,
            amountMinor: 92000,
            currency: 'CNY',
            merchantNormalized: '全季酒店',
            invoiceNumberNormalized: '26312000000188219402',
            attachmentSha256Hashes: const [sampleSha256],
          ),
        ],
      );

      expect(matches, isEmpty);
    });

    test('sorts matches by severity descending (exactFileHash > exactInvoiceNumber > probableSameExpense)', () {
      final matches = DuplicateDetector.detect(
        incurredAtUtcMs: dayMs,
        amountMinor: 5000,
        currency: 'CNY',
        merchant: '星巴克咖啡',
        invoiceNumber: '26312000000188219999',
        incomingSha256Hashes: const [sampleSha256],
        candidates: [
          DuplicateCandidate(
            expenseId: 'exp-prob',
            projectId: 'proj-1',
            projectTitle: 'P1',
            incurredAtUtcMs: dayMs,
            amountMinor: 5000,
            currency: 'CNY',
            merchantNormalized: '星巴克',
          ),
          DuplicateCandidate(
            expenseId: 'exp-inv',
            projectId: 'proj-1',
            projectTitle: 'P1',
            incurredAtUtcMs: otherDayMs,
            amountMinor: 9999,
            currency: 'CNY',
            merchantNormalized: '其他',
            invoiceNumberNormalized: '26312000000188219999',
          ),
          DuplicateCandidate(
            expenseId: 'exp-hash',
            projectId: 'proj-1',
            projectTitle: 'P1',
            incurredAtUtcMs: otherDayMs,
            amountMinor: 1111,
            currency: 'CNY',
            merchantNormalized: '其他',
            attachmentSha256Hashes: const [sampleSha256],
          ),
        ],
      );

      expect(
        matches.map((m) => m.severity).toList(),
        equals([
          DuplicateSeverity.exactFileHash,
          DuplicateSeverity.exactInvoiceNumber,
          DuplicateSeverity.probableSameExpense,
        ]),
      );
    });
  });
}
