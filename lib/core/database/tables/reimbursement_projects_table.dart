import 'package:drift/drift.dart';

import '../converters/enum_converters.dart';

@DataClassName('ReimbursementProjectRow')
@TableIndex(
  name: 'idx_projects_status_deadline',
  columns: {#status, #deadlineAt},
)
@TableIndex(name: 'idx_projects_updated_at', columns: {#updatedAt})
class ReimbursementProjects extends Table {
  @override
  String get tableName => 'reimbursement_projects';

  /// UUID v4 (lowercase 36 chars).
  TextColumn get id => text().withLength(min: 36, max: 36)();

  TextColumn get title => text().withLength(min: 1, max: 120)();

  TextColumn get status =>
      text().withDefault(const Constant('draft')).map(const ProjectStatusConverter())();

  /// ISO 4217 uppercase 3-letter code, e.g. 'CNY', 'USD'.
  TextColumn get baseCurrency => text().withLength(min: 3, max: 3)();

  /// Optional budget cap in baseCurrency minor units (strictly integer, >= 0).
  IntColumn get budgetMinor => integer().nullable()();

  /// UTC midnight epoch_ms of submission deadline.
  IntColumn get deadlineAt => integer().nullable()();

  /// UTC instant epoch_ms when transitioned to 'submitted'.
  IntColumn get submittedAt => integer().nullable()();

  /// UTC instant epoch_ms when transitioned to 'reimbursed'.
  IntColumn get reimbursedAt => integer().nullable()();

  /// Days before deadlineAt to remind user when draft/pending.
  IntColumn get deadlineRemindDays => integer().withDefault(const Constant(3))();

  /// Days after submittedAt to remind user if still not reimbursed.
  IntColumn get unpaidFollowUpDays => integer().withDefault(const Constant(15))();

  TextColumn get notes => text().withDefault(const Constant(''))();

  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
    "CHECK (status IN ('draft', 'pending', 'submitted', 'reimbursed'))",
    'CHECK (budget_minor IS NULL OR budget_minor >= 0)',
    'CHECK (length(base_currency) = 3)',
    'CHECK (deadline_remind_days >= 0 AND deadline_remind_days <= 90)',
    'CHECK (unpaid_follow_up_days >= 1 AND unpaid_follow_up_days <= 180)',
  ];
}
