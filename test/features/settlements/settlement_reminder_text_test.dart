import 'package:coinpouch/core/domain/enums.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/features/settlements/domain/settlement_reminder_text.dart';
import 'package:coinpouch/features/settlements/settlement_models.dart';
import 'package:flutter_test/flutter_test.dart';

SettlementRecord _record({
  SettlementKind kind = SettlementKind.lend,
  String title = '聚餐垫付',
  String counterparty = '张三',
  int amountMinor = 12850,
  int settledMinor = 0,
  String currency = 'CNY',
  DateTime? occurredAtUtc,
  DateTime? dueAtUtc,
}) {
  final occurred = occurredAtUtc ?? DateTime.utc(2026, 4, 5);
  return SettlementRecord(
    id: 's1',
    kind: kind,
    status: SettlementStatus.open,
    title: title,
    counterparty: counterparty,
    amount: Money(amountMinor: amountMinor, currencyCode: currency),
    settledAmount: Money(amountMinor: settledMinor, currencyCode: currency),
    occurredAtUtc: occurred,
    dueAtUtc: dueAtUtc,
    createdAtUtc: occurred,
    updatedAtUtc: occurred,
  );
}

void main() {
  group('generateSettlementReminderText', () {
    test('generates all 3 tones in Chinese with exact integer Money formatting', () {
      final record = _record(
        amountMinor: 25000,
        settledMinor: 10050, // remaining = 14950 -> ¥149.50
        dueAtUtc: DateTime.utc(2026, 4, 15),
      );

      final gentle = generateSettlementReminderText(
        record: record,
        tone: SettlementReminderTone.gentle,
        isChinese: true,
      );
      expect(gentle, contains('张三你好'));
      expect(gentle, contains('2026-04-05'));
      expect(gentle, contains('聚餐垫付'));
      expect(gentle, contains('¥149.50'));
      expect(gentle, contains('2026-04-15'));

      final direct = generateSettlementReminderText(
        record: record,
        tone: SettlementReminderTone.direct,
        isChinese: true,
      );
      expect(direct, contains('张三你好'));
      expect(direct, contains('¥149.50'));
      expect(direct, contains('2026-04-05'));
      expect(direct, contains('2026-04-15'));
      expect(direct, isNot(equals(gentle)));

      final reimburse = generateSettlementReminderText(
        record: record.copyWith(
          kind: SettlementKind.reimburse,
          title: '北京出差机票',
          counterparty: '财务部',
        ),
        tone: SettlementReminderTone.reimbursementFollowUp,
        isChinese: true,
      );
      expect(reimburse, contains('财务部您好'));
      expect(reimburse, contains('北京出差机票'));
      expect(reimburse, contains('¥149.50'));
      expect(reimburse, contains('报销'));
    });

    test('generates all 3 tones in English with exact integer Money formatting', () {
      final record = _record(
        title: 'Team Lunch',
        counterparty: 'Alex',
        amountMinor: 5000,
        settledMinor: 1250, // remaining = $37.50
        currency: 'USD',
        occurredAtUtc: DateTime.utc(2026, 4, 2),
        dueAtUtc: DateTime.utc(2026, 4, 12),
      );

      final gentle = generateSettlementReminderText(
        record: record,
        tone: SettlementReminderTone.gentle,
        isChinese: false,
      );
      expect(gentle, contains('Hi Alex'));
      expect(gentle, contains('Team Lunch'));
      expect(gentle, contains('2026-04-02'));
      expect(gentle, contains(r'$37.50'));
      expect(gentle, contains('2026-04-12'));

      final direct = generateSettlementReminderText(
        record: record,
        tone: SettlementReminderTone.direct,
        isChinese: false,
      );
      expect(direct, contains('Hi Alex'));
      expect(direct, contains(r'$37.50'));
      expect(direct, contains('2026-04-12'));
      expect(direct, isNot(equals(gentle)));

      final reimburse = generateSettlementReminderText(
        record: record.copyWith(kind: SettlementKind.reimburse),
        tone: SettlementReminderTone.reimbursementFollowUp,
        isChinese: false,
      );
      expect(reimburse, contains('Hi Alex'));
      expect(reimburse, contains('reimbursement'));
      expect(reimburse, contains(r'$37.50'));
    });

    test('handles blank counterparty fallback and omitted due date cleanly', () {
      final blankZh = _record(
        counterparty: '   ',
        title: '打车费',
        amountMinor: 3600,
        dueAtUtc: null,
      );

      final zhGentle = generateSettlementReminderText(
        record: blankZh,
        tone: SettlementReminderTone.gentle,
        isChinese: true,
      );
      expect(zhGentle, startsWith('你好，'));
      expect(zhGentle, contains('¥36.00'));
      expect(zhGentle, isNot(contains('约定到期日')));

      final zhReimburse = generateSettlementReminderText(
        record: blankZh,
        tone: SettlementReminderTone.reimbursementFollowUp,
        isChinese: true,
      );
      expect(zhReimburse, startsWith('您好，'));

      final enGentle = generateSettlementReminderText(
        record: blankZh.copyWith(
          title: 'Taxi',
          amount: Money(amountMinor: 3600, currencyCode: 'USD'),
          settledAmount: Money.zero('USD'),
        ),
        tone: SettlementReminderTone.gentle,
        isChinese: false,
      );
      expect(enGentle, startsWith('Hi there,'));
      expect(enGentle, isNot(contains('due')));

      final enReimburse = generateSettlementReminderText(
        record: blankZh.copyWith(
          title: 'Flight',
          amount: Money(amountMinor: 3600, currencyCode: 'USD'),
          settledAmount: Money.zero('USD'),
        ),
        tone: SettlementReminderTone.reimbursementFollowUp,
        isChinese: false,
      );
      expect(enReimburse, startsWith('Hi Finance team,'));
    });

    test('includes overdue days when todayUtc is after dueAtUtc', () {
      final record = _record(
        dueAtUtc: DateTime.utc(2026, 4, 10),
      );

      final zhOverdue = generateSettlementReminderText(
        record: record,
        tone: SettlementReminderTone.direct,
        isChinese: true,
        todayUtc: DateTime.utc(2026, 4, 15),
      );
      expect(zhOverdue, contains('已逾期 5 天'));

      final enOverdue = generateSettlementReminderText(
        record: record.copyWith(title: 'Hotel', counterparty: 'Sam'),
        tone: SettlementReminderTone.direct,
        isChinese: false,
        todayUtc: DateTime.utc(2026, 4, 15),
      );
      expect(enOverdue, contains('overdue by 5d'));
    });
  });
}
