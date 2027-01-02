/// Pure-Dart local reminder text generator for Balances / Settlements (`往来账`).
///
/// Generates copy-pasteable polite, direct, or reimbursement follow-up
/// messages strictly on-device with zero network calls and exact integer
/// [Money] formatting.
library;

import '../settlement_models.dart';

/// Tone presets for locally generated settlement reminder text.
enum SettlementReminderTone {
  gentle,
  direct,
  reimbursementFollowUp,
}

/// Generates a local reminder message for [record] in Chinese ([isChinese] ==
/// `true`) or English ([isChinese] == `false`).
///
/// Uses exact integer `record.remainingAmount.format(...)`, counterparty (with
/// a polite fallback when blank), title, occurred date (`YYYY-MM-DD`), and
/// optional due date (`record.dueAtUtc`).
String generateSettlementReminderText({
  required SettlementRecord record,
  required SettlementReminderTone tone,
  required bool isChinese,
  DateTime? todayUtc,
}) {
  final locale = isChinese ? 'zh_CN' : 'en_US';
  final formattedAmount = record.remainingAmount.format(locale: locale);
  final counterparty = record.counterparty.trim();
  final title = record.title.trim().isEmpty
      ? (isChinese ? '款项' : 'item')
      : record.title.trim();
  final occurredDate = _formatYmd(record.occurredAtUtc);
  final dueDate = record.dueAtUtc == null ? null : _formatYmd(record.dueAtUtc!);

  final int? overdueDays;
  if (record.dueAtUtc != null && todayUtc != null) {
    final dueDay = DateTime.utc(
      record.dueAtUtc!.year,
      record.dueAtUtc!.month,
      record.dueAtUtc!.day,
    );
    final todayDay = DateTime.utc(
      todayUtc.year,
      todayUtc.month,
      todayUtc.day,
    );
    final diff = todayDay.difference(dueDay).inDays;
    overdueDays = diff > 0 ? diff : 0;
  } else {
    overdueDays = null;
  }

  if (isChinese) {
    return _buildChineseText(
      tone: tone,
      counterparty: counterparty,
      title: title,
      formattedAmount: formattedAmount,
      occurredDate: occurredDate,
      dueDate: dueDate,
      overdueDays: overdueDays,
    );
  }

  return _buildEnglishText(
    tone: tone,
    counterparty: counterparty,
    title: title,
    formattedAmount: formattedAmount,
    occurredDate: occurredDate,
    dueDate: dueDate,
    overdueDays: overdueDays,
  );
}

String _buildChineseText({
  required SettlementReminderTone tone,
  required String counterparty,
  required String title,
  required String formattedAmount,
  required String occurredDate,
  required String? dueDate,
  required int? overdueDays,
}) {
  final greeting = switch (tone) {
    SettlementReminderTone.reimbursementFollowUp =>
      counterparty.isEmpty ? '您好' : '$counterparty您好',
    SettlementReminderTone.gentle || SettlementReminderTone.direct =>
      counterparty.isEmpty ? '你好' : '$counterparty你好',
  };

  final dueClause = dueDate == null
      ? ''
      : (overdueDays != null && overdueDays > 0
            ? '（约定到期日 $dueDate，已逾期 $overdueDays 天）'
            : '（约定到期日 $dueDate）');

  return switch (tone) {
    SettlementReminderTone.gentle =>
      '$greeting，不好意思打扰一下～之前 $occurredDate 的「$title」还有 $formattedAmount 待结清$dueClause，方便的时候麻烦处理一下，感谢！',
    SettlementReminderTone.direct =>
      '$greeting，提醒核对一下：$occurredDate 的「$title」尚有 $formattedAmount 未结清$dueClause，请方便时安排转账，谢谢。',
    SettlementReminderTone.reimbursementFollowUp =>
      '$greeting，跟进一下 $occurredDate 提交的「$title」报销款项，待到账金额 $formattedAmount$dueClause，麻烦帮忙查看审批/打款进度，谢谢！',
  };
}

String _buildEnglishText({
  required SettlementReminderTone tone,
  required String counterparty,
  required String title,
  required String formattedAmount,
  required String occurredDate,
  required String? dueDate,
  required int? overdueDays,
}) {
  final greeting = switch (tone) {
    SettlementReminderTone.reimbursementFollowUp =>
      counterparty.isEmpty ? 'Hi Finance team' : 'Hi $counterparty',
    SettlementReminderTone.gentle || SettlementReminderTone.direct =>
      counterparty.isEmpty ? 'Hi there' : 'Hi $counterparty',
  };

  final dueClause = dueDate == null
      ? ''
      : (overdueDays != null && overdueDays > 0
            ? ' (due $dueDate, overdue by ${overdueDays}d)'
            : ' (due $dueDate)');

  return switch (tone) {
    SettlementReminderTone.gentle =>
      '$greeting, hope you are doing well! Just a gentle reminder about "$title" from $occurredDate with $formattedAmount remaining$dueClause. Whenever you have a moment, please let me know. Thanks!',
    SettlementReminderTone.direct =>
      '$greeting, quick reminder regarding "$title" ($occurredDate): $formattedAmount is still outstanding$dueClause. Please settle when convenient. Thanks.',
    SettlementReminderTone.reimbursementFollowUp =>
      '$greeting, following up on the reimbursement for "$title" ($occurredDate) with $formattedAmount pending$dueClause. Could you please share an update on the payout status? Thank you!',
  };
}

String _formatYmd(DateTime dt) {
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}
