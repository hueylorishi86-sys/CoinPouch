/// Stable `snake_case` persisted enums shared across database, domain, and UI.
library;

enum ProjectStatus {
  draft('draft'),
  pending('pending'),
  submitted('submitted'),
  reimbursed('reimbursed');

  const ProjectStatus(this.dbValue);

  final String dbValue;

  static ProjectStatus fromDbValue(String value) => switch (value) {
    'draft' => ProjectStatus.draft,
    'pending' => ProjectStatus.pending,
    'submitted' => ProjectStatus.submitted,
    'reimbursed' => ProjectStatus.reimbursed,
    _ => throw ArgumentError.value(value, 'value', 'Unknown ProjectStatus'),
  };

  /// Valid next states per `docs/DOMAIN_CONTRACTS.md` §2.6.
  Set<ProjectStatus> get allowedNextStatuses => switch (this) {
    ProjectStatus.draft => const {
      ProjectStatus.pending,
      ProjectStatus.submitted,
    },
    ProjectStatus.pending => const {
      ProjectStatus.draft,
      ProjectStatus.submitted,
    },
    ProjectStatus.submitted => const {
      ProjectStatus.pending,
      ProjectStatus.reimbursed,
    },
    ProjectStatus.reimbursed => const {
      ProjectStatus.submitted,
    },
  };

  bool canTransitionTo(ProjectStatus next) => allowedNextStatuses.contains(next);
}

enum ExpenseCategory {
  transport('transport'),
  meal('meal'),
  lodging('lodging'),
  office('office'),
  telecom('telecom'),
  other('other');

  const ExpenseCategory(this.dbValue);

  final String dbValue;

  static ExpenseCategory fromDbValue(String value) => switch (value) {
    'transport' => ExpenseCategory.transport,
    'meal' => ExpenseCategory.meal,
    'lodging' => ExpenseCategory.lodging,
    'office' => ExpenseCategory.office,
    'telecom' => ExpenseCategory.telecom,
    'other' => ExpenseCategory.other,
    _ => throw ArgumentError.value(
      value,
      'value',
      'Unknown ExpenseCategory',
    ),
  };
}

enum AttachmentFileType {
  image('image'),
  pdf('pdf');

  const AttachmentFileType(this.dbValue);

  final String dbValue;

  static AttachmentFileType fromDbValue(String value) => switch (value) {
    'image' => AttachmentFileType.image,
    'pdf' => AttachmentFileType.pdf,
    _ => throw ArgumentError.value(
      value,
      'value',
      'Unknown AttachmentFileType',
    ),
  };
}

enum BillingCycle {
  weekly('weekly'),
  monthly('monthly'),
  quarterly('quarterly'),
  yearly('yearly'),
  customDays('custom_days');

  const BillingCycle(this.dbValue);

  final String dbValue;

  static BillingCycle fromDbValue(String value) => switch (value) {
    'weekly' => BillingCycle.weekly,
    'monthly' => BillingCycle.monthly,
    'quarterly' => BillingCycle.quarterly,
    'yearly' => BillingCycle.yearly,
    'custom_days' => BillingCycle.customDays,
    _ => throw ArgumentError.value(value, 'value', 'Unknown BillingCycle'),
  };
}

enum BillingChannel {
  alipay('alipay'),
  wechatPay('wechat_pay'),
  googlePlay('google_play'),
  appleIap('apple_iap'),
  creditCard('credit_card'),
  bankDebit('bank_debit'),
  paypal('paypal'),
  webStripe('web_stripe'),
  other('other');

  const BillingChannel(this.dbValue);

  final String dbValue;

  static BillingChannel fromDbValue(String value) => switch (value) {
    'alipay' => BillingChannel.alipay,
    'wechat_pay' => BillingChannel.wechatPay,
    'google_play' => BillingChannel.googlePlay,
    'apple_iap' => BillingChannel.appleIap,
    'credit_card' => BillingChannel.creditCard,
    'bank_debit' => BillingChannel.bankDebit,
    'paypal' => BillingChannel.paypal,
    'web_stripe' => BillingChannel.webStripe,
    'other' => BillingChannel.other,
    _ => throw ArgumentError.value(
      value,
      'value',
      'Unknown BillingChannel',
    ),
  };
}

enum SubscriptionCategory {
  ai('ai'),
  streaming('streaming'),
  cloud('cloud'),
  productivity('productivity'),
  music('music'),
  telecom('telecom'),
  fitness('fitness'),
  reading('reading'),
  other('other');

  const SubscriptionCategory(this.dbValue);

  final String dbValue;

  static SubscriptionCategory fromDbValue(String value) => switch (value) {
    'ai' => SubscriptionCategory.ai,
    'streaming' => SubscriptionCategory.streaming,
    'cloud' => SubscriptionCategory.cloud,
    'productivity' => SubscriptionCategory.productivity,
    'music' => SubscriptionCategory.music,
    'telecom' => SubscriptionCategory.telecom,
    'fitness' => SubscriptionCategory.fitness,
    'reading' => SubscriptionCategory.reading,
    'other' => SubscriptionCategory.other,
    _ => throw ArgumentError.value(
      value,
      'value',
      'Unknown SubscriptionCategory',
    ),
  };
}

enum SubscriptionStatus {
  active('active'),
  pendingCancel('pending_cancel'),
  cancelled('cancelled');

  const SubscriptionStatus(this.dbValue);

  final String dbValue;

  static SubscriptionStatus fromDbValue(String value) => switch (value) {
    'active' => SubscriptionStatus.active,
    'pending_cancel' => SubscriptionStatus.pendingCancel,
    'cancelled' => SubscriptionStatus.cancelled,
    _ => throw ArgumentError.value(
      value,
      'value',
      'Unknown SubscriptionStatus',
    ),
  };
}

enum ReminderTargetType {
  subscription('subscription'),
  project('project');

  const ReminderTargetType(this.dbValue);

  final String dbValue;

  static ReminderTargetType fromDbValue(String value) => switch (value) {
    'subscription' => ReminderTargetType.subscription,
    'project' => ReminderTargetType.project,
    _ => throw ArgumentError.value(
      value,
      'value',
      'Unknown ReminderTargetType',
    ),
  };
}

enum ReminderKind {
  subscriptionRenewal('subscription_renewal'),
  subscriptionTrialEnd('subscription_trial_end'),
  projectDeadline('project_deadline'),
  projectUnpaidFollowup('project_unpaid_followup');

  const ReminderKind(this.dbValue);

  final String dbValue;

  static ReminderKind fromDbValue(String value) => switch (value) {
    'subscription_renewal' => ReminderKind.subscriptionRenewal,
    'subscription_trial_end' => ReminderKind.subscriptionTrialEnd,
    'project_deadline' => ReminderKind.projectDeadline,
    'project_unpaid_followup' => ReminderKind.projectUnpaidFollowup,
    _ => throw ArgumentError.value(value, 'value', 'Unknown ReminderKind'),
  };
}

enum ReminderLogStatus {
  scheduled('scheduled'),
  sent('sent'),
  dismissed('dismissed'),
  cancelled('cancelled');

  const ReminderLogStatus(this.dbValue);

  final String dbValue;

  static ReminderLogStatus fromDbValue(String value) => switch (value) {
    'scheduled' => ReminderLogStatus.scheduled,
    'sent' => ReminderLogStatus.sent,
    'dismissed' => ReminderLogStatus.dismissed,
    'cancelled' => ReminderLogStatus.cancelled,
    _ => throw ArgumentError.value(
      value,
      'value',
      'Unknown ReminderLogStatus',
    ),
  };
}

/// Tab 2 workspace preference (persisted offline via WorkModeStorage; not a DB table enum).
enum WorkMode {
  ledger('ledger'),
  claims('claims');

  const WorkMode(this.dbValue);

  final String dbValue;

  static WorkMode fromDbValue(String value) => switch (value) {
    'ledger' => WorkMode.ledger,
    'claims' => WorkMode.claims,
    _ => throw ArgumentError.value(value, 'value', 'Unknown WorkMode'),
  };
}

/// Direction of a personal ledger cash-flow transaction.
enum LedgerTransactionType {
  expense('expense'),
  income('income');

  const LedgerTransactionType(this.dbValue);

  final String dbValue;

  static LedgerTransactionType fromDbValue(String value) => switch (value) {
    'expense' => LedgerTransactionType.expense,
    'income' => LedgerTransactionType.income,
    _ => throw ArgumentError.value(
      value,
      'value',
      'Unknown LedgerTransactionType',
    ),
  };
}

/// 29 stable bookkeeping categories: 23 expense (12 legacy + 11 v3) + 6 income.
enum LedgerCategory {
  // ---- 12 Original Expense categories (kept intact for v2-v4 compatibility) ----
  food('food', LedgerTransactionType.expense),
  transport('transport', LedgerTransactionType.expense),
  shopping('shopping', LedgerTransactionType.expense),
  housing('housing', LedgerTransactionType.expense),
  utilities('utilities', LedgerTransactionType.expense),
  entertainment('entertainment', LedgerTransactionType.expense),
  health('health', LedgerTransactionType.expense),
  education('education', LedgerTransactionType.expense),
  travel('travel', LedgerTransactionType.expense),
  subscription('subscription', LedgerTransactionType.expense),
  social('social', LedgerTransactionType.expense),
  otherExpense('other_expense', LedgerTransactionType.expense),

  // ---- 11 v3 Expense categories ----
  transfer('transfer', LedgerTransactionType.expense),
  daily('daily', LedgerTransactionType.expense),
  service('service', LedgerTransactionType.expense),
  consumption('consumption', LedgerTransactionType.expense),
  telecom('telecom', LedgerTransactionType.expense),
  redPacket('red_packet', LedgerTransactionType.expense),
  investExpense('invest_expense', LedgerTransactionType.expense),
  repayment('repayment', LedgerTransactionType.expense),
  beauty('beauty', LedgerTransactionType.expense),
  parenting('parenting', LedgerTransactionType.expense),
  pets('pets', LedgerTransactionType.expense),

  // ---- 6 Income categories ----
  salary('salary', LedgerTransactionType.income),
  bonus('bonus', LedgerTransactionType.income),
  reimbursementIn('reimbursement_in', LedgerTransactionType.income),
  investment('investment', LedgerTransactionType.income),
  sideIncome('side_income', LedgerTransactionType.income),
  otherIncome('other_income', LedgerTransactionType.income);

  const LedgerCategory(this.dbValue, this.transactionType);

  final String dbValue;
  final LedgerTransactionType transactionType;

  bool get isExpense => transactionType == LedgerTransactionType.expense;
  bool get isIncome => transactionType == LedgerTransactionType.income;

  static const List<LedgerCategory> expenseCategories = [
    food,
    transport,
    shopping,
    housing,
    utilities,
    entertainment,
    health,
    education,
    travel,
    subscription,
    social,
    transfer,
    daily,
    service,
    consumption,
    telecom,
    redPacket,
    investExpense,
    repayment,
    beauty,
    parenting,
    pets,
    otherExpense,
  ];

  /// Exact 21-item category order presented in the v3 quick calculator keypad.
  static const List<LedgerCategory> calculatorExpenseCategories = [
    transfer,
    daily,
    service,
    consumption,
    food,
    shopping,
    housing,
    transport,
    telecom,
    entertainment,
    health,
    education,
    redPacket,
    travel,
    investExpense,
    repayment,
    beauty,
    parenting,
    social,
    pets,
    otherExpense,
  ];

  static const List<LedgerCategory> incomeCategories = [
    salary,
    bonus,
    reimbursementIn,
    investment,
    sideIncome,
    otherIncome,
  ];

  static LedgerCategory fromDbValue(String value) => switch (value) {
    'food' => LedgerCategory.food,
    'transport' => LedgerCategory.transport,
    'shopping' => LedgerCategory.shopping,
    'housing' => LedgerCategory.housing,
    'utilities' => LedgerCategory.utilities,
    'entertainment' => LedgerCategory.entertainment,
    'health' => LedgerCategory.health,
    'education' => LedgerCategory.education,
    'travel' => LedgerCategory.travel,
    'subscription' => LedgerCategory.subscription,
    'social' => LedgerCategory.social,
    'other_expense' => LedgerCategory.otherExpense,
    'transfer' => LedgerCategory.transfer,
    'daily' => LedgerCategory.daily,
    'service' => LedgerCategory.service,
    'consumption' => LedgerCategory.consumption,
    'telecom' => LedgerCategory.telecom,
    'red_packet' => LedgerCategory.redPacket,
    'invest_expense' => LedgerCategory.investExpense,
    'repayment' => LedgerCategory.repayment,
    'beauty' => LedgerCategory.beauty,
    'parenting' => LedgerCategory.parenting,
    'pets' => LedgerCategory.pets,
    'salary' => LedgerCategory.salary,
    'bonus' => LedgerCategory.bonus,
    'reimbursement_in' => LedgerCategory.reimbursementIn,
    'investment' => LedgerCategory.investment,
    'side_income' => LedgerCategory.sideIncome,
    'other_income' => LedgerCategory.otherIncome,
    _ => throw ArgumentError.value(value, 'value', 'Unknown LedgerCategory'),
  };
}

/// Type of a lightweight reimbursement / IOU settlement record.
enum SettlementKind {
  reimburse('reimburse'),
  lend('lend'),
  borrow('borrow');

  const SettlementKind(this.dbValue);

  final String dbValue;

  static SettlementKind fromDbValue(String value) => switch (value) {
    'reimburse' => SettlementKind.reimburse,
    'lend' => SettlementKind.lend,
    'borrow' => SettlementKind.borrow,
    _ => throw ArgumentError.value(value, 'value', 'Unknown SettlementKind'),
  };
}

/// Lifecycle state of a settlement record (`open` vs `settled`).
enum SettlementStatus {
  open('open'),
  settled('settled');

  const SettlementStatus(this.dbValue);

  final String dbValue;

  static SettlementStatus fromDbValue(String value) => switch (value) {
    'open' => SettlementStatus.open,
    'settled' => SettlementStatus.settled,
    _ => throw ArgumentError.value(value, 'value', 'Unknown SettlementStatus'),
  };
}

/// Lightweight payment account tags (zero mandatory double-entry setup friction).
enum PaymentAccount {
  wechat('wechat'),
  alipay('alipay'),
  bankCard('bank_card'),
  creditCard('credit_card'),
  cash('cash'),
  other('other');

  const PaymentAccount(this.dbValue);

  final String dbValue;

  static PaymentAccount fromDbValue(String value) => switch (value) {
    'wechat' => PaymentAccount.wechat,
    'alipay' => PaymentAccount.alipay,
    'bank_card' => PaymentAccount.bankCard,
    'credit_card' => PaymentAccount.creditCard,
    'cash' => PaymentAccount.cash,
    'other' => PaymentAccount.other,
    _ => throw ArgumentError.value(value, 'value', 'Unknown PaymentAccount'),
  };
}

/// Origin channel of a ledger transaction persisted in
/// `ledger_transactions.import_source` and `import_batches.source`.
enum LedgerImportSource {
  manual('manual'),
  wechat('wechat'),
  alipay('alipay'),
  bank('bank');

  const LedgerImportSource(this.dbValue);

  final String dbValue;

  bool get isImported => this != LedgerImportSource.manual;

  static LedgerImportSource fromDbValue(String value) => switch (value) {
    'manual' => LedgerImportSource.manual,
    'wechat' => LedgerImportSource.wechat,
    'alipay' => LedgerImportSource.alipay,
    'bank' => LedgerImportSource.bank,
    _ => throw ArgumentError.value(
      value,
      'value',
      'Unknown LedgerImportSource',
    ),
  };
}
