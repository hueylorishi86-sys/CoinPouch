import 'package:flutter/foundation.dart' show immutable, listEquals;

import '../money/money.dart';
import 'enums.dart';

const Object _unset = Object();

/// Normalizes a [DateTime] to UTC midnight (`YYYY-MM-DDT00:00:00Z`) for
/// timezone-independent calendar dates (`incurredAt`, `deadlineAt`, etc.).
DateTime toUtcCalendarDate(DateTime dateTime) =>
    DateTime.utc(dateTime.year, dateTime.month, dateTime.day);

@immutable
final class ReimbursementProject {
  const ReimbursementProject({
    required this.id,
    required this.title,
    required this.status,
    required this.baseCurrency,
    this.budget,
    this.deadlineAtUtc,
    this.submittedAtUtc,
    this.reimbursedAtUtc,
    this.deadlineRemindDays = 3,
    this.unpaidFollowUpDays = 15,
    this.notes = '',
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });

  final String id;
  final String title;
  final ProjectStatus status;
  final String baseCurrency;
  final Money? budget;
  final DateTime? deadlineAtUtc; // UTC midnight
  final DateTime? submittedAtUtc; // UTC instant
  final DateTime? reimbursedAtUtc; // UTC instant
  final int deadlineRemindDays;
  final int unpaidFollowUpDays;
  final String notes;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;

  ReimbursementProject copyWith({
    String? id,
    String? title,
    ProjectStatus? status,
    String? baseCurrency,
    Object? budget = _unset,
    Object? deadlineAtUtc = _unset,
    Object? submittedAtUtc = _unset,
    Object? reimbursedAtUtc = _unset,
    int? deadlineRemindDays,
    int? unpaidFollowUpDays,
    String? notes,
    DateTime? createdAtUtc,
    DateTime? updatedAtUtc,
  }) {
    return ReimbursementProject(
      id: id ?? this.id,
      title: title ?? this.title,
      status: status ?? this.status,
      baseCurrency: baseCurrency ?? this.baseCurrency,
      budget: identical(budget, _unset) ? this.budget : budget as Money?,
      deadlineAtUtc: identical(deadlineAtUtc, _unset)
          ? this.deadlineAtUtc
          : deadlineAtUtc as DateTime?,
      submittedAtUtc: identical(submittedAtUtc, _unset)
          ? this.submittedAtUtc
          : submittedAtUtc as DateTime?,
      reimbursedAtUtc: identical(reimbursedAtUtc, _unset)
          ? this.reimbursedAtUtc
          : reimbursedAtUtc as DateTime?,
      deadlineRemindDays: deadlineRemindDays ?? this.deadlineRemindDays,
      unpaidFollowUpDays: unpaidFollowUpDays ?? this.unpaidFollowUpDays,
      notes: notes ?? this.notes,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReimbursementProject &&
          other.id == id &&
          other.title == title &&
          other.status == status &&
          other.baseCurrency == baseCurrency &&
          other.budget == budget &&
          other.deadlineAtUtc == deadlineAtUtc &&
          other.submittedAtUtc == submittedAtUtc &&
          other.reimbursedAtUtc == reimbursedAtUtc &&
          other.deadlineRemindDays == deadlineRemindDays &&
          other.unpaidFollowUpDays == unpaidFollowUpDays &&
          other.notes == notes &&
          other.createdAtUtc == createdAtUtc &&
          other.updatedAtUtc == updatedAtUtc;

  @override
  int get hashCode => Object.hash(
    id,
    title,
    status,
    baseCurrency,
    budget,
    deadlineAtUtc,
    submittedAtUtc,
    reimbursedAtUtc,
    deadlineRemindDays,
    unpaidFollowUpDays,
    notes,
    createdAtUtc,
    updatedAtUtc,
  );

  @override
  String toString() =>
      'ReimbursementProject(id: $id, title: $title, status: ${status.dbValue}, baseCurrency: $baseCurrency)';
}

@immutable
final class ExpenseItem {
  const ExpenseItem({
    required this.id,
    required this.projectId,
    required this.amount,
    required this.exchangeRate,
    required this.convertedAmount,
    required this.incurredAtUtc,
    required this.merchant,
    required this.merchantNormalized,
    required this.category,
    this.invoiceNumber,
    this.invoiceCode,
    this.invoiceNumberNormalized,
    this.ocrRawText,
    this.ocrVerified = false,
    this.duplicateWarningDismissed = false,
    this.notes = '',
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });

  final String id;
  final String projectId;
  final Money amount;
  final ExchangeRate exchangeRate;
  final Money convertedAmount; // in parent project's baseCurrency
  final DateTime incurredAtUtc; // UTC midnight
  final String merchant;
  final String merchantNormalized;
  final ExpenseCategory category;
  final String? invoiceNumber;
  final String? invoiceCode;
  final String? invoiceNumberNormalized;
  final String? ocrRawText;
  final bool ocrVerified;
  final bool duplicateWarningDismissed;
  final String notes;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;

  ExpenseItem copyWith({
    String? id,
    String? projectId,
    Money? amount,
    ExchangeRate? exchangeRate,
    Money? convertedAmount,
    DateTime? incurredAtUtc,
    String? merchant,
    String? merchantNormalized,
    ExpenseCategory? category,
    Object? invoiceNumber = _unset,
    Object? invoiceCode = _unset,
    Object? invoiceNumberNormalized = _unset,
    Object? ocrRawText = _unset,
    bool? ocrVerified,
    bool? duplicateWarningDismissed,
    String? notes,
    DateTime? createdAtUtc,
    DateTime? updatedAtUtc,
  }) {
    return ExpenseItem(
      id: id ?? this.id,
      projectId: projectId ?? this.projectId,
      amount: amount ?? this.amount,
      exchangeRate: exchangeRate ?? this.exchangeRate,
      convertedAmount: convertedAmount ?? this.convertedAmount,
      incurredAtUtc: incurredAtUtc ?? this.incurredAtUtc,
      merchant: merchant ?? this.merchant,
      merchantNormalized: merchantNormalized ?? this.merchantNormalized,
      category: category ?? this.category,
      invoiceNumber: identical(invoiceNumber, _unset)
          ? this.invoiceNumber
          : invoiceNumber as String?,
      invoiceCode: identical(invoiceCode, _unset) ? this.invoiceCode : invoiceCode as String?,
      invoiceNumberNormalized: identical(invoiceNumberNormalized, _unset)
          ? this.invoiceNumberNormalized
          : invoiceNumberNormalized as String?,
      ocrRawText: identical(ocrRawText, _unset) ? this.ocrRawText : ocrRawText as String?,
      ocrVerified: ocrVerified ?? this.ocrVerified,
      duplicateWarningDismissed: duplicateWarningDismissed ?? this.duplicateWarningDismissed,
      notes: notes ?? this.notes,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ExpenseItem &&
          other.id == id &&
          other.projectId == projectId &&
          other.amount == amount &&
          other.exchangeRate == exchangeRate &&
          other.convertedAmount == convertedAmount &&
          other.incurredAtUtc == incurredAtUtc &&
          other.merchant == merchant &&
          other.merchantNormalized == merchantNormalized &&
          other.category == category &&
          other.invoiceNumber == invoiceNumber &&
          other.invoiceCode == invoiceCode &&
          other.invoiceNumberNormalized == invoiceNumberNormalized &&
          other.ocrRawText == ocrRawText &&
          other.ocrVerified == ocrVerified &&
          other.duplicateWarningDismissed == duplicateWarningDismissed &&
          other.notes == notes &&
          other.createdAtUtc == createdAtUtc &&
          other.updatedAtUtc == updatedAtUtc;

  @override
  int get hashCode => Object.hash(
    id,
    projectId,
    amount,
    exchangeRate,
    convertedAmount,
    incurredAtUtc,
    merchant,
    merchantNormalized,
    category,
    invoiceNumber,
    invoiceCode,
    invoiceNumberNormalized,
    ocrRawText,
    ocrVerified,
    duplicateWarningDismissed,
    notes,
    createdAtUtc,
    updatedAtUtc,
  );

  @override
  String toString() =>
      'ExpenseItem(id: $id, projectId: $projectId, amount: $amount, merchant: $merchant)';
}

@immutable
final class AttachmentFile {
  const AttachmentFile({
    required this.id,
    required this.expenseId,
    required this.fileType,
    required this.mimeType,
    required this.localRelPath,
    required this.originalFilename,
    required this.sha256Hash,
    required this.fileSizeBytes,
    this.pageCount = 1,
    this.sortOrder = 0,
    required this.createdAtUtc,
  });

  final String id;
  final String expenseId;
  final AttachmentFileType fileType;
  final String mimeType;
  final String localRelPath;
  final String originalFilename;
  final String sha256Hash;
  final int fileSizeBytes;
  final int pageCount;
  final int sortOrder;
  final DateTime createdAtUtc;

  AttachmentFile copyWith({
    String? id,
    String? expenseId,
    AttachmentFileType? fileType,
    String? mimeType,
    String? localRelPath,
    String? originalFilename,
    String? sha256Hash,
    int? fileSizeBytes,
    int? pageCount,
    int? sortOrder,
    DateTime? createdAtUtc,
  }) {
    return AttachmentFile(
      id: id ?? this.id,
      expenseId: expenseId ?? this.expenseId,
      fileType: fileType ?? this.fileType,
      mimeType: mimeType ?? this.mimeType,
      localRelPath: localRelPath ?? this.localRelPath,
      originalFilename: originalFilename ?? this.originalFilename,
      sha256Hash: sha256Hash ?? this.sha256Hash,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      pageCount: pageCount ?? this.pageCount,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AttachmentFile &&
          other.id == id &&
          other.expenseId == expenseId &&
          other.fileType == fileType &&
          other.mimeType == mimeType &&
          other.localRelPath == localRelPath &&
          other.originalFilename == originalFilename &&
          other.sha256Hash == sha256Hash &&
          other.fileSizeBytes == fileSizeBytes &&
          other.pageCount == pageCount &&
          other.sortOrder == sortOrder &&
          other.createdAtUtc == createdAtUtc;

  @override
  int get hashCode => Object.hash(
    id,
    expenseId,
    fileType,
    mimeType,
    localRelPath,
    originalFilename,
    sha256Hash,
    fileSizeBytes,
    pageCount,
    sortOrder,
    createdAtUtc,
  );

  @override
  String toString() =>
      'AttachmentFile(id: $id, expenseId: $expenseId, type: ${fileType.dbValue}, path: $localRelPath)';
}

@immutable
final class Subscription {
  const Subscription({
    required this.id,
    required this.name,
    this.templateKey,
    required this.providerChannel,
    required this.category,
    required this.amount,
    required this.billingCycle,
    this.customCycleDays,
    required this.anchorDayOfMonth,
    required this.nextBillingAtUtc,
    this.isTrial = false,
    this.trialEndsAtUtc,
    this.status = SubscriptionStatus.active,
    this.remindDays = const [3, 1, 0],
    this.reminderHour = 9,
    this.reminderMinute = 0,
    this.cancelGuideNote = '',
    this.notes = '',
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });

  final String id;
  final String name;
  final String? templateKey;
  final BillingChannel providerChannel;
  final SubscriptionCategory category;
  final Money amount;
  final BillingCycle billingCycle;
  final int? customCycleDays;
  final int anchorDayOfMonth; // 1..31
  final DateTime nextBillingAtUtc; // UTC midnight
  final bool isTrial;
  final DateTime? trialEndsAtUtc; // UTC midnight
  final SubscriptionStatus status;
  final List<int> remindDays;
  final int reminderHour;
  final int reminderMinute;
  final String cancelGuideNote;
  final String notes;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;

  Subscription copyWith({
    String? id,
    String? name,
    Object? templateKey = _unset,
    BillingChannel? providerChannel,
    SubscriptionCategory? category,
    Money? amount,
    BillingCycle? billingCycle,
    Object? customCycleDays = _unset,
    int? anchorDayOfMonth,
    DateTime? nextBillingAtUtc,
    bool? isTrial,
    Object? trialEndsAtUtc = _unset,
    SubscriptionStatus? status,
    List<int>? remindDays,
    int? reminderHour,
    int? reminderMinute,
    String? cancelGuideNote,
    String? notes,
    DateTime? createdAtUtc,
    DateTime? updatedAtUtc,
  }) {
    return Subscription(
      id: id ?? this.id,
      name: name ?? this.name,
      templateKey: identical(templateKey, _unset) ? this.templateKey : templateKey as String?,
      providerChannel: providerChannel ?? this.providerChannel,
      category: category ?? this.category,
      amount: amount ?? this.amount,
      billingCycle: billingCycle ?? this.billingCycle,
      customCycleDays: identical(customCycleDays, _unset)
          ? this.customCycleDays
          : customCycleDays as int?,
      anchorDayOfMonth: anchorDayOfMonth ?? this.anchorDayOfMonth,
      nextBillingAtUtc: nextBillingAtUtc ?? this.nextBillingAtUtc,
      isTrial: isTrial ?? this.isTrial,
      trialEndsAtUtc: identical(trialEndsAtUtc, _unset)
          ? this.trialEndsAtUtc
          : trialEndsAtUtc as DateTime?,
      status: status ?? this.status,
      remindDays: remindDays ?? this.remindDays,
      reminderHour: reminderHour ?? this.reminderHour,
      reminderMinute: reminderMinute ?? this.reminderMinute,
      cancelGuideNote: cancelGuideNote ?? this.cancelGuideNote,
      notes: notes ?? this.notes,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Subscription &&
          other.id == id &&
          other.name == name &&
          other.templateKey == templateKey &&
          other.providerChannel == providerChannel &&
          other.category == category &&
          other.amount == amount &&
          other.billingCycle == billingCycle &&
          other.customCycleDays == customCycleDays &&
          other.anchorDayOfMonth == anchorDayOfMonth &&
          other.nextBillingAtUtc == nextBillingAtUtc &&
          other.isTrial == isTrial &&
          other.trialEndsAtUtc == trialEndsAtUtc &&
          other.status == status &&
          listEquals(other.remindDays, remindDays) &&
          other.reminderHour == reminderHour &&
          other.reminderMinute == reminderMinute &&
          other.cancelGuideNote == cancelGuideNote &&
          other.notes == notes &&
          other.createdAtUtc == createdAtUtc &&
          other.updatedAtUtc == updatedAtUtc;

  @override
  int get hashCode => Object.hashAll([
    id,
    name,
    templateKey,
    providerChannel,
    category,
    amount,
    billingCycle,
    customCycleDays,
    anchorDayOfMonth,
    nextBillingAtUtc,
    isTrial,
    trialEndsAtUtc,
    status,
    Object.hashAll(remindDays),
    reminderHour,
    reminderMinute,
    cancelGuideNote,
    notes,
    createdAtUtc,
    updatedAtUtc,
  ]);

  @override
  String toString() =>
      'Subscription(id: $id, name: $name, amount: $amount, cycle: ${billingCycle.dbValue}, status: ${status.dbValue})';
}

@immutable
final class ReminderLog {
  const ReminderLog({
    required this.id,
    required this.notificationId,
    required this.targetType,
    required this.targetId,
    required this.reminderKind,
    required this.offsetDays,
    required this.cycleAnchorAtUtc,
    required this.scheduledAtUtc,
    this.triggeredAtUtc,
    this.status = ReminderLogStatus.scheduled,
    required this.createdAtUtc,
  });

  final String id;
  final int notificationId;
  final ReminderTargetType targetType;
  final String targetId;
  final ReminderKind reminderKind;
  final int offsetDays;
  final DateTime cycleAnchorAtUtc;
  final DateTime scheduledAtUtc;
  final DateTime? triggeredAtUtc;
  final ReminderLogStatus status;
  final DateTime createdAtUtc;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReminderLog &&
          other.id == id &&
          other.notificationId == notificationId &&
          other.targetType == targetType &&
          other.targetId == targetId &&
          other.reminderKind == reminderKind &&
          other.offsetDays == offsetDays &&
          other.cycleAnchorAtUtc == cycleAnchorAtUtc &&
          other.scheduledAtUtc == scheduledAtUtc &&
          other.triggeredAtUtc == triggeredAtUtc &&
          other.status == status &&
          other.createdAtUtc == createdAtUtc;

  @override
  int get hashCode => Object.hash(
    id,
    notificationId,
    targetType,
    targetId,
    reminderKind,
    offsetDays,
    cycleAnchorAtUtc,
    scheduledAtUtc,
    triggeredAtUtc,
    status,
    createdAtUtc,
  );

  @override
  String toString() =>
      'ReminderLog(id: $id, notificationId: $notificationId, target: ${targetType.dbValue}/$targetId, kind: ${reminderKind.dbValue})';
}

@immutable
final class LedgerTransaction {
  const LedgerTransaction({
    required this.id,
    required this.type,
    required this.category,
    this.subCategory = '',
    required this.amount,
    required this.exchangeRate,
    required this.convertedAmount,
    required this.account,
    required this.occurredAtUtc,
    this.merchant = '',
    this.notes = '',
    this.isReimbursable = false,
    this.linkedExpenseId,
    this.linkedSubscriptionId,
    this.subscriptionCycleDateUtc,
    this.importSource = LedgerImportSource.manual,
    this.externalTxId,
    this.importBatchId,
    this.importFingerprint,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });

  final String id;
  final LedgerTransactionType type;
  final LedgerCategory category;
  final String subCategory;
  final Money amount;
  final ExchangeRate exchangeRate;
  final Money convertedAmount; // in baseCurrency snapshot
  final PaymentAccount account;
  final DateTime occurredAtUtc; // UTC midnight
  final String merchant;
  final String notes;
  final bool isReimbursable;
  final String? linkedExpenseId;
  final String? linkedSubscriptionId;
  final DateTime? subscriptionCycleDateUtc; // UTC midnight
  final LedgerImportSource? importSource;
  final String? externalTxId;
  final String? importBatchId;
  final String? importFingerprint;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;

  bool get isLinkedToClaim => linkedExpenseId != null;
  bool get isFromSubscription => linkedSubscriptionId != null;
  bool get isFixedSubscriptionSpend =>
      type == LedgerTransactionType.expense &&
      (linkedSubscriptionId != null || category == LedgerCategory.subscription);
  LedgerImportSource get effectiveImportSource => importSource ?? LedgerImportSource.manual;
  bool get isImported => effectiveImportSource.isImported;

  LedgerTransaction copyWith({
    String? id,
    LedgerTransactionType? type,
    LedgerCategory? category,
    String? subCategory,
    Money? amount,
    ExchangeRate? exchangeRate,
    Money? convertedAmount,
    PaymentAccount? account,
    DateTime? occurredAtUtc,
    String? merchant,
    String? notes,
    bool? isReimbursable,
    Object? linkedExpenseId = _unset,
    Object? linkedSubscriptionId = _unset,
    Object? subscriptionCycleDateUtc = _unset,
    Object? importSource = _unset,
    Object? externalTxId = _unset,
    Object? importBatchId = _unset,
    Object? importFingerprint = _unset,
    DateTime? createdAtUtc,
    DateTime? updatedAtUtc,
  }) {
    return LedgerTransaction(
      id: id ?? this.id,
      type: type ?? this.type,
      category: category ?? this.category,
      subCategory: subCategory ?? this.subCategory,
      amount: amount ?? this.amount,
      exchangeRate: exchangeRate ?? this.exchangeRate,
      convertedAmount: convertedAmount ?? this.convertedAmount,
      account: account ?? this.account,
      occurredAtUtc: occurredAtUtc ?? this.occurredAtUtc,
      merchant: merchant ?? this.merchant,
      notes: notes ?? this.notes,
      isReimbursable: isReimbursable ?? this.isReimbursable,
      linkedExpenseId: identical(linkedExpenseId, _unset)
          ? this.linkedExpenseId
          : linkedExpenseId as String?,
      linkedSubscriptionId: identical(linkedSubscriptionId, _unset)
          ? this.linkedSubscriptionId
          : linkedSubscriptionId as String?,
      subscriptionCycleDateUtc: identical(subscriptionCycleDateUtc, _unset)
          ? this.subscriptionCycleDateUtc
          : subscriptionCycleDateUtc as DateTime?,
      importSource: identical(importSource, _unset)
          ? this.importSource
          : importSource as LedgerImportSource?,
      externalTxId: identical(externalTxId, _unset)
          ? this.externalTxId
          : externalTxId as String?,
      importBatchId: identical(importBatchId, _unset)
          ? this.importBatchId
          : importBatchId as String?,
      importFingerprint: identical(importFingerprint, _unset)
          ? this.importFingerprint
          : importFingerprint as String?,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LedgerTransaction &&
          other.id == id &&
          other.type == type &&
          other.category == category &&
          other.subCategory == subCategory &&
          other.amount == amount &&
          other.exchangeRate == exchangeRate &&
          other.convertedAmount == convertedAmount &&
          other.account == account &&
          other.occurredAtUtc == occurredAtUtc &&
          other.merchant == merchant &&
          other.notes == notes &&
          other.isReimbursable == isReimbursable &&
          other.linkedExpenseId == linkedExpenseId &&
          other.linkedSubscriptionId == linkedSubscriptionId &&
          other.subscriptionCycleDateUtc == subscriptionCycleDateUtc &&
          other.importSource == importSource &&
          other.externalTxId == externalTxId &&
          other.importBatchId == importBatchId &&
          other.importFingerprint == importFingerprint &&
          other.createdAtUtc == createdAtUtc &&
          other.updatedAtUtc == updatedAtUtc;

  @override
  int get hashCode => Object.hashAll([
    id,
    type,
    category,
    subCategory,
    amount,
    exchangeRate,
    convertedAmount,
    account,
    occurredAtUtc,
    merchant,
    notes,
    isReimbursable,
    linkedExpenseId,
    linkedSubscriptionId,
    subscriptionCycleDateUtc,
    importSource,
    externalTxId,
    importBatchId,
    importFingerprint,
    createdAtUtc,
    updatedAtUtc,
  ]);

  @override
  String toString() =>
      'LedgerTransaction(id: $id, type: ${type.dbValue}, category: ${category.dbValue}, subCategory: $subCategory, amount: $amount)';
}

@immutable
final class MonthlyBudget {
  const MonthlyBudget({
    required this.yearMonth,
    this.categoryKey = totalCategoryKey,
    required this.budget,
    this.excludeReimbursable = true,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });

  static const String totalCategoryKey = '__total__';
  static final RegExp yearMonthPattern = RegExp(r'^\d{4}-(0[1-9]|1[0-2])$');

  final String yearMonth; // 'YYYY-MM'
  final String categoryKey; // '__total__' or expense LedgerCategory.dbValue
  final Money budget;
  final bool excludeReimbursable;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;

  bool get isTotalBudget => categoryKey == totalCategoryKey;
  LedgerCategory? get category => isTotalBudget ? null : LedgerCategory.fromDbValue(categoryKey);

  static String formatYearMonth(int year, int month) =>
      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}';

  MonthlyBudget copyWith({
    String? yearMonth,
    String? categoryKey,
    Money? budget,
    bool? excludeReimbursable,
    DateTime? createdAtUtc,
    DateTime? updatedAtUtc,
  }) {
    return MonthlyBudget(
      yearMonth: yearMonth ?? this.yearMonth,
      categoryKey: categoryKey ?? this.categoryKey,
      budget: budget ?? this.budget,
      excludeReimbursable: excludeReimbursable ?? this.excludeReimbursable,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MonthlyBudget &&
          other.yearMonth == yearMonth &&
          other.categoryKey == categoryKey &&
          other.budget == budget &&
          other.excludeReimbursable == excludeReimbursable &&
          other.createdAtUtc == createdAtUtc &&
          other.updatedAtUtc == updatedAtUtc;

  @override
  int get hashCode => Object.hash(
    yearMonth,
    categoryKey,
    budget,
    excludeReimbursable,
    createdAtUtc,
    updatedAtUtc,
  );

  @override
  String toString() =>
      'MonthlyBudget(yearMonth: $yearMonth, categoryKey: $categoryKey, budget: $budget)';
}

/// Persisted batch audit record for a committed bill statement import,
/// enabling 1-tap full batch undo.
@immutable
final class ImportBatch {
  const ImportBatch({
    required this.id,
    required this.source,
    required this.filename,
    required this.importedCount,
    this.skippedCount = 0,
    this.duplicateCount = 0,
    required this.createdAtUtc,
  });

  final String id;
  final LedgerImportSource source;
  final String filename;
  final int importedCount;
  final int skippedCount;
  final int duplicateCount;
  final DateTime createdAtUtc;

  ImportBatch copyWith({
    String? id,
    LedgerImportSource? source,
    String? filename,
    int? importedCount,
    int? skippedCount,
    int? duplicateCount,
    DateTime? createdAtUtc,
  }) {
    return ImportBatch(
      id: id ?? this.id,
      source: source ?? this.source,
      filename: filename ?? this.filename,
      importedCount: importedCount ?? this.importedCount,
      skippedCount: skippedCount ?? this.skippedCount,
      duplicateCount: duplicateCount ?? this.duplicateCount,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ImportBatch &&
          other.id == id &&
          other.source == source &&
          other.filename == filename &&
          other.importedCount == importedCount &&
          other.skippedCount == skippedCount &&
          other.duplicateCount == duplicateCount &&
          other.createdAtUtc == createdAtUtc;

  @override
  int get hashCode => Object.hash(
    id,
    source,
    filename,
    importedCount,
    skippedCount,
    duplicateCount,
    createdAtUtc,
  );

  @override
  String toString() =>
      'ImportBatch(id: $id, source: ${source.dbValue}, filename: $filename, imported: $importedCount, skipped: $skippedCount, duplicate: $duplicateCount)';
}

/// User-defined custom sub-category scoped to a major [LedgerCategory].
@immutable
final class CustomSubCategory {
  const CustomSubCategory({
    required this.id,
    required this.category,
    required this.name,
    this.sortOrder = 0,
    required this.createdAtUtc,
  });

  final String id;
  final LedgerCategory category;
  final String name;
  final int sortOrder;
  final DateTime createdAtUtc;

  CustomSubCategory copyWith({
    String? id,
    LedgerCategory? category,
    String? name,
    int? sortOrder,
    DateTime? createdAtUtc,
  }) {
    return CustomSubCategory(
      id: id ?? this.id,
      category: category ?? this.category,
      name: name ?? this.name,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CustomSubCategory &&
          other.id == id &&
          other.category == category &&
          other.name == name &&
          other.sortOrder == sortOrder &&
          other.createdAtUtc == createdAtUtc;

  @override
  int get hashCode => Object.hash(
    id,
    category,
    name,
    sortOrder,
    createdAtUtc,
  );

  @override
  String toString() =>
      'CustomSubCategory(id: $id, category: ${category.dbValue}, name: $name)';
}
