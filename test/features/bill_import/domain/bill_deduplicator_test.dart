import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/features/bill_import/domain/bill_deduplicator.dart';
import 'package:coinpouch/features/bill_import/domain/bill_import_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const deduplicator = DefaultBillDeduplicator();
  final fixedCreatedAt = DateTime.utc(2026, 12, 28, 10, 0);

  ParsedBillRow makeRow({
    required String rowId,
    int sourceRowNumber = 1,
    BillSource billSource = BillSource.wechat,
    LedgerTransactionType type = LedgerTransactionType.expense,
    LedgerCategory? category,
    int amountMinor = 1800,
    String currency = 'CNY',
    PaymentAccount account = PaymentAccount.wechat,
    DateTime? occurredAtUtc,
    String merchant = '瑞幸咖啡',
    String notes = '',
    String rawPaymentMethod = '',
    String rawCategory = '',
    String rawStatus = '支付成功',
    String? externalTxId,
    String fingerprint = '',
    BillRowStatus status = BillRowStatus.ready,
    BillSkipReason? skipReason,
  }) {
    final resolvedCategory =
        category ??
        (type == LedgerTransactionType.expense
            ? LedgerCategory.food
            : LedgerCategory.otherIncome);
    return ParsedBillRow(
      rowId: rowId,
      sourceRowNumber: sourceRowNumber,
      billSource: billSource,
      type: type,
      category: resolvedCategory,
      amount: Money(amountMinor: amountMinor, currencyCode: currency),
      account: account,
      occurredAtUtc: occurredAtUtc ?? DateTime.utc(2026, 12, 10),
      merchant: merchant,
      notes: notes,
      rawPaymentMethod: rawPaymentMethod,
      rawCategory: rawCategory,
      rawStatus: rawStatus,
      externalTxId: externalTxId,
      fingerprint: fingerprint,
      status: status,
      skipReason: skipReason,
    );
  }

  LedgerTransaction makeExistingTx({
    required String id,
    LedgerTransactionType type = LedgerTransactionType.expense,
    LedgerCategory? category,
    int amountMinor = 3800,
    String currency = 'CNY',
    PaymentAccount account = PaymentAccount.wechat,
    DateTime? occurredAtUtc,
    String merchant = '瑞幸咖啡',
    String notes = '',
    LedgerImportSource? importSource = LedgerImportSource.wechat,
    String? externalTxId,
    String? importBatchId,
    String? importFingerprint,
  }) {
    final money = Money(amountMinor: amountMinor, currencyCode: currency);
    final resolvedCategory =
        category ??
        (type == LedgerTransactionType.expense
            ? LedgerCategory.food
            : LedgerCategory.otherIncome);
    return LedgerTransaction(
      id: id,
      type: type,
      category: resolvedCategory,
      amount: money,
      exchangeRate: ExchangeRate.identity(currency),
      convertedAmount: money,
      account: account,
      occurredAtUtc: occurredAtUtc ?? DateTime.utc(2026, 12, 10),
      merchant: merchant,
      notes: notes,
      importSource: importSource,
      externalTxId: externalTxId,
      importBatchId: importBatchId,
      importFingerprint: importFingerprint,
      createdAtUtc: fixedCreatedAt,
      updatedAtUtc: fixedCreatedAt,
    );
  }

  group('IMP-14: Tier 1 exact external transaction ID deduplication', () {
    test('flags rows whose (importSource, externalTxId) already exists in DB', () {
      final rows = [
        makeRow(
          rowId: 'row_0',
          billSource: BillSource.wechat,
          externalTxId: '4200002310202612100001',
        ),
        makeRow(
          rowId: 'row_1',
          billSource: BillSource.wechat,
          externalTxId: '4200002310202612100002',
        ),
      ];

      final result = deduplicator.deduplicate(
        incomingRows: rows,
        existingExternalTxIdsBySource: const {
          LedgerImportSource.wechat: {'4200002310202612100001'},
        },
      );

      expect(result, hasLength(2));
      expect(result[0].status, BillRowStatus.duplicate);
      expect(result[0].duplicateKind, BillDuplicateKind.exactExternalId);
      expect(result[0].defaultSelected, isFalse);

      expect(result[1].status, BillRowStatus.ready);
      expect(result[1].duplicateKind, isNull);
      expect(result[1].defaultSelected, isTrue);
    });

    test('flags within-batch duplicate externalTxId as inFileDuplicate', () {
      final rows = [
        makeRow(
          rowId: 'row_0',
          billSource: BillSource.alipay,
          account: PaymentAccount.alipay,
          externalTxId: '2026121022001488990001',
        ),
        makeRow(
          rowId: 'row_1',
          billSource: BillSource.alipay,
          account: PaymentAccount.alipay,
          externalTxId: ' 2026121022001488990001\t ',
        ),
      ];

      final result = deduplicator.deduplicate(incomingRows: rows);

      expect(result[0].status, BillRowStatus.ready);
      expect(result[0].defaultSelected, isTrue);

      expect(result[1].status, BillRowStatus.duplicate);
      expect(result[1].duplicateKind, BillDuplicateKind.inFileDuplicate);
      expect(result[1].defaultSelected, isFalse);
    });

    test('does not false-positive across different import sources with identical externalTxId', () {
      final rows = [
        makeRow(
          rowId: 'row_0',
          billSource: BillSource.alipay,
          account: PaymentAccount.alipay,
          externalTxId: 'SHARED-ORDER-99999',
        ),
      ];

      final result = deduplicator.deduplicate(
        incomingRows: rows,
        existingExternalTxIdsBySource: const {
          LedgerImportSource.wechat: {'SHARED-ORDER-99999'},
          LedgerImportSource.bank: {'SHARED-ORDER-99999'},
        },
      );

      expect(result.single.status, BillRowStatus.ready);
      expect(result.single.duplicateKind, isNull);
      expect(result.single.defaultSelected, isTrue);
    });

    test('preserves skipped rows and does not let skipped rows poison in-file ID tracking', () {
      final rows = [
        makeRow(
          rowId: 'row_0',
          externalTxId: 'TX-REFUND-01',
          status: BillRowStatus.skipped,
          skipReason: BillSkipReason.refundRow,
        ),
        makeRow(
          rowId: 'row_1',
          externalTxId: 'TX-REFUND-01',
          status: BillRowStatus.ready,
        ),
      ];

      final result = deduplicator.deduplicate(incomingRows: rows);

      expect(result[0].status, BillRowStatus.skipped);
      expect(result[0].skipReason, BillSkipReason.refundRow);
      expect(result[0].duplicateKind, isNull);

      expect(result[1].status, BillRowStatus.ready);
      expect(result[1].duplicateKind, isNull);
    });
  });

  group('IMP-15: Tier 2 canonical same-day ordinal SHA-256 fingerprint deduplication', () {
    test('computeImportFingerprint returns deterministic 64-char lowercase SHA-256 hex', () {
      final fp0 = DefaultBillDeduplicator.computeImportFingerprint(
        source: LedgerImportSource.bank,
        occurredAtUtc: DateTime.utc(2026, 12, 10, 14, 30),
        type: LedgerTransactionType.expense,
        currencyCode: 'cny',
        amountMinor: 1800,
        merchant: '瑞幸咖啡（国贸店）',
        sameDayOrdinal: 0,
      );
      final fp0Again = DefaultBillDeduplicator.computeImportFingerprint(
        source: LedgerImportSource.bank,
        occurredAtUtc: DateTime.utc(2026, 12, 10, 0, 0),
        type: LedgerTransactionType.expense,
        currencyCode: 'CNY',
        amountMinor: 1800,
        merchant: '瑞幸咖啡(国贸店)',
        sameDayOrdinal: 0,
      );
      final fp1 = DefaultBillDeduplicator.computeImportFingerprint(
        source: LedgerImportSource.bank,
        occurredAtUtc: DateTime.utc(2026, 12, 10),
        type: LedgerTransactionType.expense,
        currencyCode: 'CNY',
        amountMinor: 1800,
        merchant: '瑞幸咖啡(国贸店)',
        sameDayOrdinal: 1,
      );

      expect(fp0, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(fp0, equals(fp0Again));
      expect(fp1, isNot(equals(fp0)));
    });

    test('keeps BOTH identical ¥18 coffees on the same day with ordinal 0 and 1 on first import, and flags BOTH on re-import', () {
      final firstImportRows = [
        makeRow(
          rowId: 'row_0',
          sourceRowNumber: 2,
          billSource: BillSource.cmb,
          account: PaymentAccount.bankCard,
          amountMinor: 1800,
          occurredAtUtc: DateTime.utc(2026, 12, 10),
          merchant: '瑞幸咖啡',
          externalTxId: null,
        ),
        makeRow(
          rowId: 'row_1',
          sourceRowNumber: 3,
          billSource: BillSource.cmb,
          account: PaymentAccount.bankCard,
          amountMinor: 1800,
          occurredAtUtc: DateTime.utc(2026, 12, 10),
          merchant: '瑞幸咖啡',
          externalTxId: null,
        ),
      ];

      final firstPass = deduplicator.deduplicate(incomingRows: firstImportRows);

      expect(firstPass[0].status, BillRowStatus.ready);
      expect(firstPass[0].defaultSelected, isTrue);
      expect(firstPass[1].status, BillRowStatus.ready);
      expect(firstPass[1].defaultSelected, isTrue);
      expect(firstPass[0].fingerprint, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(firstPass[1].fingerprint, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(firstPass[0].fingerprint, isNot(equals(firstPass[1].fingerprint)));

      // Re-importing the exact same file flags both rows via existingFingerprints.
      final persistedFingerprints = firstPass.map((r) => r.fingerprint).toSet();
      final secondPass = deduplicator.deduplicate(
        incomingRows: firstImportRows,
        existingFingerprints: persistedFingerprints,
      );

      expect(secondPass[0].status, BillRowStatus.duplicate);
      expect(secondPass[0].duplicateKind, BillDuplicateKind.exactFingerprint);
      expect(secondPass[0].defaultSelected, isFalse);

      expect(secondPass[1].status, BillRowStatus.duplicate);
      expect(secondPass[1].duplicateKind, BillDuplicateKind.exactFingerprint);
      expect(secondPass[1].defaultSelected, isFalse);
    });

    test('allows a 3rd identical coffee on the same day when 2 are already imported', () {
      final twoCoffees = [
        makeRow(
          rowId: 'row_0',
          billSource: BillSource.icbc,
          account: PaymentAccount.bankCard,
          amountMinor: 1800,
          merchant: '瑞幸咖啡',
        ),
        makeRow(
          rowId: 'row_1',
          billSource: BillSource.icbc,
          account: PaymentAccount.bankCard,
          amountMinor: 1800,
          merchant: '瑞幸咖啡',
        ),
      ];
      final existingFps = DefaultBillDeduplicator.assignFingerprints(
        twoCoffees,
      ).map((r) => r.fingerprint).toSet();

      final threeCoffees = [
        ...twoCoffees,
        makeRow(
          rowId: 'row_2',
          billSource: BillSource.icbc,
          account: PaymentAccount.bankCard,
          amountMinor: 1800,
          merchant: '瑞幸咖啡',
        ),
      ];

      final result = deduplicator.deduplicate(
        incomingRows: threeCoffees,
        existingFingerprints: existingFps,
      );

      expect(result[0].status, BillRowStatus.duplicate);
      expect(result[0].duplicateKind, BillDuplicateKind.exactFingerprint);
      expect(result[1].status, BillRowStatus.duplicate);
      expect(result[1].duplicateKind, BillDuplicateKind.exactFingerprint);
      expect(result[2].status, BillRowStatus.ready);
      expect(result[2].defaultSelected, isTrue);
    });

    test('skipped rows do not shift ordinals of active rows on re-import', () {
      final baseline = [
        makeRow(
          rowId: 'row_0',
          billSource: BillSource.cmb,
          account: PaymentAccount.bankCard,
          amountMinor: 1500,
          merchant: '星巴克',
        ),
      ];
      final baselineFp = DefaultBillDeduplicator.assignFingerprints(
        baseline,
      ).single.fingerprint;

      final withLeadingSkipped = [
        makeRow(
          rowId: 'row_skip',
          billSource: BillSource.cmb,
          account: PaymentAccount.bankCard,
          amountMinor: 1500,
          merchant: '星巴克',
          status: BillRowStatus.skipped,
          skipReason: BillSkipReason.refundedOrClosed,
        ),
        makeRow(
          rowId: 'row_active',
          billSource: BillSource.cmb,
          account: PaymentAccount.bankCard,
          amountMinor: 1500,
          merchant: '星巴克',
        ),
      ];

      final result = deduplicator.deduplicate(
        incomingRows: withLeadingSkipped,
        existingFingerprints: {baselineFp},
      );

      expect(result[0].status, BillRowStatus.skipped);
      expect(result[1].status, BillRowStatus.duplicate);
      expect(result[1].duplicateKind, BillDuplicateKind.exactFingerprint);
      expect(result[0].fingerprint, isNot(equals(result[1].fingerprint)));
    });
  });

  group('IMP-16: Tier 3 cross-source (T±1d) & manual-entry probable deduplication', () {
    test('flags CMB bank row matching existing WeChat expense on same day (T+0) and T+1', () {
      final existingWechat = makeExistingTx(
        id: 'tx-wx-1',
        importSource: LedgerImportSource.wechat,
        account: PaymentAccount.wechat,
        amountMinor: 3800,
        occurredAtUtc: DateTime.utc(2026, 12, 10),
        merchant: '瑞幸咖啡',
      );

      final bankSameDay = deduplicator.deduplicate(
        incomingRows: [
          makeRow(
            rowId: 'bank_t0',
            billSource: BillSource.cmb,
            account: PaymentAccount.bankCard,
            amountMinor: 3800,
            occurredAtUtc: DateTime.utc(2026, 12, 10),
            merchant: '财付通-瑞幸咖啡',
          ),
        ],
        existingTransactionsInWindow: [existingWechat],
      );

      expect(bankSameDay.single.status, BillRowStatus.duplicate);
      expect(bankSameDay.single.duplicateKind, BillDuplicateKind.probableCrossSource);
      expect(bankSameDay.single.duplicateMatchedTxId, 'tx-wx-1');
      expect(bankSameDay.single.defaultSelected, isFalse);

      final bankNextDay = deduplicator.deduplicate(
        incomingRows: [
          makeRow(
            rowId: 'bank_t1',
            billSource: BillSource.cmb,
            account: PaymentAccount.creditCard,
            amountMinor: 3800,
            occurredAtUtc: DateTime.utc(2026, 12, 11),
            merchant: '微信支付-瑞幸咖啡',
          ),
        ],
        existingTransactionsInWindow: [existingWechat],
      );

      expect(bankNextDay.single.status, BillRowStatus.duplicate);
      expect(bankNextDay.single.duplicateKind, BillDuplicateKind.probableCrossSource);
      expect(bankNextDay.single.duplicateMatchedTxId, 'tx-wx-1');
      expect(bankNextDay.single.defaultSelected, isFalse);
    });

    test('flags bank row with Alipay or NetsUnion clearing keywords against existing Alipay expense', () {
      final existingAlipay = makeExistingTx(
        id: 'tx-ali-1',
        importSource: LedgerImportSource.alipay,
        account: PaymentAccount.alipay,
        amountMinor: 6450,
        occurredAtUtc: DateTime.utc(2026, 12, 10),
        merchant: '盒马鲜生',
      );

      final alipayKeywordResult = deduplicator.deduplicate(
        incomingRows: [
          makeRow(
            rowId: 'bank_ali',
            billSource: BillSource.icbc,
            account: PaymentAccount.bankCard,
            amountMinor: 6450,
            occurredAtUtc: DateTime.utc(2026, 12, 11),
            merchant: '支付宝-盒马鲜生',
          ),
        ],
        existingTransactionsInWindow: [existingAlipay],
      );

      expect(alipayKeywordResult.single.status, BillRowStatus.duplicate);
      expect(alipayKeywordResult.single.duplicateKind, BillDuplicateKind.probableCrossSource);
      expect(alipayKeywordResult.single.duplicateMatchedTxId, 'tx-ali-1');

      final netsUnionResult = deduplicator.deduplicate(
        incomingRows: [
          makeRow(
            rowId: 'bank_nucc',
            billSource: BillSource.ccb,
            account: PaymentAccount.bankCard,
            amountMinor: 6450,
            occurredAtUtc: DateTime.utc(2026, 12, 10),
            merchant: '网联消费',
            notes: '线上支付',
          ),
        ],
        existingTransactionsInWindow: [existingAlipay],
      );

      expect(netsUnionResult.single.status, BillRowStatus.duplicate);
      expect(netsUnionResult.single.duplicateKind, BillDuplicateKind.probableCrossSource);
      expect(netsUnionResult.single.duplicateMatchedTxId, 'tx-ali-1');
    });

    test('symmetrically flags incoming WeChat/Alipay bank-card row against existing Bank expense within T±1d', () {
      final existingBank = makeExistingTx(
        id: 'tx-bank-1',
        importSource: LedgerImportSource.bank,
        account: PaymentAccount.creditCard,
        amountMinor: 3800,
        occurredAtUtc: DateTime.utc(2026, 12, 11),
        merchant: '财付通-瑞幸咖啡',
      );

      final result = deduplicator.deduplicate(
        incomingRows: [
          makeRow(
            rowId: 'wx_0',
            billSource: BillSource.wechat,
            account: PaymentAccount.wechat,
            amountMinor: 3800,
            occurredAtUtc: DateTime.utc(2026, 12, 10),
            merchant: '瑞幸咖啡',
            rawPaymentMethod: '招商银行信用卡(5678)',
          ),
        ],
        existingTransactionsInWindow: [existingBank],
      );

      expect(result.single.status, BillRowStatus.duplicate);
      expect(result.single.duplicateKind, BillDuplicateKind.probableCrossSource);
      expect(result.single.duplicateMatchedTxId, 'tx-bank-1');
      expect(result.single.defaultSelected, isFalse);
    });

    test('does not false-positive when WeChat payment used wallet balance only (零钱)', () {
      final existingBank = makeExistingTx(
        id: 'tx-bank-2',
        importSource: LedgerImportSource.bank,
        account: PaymentAccount.bankCard,
        amountMinor: 3800,
        occurredAtUtc: DateTime.utc(2026, 12, 10),
        merchant: '财付通-瑞幸咖啡',
      );

      final result = deduplicator.deduplicate(
        incomingRows: [
          makeRow(
            rowId: 'wx_wallet',
            billSource: BillSource.wechat,
            account: PaymentAccount.wechat,
            amountMinor: 3800,
            occurredAtUtc: DateTime.utc(2026, 12, 10),
            merchant: '瑞幸咖啡',
            rawPaymentMethod: '零钱',
          ),
        ],
        existingTransactionsInWindow: [existingBank],
      );

      expect(result.single.status, BillRowStatus.ready);
      expect(result.single.duplicateKind, isNull);
    });

    test('does not false-positive cross-source when date diff >= 2 days, amount differs, or currency differs', () {
      final existingWechat = makeExistingTx(
        id: 'tx-wx-1',
        importSource: LedgerImportSource.wechat,
        account: PaymentAccount.wechat,
        amountMinor: 3800,
        occurredAtUtc: DateTime.utc(2026, 12, 10),
        merchant: '瑞幸咖啡',
      );

      final result = deduplicator.deduplicate(
        incomingRows: [
          makeRow(
            rowId: 'diff_2_days',
            billSource: BillSource.cmb,
            account: PaymentAccount.bankCard,
            amountMinor: 3800,
            occurredAtUtc: DateTime.utc(2026, 12, 12),
            merchant: '财付通-瑞幸咖啡',
          ),
          makeRow(
            rowId: 'diff_amount',
            billSource: BillSource.cmb,
            account: PaymentAccount.bankCard,
            amountMinor: 3900,
            occurredAtUtc: DateTime.utc(2026, 12, 10),
            merchant: '财付通-瑞幸咖啡',
          ),
          makeRow(
            rowId: 'diff_currency',
            billSource: BillSource.cmb,
            account: PaymentAccount.bankCard,
            amountMinor: 3800,
            currency: 'USD',
            occurredAtUtc: DateTime.utc(2026, 12, 10),
            merchant: 'Tenpay Coffee',
          ),
        ],
        existingTransactionsInWindow: [existingWechat],
      );

      for (final row in result) {
        expect(row.status, BillRowStatus.ready, reason: row.rowId);
        expect(row.duplicateKind, isNull, reason: row.rowId);
      }
    });

    test('consumes each existing DB transaction at most once in cross-source matching', () {
      final existingWechat = makeExistingTx(
        id: 'tx-wx-single',
        importSource: LedgerImportSource.wechat,
        account: PaymentAccount.wechat,
        amountMinor: 3800,
        occurredAtUtc: DateTime.utc(2026, 12, 10),
        merchant: '瑞幸咖啡',
      );

      final result = deduplicator.deduplicate(
        incomingRows: [
          makeRow(
            rowId: 'bank_0',
            billSource: BillSource.cmb,
            account: PaymentAccount.bankCard,
            amountMinor: 3800,
            occurredAtUtc: DateTime.utc(2026, 12, 10),
            merchant: '财付通-瑞幸咖啡',
          ),
          makeRow(
            rowId: 'bank_1',
            billSource: BillSource.cmb,
            account: PaymentAccount.bankCard,
            amountMinor: 3800,
            occurredAtUtc: DateTime.utc(2026, 12, 10),
            merchant: '财付通-瑞幸咖啡',
          ),
        ],
        existingTransactionsInWindow: [existingWechat],
      );

      expect(result[0].status, BillRowStatus.duplicate);
      expect(result[0].duplicateKind, BillDuplicateKind.probableCrossSource);
      expect(result[1].status, BillRowStatus.ready);
      expect(result[1].duplicateKind, isNull);
    });

    test('flags probableManualMatch on same day + exact amount + similar or blank merchant against manual ledger entry', () {
      final existingManualNamed = makeExistingTx(
        id: 'tx-manual-1',
        importSource: LedgerImportSource.manual,
        account: PaymentAccount.wechat,
        amountMinor: 4200,
        occurredAtUtc: DateTime.utc(2026, 12, 15),
        merchant: '海底捞火锅',
      );
      final existingManualBlank = makeExistingTx(
        id: 'tx-manual-2',
        importSource: LedgerImportSource.manual,
        account: PaymentAccount.cash,
        amountMinor: 1200,
        occurredAtUtc: DateTime.utc(2026, 12, 15),
        merchant: '',
      );

      final result = deduplicator.deduplicate(
        incomingRows: [
          // Similar merchant, same day -> probableManualMatch
          makeRow(
            rowId: 'match_named',
            billSource: BillSource.wechat,
            amountMinor: 4200,
            occurredAtUtc: DateTime.utc(2026, 12, 15),
            merchant: '海底捞火锅有限公司',
          ),
          // Blank manual merchant, same day -> probableManualMatch
          makeRow(
            rowId: 'match_blank',
            billSource: BillSource.alipay,
            account: PaymentAccount.alipay,
            amountMinor: 1200,
            occurredAtUtc: DateTime.utc(2026, 12, 15),
            merchant: '便利蜂',
          ),
          // Unrelated merchant on same day -> ready
          makeRow(
            rowId: 'no_match_merchant',
            billSource: BillSource.wechat,
            amountMinor: 4200,
            occurredAtUtc: DateTime.utc(2026, 12, 15),
            merchant: '麦当劳',
          ),
          // Manual match requires exact same day (T+1 should NOT match manual)
          makeRow(
            rowId: 'no_match_next_day',
            billSource: BillSource.wechat,
            amountMinor: 4200,
            occurredAtUtc: DateTime.utc(2026, 12, 16),
            merchant: '海底捞火锅',
          ),
        ],
        existingTransactionsInWindow: [
          existingManualNamed,
          existingManualBlank,
        ],
      );

      expect(result[0].status, BillRowStatus.duplicate);
      expect(result[0].duplicateKind, BillDuplicateKind.probableManualMatch);
      expect(result[0].duplicateMatchedTxId, 'tx-manual-1');
      expect(result[0].defaultSelected, isFalse);

      expect(result[1].status, BillRowStatus.duplicate);
      expect(result[1].duplicateKind, BillDuplicateKind.probableManualMatch);
      expect(result[1].duplicateMatchedTxId, 'tx-manual-2');
      expect(result[1].defaultSelected, isFalse);

      expect(result[2].status, BillRowStatus.ready);
      expect(result[3].status, BillRowStatus.ready);
    });

    test('ranks same-day and matching-merchant cross-source candidates ahead of T+1 or unrelated merchants', () {
      final existingSameDayOther = makeExistingTx(
        id: 'tx-wx-other',
        importSource: LedgerImportSource.wechat,
        account: PaymentAccount.wechat,
        amountMinor: 3800,
        occurredAtUtc: DateTime.utc(2026, 12, 10),
        merchant: '星巴克',
      );
      final existingSameDayExact = makeExistingTx(
        id: 'tx-wx-luckin',
        importSource: LedgerImportSource.wechat,
        account: PaymentAccount.wechat,
        amountMinor: 3800,
        occurredAtUtc: DateTime.utc(2026, 12, 10),
        merchant: '瑞幸咖啡',
      );
      final existingPrevDayExact = makeExistingTx(
        id: 'tx-wx-prev',
        importSource: LedgerImportSource.wechat,
        account: PaymentAccount.wechat,
        amountMinor: 3800,
        occurredAtUtc: DateTime.utc(2026, 12, 9),
        merchant: '瑞幸咖啡',
      );

      final result = deduplicator.deduplicate(
        incomingRows: [
          makeRow(
            rowId: 'bank_luckin',
            billSource: BillSource.cmb,
            account: PaymentAccount.bankCard,
            amountMinor: 3800,
            occurredAtUtc: DateTime.utc(2026, 12, 10),
            merchant: '财付通-瑞幸咖啡',
          ),
        ],
        existingTransactionsInWindow: [
          existingPrevDayExact,
          existingSameDayOther,
          existingSameDayExact,
        ],
      );

      expect(result.single.status, BillRowStatus.duplicate);
      expect(result.single.duplicateKind, BillDuplicateKind.probableCrossSource);
      expect(result.single.duplicateMatchedTxId, 'tx-wx-luckin');
    });
  });
}
