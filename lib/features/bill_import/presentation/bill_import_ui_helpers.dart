import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/app_localizations.dart';
import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';
import '../domain/bill_import_models.dart';

/// Localized display label for a detected [BillSource].
String billSourceLabel(AppLocalizations l10n, BillSource source) =>
    switch (source) {
      BillSource.wechat => l10n.billImportSourceWechat,
      BillSource.alipay => l10n.billImportSourceAlipay,
      BillSource.cmb => l10n.billImportSourceCmb,
      BillSource.icbc => l10n.billImportSourceIcbc,
      BillSource.ccb => l10n.billImportSourceCcb,
      BillSource.abc => l10n.billImportSourceAbc,
      BillSource.boc => l10n.billImportSourceBoc,
      BillSource.bocom => l10n.billImportSourceBocom,
      BillSource.bankGeneric => l10n.billImportSourceBankGeneric,
    };

/// Localized display label for a persisted [LedgerImportSource].
String ledgerImportSourceLabel(
  AppLocalizations l10n,
  LedgerImportSource source,
) => switch (source) {
  LedgerImportSource.wechat => l10n.billImportSourceWechat,
  LedgerImportSource.alipay => l10n.billImportSourceAlipay,
  LedgerImportSource.bank => l10n.billImportSourceBankGeneric,
  LedgerImportSource.manual => l10n.ledgerTitle,
};

/// Material Rounded vector icon representing a [BillSource].
IconData billSourceIcon(BillSource source) => switch (source) {
  BillSource.wechat => Icons.chat_bubble_rounded,
  BillSource.alipay => Icons.account_balance_wallet_rounded,
  BillSource.cmb ||
  BillSource.icbc ||
  BillSource.ccb ||
  BillSource.abc ||
  BillSource.boc ||
  BillSource.bocom ||
  BillSource.bankGeneric => Icons.account_balance_rounded,
};

/// Material Rounded vector icon representing a persisted [LedgerImportSource].
IconData ledgerImportSourceIcon(LedgerImportSource source) => switch (source) {
  LedgerImportSource.wechat => Icons.chat_bubble_rounded,
  LedgerImportSource.alipay => Icons.account_balance_wallet_rounded,
  LedgerImportSource.bank => Icons.account_balance_rounded,
  LedgerImportSource.manual => Icons.edit_note_rounded,
};

/// Stable category style key for rendering a source's [CategorySquircle].
String ledgerImportSourceCategoryKey(LedgerImportSource source) =>
    switch (source) {
      LedgerImportSource.wechat => 'salary',
      LedgerImportSource.alipay => 'transport',
      LedgerImportSource.bank => 'education',
      LedgerImportSource.manual => 'other_expense',
    };

/// Technical encoding identifier badge string (ISO/IANA standard names).
String billEncodingLabel(BillTextEncoding encoding) => switch (encoding) {
  BillTextEncoding.utf8 => 'UTF-8',
  BillTextEncoding.utf8Bom => 'UTF-8 BOM',
  BillTextEncoding.gbk => 'GBK',
  BillTextEncoding.utf16 => 'UTF-16',
  BillTextEncoding.xlsxBinary => 'XLSX',
  BillTextEncoding.pdf => 'PDF',
};

/// Localized label for a [BillSkipReason].
String billSkipReasonLabel(AppLocalizations l10n, BillSkipReason reason) =>
    switch (reason) {
      BillSkipReason.neutralTransfer => l10n.billImportSkipNeutral,
      BillSkipReason.internalTransferOrRepayment => l10n.billImportSkipInternal,
      BillSkipReason.refundedOrClosed => l10n.billImportSkipRefundedClosed,
      BillSkipReason.refundRow => l10n.billImportSkipRefundRow,
      BillSkipReason.invalidAmountOrDate => l10n.billImportSkipInvalid,
    };

/// Localized label for a duplicate [ParsedBillRow].
String billDuplicateLabel(AppLocalizations l10n, ParsedBillRow row) {
  final kind = row.duplicateKind;
  if (kind == null) {
    return l10n.billImportDupFingerprint;
  }
  return switch (kind) {
    BillDuplicateKind.exactExternalId => l10n.billImportDupExactId,
    BillDuplicateKind.exactFingerprint => l10n.billImportDupFingerprint,
    BillDuplicateKind.inFileDuplicate => l10n.billImportDupInFile,
    BillDuplicateKind.probableCrossSource => l10n.billImportDupCrossSource(
      _localizeCrossSourceHint(l10n, row.duplicateHint),
    ),
    BillDuplicateKind.probableManualMatch => l10n.billImportDupManualMatch,
  };
}

String _localizeCrossSourceHint(AppLocalizations l10n, String? hint) {
  final normalized = hint?.trim().toLowerCase() ?? '';
  return switch (normalized) {
    'wechat' => l10n.billImportSourceWechat,
    'alipay' => l10n.billImportSourceAlipay,
    'bank' => l10n.billImportSourceBankGeneric,
    _ => hint != null && hint.trim().isNotEmpty
        ? hint.trim()
        : l10n.billImportSourceBankGeneric,
  };
}

/// Localized label for a non-fatal [BillRowWarning].
String billWarningLabel(AppLocalizations l10n, BillRowWarning warning) =>
    switch (warning) {
      BillRowWarning.partialRefundAdjusted => l10n.billImportWarnPartialRefund,
      BillRowWarning.fallbackCurrencyUsed =>
        l10n.billImportWarnFallbackCurrency,
      BillRowWarning.inferredCreditCardSign =>
        l10n.billImportWarnCreditCardSign,
    };

/// Maps a [BillImportException] or generic error into an actionable localized
/// message.
String billImportErrorMessage(AppLocalizations l10n, Object error) {
  if (error is BillImportException) {
    return switch (error.code) {
      BillImportErrorCode.zipArchiveNeedsExtraction =>
        l10n.billImportErrZipArchive,
      BillImportErrorCode.legacyXlsOrEncrypted => l10n.billImportErrLegacyXls,
      BillImportErrorCode.corruptedSpreadsheet => l10n.billImportErrCorrupted,
      BillImportErrorCode.emptyFile => l10n.billImportErrEmpty,
      BillImportErrorCode.fileTooLarge => l10n.billImportErrTooLarge,
      BillImportErrorCode.unsupportedFormat => l10n.billImportErrUnsupported,
      BillImportErrorCode.unrecognizedHeaders =>
        l10n.billImportErrUnrecognizedHeaders,
      BillImportErrorCode.batchNotFound => l10n.billImportErrBatchNotFound,
    };
  }
  return l10n.errorUnexpected;
}

/// Deterministic ISO `YYYY-MM-DD` UTC calendar date formatter.
String formatIsoCalendarDate(DateTime utcDate) {
  final normalized = toUtcCalendarDate(utcDate);
  final y = normalized.year.toString().padLeft(4, '0');
  final m = normalized.month.toString().padLeft(2, '0');
  final d = normalized.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Compact localized timestamp for an [ImportBatch.createdAtUtc].
String formatBatchDateTime(BuildContext context, DateTime utcDate) {
  final locale = Localizations.maybeLocaleOf(context)?.toLanguageTag();
  final localDt = utcDate.toLocal();
  try {
    return DateFormat.yMd(locale).add_Hm().format(localDt);
  } catch (_) {
    final isoDate = formatIsoCalendarDate(utcDate);
    final hh = localDt.hour.toString().padLeft(2, '0');
    final mm = localDt.minute.toString().padLeft(2, '0');
    return '$isoDate $hh:$mm';
  }
}

/// Formats a currency-keyed integer [Money] map deterministically without any
/// floating-point arithmetic.
String formatMoneyTotalsByCurrency(
  Map<String, Money> totals, {
  required String locale,
  required String fallbackCurrency,
}) {
  if (totals.isEmpty) {
    return Money.zero(fallbackCurrency).format(locale: locale);
  }
  final codes = totals.keys.toList(growable: false)..sort();
  return codes
      .map((code) => totals[code]!.format(locale: locale))
      .join(' · ');
}
