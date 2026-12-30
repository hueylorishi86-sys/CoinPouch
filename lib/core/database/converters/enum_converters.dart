import 'package:drift/drift.dart';

import '../../domain/enums.dart';

/// Stable `snake_case` [TypeConverter] implementations for all persisted enums.
/// Never use Drift `intEnum` (see `docs/DOMAIN_CONTRACTS.md` R-03).

final class ProjectStatusConverter extends TypeConverter<ProjectStatus, String> {
  const ProjectStatusConverter();

  @override
  ProjectStatus fromSql(String fromDb) => ProjectStatus.fromDbValue(fromDb);

  @override
  String toSql(ProjectStatus value) => value.dbValue;
}

final class ExpenseCategoryConverter extends TypeConverter<ExpenseCategory, String> {
  const ExpenseCategoryConverter();

  @override
  ExpenseCategory fromSql(String fromDb) => ExpenseCategory.fromDbValue(fromDb);

  @override
  String toSql(ExpenseCategory value) => value.dbValue;
}

final class AttachmentFileTypeConverter extends TypeConverter<AttachmentFileType, String> {
  const AttachmentFileTypeConverter();

  @override
  AttachmentFileType fromSql(String fromDb) => AttachmentFileType.fromDbValue(fromDb);

  @override
  String toSql(AttachmentFileType value) => value.dbValue;
}

final class BillingCycleConverter extends TypeConverter<BillingCycle, String> {
  const BillingCycleConverter();

  @override
  BillingCycle fromSql(String fromDb) => BillingCycle.fromDbValue(fromDb);

  @override
  String toSql(BillingCycle value) => value.dbValue;
}

final class BillingChannelConverter extends TypeConverter<BillingChannel, String> {
  const BillingChannelConverter();

  @override
  BillingChannel fromSql(String fromDb) => BillingChannel.fromDbValue(fromDb);

  @override
  String toSql(BillingChannel value) => value.dbValue;
}

final class SubscriptionCategoryConverter extends TypeConverter<SubscriptionCategory, String> {
  const SubscriptionCategoryConverter();

  @override
  SubscriptionCategory fromSql(String fromDb) => SubscriptionCategory.fromDbValue(fromDb);

  @override
  String toSql(SubscriptionCategory value) => value.dbValue;
}

final class SubscriptionStatusConverter extends TypeConverter<SubscriptionStatus, String> {
  const SubscriptionStatusConverter();

  @override
  SubscriptionStatus fromSql(String fromDb) => SubscriptionStatus.fromDbValue(fromDb);

  @override
  String toSql(SubscriptionStatus value) => value.dbValue;
}

final class ReminderTargetTypeConverter extends TypeConverter<ReminderTargetType, String> {
  const ReminderTargetTypeConverter();

  @override
  ReminderTargetType fromSql(String fromDb) => ReminderTargetType.fromDbValue(fromDb);

  @override
  String toSql(ReminderTargetType value) => value.dbValue;
}

final class ReminderKindConverter extends TypeConverter<ReminderKind, String> {
  const ReminderKindConverter();

  @override
  ReminderKind fromSql(String fromDb) => ReminderKind.fromDbValue(fromDb);

  @override
  String toSql(ReminderKind value) => value.dbValue;
}

final class ReminderLogStatusConverter extends TypeConverter<ReminderLogStatus, String> {
  const ReminderLogStatusConverter();

  @override
  ReminderLogStatus fromSql(String fromDb) => ReminderLogStatus.fromDbValue(fromDb);

  @override
  String toSql(ReminderLogStatus value) => value.dbValue;
}

final class LedgerTransactionTypeConverter extends TypeConverter<LedgerTransactionType, String> {
  const LedgerTransactionTypeConverter();

  @override
  LedgerTransactionType fromSql(String fromDb) => LedgerTransactionType.fromDbValue(fromDb);

  @override
  String toSql(LedgerTransactionType value) => value.dbValue;
}

final class LedgerCategoryConverter extends TypeConverter<LedgerCategory, String> {
  const LedgerCategoryConverter();

  @override
  LedgerCategory fromSql(String fromDb) => LedgerCategory.fromDbValue(fromDb);

  @override
  String toSql(LedgerCategory value) => value.dbValue;
}

final class PaymentAccountConverter extends TypeConverter<PaymentAccount, String> {
  const PaymentAccountConverter();

  @override
  PaymentAccount fromSql(String fromDb) => PaymentAccount.fromDbValue(fromDb);

  @override
  String toSql(PaymentAccount value) => value.dbValue;
}

final class LedgerImportSourceConverter extends TypeConverter<LedgerImportSource, String> {
  const LedgerImportSourceConverter();

  @override
  LedgerImportSource fromSql(String fromDb) => LedgerImportSource.fromDbValue(fromDb);

  @override
  String toSql(LedgerImportSource value) => value.dbValue;
}

final class SettlementKindConverter extends TypeConverter<SettlementKind, String> {
  const SettlementKindConverter();

  @override
  SettlementKind fromSql(String fromDb) => SettlementKind.fromDbValue(fromDb);

  @override
  String toSql(SettlementKind value) => value.dbValue;
}

final class SettlementStatusConverter extends TypeConverter<SettlementStatus, String> {
  const SettlementStatusConverter();

  @override
  SettlementStatus fromSql(String fromDb) => SettlementStatus.fromDbValue(fromDb);

  @override
  String toSql(SettlementStatus value) => value.dbValue;
}
