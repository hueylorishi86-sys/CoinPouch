import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:coinpouch/core/database/app_database.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/core/security/attachment_vault.dart';
import 'package:coinpouch/core/security/encrypted_backup_service.dart';
import 'package:coinpouch/core/security/pbkdf2.dart';
import 'package:coinpouch/features/bill_import/domain/bill_import_models.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite;

/// Creates an authentic Schema v1 encrypted SQLCipher v4 database file on disk
/// with all 6 tables, 10 table indexes, 2 custom indexes, 2 triggers, and
/// realistic seed rows across every v1 table.
void _createAuthenticV1SqlCipherDatabase({
  required String dbPath,
  required String hexKey256,
  required String projectId,
  required String expenseId,
  required String attachmentId,
  required String subscriptionId,
  required String reminderId,
  required int nowMs,
  required int dayMs,
  required String sha256Hex,
}) {
  final rawDb = sqlite.sqlite3.open(dbPath);
  try {
    configureSqlCipherRawDb(rawDb, hexKey256);

    // Exact Schema v1 tables matching Drift v1 generation.
    rawDb.execute('''
      CREATE TABLE reimbursement_projects (
        id TEXT NOT NULL PRIMARY KEY,
        title TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'draft',
        base_currency TEXT NOT NULL,
        budget_minor INTEGER NULL,
        deadline_at INTEGER NULL,
        submitted_at INTEGER NULL,
        reimbursed_at INTEGER NULL,
        deadline_remind_days INTEGER NOT NULL DEFAULT 3,
        unpaid_follow_up_days INTEGER NOT NULL DEFAULT 15,
        notes TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        CHECK (status IN ('draft', 'pending', 'submitted', 'reimbursed')),
        CHECK (budget_minor IS NULL OR budget_minor >= 0),
        CHECK (length(base_currency) = 3),
        CHECK (deadline_remind_days >= 0 AND deadline_remind_days <= 90),
        CHECK (unpaid_follow_up_days >= 1 AND unpaid_follow_up_days <= 180)
      );
    ''');

    rawDb.execute('''
      CREATE TABLE expense_items (
        id TEXT NOT NULL PRIMARY KEY,
        project_id TEXT NOT NULL REFERENCES reimbursement_projects (id) ON UPDATE CASCADE ON DELETE RESTRICT,
        amount_minor INTEGER NOT NULL,
        currency TEXT NOT NULL,
        exchange_rate_micros INTEGER NOT NULL DEFAULT 1000000,
        converted_amount_minor INTEGER NOT NULL,
        incurred_at INTEGER NOT NULL,
        merchant TEXT NOT NULL DEFAULT '',
        merchant_normalized TEXT NOT NULL DEFAULT '',
        category TEXT NOT NULL DEFAULT 'other',
        invoice_number TEXT NULL,
        invoice_code TEXT NULL,
        invoice_number_normalized TEXT NULL,
        ocr_raw_text TEXT NULL,
        ocr_verified INTEGER NOT NULL DEFAULT 0 CHECK (ocr_verified IN (0, 1)),
        duplicate_warning_dismissed INTEGER NOT NULL DEFAULT 0 CHECK (duplicate_warning_dismissed IN (0, 1)),
        notes TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        CHECK (amount_minor > 0),
        CHECK (exchange_rate_micros > 0),
        CHECK (converted_amount_minor >= 0),
        CHECK (length(currency) = 3),
        CHECK (category IN ('transport', 'meal', 'lodging', 'office', 'telecom', 'other'))
      );
    ''');

    rawDb.execute('''
      CREATE TABLE attachment_files (
        id TEXT NOT NULL PRIMARY KEY,
        expense_id TEXT NOT NULL REFERENCES expense_items (id) ON UPDATE CASCADE ON DELETE CASCADE,
        file_type TEXT NOT NULL,
        mime_type TEXT NOT NULL,
        local_rel_path TEXT NOT NULL,
        original_filename TEXT NOT NULL DEFAULT '',
        sha256_hash TEXT NOT NULL,
        file_size_bytes INTEGER NOT NULL,
        page_count INTEGER NOT NULL DEFAULT 1,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        CHECK (file_type IN ('image', 'pdf')),
        CHECK (file_size_bytes > 0),
        CHECK (page_count >= 1),
        CHECK (length(sha256_hash) = 64)
      );
    ''');

    rawDb.execute('''
      CREATE TABLE subscriptions (
        id TEXT NOT NULL PRIMARY KEY,
        name TEXT NOT NULL,
        template_key TEXT NULL,
        provider_channel TEXT NOT NULL DEFAULT 'other',
        category TEXT NOT NULL DEFAULT 'other',
        amount_minor INTEGER NOT NULL,
        currency TEXT NOT NULL,
        billing_cycle TEXT NOT NULL,
        custom_cycle_days INTEGER NULL,
        anchor_day_of_month INTEGER NOT NULL,
        next_billing_at INTEGER NOT NULL,
        is_trial INTEGER NOT NULL DEFAULT 0 CHECK (is_trial IN (0, 1)),
        trial_ends_at INTEGER NULL,
        status TEXT NOT NULL DEFAULT 'active',
        remind_days_json TEXT NOT NULL DEFAULT '[3,1,0]',
        reminder_hour INTEGER NOT NULL DEFAULT 9,
        reminder_minute INTEGER NOT NULL DEFAULT 0,
        cancel_guide_note TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        CHECK (amount_minor >= 0),
        CHECK (length(currency) = 3),
        CHECK (billing_cycle IN ('weekly', 'monthly', 'quarterly', 'yearly', 'custom_days')),
        CHECK ((billing_cycle = 'custom_days' AND custom_cycle_days IS NOT NULL AND custom_cycle_days >= 1 AND custom_cycle_days <= 3650) OR (billing_cycle != 'custom_days' AND custom_cycle_days IS NULL)),
        CHECK (anchor_day_of_month >= 1 AND anchor_day_of_month <= 31),
        CHECK (status IN ('active', 'pending_cancel', 'cancelled')),
        CHECK (reminder_hour >= 0 AND reminder_hour <= 23),
        CHECK (reminder_minute >= 0 AND reminder_minute <= 59),
        CHECK (is_trial = 0 OR trial_ends_at IS NOT NULL)
      );
    ''');

    rawDb.execute('''
      CREATE TABLE reminder_logs (
        id TEXT NOT NULL PRIMARY KEY,
        notification_id INTEGER NOT NULL,
        target_type TEXT NOT NULL,
        target_id TEXT NOT NULL,
        reminder_kind TEXT NOT NULL,
        offset_days INTEGER NOT NULL,
        cycle_anchor_at INTEGER NOT NULL,
        scheduled_at INTEGER NOT NULL,
        triggered_at INTEGER NULL,
        status TEXT NOT NULL DEFAULT 'scheduled',
        created_at INTEGER NOT NULL,
        CHECK (notification_id > 0),
        CHECK (target_type IN ('subscription', 'project')),
        CHECK (reminder_kind IN ('subscription_renewal', 'subscription_trial_end', 'project_deadline', 'project_unpaid_followup')),
        CHECK (status IN ('scheduled', 'sent', 'dismissed', 'cancelled'))
      );
    ''');

    rawDb.execute('''
      CREATE TABLE exchange_rates (
        from_currency TEXT NOT NULL,
        to_currency TEXT NOT NULL,
        rate_micros INTEGER NOT NULL,
        is_user_override INTEGER NOT NULL DEFAULT 0 CHECK (is_user_override IN (0, 1)),
        updated_at INTEGER NOT NULL,
        PRIMARY KEY (from_currency, to_currency),
        CHECK (length(from_currency) = 3),
        CHECK (length(to_currency) = 3),
        CHECK (rate_micros > 0)
      );
    ''');

    // Exact Schema v1 indexes and triggers.
    rawDb.execute(
      'CREATE INDEX idx_projects_status_deadline ON reimbursement_projects (status, deadline_at);',
    );
    rawDb.execute(
      'CREATE INDEX idx_projects_updated_at ON reimbursement_projects (updated_at);',
    );
    rawDb.execute(
      'CREATE INDEX idx_expenses_project_date ON expense_items (project_id, incurred_at, created_at);',
    );
    rawDb.execute(
      'CREATE INDEX idx_expenses_dup_fingerprint ON expense_items (incurred_at, amount_minor, currency);',
    );
    rawDb.execute(
      'CREATE INDEX idx_attachments_expense_sort ON attachment_files (expense_id, sort_order, created_at);',
    );
    rawDb.execute(
      'CREATE INDEX idx_attachments_sha256 ON attachment_files (sha256_hash);',
    );
    rawDb.execute(
      'CREATE INDEX idx_subscriptions_status_next_billing ON subscriptions (status, next_billing_at);',
    );
    rawDb.execute(
      'CREATE INDEX idx_subscriptions_trial ON subscriptions (is_trial, status, trial_ends_at);',
    );
    rawDb.execute(
      'CREATE INDEX idx_reminder_status_scheduled ON reminder_logs (status, scheduled_at);',
    );
    rawDb.execute(
      'CREATE INDEX idx_reminder_target ON reminder_logs (target_type, target_id);',
    );
    rawDb.execute('''
      CREATE INDEX idx_expenses_invoice_norm
      ON expense_items (invoice_number_normalized)
      WHERE invoice_number_normalized IS NOT NULL;
    ''');
    rawDb.execute('''
      CREATE UNIQUE INDEX ux_reminder_dedup
      ON reminder_logs (
        target_type, target_id, reminder_kind, cycle_anchor_at, offset_days
      );
    ''');
    rawDb.execute('''
      CREATE TRIGGER trg_delete_project_reminders
      AFTER DELETE ON reimbursement_projects
      BEGIN
        DELETE FROM reminder_logs
        WHERE target_type = 'project' AND target_id = OLD.id;
      END;
    ''');
    rawDb.execute('''
      CREATE TRIGGER trg_delete_subscription_reminders
      AFTER DELETE ON subscriptions
      BEGIN
        DELETE FROM reminder_logs
        WHERE target_type = 'subscription' AND target_id = OLD.id;
      END;
    ''');

    // Seed all 6 v1 tables.
    rawDb.execute(
      '''
      INSERT INTO reimbursement_projects
        (id, title, status, base_currency, budget_minor, deadline_at, notes, created_at, updated_at)
      VALUES (?, ?, 'pending', 'CNY', 500000, ?, 'Q4 Shanghai travel', ?, ?)
      ''',
      [projectId, 'Shanghai Q4 Trip', dayMs + 86400000 * 3, nowMs, nowMs],
    );

    rawDb.execute(
      '''
      INSERT INTO expense_items
        (id, project_id, amount_minor, currency, exchange_rate_micros, converted_amount_minor,
         incurred_at, merchant, merchant_normalized, category, invoice_number,
         invoice_number_normalized, ocr_verified, notes, created_at, updated_at)
      VALUES (?, ?, 92000, 'CNY', 1000000, 92000, ?, 'JI Hotel Hongqiao', 'jihotelhongqiao',
              'lodging', '26312000000188219402', '26312000000188219402', 1, '2 nights', ?, ?)
      ''',
      [expenseId, projectId, dayMs, nowMs, nowMs],
    );

    rawDb.execute(
      '''
      INSERT INTO attachment_files
        (id, expense_id, file_type, mime_type, local_rel_path, original_filename,
         sha256_hash, file_size_bytes, page_count, sort_order, created_at)
      VALUES (?, ?, 'pdf', 'application/pdf', 'vault/2026/12/hotel.pdf', 'hotel.pdf',
              ?, 4096, 1, 0, ?)
      ''',
      [attachmentId, expenseId, sha256Hex, nowMs],
    );

    rawDb.execute(
      '''
      INSERT INTO subscriptions
        (id, name, template_key, provider_channel, category, amount_minor, currency,
         billing_cycle, anchor_day_of_month, next_billing_at, is_trial, status,
         remind_days_json, reminder_hour, reminder_minute, notes, created_at, updated_at)
      VALUES (?, 'ChatGPT Plus', 'chatgpt_plus', 'web_stripe', 'ai', 2000, 'USD',
              'monthly', 28, ?, 0, 'active', '[3,1,0]', 9, 0, 'Work AI', ?, ?)
      ''',
      [subscriptionId, dayMs, nowMs, nowMs],
    );

    rawDb.execute(
      '''
      INSERT INTO reminder_logs
        (id, notification_id, target_type, target_id, reminder_kind, offset_days,
         cycle_anchor_at, scheduled_at, status, created_at)
      VALUES (?, 70001, 'subscription', ?, 'subscription_renewal', 3, ?, ?, 'scheduled', ?)
      ''',
      [reminderId, subscriptionId, dayMs, nowMs, nowMs],
    );

    rawDb.execute(
      '''
      INSERT INTO exchange_rates
        (from_currency, to_currency, rate_micros, is_user_override, updated_at)
      VALUES ('USD', 'CNY', 7250000, 1, ?)
      ''',
      [nowMs],
    );

    rawDb.execute('PRAGMA user_version = 1;');
  } finally {
    rawDb.close();
  }
}

/// Creates an authentic Schema v2 encrypted SQLCipher v4 database file on disk
/// with all 8 v2 tables (specifically `ledger_transactions` WITHOUT the 4 v3
/// import columns and WITHOUT `import_batches`), all v2 indexes & triggers, and
/// realistic seed rows across all 8 tables.
void _createAuthenticV2SqlCipherDatabase({
  required String dbPath,
  required String hexKey256,
  required String projectId,
  required String expenseId,
  required String attachmentId,
  required String subscriptionId,
  required String reminderId,
  required String ledgerTxSubId,
  required String ledgerTxExpId,
  required String ledgerTxManualId,
  required int nowMs,
  required int dayMs,
  required String sha256Hex,
}) {
  _createAuthenticV1SqlCipherDatabase(
    dbPath: dbPath,
    hexKey256: hexKey256,
    projectId: projectId,
    expenseId: expenseId,
    attachmentId: attachmentId,
    subscriptionId: subscriptionId,
    reminderId: reminderId,
    nowMs: nowMs,
    dayMs: dayMs,
    sha256Hex: sha256Hex,
  );

  final rawDb = sqlite.sqlite3.open(dbPath);
  try {
    configureSqlCipherRawDb(rawDb, hexKey256);

    rawDb.execute('''
      CREATE TABLE ledger_transactions (
        id TEXT NOT NULL PRIMARY KEY,
        type TEXT NOT NULL,
        category TEXT NOT NULL,
        amount_minor INTEGER NOT NULL,
        currency TEXT NOT NULL,
        base_currency TEXT NOT NULL,
        exchange_rate_micros INTEGER NOT NULL DEFAULT 1000000,
        converted_amount_minor INTEGER NOT NULL,
        account TEXT NOT NULL DEFAULT 'other',
        occurred_at INTEGER NOT NULL,
        merchant TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        is_reimbursable INTEGER NOT NULL DEFAULT 0 CHECK (is_reimbursable IN (0, 1)),
        linked_expense_id TEXT NULL REFERENCES expense_items (id) ON UPDATE CASCADE ON DELETE SET NULL,
        linked_subscription_id TEXT NULL REFERENCES subscriptions (id) ON UPDATE CASCADE ON DELETE SET NULL,
        subscription_cycle_date_utc INTEGER NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        CHECK (type IN ('expense', 'income')),
        CHECK ((type = 'expense' AND category IN ('food', 'transport', 'shopping', 'housing', 'utilities', 'entertainment', 'health', 'education', 'travel', 'subscription', 'social', 'other_expense')) OR (type = 'income' AND category IN ('salary', 'bonus', 'reimbursement_in', 'investment', 'side_income', 'other_income'))),
        CHECK (amount_minor > 0),
        CHECK (length(currency) = 3),
        CHECK (length(base_currency) = 3),
        CHECK (exchange_rate_micros > 0),
        CHECK (converted_amount_minor >= 0),
        CHECK (account IN ('wechat', 'alipay', 'bank_card', 'credit_card', 'cash', 'other')),
        CHECK (is_reimbursable = 0 OR type = 'expense'),
        CHECK (linked_expense_id IS NULL OR type = 'expense'),
        CHECK (linked_subscription_id IS NULL OR type = 'expense'),
        CHECK (linked_subscription_id IS NULL OR subscription_cycle_date_utc IS NOT NULL)
      );
    ''');

    rawDb.execute('''
      CREATE TABLE monthly_budgets (
        year_month TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT '__total__',
        currency TEXT NOT NULL,
        budget_minor INTEGER NOT NULL,
        exclude_reimbursable INTEGER NOT NULL DEFAULT 1 CHECK (exclude_reimbursable IN (0, 1)),
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        PRIMARY KEY (year_month, category),
        CHECK (length(year_month) = 7),
        CHECK (category = '__total__' OR category IN ('food', 'transport', 'shopping', 'housing', 'utilities', 'entertainment', 'health', 'education', 'travel', 'subscription', 'social', 'other_expense')),
        CHECK (length(currency) = 3),
        CHECK (budget_minor >= 0)
      );
    ''');

    rawDb.execute(
      'CREATE INDEX idx_ledger_occurred_type ON ledger_transactions (occurred_at, type, created_at);',
    );
    rawDb.execute(
      'CREATE INDEX idx_ledger_category_date ON ledger_transactions (category, occurred_at);',
    );
    rawDb.execute(
      'CREATE INDEX idx_ledger_account_date ON ledger_transactions (account, occurred_at);',
    );
    rawDb.execute(
      'CREATE INDEX idx_ledger_reimbursable ON ledger_transactions (is_reimbursable, linked_expense_id, occurred_at);',
    );
    rawDb.execute(
      'CREATE INDEX idx_budgets_year_month ON monthly_budgets (year_month);',
    );
    rawDb.execute('''
      CREATE UNIQUE INDEX ux_ledger_sub_cycle
      ON ledger_transactions (linked_subscription_id, subscription_cycle_date_utc)
      WHERE linked_subscription_id IS NOT NULL
        AND subscription_cycle_date_utc IS NOT NULL;
    ''');
    rawDb.execute('''
      CREATE UNIQUE INDEX ux_ledger_linked_expense
      ON ledger_transactions (linked_expense_id)
      WHERE linked_expense_id IS NOT NULL;
    ''');
    rawDb.execute('''
      CREATE INDEX idx_ledger_linked_sub
      ON ledger_transactions (linked_subscription_id, occurred_at DESC)
      WHERE linked_subscription_id IS NOT NULL;
    ''');

    rawDb.execute(
      '''
      INSERT INTO ledger_transactions
        (id, type, category, amount_minor, currency, base_currency, exchange_rate_micros,
         converted_amount_minor, account, occurred_at, merchant, notes, is_reimbursable,
         linked_expense_id, linked_subscription_id, subscription_cycle_date_utc, created_at, updated_at)
      VALUES (?, 'expense', 'subscription', 2000, 'USD', 'CNY', 7250000, 14500, 'credit_card',
              ?, 'OpenAI', 'v2 sub row', 0, NULL, ?, ?, ?, ?)
      ''',
      [ledgerTxSubId, dayMs, subscriptionId, dayMs, nowMs, nowMs],
    );

    rawDb.execute(
      '''
      INSERT INTO ledger_transactions
        (id, type, category, amount_minor, currency, base_currency, exchange_rate_micros,
         converted_amount_minor, account, occurred_at, merchant, notes, is_reimbursable,
         linked_expense_id, linked_subscription_id, subscription_cycle_date_utc, created_at, updated_at)
      VALUES (?, 'expense', 'travel', 92000, 'CNY', 'CNY', 1000000, 92000, 'wechat',
              ?, 'JI Hotel Hongqiao', 'v2 claim row', 1, ?, NULL, NULL, ?, ?)
      ''',
      [ledgerTxExpId, dayMs, expenseId, nowMs + 1, nowMs + 1],
    );

    rawDb.execute(
      '''
      INSERT INTO ledger_transactions
        (id, type, category, amount_minor, currency, base_currency, exchange_rate_micros,
         converted_amount_minor, account, occurred_at, merchant, notes, is_reimbursable,
         linked_expense_id, linked_subscription_id, subscription_cycle_date_utc, created_at, updated_at)
      VALUES (?, 'expense', 'food', 1850, 'CNY', 'CNY', 1000000, 1850, 'alipay',
              ?, 'Luckin Coffee', 'v2 manual row', 0, NULL, NULL, NULL, ?, ?)
      ''',
      [ledgerTxManualId, dayMs, nowMs + 2, nowMs + 2],
    );

    rawDb.execute(
      '''
      INSERT INTO monthly_budgets
        (year_month, category, currency, budget_minor, exclude_reimbursable, created_at, updated_at)
      VALUES ('2026-12', '__total__', 'CNY', 380000, 1, ?, ?)
      ''',
      [nowMs, nowMs],
    );

    rawDb.execute('PRAGMA user_version = 2;');
  } finally {
    rawDb.close();
  }
}

/// Builds a genuine Schema v1 encrypted `.lgbk` archive (missing v2 table keys).
Uint8List _buildLegacyV1BackupArchive({
  required String passphrase,
  required Map<String, Object?> v1PayloadJson,
  int iterations = 1500,
}) {
  final plaintextJson = utf8.encode(jsonEncode(v1PayloadJson));
  final compressed = Uint8List.fromList(gzip.encode(plaintextJson));
  final salt = generateSecureRandomBytes(16);
  final nonce = generateSecureRandomBytes(16);
  final derived = pbkdf2HmacSha256(
    password: utf8.encode(passphrase),
    salt: salt,
    iterations: iterations,
    keyLength: 64,
  );
  final encKey = derived.sublist(0, 32);
  final macKey = derived.sublist(32, 64);
  final ciphertext = ctrHmacSha256Transform(
    encKey: encKey,
    nonce: nonce,
    input: compressed,
  );

  const headerLen = 41;
  final authLen = headerLen + ciphertext.length;
  final out = Uint8List(authLen + 32);
  out.setRange(0, 4, const [0x4C, 0x47, 0x42, 0x4B]); // 'LGBK'
  out[4] = 1;
  ByteData.sublistView(out, 5, 9).setUint32(0, iterations, Endian.big);
  out.setRange(9, 25, salt);
  out.setRange(25, 41, nonce);
  out.setRange(41, authLen, ciphertext);
  final tag = Hmac(sha256, macKey).convert(Uint8List.sublistView(out, 0, authLen)).bytes;
  out.setRange(authLen, out.length, tag);
  return out;
}

void main() {
  const projectId = '11111111-1111-4111-8111-111111111111';
  const expenseId = '22222222-2222-4222-8222-222222222222';
  const attachmentId = '33333333-3333-4333-8333-333333333333';
  const subscriptionId = '44444444-4444-4444-8444-444444444444';
  const reminderId = '55555555-5555-4555-8555-555555555555';
  const ledgerTxSubId = '66666666-6666-4666-8666-666666666661';
  const ledgerTxExpId = '66666666-6666-4666-8666-666666666662';
  const ledgerTxDupId = '66666666-6666-4666-8666-666666666663';
  const ledgerTxIncomeId = '66666666-6666-4666-8666-666666666664';

  final nowMs = DateTime.utc(2026, 12, 28, 9, 0).millisecondsSinceEpoch;
  final dayMs = DateTime.utc(2026, 12, 28).millisecondsSinceEpoch;
  final nextCycleMs = DateTime.utc(2027, 1, 28).millisecondsSinceEpoch;
  final sha256Hex = 'a' * 64;
  final hexKey256 = '0123456789abcdef' * 4;

  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('Domain v2 Enums, Entities & Exceptions', () {
    test('roundtrips WorkMode, LedgerTransactionType, LedgerCategory (12+6), PaymentAccount', () {
      expect(WorkMode.values.length, equals(2));
      for (final mode in WorkMode.values) {
        expect(WorkMode.fromDbValue(mode.dbValue), equals(mode));
      }
      expect(() => WorkMode.fromDbValue('invalid'), throwsArgumentError);

      expect(LedgerTransactionType.values.length, equals(2));
      for (final type in LedgerTransactionType.values) {
        expect(LedgerTransactionType.fromDbValue(type.dbValue), equals(type));
      }
      expect(() => LedgerTransactionType.fromDbValue('transfer'), throwsArgumentError);

      expect(LedgerCategory.expenseCategories.length, equals(23));
      expect(LedgerCategory.calculatorExpenseCategories.length, equals(21));
      expect(LedgerCategory.incomeCategories.length, equals(6));
      expect(LedgerCategory.values.length, equals(29));
      for (final cat in LedgerCategory.values) {
        expect(LedgerCategory.fromDbValue(cat.dbValue), equals(cat));
        expect(cat.isExpense, equals(!cat.isIncome));
      }
      expect(
        LedgerCategory.expenseCategories.every((c) => c.isExpense),
        isTrue,
      );
      expect(
        LedgerCategory.incomeCategories.every((c) => c.isIncome),
        isTrue,
      );
      expect(() => LedgerCategory.fromDbValue('unknown_cat'), throwsArgumentError);

      expect(PaymentAccount.values.length, equals(6));
      for (final acc in PaymentAccount.values) {
        expect(PaymentAccount.fromDbValue(acc.dbValue), equals(acc));
      }
      expect(() => PaymentAccount.fromDbValue('crypto'), throwsArgumentError);
    });

    test('LedgerTransaction and MonthlyBudget immutability, getters, copyWith, and exceptions', () {
      final nowUtc = DateTime.utc(2026, 12, 28, 9, 0);
      final dayUtc = DateTime.utc(2026, 12, 28);
      final tx = LedgerTransaction(
        id: ledgerTxSubId,
        type: LedgerTransactionType.expense,
        category: LedgerCategory.subscription,
        amount: Money(amountMinor: 2000, currencyCode: 'USD'),
        exchangeRate: ExchangeRate(
          fromCurrency: 'USD',
          toCurrency: 'CNY',
          rateMicros: 7250000,
        ),
        convertedAmount: Money(amountMinor: 14500, currencyCode: 'CNY'),
        account: PaymentAccount.creditCard,
        occurredAtUtc: dayUtc,
        merchant: 'OpenAI',
        notes: 'ChatGPT Plus',
        isReimbursable: true,
        linkedExpenseId: expenseId,
        linkedSubscriptionId: subscriptionId,
        subscriptionCycleDateUtc: dayUtc,
        createdAtUtc: nowUtc,
        updatedAtUtc: nowUtc,
      );

      expect(tx.isLinkedToClaim, isTrue);
      expect(tx.isFromSubscription, isTrue);
      expect(tx.isFixedSubscriptionSpend, isTrue);

      final cleared = tx.copyWith(
        linkedExpenseId: null,
        linkedSubscriptionId: null,
        subscriptionCycleDateUtc: null,
        category: LedgerCategory.food,
      );
      expect(cleared.linkedExpenseId, isNull);
      expect(cleared.linkedSubscriptionId, isNull);
      expect(cleared.subscriptionCycleDateUtc, isNull);
      expect(cleared.isLinkedToClaim, isFalse);
      expect(cleared.isFromSubscription, isFalse);
      expect(cleared.isFixedSubscriptionSpend, isFalse);
      expect(cleared, isNot(equals(tx)));
      expect(tx == tx.copyWith(), isTrue);
      expect(tx.hashCode, equals(tx.copyWith().hashCode));

      final totalBudget = MonthlyBudget(
        yearMonth: MonthlyBudget.formatYearMonth(2026, 5),
        budget: Money(amountMinor: 300000, currencyCode: 'CNY'),
        createdAtUtc: nowUtc,
        updatedAtUtc: nowUtc,
      );
      expect(totalBudget.yearMonth, equals('2026-05'));
      expect(MonthlyBudget.yearMonthPattern.hasMatch(totalBudget.yearMonth), isTrue);
      expect(totalBudget.isTotalBudget, isTrue);
      expect(totalBudget.category, isNull);
      expect(totalBudget.excludeReimbursable, isTrue);

      final foodBudget = totalBudget.copyWith(
        categoryKey: LedgerCategory.food.dbValue,
        excludeReimbursable: false,
      );
      expect(foodBudget.isTotalBudget, isFalse);
      expect(foodBudget.category, equals(LedgerCategory.food));
      expect(foodBudget.excludeReimbursable, isFalse);
      expect(foodBudget, isNot(equals(totalBudget)));

      const syncEx = InvalidSubscriptionSyncException('Cancelled subscription');
      const promoEx = InvalidLedgerPromotionException('Income cannot be promoted');
      expect(syncEx, isA<DomainException>());
      expect(promoEx, isA<DomainException>());
    });
  });

  group('SQLCipher Schema v1 -> v2 Migration (MIG-01..MIG-04)', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('coinpouch_mig_v2_');
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
      'MIG-01: upgrades real on-disk SQLCipher v1 database to v2 with 100% data retention',
      () async {
        // Production DB filename is coinpouch_v1.db (migrated from leakguard_v1.db).
        expect(defaultDatabaseFilename, equals('coinpouch_v1.db'));
        expect(legacyDatabaseFilename, equals('leakguard_v1.db'));

        final dbPath = p.join(tempDir.path, defaultDatabaseFilename);
        _createAuthenticV1SqlCipherDatabase(
          dbPath: dbPath,
          hexKey256: hexKey256,
          projectId: projectId,
          expenseId: expenseId,
          attachmentId: attachmentId,
          subscriptionId: subscriptionId,
          reminderId: reminderId,
          nowMs: nowMs,
          dayMs: dayMs,
          sha256Hex: sha256Hex,
        );

        final db = AppDatabase.openEncryptedAtPath(dbPath, hexKey256);
        addTearDown(db.close);

        expect(db.schemaVersion, equals(6));

        // Opening and querying triggers Drift onUpgrade(1 -> 6).
        final userVersion = await db.customSelect('PRAGMA user_version;').getSingle();
        expect(userVersion.read<int>('user_version'), equals(6));

        final integrity = await db.customSelect('PRAGMA integrity_check;').getSingle();
        expect(integrity.data.values.first, equals('ok'));

        final fkErrors = await db.customSelect('PRAGMA foreign_key_check;').get();
        expect(fkErrors, isEmpty);

        // Verify ALL 6 pre-existing v1 tables retained 100% of rows & fields.
        final projects = await db.claimsDao.getAllProjects();
        expect(projects, hasLength(1));
        expect(projects.single.id, equals(projectId));
        expect(projects.single.title, equals('Shanghai Q4 Trip'));
        expect(projects.single.status, equals(ProjectStatus.pending));
        expect(projects.single.budgetMinor, equals(500000));

        final expenses = await db.claimsDao.getExpensesForProject(projectId);
        expect(expenses, hasLength(1));
        expect(expenses.single.id, equals(expenseId));
        expect(expenses.single.amountMinor, equals(92000));
        expect(expenses.single.invoiceNumberNormalized, equals('26312000000188219402'));
        expect(expenses.single.ocrVerified, isTrue);

        final attachments = await db.claimsDao.getAttachmentsForExpense(expenseId);
        expect(attachments, hasLength(1));
        expect(attachments.single.id, equals(attachmentId));
        expect(attachments.single.sha256Hash, equals(sha256Hex));

        final subs = await db.subscriptionsDao.getAllSubscriptions();
        expect(subs, hasLength(1));
        expect(subs.single.id, equals(subscriptionId));
        expect(subs.single.name, equals('ChatGPT Plus'));
        expect(subs.single.amountMinor, equals(2000));
        expect(subs.single.remindDaysJson, equals([3, 1, 0]));

        final reminders = await db.remindersDao.getScheduledReminders();
        expect(reminders, hasLength(1));
        expect(reminders.single.id, equals(reminderId));
        expect(reminders.single.notificationId, equals(70001));

        final rate = await db.exchangeRatesDao.getRate('USD', 'CNY');
        expect(rate, isNotNull);
        expect(rate!.rateMicros, equals(7250000));
        expect(rate.isUserOverride, isTrue);
      },
    );

    test(
      'MIG-02: post-upgrade v2 tables enforce CHECK constraints, ux_ledger_sub_cycle, ux_ledger_linked_expense, ON DELETE SET NULL, and LedgerDao ops',
      () async {
        final dbPath = p.join(tempDir.path, defaultDatabaseFilename);
        _createAuthenticV1SqlCipherDatabase(
          dbPath: dbPath,
          hexKey256: hexKey256,
          projectId: projectId,
          expenseId: expenseId,
          attachmentId: attachmentId,
          subscriptionId: subscriptionId,
          reminderId: reminderId,
          nowMs: nowMs,
          dayMs: dayMs,
          sha256Hex: sha256Hex,
        );

        final db = AppDatabase.openEncryptedAtPath(dbPath, hexKey256);
        addTearDown(db.close);

        // 1. Insert monthly budgets via LedgerDao.
        await db.ledgerDao.upsertMonthlyBudget(
          MonthlyBudgetsCompanion.insert(
            yearMonth: '2026-12',
            currency: 'CNY',
            budgetMinor: 300000,
            createdAt: nowMs,
            updatedAt: nowMs,
          ),
        );
        await db.ledgerDao.upsertBudget(
          MonthlyBudgetsCompanion.insert(
            yearMonth: '2026-12',
            category: Value(LedgerCategory.food.dbValue),
            currency: 'CNY',
            budgetMinor: 120000,
            excludeReimbursable: const Value(false),
            createdAt: nowMs,
            updatedAt: nowMs,
          ),
        );

        final budgets = await db.ledgerDao.watchBudgetsForMonth('2026-12').first;
        expect(budgets, hasLength(2));
        final totalBudget = await db.ledgerDao.getBudget(
          '2026-12',
          MonthlyBudget.totalCategoryKey,
        );
        expect(totalBudget, isNotNull);
        expect(totalBudget!.budgetMinor, equals(300000));
        expect(totalBudget.excludeReimbursable, isTrue);

        // Upsert updates existing budget cleanly.
        await db.ledgerDao.upsertMonthlyBudget(
          MonthlyBudgetsCompanion.insert(
            yearMonth: '2026-12',
            currency: 'CNY',
            budgetMinor: 350000,
            createdAt: nowMs,
            updatedAt: nowMs + 1000,
          ),
        );
        final updatedBudget = await db.ledgerDao.getBudget(
          '2026-12',
          MonthlyBudget.totalCategoryKey,
        );
        expect(updatedBudget!.budgetMinor, equals(350000));

        // 2. Insert ledger transactions referencing pre-existing v1 subscription & expense.
        await db.ledgerDao.insertTransaction(
          LedgerTransactionsCompanion.insert(
            id: ledgerTxSubId,
            type: LedgerTransactionType.expense,
            category: LedgerCategory.subscription,
            amountMinor: 2000,
            currency: 'USD',
            baseCurrency: 'CNY',
            exchangeRateMicros: const Value(7250000),
            convertedAmountMinor: 14500,
            account: const Value(PaymentAccount.creditCard),
            occurredAt: dayMs,
            merchant: const Value('OpenAI'),
            notes: const Value('Dec cycle'),
            linkedSubscriptionId: const Value(subscriptionId),
            subscriptionCycleDateUtc: Value(dayMs),
            createdAt: nowMs,
            updatedAt: nowMs,
          ),
        );

        await db.ledgerDao.insertTransaction(
          LedgerTransactionsCompanion.insert(
            id: ledgerTxExpId,
            type: LedgerTransactionType.expense,
            category: LedgerCategory.travel,
            amountMinor: 92000,
            currency: 'CNY',
            baseCurrency: 'CNY',
            convertedAmountMinor: 92000,
            account: const Value(PaymentAccount.wechat),
            occurredAt: dayMs,
            merchant: const Value('JI Hotel Hongqiao'),
            isReimbursable: const Value(true),
            linkedExpenseId: const Value(expenseId),
            createdAt: nowMs + 10,
            updatedAt: nowMs + 10,
          ),
        );

        await db.ledgerDao.insertTransaction(
          LedgerTransactionsCompanion.insert(
            id: ledgerTxIncomeId,
            type: LedgerTransactionType.income,
            category: LedgerCategory.salary,
            amountMinor: 2000000,
            currency: 'CNY',
            baseCurrency: 'CNY',
            convertedAmountMinor: 2000000,
            account: const Value(PaymentAccount.bankCard),
            occurredAt: nextCycleMs,
            merchant: const Value('Acme Corp'),
            createdAt: nowMs + 20,
            updatedAt: nowMs + 20,
          ),
        );

        // 3. ux_ledger_sub_cycle MUST reject duplicate (subscriptionId, cycleDateUtc).
        await expectLater(
          () => db.ledgerDao.insertTransaction(
            LedgerTransactionsCompanion.insert(
              id: ledgerTxDupId,
              type: LedgerTransactionType.expense,
              category: LedgerCategory.subscription,
              amountMinor: 2000,
              currency: 'USD',
              baseCurrency: 'CNY',
              convertedAmountMinor: 14500,
              occurredAt: dayMs,
              linkedSubscriptionId: const Value(subscriptionId),
              subscriptionCycleDateUtc: Value(dayMs),
              createdAt: nowMs + 30,
              updatedAt: nowMs + 30,
            ),
          ),
          throwsA(isA<sqlite.SqliteException>()),
        );

        // 4. ux_ledger_linked_expense MUST reject duplicate linked_expense_id.
        await expectLater(
          () => db.ledgerDao.insertTransaction(
            LedgerTransactionsCompanion.insert(
              id: ledgerTxDupId,
              type: LedgerTransactionType.expense,
              category: LedgerCategory.travel,
              amountMinor: 92000,
              currency: 'CNY',
              baseCurrency: 'CNY',
              convertedAmountMinor: 92000,
              occurredAt: dayMs,
              isReimbursable: const Value(true),
              linkedExpenseId: const Value(expenseId),
              createdAt: nowMs + 31,
              updatedAt: nowMs + 31,
            ),
          ),
          throwsA(isA<sqlite.SqliteException>()),
        );

        // 5. CHECK constraints reject dirty writes.
        // 5a. Income with expense category 'food'
        await expectLater(
          () => db.ledgerDao.insertTransaction(
            LedgerTransactionsCompanion.insert(
              id: ledgerTxDupId,
              type: LedgerTransactionType.income,
              category: LedgerCategory.food,
              amountMinor: 100,
              currency: 'CNY',
              baseCurrency: 'CNY',
              convertedAmountMinor: 100,
              occurredAt: dayMs,
              createdAt: nowMs,
              updatedAt: nowMs,
            ),
          ),
          throwsA(isA<sqlite.SqliteException>()),
        );
        // 5b. Income marked isReimbursable = true
        await expectLater(
          () => db.ledgerDao.insertTransaction(
            LedgerTransactionsCompanion.insert(
              id: ledgerTxDupId,
              type: LedgerTransactionType.income,
              category: LedgerCategory.salary,
              amountMinor: 100,
              currency: 'CNY',
              baseCurrency: 'CNY',
              convertedAmountMinor: 100,
              occurredAt: dayMs,
              isReimbursable: const Value(true),
              createdAt: nowMs,
              updatedAt: nowMs,
            ),
          ),
          throwsA(isA<sqlite.SqliteException>()),
        );
        // 5c. linked_subscription_id without subscription_cycle_date_utc
        await expectLater(
          () => db.ledgerDao.insertTransaction(
            LedgerTransactionsCompanion.insert(
              id: ledgerTxDupId,
              type: LedgerTransactionType.expense,
              category: LedgerCategory.subscription,
              amountMinor: 1000,
              currency: 'USD',
              baseCurrency: 'CNY',
              convertedAmountMinor: 7250,
              occurredAt: dayMs,
              linkedSubscriptionId: const Value(subscriptionId),
              subscriptionCycleDateUtc: const Value(null),
              createdAt: nowMs,
              updatedAt: nowMs,
            ),
          ),
          throwsA(isA<sqlite.SqliteException>()),
        );
        // 5d. amount_minor = 0 rejected
        await expectLater(
          () => db.ledgerDao.insertTransaction(
            LedgerTransactionsCompanion.insert(
              id: ledgerTxDupId,
              type: LedgerTransactionType.expense,
              category: LedgerCategory.food,
              amountMinor: 0,
              currency: 'CNY',
              baseCurrency: 'CNY',
              convertedAmountMinor: 0,
              occurredAt: dayMs,
              createdAt: nowMs,
              updatedAt: nowMs,
            ),
          ),
          throwsA(isA<sqlite.SqliteException>()),
        );
        // 5e. MonthlyBudget invalid category ('salary' is income) rejected
        await expectLater(
          () => db.ledgerDao.upsertBudget(
            MonthlyBudgetsCompanion.insert(
              yearMonth: '2026-12',
              category: Value(LedgerCategory.salary.dbValue),
              currency: 'CNY',
              budgetMinor: 50000,
              createdAt: nowMs,
              updatedAt: nowMs,
            ),
          ),
          throwsA(isA<sqlite.SqliteException>()),
        );

        // 6. Verify LedgerDao reactive & lookup methods.
        final decStart = DateTime.utc(2026, 12, 1).millisecondsSinceEpoch;
        final janStart = DateTime.utc(2027, 1, 1).millisecondsSinceEpoch;
        final decRows = await db.ledgerDao.watchTransactionsInRange(decStart, janStart).first;
        expect(decRows, hasLength(2));
        expect(decRows.first.id, equals(ledgerTxExpId)); // occurredAt DESC, createdAt DESC
        expect(decRows.last.id, equals(ledgerTxSubId));

        final decMonthRows = await db.ledgerDao.watchTransactionsForMonth(2026, 12).first;
        expect(decMonthRows.map((r) => r.id).toList(), equals([ledgerTxExpId, ledgerTxSubId]));

        final subHistory = await db.ledgerDao.watchBySubscriptionId(subscriptionId).first;
        expect(subHistory, hasLength(1));
        expect(subHistory.single.id, equals(ledgerTxSubId));

        final foundCycle = await db.ledgerDao.findBySubCycle(subscriptionId, dayMs);
        expect(foundCycle, isNotNull);
        expect(foundCycle!.id, equals(ledgerTxSubId));

        final foundCycleCanonical = await db.ledgerDao.findBySubscriptionCycle(
          subscriptionId,
          dayMs,
        );
        expect(foundCycleCanonical!.id, equals(ledgerTxSubId));

        final foundExpenseLink = await db.ledgerDao.findByLinkedExpenseId(expenseId);
        expect(foundExpenseLink, isNotNull);
        expect(foundExpenseLink!.id, equals(ledgerTxExpId));

        final cycleKeys = await db.ledgerDao.getLoggedSubscriptionCycleKeys([subscriptionId]);
        expect(cycleKeys, equals({(subscriptionId, dayMs)}));
        expect(await db.ledgerDao.getLoggedSubscriptionCycleKeys(const []), isEmpty);

        // 7. Verify FK ON DELETE SET NULL preserves ledger rows cleanly!
        await db.claimsDao.deleteExpenseById(expenseId);
        final afterExpDelete = await db.ledgerDao.getTransactionById(ledgerTxExpId);
        expect(afterExpDelete, isNotNull);
        expect(afterExpDelete!.amountMinor, equals(92000));
        expect(afterExpDelete.merchant, equals('JI Hotel Hongqiao'));
        expect(afterExpDelete.linkedExpenseId, isNull);

        await db.subscriptionsDao.deleteSubscriptionById(subscriptionId);
        final afterSubDelete = await db.ledgerDao.getTransactionById(ledgerTxSubId);
        expect(afterSubDelete, isNotNull);
        expect(afterSubDelete!.amountMinor, equals(2000));
        expect(afterSubDelete.merchant, equals('OpenAI'));
        expect(afterSubDelete.linkedSubscriptionId, isNull);
        expect(afterSubDelete.subscriptionCycleDateUtc, equals(dayMs));

        final fkErrors = await db.customSelect('PRAGMA foreign_key_check;').get();
        expect(fkErrors, isEmpty);

        // 8. Update, transactional rollback, & delete via LedgerDao.
        final updatedCount = await db.ledgerDao.updateTransactionById(
          ledgerTxIncomeId,
          const LedgerTransactionsCompanion(notes: Value('Year-end salary')),
        );
        expect(updatedCount, equals(1));
        expect(
          (await db.ledgerDao.watchTransactionById(ledgerTxIncomeId).first)!.notes,
          equals('Year-end salary'),
        );

        // Transactional rollback: failed second op rolls back first insert atomically.
        const rollbackTxId = '66666666-6666-4666-8666-666666666699';
        await expectLater(
          () => db.ledgerDao.transaction(() async {
            await db.ledgerDao.insertTransaction(
              LedgerTransactionsCompanion.insert(
                id: rollbackTxId,
                type: LedgerTransactionType.expense,
                category: LedgerCategory.food,
                amountMinor: 1200,
                currency: 'CNY',
                baseCurrency: 'CNY',
                convertedAmountMinor: 1200,
                occurredAt: dayMs,
                createdAt: nowMs,
                updatedAt: nowMs,
              ),
            );
            // Violates CHECK (amount_minor > 0) -> rolls back entire transaction.
            await db.ledgerDao.insertTransaction(
              LedgerTransactionsCompanion.insert(
                id: ledgerTxDupId,
                type: LedgerTransactionType.expense,
                category: LedgerCategory.food,
                amountMinor: 0,
                currency: 'CNY',
                baseCurrency: 'CNY',
                convertedAmountMinor: 0,
                occurredAt: dayMs,
                createdAt: nowMs,
                updatedAt: nowMs,
              ),
            );
          }),
          throwsA(isA<sqlite.SqliteException>()),
        );
        expect(await db.ledgerDao.getTransactionById(rollbackTxId), isNull);

        expect(await db.ledgerDao.deleteTransactionById(ledgerTxIncomeId), equals(1));
        expect(await db.ledgerDao.getTransactionById(ledgerTxIncomeId), isNull);
        expect(await db.ledgerDao.deleteBudget('2026-12', LedgerCategory.food.dbValue), equals(1));
      },
    );

    test(
      'MIG-03: fresh install v2 and upgraded v1->v2 produce identical tables, indexes, triggers, and query plans',
      () async {
        final dbPath = p.join(tempDir.path, 'upgraded_parity.db');
        _createAuthenticV1SqlCipherDatabase(
          dbPath: dbPath,
          hexKey256: hexKey256,
          projectId: projectId,
          expenseId: expenseId,
          attachmentId: attachmentId,
          subscriptionId: subscriptionId,
          reminderId: reminderId,
          nowMs: nowMs,
          dayMs: dayMs,
          sha256Hex: sha256Hex,
        );

        final upgradedDb = AppDatabase.openEncryptedAtPath(dbPath, hexKey256);
        final freshDb = AppDatabase.inMemory();
        addTearDown(() async {
          await upgradedDb.close();
          await freshDb.close();
        });

        Future<Map<String, Set<String>>> readSchemaObjects(AppDatabase db) async {
          final rows = await db
              .customSelect('''
                SELECT type, name
                FROM sqlite_master
                WHERE type IN ('table', 'index', 'trigger')
                  AND name NOT LIKE 'sqlite_%'
              ''')
              .get();
          final result = <String, Set<String>>{
            'table': <String>{},
            'index': <String>{},
            'trigger': <String>{},
          };
          for (final row in rows) {
            final type = row.read<String>('type');
            final name = row.read<String>('name');
            result[type]?.add(name);
          }
          return result;
        }

        final upgradedObjects = await readSchemaObjects(upgradedDb);
        final freshObjects = await readSchemaObjects(freshDb);

        expect(
          upgradedObjects['table'],
          equals({
            'reimbursement_projects',
            'expense_items',
            'attachment_files',
            'subscriptions',
            'reminder_logs',
            'exchange_rates',
            'ledger_transactions',
            'monthly_budgets',
            'import_batches',
            'savings_jars',
            'savings_jar_entries',
            'custom_sub_categories',
            'settlement_records',
            'settlement_payments',
          }),
        );
        expect(upgradedObjects['table'], equals(freshObjects['table']));
        expect(upgradedObjects['index'], equals(freshObjects['index']));
        expect(upgradedObjects['trigger'], equals(freshObjects['trigger']));

        // Verify critical v2 indexes are present and used by SQLite query planner.
        expect(
          upgradedObjects['index'],
          containsAll([
            'ux_ledger_sub_cycle',
            'ux_ledger_linked_expense',
            'idx_ledger_linked_sub',
            'idx_ledger_occurred_type',
            'idx_ledger_category_date',
            'idx_ledger_account_date',
            'idx_ledger_reimbursable',
            'idx_budgets_year_month',
          ]),
        );

        final subCyclePlan = await upgradedDb
            .customSelect(
              '''
              EXPLAIN QUERY PLAN
              SELECT id FROM ledger_transactions
              WHERE linked_subscription_id = ?
                AND linked_subscription_id IS NOT NULL
                AND subscription_cycle_date_utc = ?
                AND subscription_cycle_date_utc IS NOT NULL
              ''',
              variables: [const Variable<String>(subscriptionId), Variable<int>(dayMs)],
            )
            .get();
        expect(
          subCyclePlan.map((r) => r.read<String>('detail')).join(' | '),
          contains('ux_ledger_sub_cycle'),
        );

        final linkedExpPlan = await upgradedDb
            .customSelect(
              '''
              EXPLAIN QUERY PLAN
              SELECT id FROM ledger_transactions
              WHERE linked_expense_id = ?
                AND linked_expense_id IS NOT NULL
              ''',
              variables: [const Variable<String>(expenseId)],
            )
            .get();
        expect(
          linkedExpPlan.map((r) => r.read<String>('detail')).join(' | '),
          contains('ux_ledger_linked_expense'),
        );

        final subHistoryPlan = await upgradedDb
            .customSelect(
              '''
              EXPLAIN QUERY PLAN
              SELECT id FROM ledger_transactions
              WHERE linked_subscription_id = ?
                AND linked_subscription_id IS NOT NULL
              ORDER BY occurred_at DESC
              ''',
              variables: [const Variable<String>(subscriptionId)],
            )
            .get();
        expect(
          subHistoryPlan.map((r) => r.read<String>('detail')).join(' | '),
          contains('idx_ledger_linked_sub'),
        );

        final rangePlan = await upgradedDb
            .customSelect(
              '''
              EXPLAIN QUERY PLAN
              SELECT id FROM ledger_transactions
              WHERE occurred_at >= ? AND occurred_at < ?
              ORDER BY occurred_at DESC
              ''',
              variables: [
                Variable<int>(DateTime.utc(2026, 12, 1).millisecondsSinceEpoch),
                Variable<int>(DateTime.utc(2027, 1, 1).millisecondsSinceEpoch),
              ],
            )
            .get();
        expect(
          rangePlan.map((r) => r.read<String>('detail')).join(' | '),
          contains('idx_ledger_occurred_type'),
        );
      },
    );

    test(
      'MIG-04: EncryptedBackupService restores legacy v1 backup into v2 DB and roundtrips v2 8-table backup',
      () async {
        final v2DbA = AppDatabase.inMemory();
        final v2DbB = AppDatabase.inMemory();
        addTearDown(() async {
          await v2DbA.close();
          await v2DbB.close();
        });

        final vaultA = AttachmentVaultImpl(
          baseDirectoryProvider: () async => Directory(p.join(tempDir.path, 'vault_a')),
          clockUtc: () => DateTime.utc(2026, 12, 28),
        );
        final vaultB = AttachmentVaultImpl(
          baseDirectoryProvider: () async => Directory(p.join(tempDir.path, 'vault_b')),
          clockUtc: () => DateTime.utc(2026, 12, 28),
        );
        final backupA = EncryptedBackupService(
          database: v2DbA,
          attachmentVault: vaultA,
          clockUtc: () => DateTime.utc(2026, 12, 28, 10, 0),
          pbkdf2Iterations: 1500,
        );
        final backupB = EncryptedBackupService(
          database: v2DbB,
          attachmentVault: vaultB,
          clockUtc: () => DateTime.utc(2026, 12, 28, 11, 0),
          pbkdf2Iterations: 1500,
        );

        // Pre-seed v2 rows in v2DbA that must be replaced cleanly by a legacy v1 backup.
        await v2DbA.ledgerDao.upsertBudget(
          MonthlyBudgetsCompanion.insert(
            yearMonth: '2026-12',
            currency: 'CNY',
            budgetMinor: 500000,
            createdAt: nowMs,
            updatedAt: nowMs,
          ),
        );

        // Part 1: Restore a genuine Schema v1 archive (WITHOUT ledger_transactions/monthly_budgets keys).
        const pass = 'Mig04-Passphrase!';
        final v1Path = p.join(tempDir.path, 'legacy_v1.lgbk');
        final v1Payload = <String, Object?>{
          'format': 'leakguard_backup_v1',
          'schemaVersion': 1,
          'exportedAtUtcMs': nowMs,
          'tables': <String, Object?>{
            'reimbursement_projects': [
              {
                'id': projectId,
                'title': 'Legacy v1 Project',
                'status': 'pending',
                'baseCurrency': 'CNY',
                'budgetMinor': 400000,
                'deadlineAt': null,
                'submittedAt': null,
                'reimbursedAt': null,
                'deadlineRemindDays': 3,
                'unpaidFollowUpDays': 15,
                'notes': 'from v1',
                'createdAt': nowMs,
                'updatedAt': nowMs,
              },
            ],
            'expense_items': [
              {
                'id': expenseId,
                'projectId': projectId,
                'amountMinor': 6850,
                'currency': 'CNY',
                'exchangeRateMicros': 1000000,
                'convertedAmountMinor': 6850,
                'incurredAt': dayMs,
                'merchant': 'Legacy Diner',
                'merchantNormalized': 'legacydiner',
                'category': 'meal',
                'invoiceNumber': null,
                'invoiceCode': null,
                'invoiceNumberNormalized': null,
                'ocrRawText': null,
                'ocrVerified': false,
                'duplicateWarningDismissed': false,
                'notes': '',
                'createdAt': nowMs,
                'updatedAt': nowMs,
              },
            ],
            'attachment_files': <Object?>[],
            'subscriptions': [
              {
                'id': subscriptionId,
                'name': 'Legacy Sub',
                'templateKey': null,
                'providerChannel': 'alipay',
                'category': 'cloud',
                'amountMinor': 600,
                'currency': 'CNY',
                'billingCycle': 'monthly',
                'customCycleDays': null,
                'anchorDayOfMonth': 28,
                'nextBillingAt': dayMs,
                'isTrial': false,
                'trialEndsAt': null,
                'status': 'active',
                'remindDays': [3, 1, 0],
                'reminderHour': 9,
                'reminderMinute': 0,
                'cancelGuideNote': '',
                'notes': '',
                'createdAt': nowMs,
                'updatedAt': nowMs,
              },
            ],
            'reminder_logs': <Object?>[],
            'exchange_rates': <Object?>[],
          },
          'attachments': <Object?>[],
        };
        await File(v1Path).writeAsBytes(
          _buildLegacyV1BackupArchive(passphrase: pass, v1PayloadJson: v1Payload),
          flush: true,
        );

        final v1Restore = await backupA.restoreEncryptedBackup(pass, v1Path);
        expect(v1Restore.schemaVersion, equals(1));
        expect((await v2DbA.claimsDao.getAllProjects()).single.title, equals('Legacy v1 Project'));
        expect((await v2DbA.subscriptionsDao.getAllSubscriptions()).single.name, equals('Legacy Sub'));
        expect(await v2DbA.ledgerDao.getAllTransactions(), isEmpty);
        expect(await v2DbA.ledgerDao.getBudgetsForMonth('2026-12'), isEmpty);

        // Part 2: Add v2 ledger rows (with cross-table FKs) + monthly budget, export v2, restore into v2DbB.
        await v2DbA.ledgerDao.insertTransaction(
          LedgerTransactionsCompanion.insert(
            id: ledgerTxSubId,
            type: LedgerTransactionType.expense,
            category: LedgerCategory.subscription,
            amountMinor: 600,
            currency: 'CNY',
            baseCurrency: 'CNY',
            convertedAmountMinor: 600,
            account: const Value(PaymentAccount.alipay),
            occurredAt: dayMs,
            merchant: const Value('Legacy Sub'),
            linkedSubscriptionId: const Value(subscriptionId),
            subscriptionCycleDateUtc: Value(dayMs),
            createdAt: nowMs,
            updatedAt: nowMs,
          ),
        );
        await v2DbA.ledgerDao.insertTransaction(
          LedgerTransactionsCompanion.insert(
            id: ledgerTxExpId,
            type: LedgerTransactionType.expense,
            category: LedgerCategory.food,
            amountMinor: 6850,
            currency: 'CNY',
            baseCurrency: 'CNY',
            convertedAmountMinor: 6850,
            account: const Value(PaymentAccount.wechat),
            occurredAt: dayMs,
            merchant: const Value('Legacy Diner'),
            isReimbursable: const Value(true),
            linkedExpenseId: const Value(expenseId),
            createdAt: nowMs + 1,
            updatedAt: nowMs + 1,
          ),
        );
        await v2DbA.ledgerDao.upsertBudget(
          MonthlyBudgetsCompanion.insert(
            yearMonth: '2026-12',
            currency: 'CNY',
            budgetMinor: 280000,
            excludeReimbursable: const Value(true),
            createdAt: nowMs,
            updatedAt: nowMs,
          ),
        );

        final v2Path = p.join(tempDir.path, 'full_v2.lgbk');
        await backupA.exportEncryptedBackup(pass, v2Path);
        final v2Restore = await backupB.restoreEncryptedBackup(pass, v2Path);

        expect(v2Restore.schemaVersion, equals(6));
        final restoredTxs = await v2DbB.ledgerDao.getAllTransactions();
        expect(restoredTxs, hasLength(2));
        final restoredSubTx = restoredTxs.firstWhere((t) => t.id == ledgerTxSubId);
        expect(restoredSubTx.linkedSubscriptionId, equals(subscriptionId));
        expect(restoredSubTx.subscriptionCycleDateUtc, equals(dayMs));
        final restoredExpTx = restoredTxs.firstWhere((t) => t.id == ledgerTxExpId);
        expect(restoredExpTx.linkedExpenseId, equals(expenseId));
        expect(restoredExpTx.isReimbursable, isTrue);

        final restoredBudget = await v2DbB.ledgerDao.getBudget(
          '2026-12',
          MonthlyBudget.totalCategoryKey,
        );
        expect(restoredBudget, isNotNull);
        expect(restoredBudget!.budgetMinor, equals(280000));

        final fkErrors = await v2DbB.customSelect('PRAGMA foreign_key_check;').get();
        expect(fkErrors, isEmpty);
      },
    );
  });

  group('Domain v3 Entities, Exceptions & Shared Bill Import DTOs', () {
    test('LedgerImportSource roundtrip, LedgerTransaction v3 provenance fields, and ImportBatch value semantics', () {
      expect(LedgerImportSource.values.length, equals(4));
      for (final src in LedgerImportSource.values) {
        expect(LedgerImportSource.fromDbValue(src.dbValue), equals(src));
      }
      expect(LedgerImportSource.manual.isImported, isFalse);
      expect(LedgerImportSource.wechat.isImported, isTrue);
      expect(LedgerImportSource.alipay.isImported, isTrue);
      expect(LedgerImportSource.bank.isImported, isTrue);
      expect(() => LedgerImportSource.fromDbValue('paypal'), throwsArgumentError);

      final nowUtc = DateTime.utc(2026, 12, 28, 9, 0);
      final dayUtc = DateTime.utc(2026, 12, 28);

      // Existing callers omitting v3 fields still compile with safe defaults.
      final manualTx = LedgerTransaction(
        id: ledgerTxSubId,
        type: LedgerTransactionType.expense,
        category: LedgerCategory.food,
        amount: Money(amountMinor: 1850, currencyCode: 'CNY'),
        exchangeRate: ExchangeRate.identity('CNY'),
        convertedAmount: Money(amountMinor: 1850, currencyCode: 'CNY'),
        account: PaymentAccount.wechat,
        occurredAtUtc: dayUtc,
        createdAtUtc: nowUtc,
        updatedAtUtc: nowUtc,
      );
      expect(manualTx.importSource, equals(LedgerImportSource.manual));
      expect(manualTx.effectiveImportSource, equals(LedgerImportSource.manual));
      expect(manualTx.isImported, isFalse);
      expect(manualTx.externalTxId, isNull);
      expect(manualTx.importBatchId, isNull);
      expect(manualTx.importFingerprint, isNull);

      // Null importSource also resolves to effectiveImportSource == manual.
      final nullSourceTx = manualTx.copyWith(importSource: null);
      expect(nullSourceTx.importSource, isNull);
      expect(nullSourceTx.effectiveImportSource, equals(LedgerImportSource.manual));
      expect(nullSourceTx.isImported, isFalse);

      // Imported transaction with all 20 fields exercises Object.hashAll cleanly.
      const batchId = '77777777-7777-4777-8777-777777777771';
      final fp = 'b' * 64;
      final importedTx = manualTx.copyWith(
        importSource: LedgerImportSource.wechat,
        externalTxId: '4200002310202612280001',
        importBatchId: batchId,
        importFingerprint: fp,
      );
      expect(importedTx.effectiveImportSource, equals(LedgerImportSource.wechat));
      expect(importedTx.isImported, isTrue);
      expect(importedTx.externalTxId, equals('4200002310202612280001'));
      expect(importedTx.importBatchId, equals(batchId));
      expect(importedTx.importFingerprint, equals(fp));
      expect(importedTx, isNot(equals(manualTx)));
      expect(importedTx == importedTx.copyWith(), isTrue);
      expect(importedTx.hashCode, equals(importedTx.copyWith().hashCode));

      final batch = ImportBatch(
        id: batchId,
        source: LedgerImportSource.wechat,
        filename: 'wechat_2026_12.csv',
        importedCount: 42,
        skippedCount: 8,
        duplicateCount: 5,
        createdAtUtc: nowUtc,
      );
      expect(batch == batch.copyWith(), isTrue);
      expect(batch.hashCode, equals(batch.copyWith().hashCode));
      expect(batch.copyWith(importedCount: 40).importedCount, equals(40));
      expect(batch.toString(), contains('wechat_2026_12.csv'));

      const billEx = BillImportException(
        BillImportErrorCode.zipArchiveNeedsExtraction,
        message: 'Extract zip first',
      );
      expect(billEx, isA<DomainException>());
      expect(billEx.code, equals(BillImportErrorCode.zipArchiveNeedsExtraction));
      expect(billEx.message, equals('Extract zip first'));
      expect(BillImportErrorCode.values, hasLength(8));
    });

    test('bill_import_models DTOs (ParsedBillRow, ManualColumnMapping, BillImportPreview, LatentSubscriptionCandidate, ImportBatchCommitResult)', () {
      expect(BillSource.wechat.importSource, equals(LedgerImportSource.wechat));
      expect(BillSource.alipay.importSource, equals(LedgerImportSource.alipay));
      for (final bankSrc in const [
        BillSource.cmb,
        BillSource.icbc,
        BillSource.ccb,
        BillSource.abc,
        BillSource.boc,
        BillSource.bocom,
        BillSource.bankGeneric,
      ]) {
        expect(bankSrc.importSource, equals(LedgerImportSource.bank));
      }

      final dayUtc = DateTime.utc(2026, 12, 28);
      final readyRow = ParsedBillRow(
        rowId: 'row_0',
        sourceRowNumber: 18,
        billSource: BillSource.wechat,
        type: LedgerTransactionType.expense,
        category: LedgerCategory.food,
        amount: Money(amountMinor: 3580, currencyCode: 'CNY'),
        account: PaymentAccount.wechat,
        occurredAtUtc: dayUtc,
        merchant: 'Luckin Coffee',
        notes: 'Coconut Latte',
        rawPaymentMethod: '零钱',
        rawCategory: '',
        rawStatus: '支付成功',
        externalTxId: '4200002310',
        fingerprint: 'c' * 64,
        status: BillRowStatus.ready,
        warnings: const [BillRowWarning.partialRefundAdjusted],
      );
      expect(readyRow.isSelectable, isTrue);
      expect(readyRow.defaultSelected, isTrue);
      expect(readyRow == readyRow.copyWith(), isTrue);
      expect(readyRow.hashCode, equals(readyRow.copyWith().hashCode));

      final dupRow = readyRow.copyWith(
        rowId: 'row_1',
        status: BillRowStatus.duplicate,
        duplicateKind: BillDuplicateKind.exactExternalId,
        duplicateMatchedTxId: ledgerTxSubId,
        duplicateHint: 'WeChat',
      );
      expect(dupRow.isSelectable, isTrue);
      expect(dupRow.defaultSelected, isFalse);

      final invalidRow = readyRow.copyWith(
        rowId: 'row_2',
        amount: Money.zero('CNY'),
        status: BillRowStatus.skipped,
        skipReason: BillSkipReason.invalidAmountOrDate,
      );
      expect(invalidRow.isSelectable, isFalse);
      expect(invalidRow.defaultSelected, isFalse);

      final preview = BillImportPreview(
        filename: 'wechat.csv',
        detectedSource: BillSource.wechat,
        detectedEncoding: BillTextEncoding.utf8Bom,
        rows: [readyRow, dupRow, invalidRow],
        rawHeaders: const ['交易时间', '金额(元)'],
        sampleRows: const [
          ['2026-12-28 09:00:00', '¥35.80'],
        ],
        earliestDateUtc: dayUtc,
        latestDateUtc: dayUtc,
      );
      expect(preview.readyCount, equals(1));
      expect(preview.duplicateCount, equals(1));
      expect(preview.skippedCount, equals(1));

      const mapping = ManualColumnMapping(
        headerRowIndex: 2,
        dateColumnIndex: 0,
        singleAmountColumnIndex: 3,
        merchantColumnIndex: 1,
        signConvention: BankAmountSignConvention.positiveIsExpense,
      );
      expect(mapping.hasValidAmountColumns, isTrue);

      final candidate = LatentSubscriptionCandidate(
        candidateKey: 'bilibili_vip|CNY',
        displayName: 'Bilibili VIP',
        amount: Money(amountMinor: 2500, currencyCode: 'CNY'),
        billingCycle: BillingCycle.monthly,
        anchorDayOfMonth: 15,
        nextBillingAtUtc: DateTime.utc(2027, 1, 15),
        category: SubscriptionCategory.streaming,
        providerChannel: BillingChannel.wechatPay,
        occurrenceDatesUtc: [DateTime.utc(2026, 11, 15), DateTime.utc(2026, 12, 15)],
        matchedLedgerTxIds: const [ledgerTxSubId],
        confidenceHigh: true,
        templateKey: 'bilibili_vip',
      );
      expect(candidate == candidate.copyWith(), isTrue);
      expect(candidate.hashCode, equals(candidate.copyWith().hashCode));

      final batch = ImportBatch(
        id: '77777777-7777-4777-8777-777777777771',
        source: LedgerImportSource.wechat,
        filename: 'wechat.csv',
        importedCount: 1,
        createdAtUtc: dayUtc,
      );
      final ImportBatchCommitResult commitResult = ImportBatchResult(
        batch: batch,
        insertedTransactions: const [],
        skippedByDbConflictCount: 0,
        totalExpenseByCurrency: {'CNY': Money(amountMinor: 3580, currencyCode: 'CNY')},
        totalIncomeByCurrency: const {},
        latentSubscriptions: [candidate],
      );
      expect(commitResult.batch.id, equals(batch.id));
      expect(commitResult.latentSubscriptions, hasLength(1));

      const undoResult = UndoImportBatchResult(
        batchId: '77777777-7777-4777-8777-777777777771',
        deletedTransactionsCount: 1,
      );
      expect(undoResult.deletedTransactionsCount, equals(1));
    });
  });

  group('SQLCipher Schema v2 -> v3 & v1 -> v3 Migration (MIG3-01..MIG3-03)', () {
    late Directory tempDir;

    const ledgerTxV2ManualId = '66666666-6666-4666-8666-666666666665';
    const batchAId = '77777777-7777-4777-8777-777777777771';
    const batchBId = '77777777-7777-4777-8777-777777777772';
    const importedTxA1 = '88888888-8888-4888-8888-888888888881';
    const importedTxA2 = '88888888-8888-4888-8888-888888888882';
    const importedTxAlipaySameExt = '88888888-8888-4888-8888-888888888883';
    const importedTxB1 = '88888888-8888-4888-8888-888888888884';
    const manualNullTx1 = '88888888-8888-4888-8888-888888888885';
    const manualNullTx2 = '88888888-8888-4888-8888-888888888886';

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('coinpouch_mig_v3_');
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
      'MIG3-01: upgrades real on-disk SQLCipher v2->v3 AND v1->v3 with 100% row retention and NULL v3 columns on legacy rows',
      () async {
        expect(defaultDatabaseFilename, equals('coinpouch_v1.db'));
        expect(legacyDatabaseFilename, equals('leakguard_v1.db'));

        // Part A: Real on-disk SQLCipher v2 -> v3 upgrade.
        final v2DbPath = p.join(tempDir.path, defaultDatabaseFilename);
        _createAuthenticV2SqlCipherDatabase(
          dbPath: v2DbPath,
          hexKey256: hexKey256,
          projectId: projectId,
          expenseId: expenseId,
          attachmentId: attachmentId,
          subscriptionId: subscriptionId,
          reminderId: reminderId,
          ledgerTxSubId: ledgerTxSubId,
          ledgerTxExpId: ledgerTxExpId,
          ledgerTxManualId: ledgerTxV2ManualId,
          nowMs: nowMs,
          dayMs: dayMs,
          sha256Hex: sha256Hex,
        );

        final upgradedFromV2 = AppDatabase.openEncryptedAtPath(v2DbPath, hexKey256);
        addTearDown(upgradedFromV2.close);

        expect(upgradedFromV2.schemaVersion, equals(6));
        expect(
          (await upgradedFromV2.customSelect('PRAGMA user_version;').getSingle())
              .read<int>('user_version'),
          equals(6),
        );
        expect(
          (await upgradedFromV2.customSelect('PRAGMA integrity_check;').getSingle())
              .data
              .values
              .first,
          equals('ok'),
        );
        expect(
          await upgradedFromV2.customSelect('PRAGMA foreign_key_check;').get(),
          isEmpty,
        );

        // Verify ALL 8 pre-existing v2 tables preserved 100% of rows & fields.
        expect((await upgradedFromV2.claimsDao.getAllProjects()).single.id, equals(projectId));
        expect(
          (await upgradedFromV2.claimsDao.getExpensesForProject(projectId)).single.amountMinor,
          equals(92000),
        );
        expect(
          (await upgradedFromV2.claimsDao.getAttachmentsForExpense(expenseId)).single.sha256Hash,
          equals(sha256Hex),
        );
        expect(
          (await upgradedFromV2.subscriptionsDao.getAllSubscriptions()).single.id,
          equals(subscriptionId),
        );
        expect(
          (await upgradedFromV2.remindersDao.getScheduledReminders()).single.id,
          equals(reminderId),
        );
        expect(
          (await upgradedFromV2.exchangeRatesDao.getRate('USD', 'CNY'))!.rateMicros,
          equals(7250000),
        );
        expect(
          (await upgradedFromV2.ledgerDao.getBudget('2026-12', MonthlyBudget.totalCategoryKey))!
              .budgetMinor,
          equals(380000),
        );

        final preservedLedger = await upgradedFromV2.ledgerDao.getAllTransactions();
        expect(preservedLedger, hasLength(3));
        for (final row in preservedLedger) {
          expect(row.importSource, isNull);
          expect(row.externalTxId, isNull);
          expect(row.importBatchId, isNull);
          expect(row.importFingerprint, isNull);
        }
        expect(await upgradedFromV2.ledgerDao.getImportBatches(), isEmpty);

        // Part B: Real on-disk SQLCipher v1 -> v3 direct upgrade (must NOT duplicate-column error!).
        final v1DbPath = p.join(tempDir.path, 'direct_v1_to_v3.db');
        _createAuthenticV1SqlCipherDatabase(
          dbPath: v1DbPath,
          hexKey256: hexKey256,
          projectId: projectId,
          expenseId: expenseId,
          attachmentId: attachmentId,
          subscriptionId: subscriptionId,
          reminderId: reminderId,
          nowMs: nowMs,
          dayMs: dayMs,
          sha256Hex: sha256Hex,
        );

        final upgradedFromV1 = AppDatabase.openEncryptedAtPath(v1DbPath, hexKey256);
        addTearDown(upgradedFromV1.close);

        expect(
          (await upgradedFromV1.customSelect('PRAGMA user_version;').getSingle())
              .read<int>('user_version'),
          equals(6),
        );
        expect(
          (await upgradedFromV1.customSelect('PRAGMA integrity_check;').getSingle())
              .data
              .values
              .first,
          equals('ok'),
        );
        expect(
          await upgradedFromV1.customSelect('PRAGMA foreign_key_check;').get(),
          isEmpty,
        );
        expect((await upgradedFromV1.claimsDao.getAllProjects()).single.id, equals(projectId));
        expect(
          (await upgradedFromV1.subscriptionsDao.getAllSubscriptions()).single.name,
          equals('ChatGPT Plus'),
        );
        expect(await upgradedFromV1.ledgerDao.getAllImportBatches(), isEmpty);
      },
    );

    test(
      'MIG3-02: enforces ux_ledger_ext_tx, allows NULL manual rows & cross-source IDs, verifies schema parity, LedgerDao batch/dedup queries, and ON DELETE SET NULL',
      () async {
        final v2DbPath = p.join(tempDir.path, 'parity_v2_to_v3.db');
        _createAuthenticV2SqlCipherDatabase(
          dbPath: v2DbPath,
          hexKey256: hexKey256,
          projectId: projectId,
          expenseId: expenseId,
          attachmentId: attachmentId,
          subscriptionId: subscriptionId,
          reminderId: reminderId,
          ledgerTxSubId: ledgerTxSubId,
          ledgerTxExpId: ledgerTxExpId,
          ledgerTxManualId: ledgerTxV2ManualId,
          nowMs: nowMs,
          dayMs: dayMs,
          sha256Hex: sha256Hex,
        );
        final v1DbPath = p.join(tempDir.path, 'parity_v1_to_v3.db');
        _createAuthenticV1SqlCipherDatabase(
          dbPath: v1DbPath,
          hexKey256: hexKey256,
          projectId: projectId,
          expenseId: expenseId,
          attachmentId: attachmentId,
          subscriptionId: subscriptionId,
          reminderId: reminderId,
          nowMs: nowMs,
          dayMs: dayMs,
          sha256Hex: sha256Hex,
        );

        final dbFromV2 = AppDatabase.openEncryptedAtPath(v2DbPath, hexKey256);
        final dbFromV1 = AppDatabase.openEncryptedAtPath(v1DbPath, hexKey256);
        final freshV3 = AppDatabase.inMemory();
        addTearDown(() async {
          await dbFromV2.close();
          await dbFromV1.close();
          await freshV3.close();
        });

        Future<Map<String, Set<String>>> readSchemaObjects(AppDatabase db) async {
          final rows = await db
              .customSelect('''
                SELECT type, name
                FROM sqlite_master
                WHERE type IN ('table', 'index', 'trigger')
                  AND name NOT LIKE 'sqlite_%'
              ''')
              .get();
          final result = <String, Set<String>>{
            'table': <String>{},
            'index': <String>{},
            'trigger': <String>{},
          };
          for (final row in rows) {
            result[row.read<String>('type')]?.add(row.read<String>('name'));
          }
          return result;
        }

        final freshObjects = await readSchemaObjects(freshV3);
        final v2UpgradedObjects = await readSchemaObjects(dbFromV2);
        final v1UpgradedObjects = await readSchemaObjects(dbFromV1);

        expect(v2UpgradedObjects['table'], equals(freshObjects['table']));
        expect(v2UpgradedObjects['index'], equals(freshObjects['index']));
        expect(v2UpgradedObjects['trigger'], equals(freshObjects['trigger']));
        expect(v1UpgradedObjects['table'], equals(freshObjects['table']));
        expect(v1UpgradedObjects['index'], equals(freshObjects['index']));
        expect(v1UpgradedObjects['trigger'], equals(freshObjects['trigger']));

        expect(
          v2UpgradedObjects['index'],
          containsAll([
            'idx_import_batches_created',
            'ux_ledger_ext_tx',
            'idx_ledger_import_batch',
            'idx_ledger_import_fp',
          ]),
        );

        // CHECK constraint: import_batches.source cannot be 'manual'.
        await expectLater(
          () => dbFromV2.ledgerDao.insertImportBatch(
            ImportBatchesCompanion.insert(
              id: batchAId,
              source: LedgerImportSource.manual,
              filename: 'invalid_manual.csv',
              importedCount: 1,
              createdAt: nowMs,
            ),
          ),
          throwsA(isA<sqlite.SqliteException>()),
        );

        // CHECK constraint on fresh v3: external_tx_id != NULL requires import_source != NULL.
        await expectLater(
          () => freshV3.ledgerDao.insertTransaction(
            LedgerTransactionsCompanion.insert(
              id: importedTxA1,
              type: LedgerTransactionType.expense,
              category: LedgerCategory.food,
              amountMinor: 1000,
              currency: 'CNY',
              baseCurrency: 'CNY',
              convertedAmountMinor: 1000,
              occurredAt: dayMs,
              importSource: const Value(null),
              externalTxId: const Value('ORPHAN-EXT-1'),
              createdAt: nowMs,
              updatedAt: nowMs,
            ),
          ),
          throwsA(isA<sqlite.SqliteException>()),
        );

        // Insert two valid batches ordered by createdAt DESC.
        await dbFromV2.ledgerDao.insertImportBatch(
          ImportBatchesCompanion.insert(
            id: batchAId,
            source: LedgerImportSource.wechat,
            filename: 'wechat_dec.xlsx',
            importedCount: 2,
            skippedCount: const Value(1),
            duplicateCount: const Value(0),
            createdAt: nowMs,
          ),
        );
        await dbFromV2.ledgerDao.insertImportBatch(
          ImportBatchesCompanion.insert(
            id: batchBId,
            source: LedgerImportSource.bank,
            filename: 'cmb_dec.csv',
            importedCount: 1,
            skippedCount: const Value(0),
            duplicateCount: const Value(2),
            createdAt: nowMs + 5000,
          ),
        );

        final watchedBatches = await dbFromV2.ledgerDao.watchImportBatches().first;
        expect(watchedBatches.map((b) => b.id).toList(), equals([batchBId, batchAId]));
        expect((await dbFromV2.ledgerDao.getImportBatchById(batchAId))!.filename, equals('wechat_dec.xlsx'));

        final fp1 = '1' * 64;
        final fp2 = '2' * 64;
        final fp3 = '3' * 64;
        final fp4 = '4' * 64;

        // Bulk insert with insertOrIgnore: 2 unique + 1 duplicate (wechat, WX-001) => exactly 2 inserted.
        final insertedCount = await dbFromV2.ledgerDao.insertTransactionsBatch([
          LedgerTransactionsCompanion.insert(
            id: importedTxA1,
            type: LedgerTransactionType.expense,
            category: LedgerCategory.food,
            amountMinor: 3580,
            currency: 'CNY',
            baseCurrency: 'CNY',
            convertedAmountMinor: 3580,
            account: const Value(PaymentAccount.wechat),
            occurredAt: dayMs,
            merchant: const Value('Starbucks'),
            importSource: const Value(LedgerImportSource.wechat),
            externalTxId: const Value('WX-001'),
            importBatchId: const Value(batchAId),
            importFingerprint: Value(fp1),
            createdAt: nowMs + 10,
            updatedAt: nowMs + 10,
          ),
          LedgerTransactionsCompanion.insert(
            id: importedTxA2,
            type: LedgerTransactionType.expense,
            category: LedgerCategory.transport,
            amountMinor: 2400,
            currency: 'CNY',
            baseCurrency: 'CNY',
            convertedAmountMinor: 2400,
            account: const Value(PaymentAccount.wechat),
            occurredAt: dayMs + 86400000,
            merchant: const Value('DiDi'),
            importSource: const Value(LedgerImportSource.wechat),
            externalTxId: const Value('WX-002'),
            importBatchId: const Value(batchAId),
            importFingerprint: Value(fp2),
            createdAt: nowMs + 11,
            updatedAt: nowMs + 11,
          ),
          // Conflicting (wechat, WX-001) must be silently ignored by insertOrIgnore.
          LedgerTransactionsCompanion.insert(
            id: ledgerTxDupId,
            type: LedgerTransactionType.expense,
            category: LedgerCategory.food,
            amountMinor: 3580,
            currency: 'CNY',
            baseCurrency: 'CNY',
            convertedAmountMinor: 3580,
            account: const Value(PaymentAccount.wechat),
            occurredAt: dayMs,
            importSource: const Value(LedgerImportSource.wechat),
            externalTxId: const Value('WX-001'),
            importBatchId: const Value(batchAId),
            importFingerprint: Value(fp1),
            createdAt: nowMs + 12,
            updatedAt: nowMs + 12,
          ),
        ]);
        expect(insertedCount, equals(2));

        // Raw insert with duplicate (wechat, WX-001) MUST throw SqliteException via ux_ledger_ext_tx.
        await expectLater(
          () => dbFromV2.ledgerDao.insertTransaction(
            LedgerTransactionsCompanion.insert(
              id: ledgerTxDupId,
              type: LedgerTransactionType.expense,
              category: LedgerCategory.food,
              amountMinor: 3580,
              currency: 'CNY',
              baseCurrency: 'CNY',
              convertedAmountMinor: 3580,
              occurredAt: dayMs,
              importSource: const Value(LedgerImportSource.wechat),
              externalTxId: const Value('WX-001'),
              createdAt: nowMs + 13,
              updatedAt: nowMs + 13,
            ),
          ),
          throwsA(isA<sqlite.SqliteException>()),
        );

        // Same external_tx_id under DIFFERENT import_source (alipay) MUST succeed!
        await dbFromV2.ledgerDao.insertTransaction(
          LedgerTransactionsCompanion.insert(
            id: importedTxAlipaySameExt,
            type: LedgerTransactionType.expense,
            category: LedgerCategory.food,
            amountMinor: 3580,
            currency: 'CNY',
            baseCurrency: 'CNY',
            convertedAmountMinor: 3580,
            account: const Value(PaymentAccount.alipay),
            occurredAt: dayMs,
            importSource: const Value(LedgerImportSource.alipay),
            externalTxId: const Value('WX-001'),
            importFingerprint: Value(fp3),
            createdAt: nowMs + 14,
            updatedAt: nowMs + 14,
          ),
        );

        // Multiple manual rows with NULL external_tx_id MUST succeed (partial index ignores NULL).
        await dbFromV2.ledgerDao.insertTransaction(
          LedgerTransactionsCompanion.insert(
            id: manualNullTx1,
            type: LedgerTransactionType.expense,
            category: LedgerCategory.food,
            amountMinor: 1200,
            currency: 'CNY',
            baseCurrency: 'CNY',
            convertedAmountMinor: 1200,
            occurredAt: dayMs,
            importSource: const Value(LedgerImportSource.manual),
            externalTxId: const Value(null),
            createdAt: nowMs + 15,
            updatedAt: nowMs + 15,
          ),
        );
        await dbFromV2.ledgerDao.insertTransaction(
          LedgerTransactionsCompanion.insert(
            id: manualNullTx2,
            type: LedgerTransactionType.expense,
            category: LedgerCategory.food,
            amountMinor: 1200,
            currency: 'CNY',
            baseCurrency: 'CNY',
            convertedAmountMinor: 1200,
            occurredAt: dayMs,
            importSource: const Value(LedgerImportSource.manual),
            externalTxId: const Value(null),
            createdAt: nowMs + 16,
            updatedAt: nowMs + 16,
          ),
        );

        // Insert a bank transaction in batchB (no externalTxId, only fingerprint).
        await dbFromV2.ledgerDao.insertTransaction(
          LedgerTransactionsCompanion.insert(
            id: importedTxB1,
            type: LedgerTransactionType.expense,
            category: LedgerCategory.shopping,
            amountMinor: 19900,
            currency: 'CNY',
            baseCurrency: 'CNY',
            convertedAmountMinor: 19900,
            account: const Value(PaymentAccount.creditCard),
            occurredAt: dayMs + 86400000 * 2,
            merchant: const Value('JD.com'),
            importSource: const Value(LedgerImportSource.bank),
            importBatchId: const Value(batchBId),
            importFingerprint: Value(fp4),
            createdAt: nowMs + 17,
            updatedAt: nowMs + 17,
          ),
        );

        // Dedup lookup methods (including >500 chunking stress test!).
        final manyIds = [
          'WX-001',
          for (var i = 0; i < 650; i++) 'MISSING-$i',
          'WX-002',
        ];
        final foundWechatIds = await dbFromV2.ledgerDao.findExistingExternalTxIds(
          LedgerImportSource.wechat,
          manyIds,
        );
        expect(foundWechatIds, equals({'WX-001', 'WX-002'}));

        final foundAlipayIds = await dbFromV2.ledgerDao.findExistingExternalTxIds(
          LedgerImportSource.alipay,
          const ['WX-001', 'WX-002'],
        );
        expect(foundAlipayIds, equals({'WX-001'}));

        final manyFps = [
          fp1,
          for (var i = 0; i < 600; i++) i.toString().padLeft(64, '0'),
          fp4,
        ];
        final foundFps = await dbFromV2.ledgerDao.findExistingFingerprints(manyFps);
        expect(foundFps, equals({fp1, fp4}));

        // Inclusive date-window query.
        final windowRows = await dbFromV2.ledgerDao.getTransactionsInDateWindow(
          dayMs + 86400000,
          dayMs + 86400000 * 2,
        );
        expect(windowRows.map((r) => r.id).toSet(), equals({importedTxA2, importedTxB1}));

        // Verify SQLite query planner hits all 3 new v3 partial indexes.
        final extPlan = await dbFromV2
            .customSelect(
              '''
              EXPLAIN QUERY PLAN
              SELECT external_tx_id FROM ledger_transactions
              WHERE import_source = ? AND external_tx_id IS NOT NULL AND external_tx_id IN (?)
              ''',
              variables: [const Variable<String>('wechat'), const Variable<String>('WX-001')],
            )
            .get();
        expect(
          extPlan.map((r) => r.read<String>('detail')).join(' | '),
          contains('ux_ledger_ext_tx'),
        );

        final batchPlan = await dbFromV2
            .customSelect(
              '''
              EXPLAIN QUERY PLAN
              SELECT id FROM ledger_transactions
              WHERE import_batch_id IS NOT NULL AND import_batch_id = ?
              ''',
              variables: [const Variable<String>(batchAId)],
            )
            .get();
        expect(
          batchPlan.map((r) => r.read<String>('detail')).join(' | '),
          contains('idx_ledger_import_batch'),
        );

        final fpPlan = await dbFromV2
            .customSelect(
              '''
              EXPLAIN QUERY PLAN
              SELECT import_fingerprint FROM ledger_transactions
              WHERE import_fingerprint IS NOT NULL AND import_fingerprint IN (?)
              ''',
              variables: [Variable<String>(fp1)],
            )
            .get();
        expect(
          fpPlan.map((r) => r.read<String>('detail')).join(' | '),
          contains('idx_ledger_import_fp'),
        );

        // Batch undo: deleteTransactionsByBatchId(batchA) removes ONLY batchA rows.
        expect(await dbFromV2.ledgerDao.countTransactionsByBatchId(batchAId), equals(2));
        expect(await dbFromV2.ledgerDao.deleteTransactionsByBatchId(batchAId), equals(2));
        expect(await dbFromV2.ledgerDao.countTransactionsByBatchId(batchAId), equals(0));
        expect(await dbFromV2.ledgerDao.deleteImportBatchById(batchAId), equals(1));
        expect(await dbFromV2.ledgerDao.getTransactionById(importedTxA1), isNull);
        expect(await dbFromV2.ledgerDao.getTransactionById(importedTxB1), isNotNull);

        // FK ON DELETE SET NULL: deleting batchB directly nulls import_batch_id on importedTxB1 without deleting the row.
        expect(await dbFromV2.ledgerDao.deleteImportBatchById(batchBId), equals(1));
        final afterBatchDelete = await dbFromV2.ledgerDao.getTransactionById(importedTxB1);
        expect(afterBatchDelete, isNotNull);
        expect(afterBatchDelete!.importBatchId, isNull);
        expect(afterBatchDelete.amountMinor, equals(19900));
        expect(
          await dbFromV2.customSelect('PRAGMA foreign_key_check;').get(),
          isEmpty,
        );
      },
    );

    test(
      'MIG3-03: EncryptedBackupService restores v1 & v2 archives into v3 DB and roundtrips all 9 v3 tables cleanly',
      () async {
        final v3DbA = AppDatabase.inMemory();
        final v3DbB = AppDatabase.inMemory();
        addTearDown(() async {
          await v3DbA.close();
          await v3DbB.close();
        });

        final vaultA = AttachmentVaultImpl(
          baseDirectoryProvider: () async => Directory(p.join(tempDir.path, 'v3_vault_a')),
          clockUtc: () => DateTime.utc(2026, 12, 28),
        );
        final vaultB = AttachmentVaultImpl(
          baseDirectoryProvider: () async => Directory(p.join(tempDir.path, 'v3_vault_b')),
          clockUtc: () => DateTime.utc(2026, 12, 28),
        );
        final backupA = EncryptedBackupService(
          database: v3DbA,
          attachmentVault: vaultA,
          clockUtc: () => DateTime.utc(2026, 12, 28, 10, 0),
          pbkdf2Iterations: 1500,
        );
        final backupB = EncryptedBackupService(
          database: v3DbB,
          attachmentVault: vaultB,
          clockUtc: () => DateTime.utc(2026, 12, 28, 11, 0),
          pbkdf2Iterations: 1500,
        );

        const pass = 'Mig3-03-Backup-Pass!';

        // 1. Seed stale import batch on v3DbA, then restore a genuine v2 archive (no import_batches, no v3 ledger columns).
        await v3DbA.ledgerDao.insertImportBatch(
          ImportBatchesCompanion.insert(
            id: batchBId,
            source: LedgerImportSource.bank,
            filename: 'stale_batch.csv',
            importedCount: 1,
            createdAt: nowMs,
          ),
        );

        final v2Payload = <String, Object?>{
          'format': 'leakguard_backup_v1',
          'schemaVersion': 2,
          'exportedAtUtcMs': nowMs,
          'tables': <String, Object?>{
            'reimbursement_projects': <Object?>[],
            'expense_items': <Object?>[],
            'attachment_files': <Object?>[],
            'subscriptions': <Object?>[],
            'reminder_logs': <Object?>[],
            'exchange_rates': <Object?>[],
            'ledger_transactions': [
              {
                'id': ledgerTxV2ManualId,
                'type': 'expense',
                'category': 'food',
                'amountMinor': 2800,
                'currency': 'CNY',
                'baseCurrency': 'CNY',
                'exchangeRateMicros': 1000000,
                'convertedAmountMinor': 2800,
                'account': 'alipay',
                'occurredAt': dayMs,
                'merchant': 'Legacy V2 Coffee',
                'notes': 'from v2 archive',
                'isReimbursable': false,
                'linkedExpenseId': null,
                'linkedSubscriptionId': null,
                'subscriptionCycleDateUtc': null,
                'createdAt': nowMs,
                'updatedAt': nowMs,
              },
            ],
            'monthly_budgets': [
              {
                'yearMonth': '2026-12',
                'category': '__total__',
                'currency': 'CNY',
                'budgetMinor': 300000,
                'excludeReimbursable': true,
                'createdAt': nowMs,
                'updatedAt': nowMs,
              },
            ],
          },
          'attachments': <Object?>[],
        };
        final v2Path = p.join(tempDir.path, 'legacy_v2.lgbk');
        await File(v2Path).writeAsBytes(
          _buildLegacyV1BackupArchive(passphrase: pass, v1PayloadJson: v2Payload),
          flush: true,
        );

        final v2Restore = await backupA.restoreEncryptedBackup(pass, v2Path);
        expect(v2Restore.schemaVersion, equals(2));
        expect(await v3DbA.ledgerDao.getImportBatches(), isEmpty);
        final restoredV2Tx = (await v3DbA.ledgerDao.getAllTransactions()).single;
        expect(restoredV2Tx.id, equals(ledgerTxV2ManualId));
        expect(restoredV2Tx.importSource, isNull);
        expect(restoredV2Tx.externalTxId, isNull);
        expect(restoredV2Tx.importBatchId, isNull);
        expect(restoredV2Tx.importFingerprint, isNull);

        // 2. Add v3 import_batches + imported ledger row -> export v3 -> restore into v3DbB.
        final fp = 'e' * 64;
        await v3DbA.ledgerDao.insertImportBatch(
          ImportBatchesCompanion.insert(
            id: batchAId,
            source: LedgerImportSource.wechat,
            filename: 'wechat_2026_12.xlsx',
            importedCount: 1,
            skippedCount: const Value(3),
            duplicateCount: const Value(2),
            createdAt: nowMs + 100,
          ),
        );
        await v3DbA.ledgerDao.insertTransaction(
          LedgerTransactionsCompanion.insert(
            id: importedTxA1,
            type: LedgerTransactionType.expense,
            category: LedgerCategory.transport,
            amountMinor: 4500,
            currency: 'CNY',
            baseCurrency: 'CNY',
            convertedAmountMinor: 4500,
            account: const Value(PaymentAccount.wechat),
            occurredAt: dayMs,
            merchant: const Value('DiDi Express'),
            importSource: const Value(LedgerImportSource.wechat),
            externalTxId: const Value('4200002310202612289999'),
            importBatchId: const Value(batchAId),
            importFingerprint: Value(fp),
            createdAt: nowMs + 101,
            updatedAt: nowMs + 101,
          ),
        );

        final v3Path = p.join(tempDir.path, 'full_v3.lgbk');
        await backupA.exportEncryptedBackup(pass, v3Path);
        final v3Restore = await backupB.restoreEncryptedBackup(pass, v3Path);

        expect(v3Restore.schemaVersion, equals(6));
        final restoredBatches = await v3DbB.ledgerDao.getImportBatches();
        expect(restoredBatches, hasLength(1));
        expect(restoredBatches.single.id, equals(batchAId));
        expect(restoredBatches.single.source, equals(LedgerImportSource.wechat));
        expect(restoredBatches.single.filename, equals('wechat_2026_12.xlsx'));
        expect(restoredBatches.single.importedCount, equals(1));
        expect(restoredBatches.single.skippedCount, equals(3));
        expect(restoredBatches.single.duplicateCount, equals(2));

        final restoredTxs = await v3DbB.ledgerDao.getAllTransactions();
        expect(restoredTxs, hasLength(2));
        final restoredImported = restoredTxs.firstWhere((t) => t.id == importedTxA1);
        expect(restoredImported.importSource, equals(LedgerImportSource.wechat));
        expect(restoredImported.externalTxId, equals('4200002310202612289999'));
        expect(restoredImported.importBatchId, equals(batchAId));
        expect(restoredImported.importFingerprint, equals(fp));

        expect(
          await v3DbB.customSelect('PRAGMA foreign_key_check;').get(),
          isEmpty,
        );
      },
    );
  });
}
