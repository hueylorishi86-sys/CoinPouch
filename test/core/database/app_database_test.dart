import 'dart:convert';
import 'dart:io';

import 'package:coinpouch/core/database/app_database.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite show sqlite3;
import 'package:sqlite3/sqlite3.dart' show SqliteException;

void main() {
  const projectId = '11111111-1111-4111-8111-111111111111';
  const expenseId = '22222222-2222-4222-8222-222222222222';
  const attachmentId1 = '33333333-3333-4333-8333-333333333331';
  const attachmentId2 = '33333333-3333-4333-8333-333333333332';
  const subscriptionId = '44444444-4444-4444-8444-444444444444';
  const reminderId1 = '55555555-5555-4555-8555-555555555551';
  const reminderId2 = '55555555-5555-4555-8555-555555555552';

  final nowMs = DateTime.utc(2026, 12, 28, 9, 0).millisecondsSinceEpoch;
  final dayMs = DateTime.utc(2026, 12, 28).millisecondsSinceEpoch;
  final sha256A = 'a' * 64;
  final sha256B = 'b' * 64;

  Future<void> seedProject(AppDatabase db, {String id = projectId}) async {
    await db
        .into(db.reimbursementProjects)
        .insert(
          ReimbursementProjectsCompanion.insert(
            id: id,
            title: 'Dec Shanghai Trip',
            baseCurrency: 'CNY',
            createdAt: nowMs,
            updatedAt: nowMs,
          ),
        );
  }

  Future<void> seedExpense(
    AppDatabase db, {
    String id = expenseId,
    String projId = projectId,
    String? invoiceNorm,
  }) async {
    await db
        .into(db.expenseItems)
        .insert(
          ExpenseItemsCompanion.insert(
            id: id,
            projectId: projId,
            amountMinor: 6850,
            currency: 'CNY',
            convertedAmountMinor: 6850,
            incurredAt: dayMs,
            invoiceNumberNormalized: Value(invoiceNorm),
            createdAt: nowMs,
            updatedAt: nowMs,
          ),
        );
  }

  Future<void> seedSubscription(
    AppDatabase db, {
    String id = subscriptionId,
  }) async {
    await db
        .into(db.subscriptions)
        .insert(
          SubscriptionsCompanion.insert(
            id: id,
            name: 'ChatGPT Plus',
            amountMinor: 2000,
            currency: 'USD',
            billingCycle: BillingCycle.monthly,
            anchorDayOfMonth: 28,
            nextBillingAt: dayMs,
            createdAt: nowMs,
            updatedAt: nowMs,
          ),
        );
  }

  group('Drift Schema v1 Integration Tests (DB-01..DB-07)', () {
    late AppDatabase db;

    setUpAll(() {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    });

    setUp(() {
      db = AppDatabase.inMemory();
    });

    tearDown(() async {
      await db.close();
    });

    test('DB-01: enables PRAGMA foreign_keys = ON and bundles SQLCipher v4', () async {
      final fkRow = await db.customSelect('PRAGMA foreign_keys;').getSingle();
      expect(fkRow.read<int>('foreign_keys'), equals(1));

      final cipherRows = await db.customSelect('PRAGMA cipher_version;').get();
      expect(cipherRows, isNotEmpty);
      expect(cipherRows.first.data.values.first.toString(), startsWith('4.'));
    });

    test('DB-02: enforces ON DELETE RESTRICT on expense_items.project_id', () async {
      await seedProject(db);
      await seedExpense(db);

      await expectLater(
        () => db.customStatement(
          'DELETE FROM reimbursement_projects WHERE id = ?',
          [projectId],
        ),
        throwsA(isA<SqliteException>()),
      );

      final remaining = await db.select(db.reimbursementProjects).get();
      expect(remaining.length, equals(1));
    });

    test('DB-03: enforces ON DELETE CASCADE on attachment_files.expense_id', () async {
      await seedProject(db);
      await seedExpense(db);

      await db
          .into(db.attachmentFiles)
          .insert(
            AttachmentFilesCompanion.insert(
              id: attachmentId1,
              expenseId: expenseId,
              fileType: AttachmentFileType.image,
              mimeType: 'image/jpeg',
              localRelPath: 'vault/2026/12/a.jpg',
              sha256Hash: sha256A,
              fileSizeBytes: 12345,
              createdAt: nowMs,
            ),
          );
      await db
          .into(db.attachmentFiles)
          .insert(
            AttachmentFilesCompanion.insert(
              id: attachmentId2,
              expenseId: expenseId,
              fileType: AttachmentFileType.pdf,
              mimeType: 'application/pdf',
              localRelPath: 'vault/2026/12/b.pdf',
              sha256Hash: sha256B,
              fileSizeBytes: 54321,
              pageCount: const Value(2),
              createdAt: nowMs,
            ),
          );

      expect((await db.select(db.attachmentFiles).get()).length, equals(2));

      await (db.delete(db.expenseItems)..where((t) => t.id.equals(expenseId))).go();

      expect(await db.select(db.attachmentFiles).get(), isEmpty);
    });

    test('DB-04: AFTER DELETE triggers clean up polymorphic reminder_logs', () async {
      await seedProject(db);
      await seedSubscription(db);

      await db
          .into(db.reminderLogs)
          .insert(
            ReminderLogsCompanion.insert(
              id: reminderId1,
              notificationId: 10001,
              targetType: ReminderTargetType.project,
              targetId: projectId,
              reminderKind: ReminderKind.projectDeadline,
              offsetDays: 3,
              cycleAnchorAt: dayMs,
              scheduledAt: nowMs,
              createdAt: nowMs,
            ),
          );
      await db
          .into(db.reminderLogs)
          .insert(
            ReminderLogsCompanion.insert(
              id: reminderId2,
              notificationId: 10002,
              targetType: ReminderTargetType.subscription,
              targetId: subscriptionId,
              reminderKind: ReminderKind.subscriptionRenewal,
              offsetDays: 1,
              cycleAnchorAt: dayMs,
              scheduledAt: nowMs,
              createdAt: nowMs,
            ),
          );

      expect((await db.select(db.reminderLogs).get()).length, equals(2));

      await (db.delete(db.reimbursementProjects)..where((t) => t.id.equals(projectId))).go();
      final afterProjectDelete = await db.select(db.reminderLogs).get();
      expect(afterProjectDelete.length, equals(1));
      expect(afterProjectDelete.single.targetType, equals(ReminderTargetType.subscription));

      await (db.delete(db.subscriptions)..where((t) => t.id.equals(subscriptionId))).go();
      expect(await db.select(db.reminderLogs).get(), isEmpty);
    });

    test('DB-05: enforces SQLite CHECK constraints against dirty writes', () async {
      await seedProject(db);

      // 1. amount_minor = 0 rejected
      await expectLater(
        () => db
            .into(db.expenseItems)
            .insert(
              ExpenseItemsCompanion.insert(
                id: expenseId,
                projectId: projectId,
                amountMinor: 0,
                currency: 'CNY',
                convertedAmountMinor: 0,
                incurredAt: dayMs,
                createdAt: nowMs,
                updatedAt: nowMs,
              ),
            ),
        throwsA(isA<SqliteException>()),
      );

      // 2. invalid status = 'foo' rejected via SQL CHECK
      await expectLater(
        () => db.customStatement(
          '''
          INSERT INTO reimbursement_projects
            (id, title, status, base_currency, created_at, updated_at)
          VALUES (?, 'Bad', 'foo', 'CNY', ?, ?)
          ''',
          ['99999999-9999-4999-8999-999999999999', nowMs, nowMs],
        ),
        throwsA(isA<SqliteException>()),
      );

      // 3. invalid currency length = 'CN' rejected via SQL CHECK
      await expectLater(
        () => db.customStatement(
          '''
          INSERT INTO expense_items
            (id, project_id, amount_minor, currency, converted_amount_minor, incurred_at, created_at, updated_at)
          VALUES (?, ?, 100, 'CN', 100, ?, ?, ?)
          ''',
          [expenseId, projectId, dayMs, nowMs, nowMs],
        ),
        throwsA(isA<SqliteException>()),
      );

      // 4. custom_days with custom_cycle_days = NULL rejected (and non-custom with non-null rejected)
      await expectLater(
        () => db
            .into(db.subscriptions)
            .insert(
              SubscriptionsCompanion.insert(
                id: subscriptionId,
                name: 'Bad Custom Cycle',
                amountMinor: 1000,
                currency: 'USD',
                billingCycle: BillingCycle.customDays,
                customCycleDays: const Value(null),
                anchorDayOfMonth: 15,
                nextBillingAt: dayMs,
                createdAt: nowMs,
                updatedAt: nowMs,
              ),
            ),
        throwsA(isA<SqliteException>()),
      );

      await expectLater(
        () => db
            .into(db.subscriptions)
            .insert(
              SubscriptionsCompanion.insert(
                id: subscriptionId,
                name: 'Bad Monthly With Custom Days',
                amountMinor: 1000,
                currency: 'USD',
                billingCycle: BillingCycle.monthly,
                customCycleDays: const Value(30),
                anchorDayOfMonth: 15,
                nextBillingAt: dayMs,
                createdAt: nowMs,
                updatedAt: nowMs,
              ),
            ),
        throwsA(isA<SqliteException>()),
      );

      // 7. exchange_rates.rate_micros = 0 rejected
      await expectLater(
        () => db
            .into(db.exchangeRates)
            .insert(
              ExchangeRatesCompanion.insert(
                fromCurrency: 'USD',
                toCurrency: 'CNY',
                rateMicros: 0,
                updatedAt: nowMs,
              ),
            ),
        throwsA(isA<SqliteException>()),
      );

      // 5. anchor_day_of_month = 32 rejected
      await expectLater(
        () => db
            .into(db.subscriptions)
            .insert(
              SubscriptionsCompanion.insert(
                id: subscriptionId,
                name: 'Bad Anchor Day',
                amountMinor: 1000,
                currency: 'USD',
                billingCycle: BillingCycle.monthly,
                anchorDayOfMonth: 32,
                nextBillingAt: dayMs,
                createdAt: nowMs,
                updatedAt: nowMs,
              ),
            ),
        throwsA(isA<SqliteException>()),
      );

      // 6. is_trial = true without trial_ends_at rejected
      await expectLater(
        () => db
            .into(db.subscriptions)
            .insert(
              SubscriptionsCompanion.insert(
                id: subscriptionId,
                name: 'Bad Trial',
                amountMinor: 1000,
                currency: 'USD',
                billingCycle: BillingCycle.monthly,
                anchorDayOfMonth: 15,
                nextBillingAt: dayMs,
                isTrial: const Value(true),
                trialEndsAt: const Value(null),
                createdAt: nowMs,
                updatedAt: nowMs,
              ),
            ),
        throwsA(isA<SqliteException>()),
      );
    });

    test('DB-06: enforces ux_reminder_dedup uniqueness and idempotent upsert', () async {
      await seedSubscription(db);

      final first = ReminderLogsCompanion.insert(
        id: reminderId1,
        notificationId: 20001,
        targetType: ReminderTargetType.subscription,
        targetId: subscriptionId,
        reminderKind: ReminderKind.subscriptionRenewal,
        offsetDays: 3,
        cycleAnchorAt: dayMs,
        scheduledAt: nowMs,
        createdAt: nowMs,
      );
      await db.into(db.reminderLogs).insert(first);

      // Duplicate dedup tuple with a different primary key must fail raw insert
      final duplicate = ReminderLogsCompanion.insert(
        id: reminderId2,
        notificationId: 20001,
        targetType: ReminderTargetType.subscription,
        targetId: subscriptionId,
        reminderKind: ReminderKind.subscriptionRenewal,
        offsetDays: 3,
        cycleAnchorAt: dayMs,
        scheduledAt: nowMs + 60000,
        createdAt: nowMs,
      );
      await expectLater(
        () => db.into(db.reminderLogs).insert(duplicate),
        throwsA(isA<SqliteException>()),
      );

      // Idempotent upsert via RemindersDao updates existing row cleanly
      await db.remindersDao.upsertReminderLog(duplicate);
      final rows = await db.select(db.reminderLogs).get();
      expect(rows.length, equals(1));
      expect(rows.single.scheduledAt, equals(nowMs + 60000));
    });

    test('DB-07: EXPLAIN QUERY PLAN hits idx_expenses_invoice_norm, idx_attachments_sha256, and idx_expenses_dup_fingerprint', () async {
      await seedProject(db);
      await seedExpense(db, invoiceNorm: '26312000000188219402');

      final invoicePlan = await db
          .customSelect(
            '''
        EXPLAIN QUERY PLAN
        SELECT id FROM expense_items
        WHERE invoice_number_normalized = ?
          AND invoice_number_normalized IS NOT NULL
        ''',
            variables: [const Variable<String>('26312000000188219402')],
          )
          .get();
      final invoiceDetails = invoicePlan.map((row) => row.read<String>('detail')).join(' | ');
      expect(invoiceDetails, contains('idx_expenses_invoice_norm'));

      final shaPlan = await db
          .customSelect(
            '''
        EXPLAIN QUERY PLAN
        SELECT id FROM attachment_files
        WHERE sha256_hash = ?
        ''',
            variables: [Variable<String>(sha256A)],
          )
          .get();
      final shaDetails = shaPlan.map((row) => row.read<String>('detail')).join(' | ');
      expect(shaDetails, contains('idx_attachments_sha256'));

      final dupPlan = await db
          .customSelect(
            '''
        EXPLAIN QUERY PLAN
        SELECT id FROM expense_items
        WHERE incurred_at = ? AND amount_minor = ? AND currency = ?
        ''',
            variables: [
              Variable<int>(dayMs),
              const Variable<int>(6850),
              const Variable<String>('CNY'),
            ],
          )
          .get();
      final dupDetails = dupPlan.map((row) => row.read<String>('detail')).join(' | ');
      expect(dupDetails, contains('idx_expenses_dup_fingerprint'));
    });

    test(
      'opens encrypted SQLCipher v4 file database with valid key and rejects wrong key',
      () async {
        final tempDir = await Directory.systemTemp.createTemp('coinpouch_db_test_');
        addTearDown(() async {
          if (tempDir.existsSync()) {
            await tempDir.delete(recursive: true);
          }
        });

        final dbPath = p.join(tempDir.path, 'coinpouch_enc.db');
        final validKey = '0123456789abcdef' * 4;
        final wrongKey = 'fedcba9876543210' * 4;

        final encDb1 = AppDatabase.openEncryptedAtPath(dbPath, validKey);
        await seedProject(encDb1);
        await encDb1.close();

        // Reopen with same key succeeds and reads persisted row
        final encDb2 = AppDatabase.openEncryptedAtPath(dbPath, validKey);
        final projects = await encDb2.select(encDb2.reimbursementProjects).get();
        expect(projects.length, equals(1));
        expect(projects.single.title, equals('Dec Shanghai Trip'));
        await encDb2.close();

        // Reopen with wrong key must fail
        final encDbWrong = AppDatabase.openEncryptedAtPath(dbPath, wrongKey);
        addTearDown(encDbWrong.close);
        await expectLater(
          () => encDbWrong.select(encDbWrong.reimbursementProjects).get(),
          throwsA(isA<SqliteException>()),
        );
      },
    );
  });

  group('Shared Domain Contracts', () {
    test('enforces ProjectStatus state machine transitions', () {
      expect(ProjectStatus.draft.canTransitionTo(ProjectStatus.pending), isTrue);
      expect(ProjectStatus.draft.canTransitionTo(ProjectStatus.submitted), isTrue);
      expect(ProjectStatus.draft.canTransitionTo(ProjectStatus.reimbursed), isFalse);

      expect(ProjectStatus.pending.canTransitionTo(ProjectStatus.draft), isTrue);
      expect(ProjectStatus.pending.canTransitionTo(ProjectStatus.submitted), isTrue);
      expect(ProjectStatus.pending.canTransitionTo(ProjectStatus.reimbursed), isFalse);

      expect(ProjectStatus.submitted.canTransitionTo(ProjectStatus.pending), isTrue);
      expect(ProjectStatus.submitted.canTransitionTo(ProjectStatus.reimbursed), isTrue);
      expect(ProjectStatus.submitted.canTransitionTo(ProjectStatus.draft), isFalse);

      expect(ProjectStatus.reimbursed.canTransitionTo(ProjectStatus.submitted), isTrue);
      expect(ProjectStatus.reimbursed.canTransitionTo(ProjectStatus.draft), isFalse);
      expect(ProjectStatus.reimbursed.canTransitionTo(ProjectStatus.pending), isFalse);

      const ex = InvalidProjectTransitionException(
        ProjectStatus.draft,
        ProjectStatus.reimbursed,
      );
      expect(ex.from, equals(ProjectStatus.draft));
      expect(ex.to, equals(ProjectStatus.reimbursed));
    });

    test('supports LocalWallTime comparison and ReimbursementProject copyWith null clearing', () {
      const t1 = LocalWallTime(year: 2026, month: 12, day: 28, hour: 9, minute: 0);
      const t2 = LocalWallTime(year: 2026, month: 12, day: 28, hour: 9, minute: 1);
      expect(t2.isAfter(t1), isTrue);
      expect(t1.isAtOrBefore(t1), isTrue);
      expect(t1.isAtOrBefore(t2), isTrue);
      expect(t2.isAtOrBefore(t1), isFalse);

      final nowUtc = DateTime.utc(2026, 12, 28, 9, 0);
      final proj = ReimbursementProject(
        id: projectId,
        title: 'Trip',
        status: ProjectStatus.submitted,
        baseCurrency: 'CNY',
        budget: Money(amountMinor: 500000, currencyCode: 'CNY'),
        submittedAtUtc: nowUtc,
        createdAtUtc: nowUtc,
        updatedAtUtc: nowUtc,
      );
      final reverted = proj.copyWith(
        status: ProjectStatus.pending,
        submittedAtUtc: null,
      );
      expect(reverted.status, equals(ProjectStatus.pending));
      expect(reverted.submittedAtUtc, isNull);
      expect(reverted.budget, equals(proj.budget));
    });
  });

  group('Drift Schema v4 -> v5 Migration & New Tables', () {
    setUpAll(() {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    });

    void createAuthenticV4Database({
      required String dbPath,
      required String hexKey256,
      required String ledgerTxId,
      required String jarId,
      required String jarEntryId,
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

        rawDb.execute('''
          CREATE TABLE savings_jars (
            id TEXT NOT NULL PRIMARY KEY,
            name TEXT NOT NULL,
            icon_key TEXT NOT NULL DEFAULT 'piggy',
            color_key TEXT NOT NULL DEFAULT 'emerald',
            target_amount_minor INTEGER NULL,
            currency TEXT NOT NULL DEFAULT 'CNY',
            archived INTEGER NOT NULL DEFAULT 0 CHECK (archived IN (0, 1)),
            sort_order INTEGER NOT NULL DEFAULT 0,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL,
            CHECK (length(trim(name)) >= 1 AND length(name) <= 80),
            CHECK (target_amount_minor IS NULL OR target_amount_minor >= 0),
            CHECK (length(currency) = 3)
          );
        ''');

        rawDb.execute('''
          CREATE TABLE savings_jar_entries (
            id TEXT NOT NULL PRIMARY KEY,
            jar_id TEXT NOT NULL REFERENCES savings_jars (id) ON UPDATE CASCADE ON DELETE CASCADE,
            kind TEXT NOT NULL,
            amount_minor INTEGER NOT NULL,
            currency TEXT NOT NULL DEFAULT 'CNY',
            occurred_at INTEGER NOT NULL,
            title TEXT NOT NULL DEFAULT '',
            notes TEXT NOT NULL DEFAULT '',
            linked_ledger_tx_id TEXT NULL REFERENCES ledger_transactions (id) ON UPDATE CASCADE ON DELETE SET NULL,
            import_batch_id TEXT NULL REFERENCES import_batches (id) ON UPDATE CASCADE ON DELETE SET NULL,
            external_tx_id TEXT NULL,
            import_fingerprint TEXT NULL,
            created_at INTEGER NOT NULL,
            CHECK (kind IN ('deposit', 'withdraw', 'spend')),
            CHECK (amount_minor > 0),
            CHECK (length(currency) = 3)
          );
        ''');

        // v1..v4 indexes & triggers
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
        rawDb.execute('CREATE INDEX idx_jar_entries_jar_date ON savings_jar_entries (jar_id, occurred_at);');
        rawDb.execute('CREATE INDEX idx_jar_entries_batch ON savings_jar_entries (import_batch_id) WHERE import_batch_id IS NOT NULL;');
        rawDb.execute('CREATE UNIQUE INDEX ux_jar_entries_ext_tx ON savings_jar_entries (external_tx_id) WHERE external_tx_id IS NOT NULL;');
        rawDb.execute('CREATE INDEX idx_jar_entries_fp ON savings_jar_entries (import_fingerprint) WHERE import_fingerprint IS NOT NULL;');

        // Seed v4 data including a FK link from savings_jar_entries -> ledger_transactions
        rawDb.execute(
          '''
          INSERT INTO ledger_transactions
            (id, type, category, amount_minor, currency, base_currency, converted_amount_minor, account, occurred_at, merchant, created_at, updated_at)
          VALUES (?, 'expense', 'food', 2850, 'CNY', 'CNY', 2850, 'wechat', ?, 'Old V4 Lunch', ?, ?)
          ''',
          [ledgerTxId, dayMs, nowMs, nowMs],
        );
        rawDb.execute(
          '''
          INSERT INTO savings_jars
            (id, name, created_at, updated_at)
          VALUES (?, 'Travel Jar', ?, ?)
          ''',
          [jarId, nowMs, nowMs],
        );
        rawDb.execute(
          '''
          INSERT INTO savings_jar_entries
            (id, jar_id, kind, amount_minor, currency, occurred_at, title, linked_ledger_tx_id, created_at)
          VALUES (?, ?, 'spend', 2850, 'CNY', ?, 'Linked Jar Spend', ?, ?)
          ''',
          [jarEntryId, jarId, dayMs, ledgerTxId, nowMs],
        );

        rawDb.execute('PRAGMA user_version = 4;');
      } finally {
        rawDb.close();
      }
    }

    test('upgrades v4 SQLCipher DB to v5 preserving rows, accepting new categories, and achieving schema parity', () async {
      final tempDir = await Directory.systemTemp.createTemp('coinpouch_v4_to_v5_');
      addTearDown(() async {
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      });

      final dbPath = p.join(tempDir.path, 'v4_upgrade.db');
      final hexKey = '0123456789abcdef' * 4;
      const existingTxId = '66666666-6666-4666-8666-666666666601';
      const petsTxId = '66666666-6666-4666-8666-666666666602';
      const transferTxId = '66666666-6666-4666-8666-666666666603';
      const jarId = '77777777-7777-4777-8777-777777777701';
      const jarEntryId = '77777777-7777-4777-8777-777777777702';
      const customSubId1 = '88888888-8888-4888-8888-888888888801';
      const customSubId2 = '88888888-8888-4888-8888-888888888802';
      const settlementId = '99999999-9999-4999-8999-999999999901';

      createAuthenticV4Database(
        dbPath: dbPath,
        hexKey256: hexKey,
        ledgerTxId: existingTxId,
        jarId: jarId,
        jarEntryId: jarEntryId,
      );

      final upgradedDb = AppDatabase.openEncryptedAtPath(dbPath, hexKey);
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
        (await upgradedDb.customSelect('PRAGMA foreign_keys;').getSingle())
            .read<int>('foreign_keys'),
        equals(1),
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

      // Existing v4 rows survive intact with default subCategory == ''
      final existingTx = await upgradedDb.ledgerDao.getTransactionById(existingTxId);
      expect(existingTx, isNotNull);
      expect(existingTx!.merchant, equals('Old V4 Lunch'));
      expect(existingTx.amountMinor, equals(2850));
      expect(existingTx.subCategory, equals(''));

      final jarEntries = await upgradedDb.piggyBankDao.getEntriesForJar(jarId);
      expect(jarEntries, hasLength(1));
      expect(jarEntries.single.linkedLedgerTxId, equals(existingTxId));

      // Inserting new v3 categories ('pets', 'transfer') with subCategory works!
      await upgradedDb.ledgerDao.insertTransaction(
        LedgerTransactionsCompanion.insert(
          id: petsTxId,
          type: LedgerTransactionType.expense,
          category: LedgerCategory.pets,
          subCategory: const Value('宠物主粮'),
          amountMinor: 12800,
          currency: 'CNY',
          baseCurrency: 'CNY',
          convertedAmountMinor: 12800,
          occurredAt: dayMs,
          merchant: const Value('渴望猫粮'),
          createdAt: nowMs,
          updatedAt: nowMs,
        ),
      );
      await upgradedDb.ledgerDao.insertTransaction(
        LedgerTransactionsCompanion.insert(
          id: transferTxId,
          type: LedgerTransactionType.expense,
          category: LedgerCategory.transfer,
          subCategory: const Value('亲友转账'),
          amountMinor: 50000,
          currency: 'CNY',
          baseCurrency: 'CNY',
          convertedAmountMinor: 50000,
          occurredAt: dayMs,
          merchant: const Value('转账给好友'),
          createdAt: nowMs + 1,
          updatedAt: nowMs + 1,
        ),
      );
      final petsRow = await upgradedDb.ledgerDao.getTransactionById(petsTxId);
      expect(petsRow!.category, equals(LedgerCategory.pets));
      expect(petsRow.subCategory, equals('宠物主粮'));

      // CustomSubCategories CRUD + unique (category, name) index check
      await upgradedDb.ledgerDao.insertCustomSubCategory(
        CustomSubCategoriesCompanion.insert(
          id: customSubId1,
          category: LedgerCategory.food,
          name: '夜宵',
          createdAt: nowMs,
        ),
      );
      await expectLater(
        () => upgradedDb.ledgerDao.insertCustomSubCategory(
          CustomSubCategoriesCompanion.insert(
            id: customSubId2,
            category: LedgerCategory.food,
            name: '夜宵',
            createdAt: nowMs + 1,
          ),
        ),
        throwsA(isA<SqliteException>()),
      );
      final foodCustomSubs = await upgradedDb.ledgerDao.getCustomSubCategories(
        category: LedgerCategory.food,
      );
      expect(foodCustomSubs, hasLength(1));
      expect(foodCustomSubs.single.name, equals('夜宵'));

      // SettlementRecords CRUD + CHECK + ON DELETE SET NULL on linkedProjectId
      await seedProject(upgradedDb);
      await upgradedDb.settlementsDao.insertRecord(
        SettlementRecordsCompanion.insert(
          id: settlementId,
          kind: SettlementKind.reimburse,
          title: '客户招待打车',
          counterparty: const Value('公司财务'),
          amountMinor: 8600,
          currency: 'CNY',
          occurredAt: dayMs,
          linkedProjectId: const Value(projectId),
          createdAt: nowMs,
          updatedAt: nowMs,
        ),
      );
      final settledCheck = await upgradedDb.settlementsDao.getById(settlementId);
      expect(settledCheck!.status, equals(SettlementStatus.open));
      expect(settledCheck.linkedProjectId, equals(projectId));

      await (upgradedDb.delete(upgradedDb.reimbursementProjects)
            ..where((t) => t.id.equals(projectId)))
          .go();
      final afterProjectDeleted = await upgradedDb.settlementsDao.getById(settlementId);
      expect(afterProjectDeleted, isNotNull);
      expect(afterProjectDeleted!.linkedProjectId, isNull);

      // Schema parity (tables, indexes, triggers) vs fresh v5 database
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
      expect(
        upgradedObjects['table'],
        containsAll(['custom_sub_categories', 'settlement_records', 'settlement_payments']),
      );
      expect(upgradedObjects['table'], equals(freshObjects['table']));
      expect(upgradedObjects['index'], equals(freshObjects['index']));
      expect(upgradedObjects['trigger'], equals(freshObjects['trigger']));
    });

    test('upgrades v5 SQLCipher DB to v6 backfilling settled_amount_minor and creating settlement_payments', () async {
      final tempDir = await Directory.systemTemp.createTemp('coinpouch_v5_to_v6_');
      addTearDown(() async {
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      });

      final dbPath = p.join(tempDir.path, 'v5_upgrade.db');
      final hexKey = '0123456789abcdef' * 4;
      const existingTxId = '66666666-6666-4666-8666-666666666611';
      const jarId = '77777777-7777-4777-8777-777777777711';
      const jarEntryId = '77777777-7777-4777-8777-777777777712';
      const openSettlementId = '99999999-9999-4999-8999-999999999911';
      const settledSettlementId = '99999999-9999-4999-8999-999999999912';
      const paymentId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa11';

      createAuthenticV4Database(
        dbPath: dbPath,
        hexKey256: hexKey,
        ledgerTxId: existingTxId,
        jarId: jarId,
        jarEntryId: jarEntryId,
      );

      final rawDb = sqlite.sqlite3.open(dbPath);
      try {
        configureSqlCipherRawDb(rawDb, hexKey);
        rawDb.execute('''
          CREATE TABLE custom_sub_categories (
            id TEXT NOT NULL PRIMARY KEY,
            category TEXT NOT NULL,
            name TEXT NOT NULL,
            sort_order INTEGER NOT NULL DEFAULT 0,
            created_at INTEGER NOT NULL,
            CHECK (length(trim(name)) >= 1 AND length(name) <= 40)
          );
        ''');
        rawDb.execute(
          'CREATE UNIQUE INDEX ux_custom_sub_cat_name ON custom_sub_categories (category, name);',
        );
        rawDb.execute('''
          CREATE TABLE settlement_records (
            id TEXT NOT NULL PRIMARY KEY,
            kind TEXT NOT NULL,
            status TEXT NOT NULL DEFAULT 'open',
            title TEXT NOT NULL,
            counterparty TEXT NOT NULL DEFAULT '',
            amount_minor INTEGER NOT NULL,
            currency TEXT NOT NULL,
            occurred_at INTEGER NOT NULL,
            due_at INTEGER NULL,
            settled_at INTEGER NULL,
            notes TEXT NOT NULL DEFAULT '',
            linked_project_id TEXT NULL REFERENCES reimbursement_projects (id) ON UPDATE CASCADE ON DELETE SET NULL,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL,
            CHECK (amount_minor > 0),
            CHECK (length(currency) = 3),
            CHECK (kind IN ('reimburse', 'lend', 'borrow')),
            CHECK (status IN ('open', 'settled')),
            CHECK (length(trim(title)) >= 1 AND length(title) <= 120)
          );
        ''');
        rawDb.execute(
          'CREATE INDEX idx_settlements_status_kind_date ON settlement_records (status, kind, occurred_at);',
        );
        rawDb.execute(
          '''
          INSERT INTO settlement_records
            (id, kind, status, title, counterparty, amount_minor, currency, occurred_at, created_at, updated_at)
          VALUES (?, 'lend', 'open', 'Open IOU', 'Alice', 12000, 'CNY', ?, ?, ?)
          ''',
          [openSettlementId, dayMs, nowMs, nowMs],
        );
        rawDb.execute(
          '''
          INSERT INTO settlement_records
            (id, kind, status, title, counterparty, amount_minor, currency, occurred_at, settled_at, created_at, updated_at)
          VALUES (?, 'reimburse', 'settled', 'Settled Taxi', 'Corp', 8800, 'CNY', ?, ?, ?, ?)
          ''',
          [settledSettlementId, dayMs, nowMs, nowMs, nowMs],
        );
        rawDb.execute('PRAGMA user_version = 5;');
      } finally {
        rawDb.close();
      }

      final upgradedDb = AppDatabase.openEncryptedAtPath(dbPath, hexKey);
      addTearDown(upgradedDb.close);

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

      final openRow = await upgradedDb.settlementsDao.getById(openSettlementId);
      expect(openRow, isNotNull);
      expect(openRow!.settledAmountMinor, equals(0));

      final settledRow = await upgradedDb.settlementsDao.getById(settledSettlementId);
      expect(settledRow, isNotNull);
      expect(settledRow!.settledAmountMinor, equals(8800));

      // Verify settlement_payments CHECK (> 0) and ON DELETE CASCADE
      await expectLater(
        () => upgradedDb.settlementsDao.insertPayment(
          SettlementPaymentsCompanion.insert(
            id: paymentId,
            settlementId: openSettlementId,
            amountMinor: 0,
            occurredAt: dayMs,
            createdAt: nowMs,
          ),
        ),
        throwsA(isA<SqliteException>()),
      );

      await upgradedDb.settlementsDao.insertPayment(
        SettlementPaymentsCompanion.insert(
          id: paymentId,
          settlementId: openSettlementId,
          amountMinor: 4000,
          occurredAt: dayMs,
          notes: const Value('First installment'),
          createdAt: nowMs,
        ),
      );
      expect(await upgradedDb.settlementsDao.getPayments(openSettlementId), hasLength(1));

      await upgradedDb.settlementsDao.deleteRecordById(openSettlementId);
      expect(await upgradedDb.settlementsDao.getPayments(openSettlementId), isEmpty);
    });
  });

  group('DB filename migration & SQLCipher self-check', () {
    test('migrateLegacyDatabaseFileIfNeeded renames legacy DB and sidecars', () async {
      final tempDir = await Directory.systemTemp.createTemp('coinpouch_db_mig_');
      addTearDown(() async {
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      });

      final legacyDb = File(p.join(tempDir.path, legacyDatabaseFilename));
      final legacyWal = File('${legacyDb.path}-wal');
      final legacyShm = File('${legacyDb.path}-shm');
      await legacyDb.writeAsString('legacy-db');
      await legacyWal.writeAsString('legacy-wal');
      await legacyShm.writeAsString('legacy-shm');

      await migrateLegacyDatabaseFileIfNeeded(tempDir);

      final targetDb = File(p.join(tempDir.path, defaultDatabaseFilename));
      final targetWal = File('${targetDb.path}-wal');
      final targetShm = File('${targetDb.path}-shm');
      expect(defaultDatabaseFilename, equals('coinpouch_v1.db'));
      expect(legacyDatabaseFilename, equals('leakguard_v1.db'));
      expect(targetDb.existsSync(), isTrue);
      expect(targetWal.existsSync(), isTrue);
      expect(targetShm.existsSync(), isTrue);
      expect(await targetDb.readAsString(), equals('legacy-db'));
      expect(await targetWal.readAsString(), equals('legacy-wal'));
      expect(await targetShm.readAsString(), equals('legacy-shm'));
      expect(legacyDb.existsSync(), isFalse);
      expect(legacyWal.existsSync(), isFalse);
      expect(legacyShm.existsSync(), isFalse);
    });

    test('migrateLegacyDatabaseFileIfNeeded is a no-op when target DB exists', () async {
      final tempDir = await Directory.systemTemp.createTemp('coinpouch_db_noop_');
      addTearDown(() async {
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      });

      final targetDb = File(p.join(tempDir.path, defaultDatabaseFilename));
      final legacyDb = File(p.join(tempDir.path, legacyDatabaseFilename));
      await targetDb.writeAsString('new-db');
      await legacyDb.writeAsString('old-db');

      await migrateLegacyDatabaseFileIfNeeded(tempDir);

      expect(await targetDb.readAsString(), equals('new-db'));
      expect(await legacyDb.readAsString(), equals('old-db'));
    });

    test('configureSqlCipherRawDb verifies SQLCipher active and encrypts header bytes', () async {
      final tempDir = await Directory.systemTemp.createTemp('coinpouch_cipher_check_');
      addTearDown(() async {
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      });

      final dbPath = p.join(tempDir.path, defaultDatabaseFilename);
      final hexKey = '0123456789abcdef' * 4;
      final rawDb = sqlite.sqlite3.open(dbPath);
      String cipherVersion;
      try {
        configureSqlCipherRawDb(rawDb, hexKey);
        cipherVersion = verifySqlCipherActive(rawDb);
        rawDb.execute('CREATE TABLE t (id INTEGER PRIMARY KEY, val TEXT);');
        rawDb.execute("INSERT INTO t (val) VALUES ('secret');");
      } finally {
        rawDb.close();
      }

      expect(cipherVersion, isNotEmpty);
      expect(cipherVersion, startsWith('4.'));

      final bytes = await File(dbPath).readAsBytes();
      expect(bytes.length, greaterThanOrEqualTo(16));
      final header16 = bytes.sublist(0, 16);
      final plaintextPrefix = utf8.encode('SQLite format 3');
      final startsWithPlaintext = List<int>.generate(
        plaintextPrefix.length,
        (i) => header16[i],
      ).toString() == plaintextPrefix.toString();
      expect(startsWithPlaintext, isFalse);
    });
  });
}
