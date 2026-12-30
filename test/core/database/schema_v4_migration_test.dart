import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:leakguard/core/database/app_database.dart';
import 'package:leakguard/core/domain/domain.dart';
import 'package:leakguard/core/security/attachment_vault.dart';
import 'package:leakguard/core/security/encrypted_backup_service.dart';
import 'package:leakguard/core/security/pbkdf2.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite;

/// Creates an authentic Schema v3 encrypted SQLCipher v4 database on disk
/// with all 9 v3 tables, indexes, triggers, and seed rows (WITHOUT `savings_jars`
/// and `savings_jar_entries`).
void _createAuthenticV3SqlCipherDatabase({
  required String dbPath,
  required String hexKey256,
  required String projectId,
  required String expenseId,
  required String subscriptionId,
  required String batchId,
  required String ledgerTxId,
  required int nowMs,
  required int dayMs,
}) {
  final rawDb = sqlite.sqlite3.open(dbPath);
  try {
    configureSqlCipherRawDb(rawDb, hexKey256);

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

    rawDb.execute('''
      CREATE TABLE import_batches (
        id TEXT NOT NULL PRIMARY KEY,
        source TEXT NOT NULL,
        filename TEXT NOT NULL,
        imported_count INTEGER NOT NULL,
        skipped_count INTEGER NOT NULL DEFAULT 0,
        duplicate_count INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        CHECK (source IN ('wechat', 'alipay', 'bank')),
        CHECK (imported_count >= 0),
        CHECK (skipped_count >= 0),
        CHECK (duplicate_count >= 0)
      );
    ''');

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
        import_source TEXT NULL,
        external_tx_id TEXT NULL,
        import_batch_id TEXT NULL REFERENCES import_batches (id) ON UPDATE CASCADE ON DELETE SET NULL,
        import_fingerprint TEXT NULL,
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
        CHECK (linked_subscription_id IS NULL OR subscription_cycle_date_utc IS NOT NULL),
        CHECK (import_source IS NULL OR import_source IN ('manual', 'wechat', 'alipay', 'bank')),
        CHECK (external_tx_id IS NULL OR import_source IS NOT NULL)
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

    // v1/v2/v3 indexes & triggers
    rawDb.execute('CREATE INDEX idx_projects_status_deadline ON reimbursement_projects (status, deadline_at);');
    rawDb.execute('CREATE INDEX idx_projects_updated_at ON reimbursement_projects (updated_at);');
    rawDb.execute('CREATE INDEX idx_expenses_project_date ON expense_items (project_id, incurred_at, created_at);');
    rawDb.execute('CREATE INDEX idx_expenses_dup_fingerprint ON expense_items (incurred_at, amount_minor, currency);');
    rawDb.execute('CREATE INDEX idx_attachments_expense_sort ON attachment_files (expense_id, sort_order, created_at);');
    rawDb.execute('CREATE INDEX idx_attachments_sha256 ON attachment_files (sha256_hash);');
    rawDb.execute('CREATE INDEX idx_subscriptions_status_next_billing ON subscriptions (status, next_billing_at);');
    rawDb.execute('CREATE INDEX idx_subscriptions_trial ON subscriptions (is_trial, status, trial_ends_at);');
    rawDb.execute('CREATE INDEX idx_reminder_status_scheduled ON reminder_logs (status, scheduled_at);');
    rawDb.execute('CREATE INDEX idx_reminder_target ON reminder_logs (target_type, target_id);');
    rawDb.execute('CREATE INDEX idx_expenses_invoice_norm ON expense_items (invoice_number_normalized) WHERE invoice_number_normalized IS NOT NULL;');
    rawDb.execute('CREATE UNIQUE INDEX ux_reminder_dedup ON reminder_logs (target_type, target_id, reminder_kind, cycle_anchor_at, offset_days);');
    rawDb.execute('''
      CREATE TRIGGER trg_delete_project_reminders AFTER DELETE ON reimbursement_projects
      BEGIN DELETE FROM reminder_logs WHERE target_type = 'project' AND target_id = OLD.id; END;
    ''');
    rawDb.execute('''
      CREATE TRIGGER trg_delete_subscription_reminders AFTER DELETE ON subscriptions
      BEGIN DELETE FROM reminder_logs WHERE target_type = 'subscription' AND target_id = OLD.id; END;
    ''');
    rawDb.execute('CREATE INDEX idx_ledger_occurred_type ON ledger_transactions (occurred_at, type, created_at);');
    rawDb.execute('CREATE INDEX idx_ledger_category_date ON ledger_transactions (category, occurred_at);');
    rawDb.execute('CREATE INDEX idx_ledger_account_date ON ledger_transactions (account, occurred_at);');
    rawDb.execute('CREATE INDEX idx_ledger_reimbursable ON ledger_transactions (is_reimbursable, linked_expense_id, occurred_at);');
    rawDb.execute('CREATE INDEX idx_budgets_year_month ON monthly_budgets (year_month);');
    rawDb.execute('CREATE UNIQUE INDEX ux_ledger_sub_cycle ON ledger_transactions (linked_subscription_id, subscription_cycle_date_utc) WHERE linked_subscription_id IS NOT NULL AND subscription_cycle_date_utc IS NOT NULL;');
    rawDb.execute('CREATE UNIQUE INDEX ux_ledger_linked_expense ON ledger_transactions (linked_expense_id) WHERE linked_expense_id IS NOT NULL;');
    rawDb.execute('CREATE INDEX idx_ledger_linked_sub ON ledger_transactions (linked_subscription_id, occurred_at DESC) WHERE linked_subscription_id IS NOT NULL;');
    rawDb.execute('CREATE INDEX idx_import_batches_created ON import_batches (created_at);');
    rawDb.execute('CREATE UNIQUE INDEX ux_ledger_ext_tx ON ledger_transactions (import_source, external_tx_id) WHERE external_tx_id IS NOT NULL;');
    rawDb.execute('CREATE INDEX idx_ledger_import_batch ON ledger_transactions (import_batch_id) WHERE import_batch_id IS NOT NULL;');
    rawDb.execute('CREATE INDEX idx_ledger_import_fp ON ledger_transactions (import_fingerprint) WHERE import_fingerprint IS NOT NULL;');

    // Seed v3 data
    rawDb.execute(
      '''
      INSERT INTO reimbursement_projects
        (id, title, status, base_currency, budget_minor, created_at, updated_at)
      VALUES (?, 'Chengdu Q4 Claim', 'pending', 'CNY', 300000, ?, ?)
      ''',
      [projectId, nowMs, nowMs],
    );
    rawDb.execute(
      '''
      INSERT INTO expense_items
        (id, project_id, amount_minor, currency, converted_amount_minor, incurred_at, merchant, category, created_at, updated_at)
      VALUES (?, ?, 45600, 'CNY', 45600, ?, 'Chengdu Hotel', 'lodging', ?, ?)
      ''',
      [expenseId, projectId, dayMs, nowMs, nowMs],
    );
    rawDb.execute(
      '''
      INSERT INTO subscriptions
        (id, name, amount_minor, currency, billing_cycle, anchor_day_of_month, next_billing_at, created_at, updated_at)
      VALUES (?, 'iCloud+', 2100, 'CNY', 'monthly', 15, ?, ?, ?)
      ''',
      [subscriptionId, dayMs, nowMs, nowMs],
    );
    rawDb.execute(
      '''
      INSERT INTO import_batches
        (id, source, filename, imported_count, skipped_count, duplicate_count, created_at)
      VALUES (?, 'alipay', 'alipay_202612.csv', 1, 2, 0, ?)
      ''',
      [batchId, nowMs],
    );
    rawDb.execute(
      '''
      INSERT INTO ledger_transactions
        (id, type, category, amount_minor, currency, base_currency, converted_amount_minor, account, occurred_at, merchant, import_source, external_tx_id, import_batch_id, import_fingerprint, created_at, updated_at)
      VALUES (?, 'expense', 'food', 3250, 'CNY', 'CNY', 3250, 'alipay', ?, 'Luckin Coffee', 'alipay', 'ALIPAY-V3-001', ?, ?, ?, ?)
      ''',
      [ledgerTxId, dayMs, batchId, 'f' * 64, nowMs, nowMs],
    );
    rawDb.execute(
      '''
      INSERT INTO monthly_budgets
        (year_month, category, currency, budget_minor, exclude_reimbursable, created_at, updated_at)
      VALUES ('2026-12', '__total__', 'CNY', 400000, 1, ?, ?)
      ''',
      [nowMs, nowMs],
    );

    rawDb.execute('PRAGMA user_version = 3;');
  } finally {
    rawDb.close();
  }
}

Uint8List _buildLegacyArchive({
  required String passphrase,
  required Map<String, Object?> payloadJson,
  int iterations = 1500,
}) {
  final plaintextJson = utf8.encode(jsonEncode(payloadJson));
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
  out.setRange(0, 4, const [0x4C, 0x47, 0x42, 0x4B]);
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
  const subscriptionId = '44444444-4444-4444-8444-444444444444';
  const batchId = '77777777-7777-4777-8777-777777777771';
  const ledgerTxId = '88888888-8888-4888-8888-888888888881';
  const jarId1 = '99999999-9999-4999-8999-999999999901';
  const jarId2 = '99999999-9999-4999-8999-999999999902';
  const entryId1 = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa01';
  const entryId2 = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa02';
  const entryId3 = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa03';
  const entryId4 = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa04';

  final nowMs = DateTime.utc(2026, 12, 29, 10, 0).millisecondsSinceEpoch;
  final dayMs = DateTime.utc(2026, 12, 29).millisecondsSinceEpoch;
  final hexKey256 = '0123456789abcdef' * 4;

  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('SQLCipher Schema v3 -> v4 Migration & PiggyBankDao', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('leakguard_mig_v4_');
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
      'upgrades real on-disk SQLCipher v3 database to v4 with 100% row retention and identical schema parity vs fresh v4',
      () async {
        final dbPath = p.join(tempDir.path, defaultDatabaseFilename);
        _createAuthenticV3SqlCipherDatabase(
          dbPath: dbPath,
          hexKey256: hexKey256,
          projectId: projectId,
          expenseId: expenseId,
          subscriptionId: subscriptionId,
          batchId: batchId,
          ledgerTxId: ledgerTxId,
          nowMs: nowMs,
          dayMs: dayMs,
        );

        final upgradedDb = AppDatabase.openEncryptedAtPath(dbPath, hexKey256);
        final freshDb = AppDatabase.inMemory();
        addTearDown(() async {
          await upgradedDb.close();
          await freshDb.close();
        });

        expect(upgradedDb.schemaVersion, equals(6));
        expect(
          (await upgradedDb.customSelect('PRAGMA user_version;').getSingle())
              .read<int>('user_version'),
          equals(6),
        );
        expect(
          (await upgradedDb.customSelect('PRAGMA integrity_check;').getSingle())
              .data
              .values
              .first,
          equals('ok'),
        );
        expect(
          await upgradedDb.customSelect('PRAGMA foreign_key_check;').get(),
          isEmpty,
        );

        // Verify ALL pre-existing v3 rows retained 100% intact.
        expect((await upgradedDb.claimsDao.getAllProjects()).single.id, equals(projectId));
        expect(
          (await upgradedDb.claimsDao.getExpensesForProject(projectId)).single.amountMinor,
          equals(45600),
        );
        expect(
          (await upgradedDb.subscriptionsDao.getAllSubscriptions()).single.id,
          equals(subscriptionId),
        );
        expect((await upgradedDb.ledgerDao.getImportBatches()).single.id, equals(batchId));
        final preservedTx = (await upgradedDb.ledgerDao.getAllTransactions()).single;
        expect(preservedTx.id, equals(ledgerTxId));
        expect(preservedTx.amountMinor, equals(3250));
        expect(preservedTx.externalTxId, equals('ALIPAY-V3-001'));
        expect(
          (await upgradedDb.ledgerDao.getBudget('2026-12', MonthlyBudget.totalCategoryKey))!
              .budgetMinor,
          equals(400000),
        );

        // Verify 100% schema parity (tables, indexes, triggers) vs fresh v4 DB.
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

        final upgradedObjects = await readSchemaObjects(upgradedDb);
        final freshObjects = await readSchemaObjects(freshDb);

        expect(upgradedObjects['table'], containsAll(['savings_jars', 'savings_jar_entries']));
        expect(upgradedObjects['table'], equals(freshObjects['table']));
        expect(upgradedObjects['index'], equals(freshObjects['index']));
        expect(upgradedObjects['trigger'], equals(freshObjects['trigger']));
        expect(
          upgradedObjects['index'],
          containsAll([
            'idx_jar_entries_jar_date',
            'idx_jar_entries_batch',
            'ux_jar_entries_ext_tx',
            'idx_jar_entries_fp',
          ]),
        );
      },
    );

    test(
      'enforces savings_jars / savings_jar_entries CHECK constraints, ON DELETE CASCADE, ux_jar_entries_ext_tx, query plans, and PiggyBankDao balance math',
      () async {
        final dbPath = p.join(tempDir.path, 'v3_to_v4_constraints.db');
        _createAuthenticV3SqlCipherDatabase(
          dbPath: dbPath,
          hexKey256: hexKey256,
          projectId: projectId,
          expenseId: expenseId,
          subscriptionId: subscriptionId,
          batchId: batchId,
          ledgerTxId: ledgerTxId,
          nowMs: nowMs,
          dayMs: dayMs,
        );

        final db = AppDatabase.openEncryptedAtPath(dbPath, hexKey256);
        addTearDown(db.close);

        // Insert a valid savings jar.
        await db.piggyBankDao.insertJar(
          SavingsJarsCompanion.insert(
            id: jarId1,
            name: '攒钱去旅行',
            targetAmountMinor: const Value(500000),
            createdAt: nowMs,
            updatedAt: nowMs,
          ),
        );

        final foundJar = await db.piggyBankDao.findJarByNameIgnoreCase('  攒钱去旅行 ');
        expect(foundJar, isNotNull);
        expect(foundJar!.iconKey, equals('piggy'));
        expect(foundJar.colorKey, equals('emerald'));
        expect(foundJar.currency, equals('CNY'));
        expect(foundJar.archived, isFalse);

        // CHECK: negative target_amount_minor rejected.
        await expectLater(
          () => db.piggyBankDao.insertJar(
            SavingsJarsCompanion.insert(
              id: jarId2,
              name: 'Bad Target',
              targetAmountMinor: const Value(-1),
              createdAt: nowMs,
              updatedAt: nowMs,
            ),
          ),
          throwsA(isA<sqlite.SqliteException>()),
        );

        // CHECK: invalid entry kind rejected.
        await expectLater(
          () => db.piggyBankDao.insertEntry(
            SavingsJarEntriesCompanion.insert(
              id: entryId1,
              jarId: jarId1,
              kind: 'transfer',
              amountMinor: 500,
              currency: 'CNY',
              occurredAt: dayMs,
              createdAt: nowMs,
            ),
          ),
          throwsA(isA<sqlite.SqliteException>()),
        );

        // CHECK: zero amountMinor rejected.
        await expectLater(
          () => db.piggyBankDao.insertEntry(
            SavingsJarEntriesCompanion.insert(
              id: entryId1,
              jarId: jarId1,
              kind: 'deposit',
              amountMinor: 0,
              currency: 'CNY',
              occurredAt: dayMs,
              createdAt: nowMs,
            ),
          ),
          throwsA(isA<sqlite.SqliteException>()),
        );

        // Batch insert with insertOrIgnore: 2 unique + 1 duplicate externalTxId -> 2 inserted.
        final fp1 = '1' * 64;
        final fp2 = '2' * 64;
        final inserted = await db.piggyBankDao.insertEntriesBatch([
          SavingsJarEntriesCompanion.insert(
            id: entryId1,
            jarId: jarId1,
            kind: 'deposit',
            amountMinor: 10000,
            currency: 'CNY',
            occurredAt: dayMs,
            title: const Value('自动攒'),
            importBatchId: const Value(batchId),
            externalTxId: const Value('JAR-EXT-001'),
            importFingerprint: Value(fp1),
            createdAt: nowMs,
          ),
          SavingsJarEntriesCompanion.insert(
            id: entryId2,
            jarId: jarId1,
            kind: 'spend',
            amountMinor: 2726,
            currency: 'CNY',
            occurredAt: dayMs,
            title: const Value('淘宝闪购'),
            linkedLedgerTxId: const Value(ledgerTxId),
            importBatchId: const Value(batchId),
            externalTxId: const Value('JAR-EXT-002'),
            importFingerprint: Value(fp2),
            createdAt: nowMs + 1,
          ),
          // Conflicting externalTxId ignored cleanly!
          SavingsJarEntriesCompanion.insert(
            id: entryId3,
            jarId: jarId1,
            kind: 'deposit',
            amountMinor: 10000,
            currency: 'CNY',
            occurredAt: dayMs,
            externalTxId: const Value('JAR-EXT-001'),
            createdAt: nowMs + 2,
          ),
        ]);
        expect(inserted, equals(2));

        // Multiple manual entries with NULL externalTxId MUST succeed.
        await db.piggyBankDao.insertEntry(
          SavingsJarEntriesCompanion.insert(
            id: entryId3,
            jarId: jarId1,
            kind: 'deposit',
            amountMinor: 5000,
            currency: 'CNY',
            occurredAt: dayMs,
            externalTxId: const Value(null),
            createdAt: nowMs + 3,
          ),
        );
        await db.piggyBankDao.insertEntry(
          SavingsJarEntriesCompanion.insert(
            id: entryId4,
            jarId: jarId1,
            kind: 'withdraw',
            amountMinor: 1000,
            currency: 'CNY',
            occurredAt: dayMs,
            externalTxId: const Value(null),
            createdAt: nowMs + 4,
          ),
        );

        // Exact integer jar balance: 10000 + 5000 - 2726 - 1000 = 11274
        final totals = await db.piggyBankDao.computeJarTotals(jarId1);
        expect(totals.balanceMinor, equals(11274));
        expect(totals.totalDepositedMinor, equals(15000));
        expect(totals.totalOutflowMinor, equals(3726));
        expect(totals.entryCount, equals(4));

        // Verify dedup lookups & EXPLAIN QUERY PLAN for all 4 v4 indexes.
        expect(
          await db.piggyBankDao.findExistingExternalTxIds(['JAR-EXT-001', 'MISSING']),
          equals({'JAR-EXT-001'}),
        );
        expect(
          await db.piggyBankDao.findExistingImportFingerprints([fp1, '9' * 64]),
          equals({fp1}),
        );

        final jarDatePlan = await db
            .customSelect(
              '''
              EXPLAIN QUERY PLAN
              SELECT id FROM savings_jar_entries
              WHERE jar_id = ? ORDER BY occurred_at DESC
              ''',
              variables: [const Variable<String>(jarId1)],
            )
            .get();
        expect(
          jarDatePlan.map((r) => r.read<String>('detail')).join(' | '),
          contains('idx_jar_entries_jar_date'),
        );

        final batchPlan = await db
            .customSelect(
              '''
              EXPLAIN QUERY PLAN
              SELECT id FROM savings_jar_entries
              WHERE import_batch_id IS NOT NULL AND import_batch_id = ?
              ''',
              variables: [const Variable<String>(batchId)],
            )
            .get();
        expect(
          batchPlan.map((r) => r.read<String>('detail')).join(' | '),
          contains('idx_jar_entries_batch'),
        );

        final extPlan = await db
            .customSelect(
              '''
              EXPLAIN QUERY PLAN
              SELECT external_tx_id FROM savings_jar_entries
              WHERE external_tx_id IS NOT NULL AND external_tx_id IN (?)
              ''',
              variables: [const Variable<String>('JAR-EXT-001')],
            )
            .get();
        expect(
          extPlan.map((r) => r.read<String>('detail')).join(' | '),
          contains('ux_jar_entries_ext_tx'),
        );

        final fpPlan = await db
            .customSelect(
              '''
              EXPLAIN QUERY PLAN
              SELECT import_fingerprint FROM savings_jar_entries
              WHERE import_fingerprint IS NOT NULL AND import_fingerprint IN (?)
              ''',
              variables: [Variable<String>(fp1)],
            )
            .get();
        expect(
          fpPlan.map((r) => r.read<String>('detail')).join(' | '),
          contains('idx_jar_entries_fp'),
        );

        // Batch delete removes ONLY imported entries.
        expect(await db.piggyBankDao.deleteEntriesByBatchId(batchId), equals(2));
        expect((await db.piggyBankDao.getEntriesForJar(jarId1)), hasLength(2));

        // ON DELETE CASCADE deletes remaining entries when jar is deleted.
        expect(await db.piggyBankDao.deleteJarById(jarId1), equals(1));
        expect(await db.piggyBankDao.getAllEntries(), isEmpty);
      },
    );

    test(
      'EncryptedBackupService v4 round-trips all 11 tables and restores legacy v3 archive backward-compatibly',
      () async {
        final dbA = AppDatabase.inMemory();
        final dbB = AppDatabase.inMemory();
        addTearDown(() async {
          await dbA.close();
          await dbB.close();
        });

        final vaultA = AttachmentVaultImpl(
          baseDirectoryProvider: () async => Directory(p.join(tempDir.path, 'v4_vault_a')),
          clockUtc: () => DateTime.utc(2026, 12, 29),
        );
        final vaultB = AttachmentVaultImpl(
          baseDirectoryProvider: () async => Directory(p.join(tempDir.path, 'v4_vault_b')),
          clockUtc: () => DateTime.utc(2026, 12, 29),
        );
        final backupA = EncryptedBackupService(
          database: dbA,
          attachmentVault: vaultA,
          clockUtc: () => DateTime.utc(2026, 12, 29, 10, 0),
          pbkdf2Iterations: 1500,
        );
        final backupB = EncryptedBackupService(
          database: dbB,
          attachmentVault: vaultB,
          clockUtc: () => DateTime.utc(2026, 12, 29, 11, 0),
          pbkdf2Iterations: 1500,
        );

        const pass = 'V4-Backup-Roundtrip!';

        // 1. Seed jar + entry on dbA, then restore a genuine v3 backup (no savings_jars keys) -> jars cleared cleanly.
        await dbA.piggyBankDao.insertJar(
          SavingsJarsCompanion.insert(
            id: jarId1,
            name: 'Stale Jar',
            createdAt: nowMs,
            updatedAt: nowMs,
          ),
        );
        final v3Path = p.join(tempDir.path, 'legacy_v3.lgbk');
        final v3Payload = <String, Object?>{
          'format': 'leakguard_backup_v1',
          'schemaVersion': 3,
          'exportedAtUtcMs': nowMs,
          'tables': <String, Object?>{
            'reimbursement_projects': <Object?>[],
            'expense_items': <Object?>[],
            'attachment_files': <Object?>[],
            'subscriptions': <Object?>[],
            'reminder_logs': <Object?>[],
            'exchange_rates': <Object?>[],
            'import_batches': <Object?>[],
            'ledger_transactions': <Object?>[],
            'monthly_budgets': <Object?>[],
          },
          'attachments': <Object?>[],
        };
        await File(v3Path).writeAsBytes(
          _buildLegacyArchive(passphrase: pass, payloadJson: v3Payload),
          flush: true,
        );

        final v3Restore = await backupA.restoreEncryptedBackup(pass, v3Path);
        expect(v3Restore.schemaVersion, equals(3));
        expect(await dbA.piggyBankDao.getAllJars(), isEmpty);

        // 2. Populate v4 savings_jars + savings_jar_entries, export v4, restore into dbB.
        await dbA.piggyBankDao.insertJar(
          SavingsJarsCompanion.insert(
            id: jarId1,
            name: '私房钱',
            iconKey: const Value('sparkle'),
            colorKey: const Value('amber'),
            targetAmountMinor: const Value(200000),
            currency: const Value('CNY'),
            sortOrder: const Value(1),
            createdAt: nowMs,
            updatedAt: nowMs,
          ),
        );
        await dbA.piggyBankDao.insertEntry(
          SavingsJarEntriesCompanion.insert(
            id: entryId1,
            jarId: jarId1,
            kind: 'deposit',
            amountMinor: 50000,
            currency: 'CNY',
            occurredAt: dayMs,
            title: const Value('小荷包-自动攒'),
            notes: const Value('daily save'),
            externalTxId: const Value('ALI-JAR-100'),
            importFingerprint: Value('d' * 64),
            createdAt: nowMs,
          ),
        );

        final v4Path = p.join(tempDir.path, 'full_v4.lgbk');
        await backupA.exportEncryptedBackup(pass, v4Path);
        final v4Restore = await backupB.restoreEncryptedBackup(pass, v4Path);

        expect(v4Restore.schemaVersion, equals(6));
        final restoredJars = await dbB.piggyBankDao.getAllJars();
        expect(restoredJars, hasLength(1));
        expect(restoredJars.single.id, equals(jarId1));
        expect(restoredJars.single.name, equals('私房钱'));
        expect(restoredJars.single.iconKey, equals('sparkle'));
        expect(restoredJars.single.colorKey, equals('amber'));
        expect(restoredJars.single.targetAmountMinor, equals(200000));

        final restoredEntries = await dbB.piggyBankDao.getEntriesForJar(jarId1);
        expect(restoredEntries, hasLength(1));
        expect(restoredEntries.single.amountMinor, equals(50000));
        expect(restoredEntries.single.kind, equals('deposit'));
        expect(restoredEntries.single.externalTxId, equals('ALI-JAR-100'));

        expect(
          await dbB.customSelect('PRAGMA foreign_key_check;').get(),
          isEmpty,
        );
      },
    );
  });
}
