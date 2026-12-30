import 'package:drift/drift.dart';

import '../converters/enum_converters.dart';
import '../converters/int_list_converter.dart';

@DataClassName('SubscriptionRow')
@TableIndex(
  name: 'idx_subscriptions_status_next_billing',
  columns: {#status, #nextBillingAt},
)
@TableIndex(
  name: 'idx_subscriptions_trial',
  columns: {#isTrial, #status, #trialEndsAt},
)
class Subscriptions extends Table {
  @override
  String get tableName => 'subscriptions';

  TextColumn get id => text().withLength(min: 36, max: 36)();

  TextColumn get name => text().withLength(min: 1, max: 100)();

  /// Optional built-in template key, e.g. 'chatgpt_plus', 'icloud_plus'.
  TextColumn get templateKey => text().nullable()();

  TextColumn get providerChannel =>
      text().withDefault(const Constant('other')).map(const BillingChannelConverter())();

  TextColumn get category =>
      text().withDefault(const Constant('other')).map(const SubscriptionCategoryConverter())();

  /// Strictly integer minor units (>= 0; post-trial renewal price when isTrial).
  IntColumn get amountMinor => integer()();

  TextColumn get currency => text().withLength(min: 3, max: 3)();

  TextColumn get billingCycle => text().map(const BillingCycleConverter())();

  /// Required iff billingCycle == 'custom_days' (1..3650); NULL otherwise.
  IntColumn get customCycleDays => integer().nullable()();

  /// Original billing day-of-month (1..31) used to clamp month-end without drift.
  IntColumn get anchorDayOfMonth => integer()();

  /// UTC midnight epoch_ms of next charge / renewal date.
  IntColumn get nextBillingAt => integer()();

  BoolColumn get isTrial => boolean().withDefault(const Constant(false))();

  /// UTC midnight epoch_ms when free trial converts to paid charge.
  IntColumn get trialEndsAt => integer().nullable()();

  TextColumn get status =>
      text().withDefault(const Constant('active')).map(const SubscriptionStatusConverter())();

  /// JSON integer array of reminder day offsets descending, e.g. '[3,1,0]'.
  TextColumn get remindDaysJson =>
      text().withDefault(const Constant('[3,1,0]')).map(const IntListJsonConverter())();

  /// Local wall-clock hour (0..23) and minute (0..59) for firing reminders.
  IntColumn get reminderHour => integer().withDefault(const Constant(9))();
  IntColumn get reminderMinute => integer().withDefault(const Constant(0))();

  TextColumn get cancelGuideNote => text().withDefault(const Constant(''))();
  TextColumn get notes => text().withDefault(const Constant(''))();

  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => const [
    'CHECK (amount_minor >= 0)',
    'CHECK (length(currency) = 3)',
    "CHECK (billing_cycle IN ('weekly', 'monthly', 'quarterly', 'yearly', 'custom_days'))",
    "CHECK ((billing_cycle = 'custom_days' AND custom_cycle_days IS NOT NULL AND custom_cycle_days >= 1 AND custom_cycle_days <= 3650) OR (billing_cycle != 'custom_days' AND custom_cycle_days IS NULL))",
    'CHECK (anchor_day_of_month >= 1 AND anchor_day_of_month <= 31)',
    "CHECK (status IN ('active', 'pending_cancel', 'cancelled'))",
    'CHECK (reminder_hour >= 0 AND reminder_hour <= 23)',
    'CHECK (reminder_minute >= 0 AND reminder_minute <= 59)',
    'CHECK (is_trial = 0 OR trial_ends_at IS NOT NULL)',
  ];
}
