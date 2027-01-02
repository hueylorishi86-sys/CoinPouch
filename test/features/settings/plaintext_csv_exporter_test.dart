import 'dart:convert';
import 'dart:io';

import 'package:coinpouch/core/database/app_database.dart';
import 'package:coinpouch/core/domain/enums.dart';
import 'package:coinpouch/features/settings/data/plaintext_csv_export_service.dart';
import 'package:coinpouch/features/settings/domain/plaintext_csv_exporter.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  group('plaintext_csv_exporter pure helpers', () {
    test('escapeCsvField follows RFC 4180 without altering numbers or dates', () {
      expect(escapeCsvField('plain'), 'plain');
      expect(escapeCsvField('123.45'), '123.45');
      expect(escapeCsvField('2026-05-01'), '2026-05-01');
      expect(escapeCsvField('hello, world'), '"hello, world"');
      expect(escapeCsvField('say "hi"'), '"say ""hi"""');
      expect(escapeCsvField('line1\nline2'), '"line1\nline2"');
      expect(escapeCsvField('line1\r\nline2'), '"line1\r\nline2"');
      expect(
        escapeCsvField('a, "b"\r\nc'),
        '"a, ""b""\r\nc"',
      );
    });

    test('encodeCsvWithBom emits UTF-8 BOM, CRLF line endings, and Chinese text', () {
      final bytes = encodeCsvWithBom(
        <String>['名称', '备注'],
        <List<String>>[
          <String>['午餐,拉面', '加蛋 "半熟"\n好味'],
        ],
      );

      expect(bytes.sublist(0, 3), kUtf8Bom);
      final decoded = utf8.decode(bytes.sublist(3));
      expect(
        decoded,
        '名称,备注\r\n"午餐,拉面","加蛋 ""半熟""\n好味"\r\n',
      );
    });

    test('formatMinorAmount preserves exact integer minor-unit precision', () {
      expect(formatMinorAmount(12345, 'CNY'), '123.45');
      expect(formatMinorAmount(-50, 'CNY'), '-0.50');
      expect(formatMinorAmount(0, 'CNY'), '0.00');
      expect(formatMinorAmount(1500, 'JPY'), '1500');
      expect(formatMinorAmount(12345, 'KWD'), '12.345');
      expect(formatMinorAmount(-7, 'KWD'), '-0.007');
    });

    test('formatIsoDateUtc and formatIsoDateTimeUtc format UTC timestamps', () {
      final epochMs = DateTime.utc(2026, 3, 5, 8, 9, 10, 250).millisecondsSinceEpoch;
      expect(formatIsoDateUtc(epochMs), '2026-03-05');
      expect(formatIsoDateTimeUtc(epochMs), '2026-03-05T08:09:10.250Z');
    });
  });

  group('PlaintextCsvExportService', () {
    late AppDatabase db;
    late Directory tempRoot;

    setUp(() {
      db = AppDatabase.inMemory();
      tempRoot = Directory.systemTemp.createTempSync('coinpouch_csv_test_');
    });

    tearDown(() async {
      await db.close();
      if (tempRoot.existsSync()) {
        tempRoot.deleteSync(recursive: true);
      }
    });

    test('exports all 6 valid UTF-8 BOM CSV files on empty database', () async {
      final fixedNow = DateTime.utc(2026, 4, 18, 9, 30, 45);
      final service = PlaintextCsvExportService(
        database: db,
        clockUtc: () => fixedNow,
      );

      final result = await service.exportAllToDirectory(tempRoot);

      expect(
        result.outputDirectoryPath,
        p.join(tempRoot.path, 'coinpouch_plaintext_20260418_093045'),
      );
      expect(result.exportedAtUtc, fixedNow);
      expect(result.filePaths.length, 6);
      expect(result.totalFileSizeBytes, greaterThan(0));

      expect(result.rowCountsByFile, <String, int>{
        'transactions.csv': 0,
        'accounts.csv': PaymentAccount.values.length,
        'categories.csv': LedgerCategory.values.length,
        'reimbursements_and_loans.csv': 0,
        'subscriptions.csv': 0,
        'piggy_bank.csv': 0,
      });

      var sumSize = 0;
      for (final filePath in result.filePaths) {
        final file = File(filePath);
        expect(file.existsSync(), isTrue);
        expect(File('$filePath.tmp').existsSync(), isFalse);
        final bytes = file.readAsBytesSync();
        expect(bytes.sublist(0, 3), kUtf8Bom);
        sumSize += bytes.length;
      }
      expect(result.totalFileSizeBytes, sumSize);

      final accountsCsv = _readCsvWithoutBom(
        p.join(result.outputDirectoryPath, 'accounts.csv'),
      );
      final accountLines = accountsCsv.trim().split('\r\n');
      expect(
        accountLines.first,
        'account_code,currency,transaction_count,total_expense,total_income,net_amount',
      );
      expect(accountLines.length, 1 + PaymentAccount.values.length);
      expect(accountLines[1], 'wechat,CNY,0,0.00,0.00,0.00');
      expect(accountLines.last, 'other,CNY,0,0.00,0.00,0.00');
    });

    test('exports populated database across all 6 CSV categories accurately', () async {
      final t1 = DateTime.utc(2026, 4, 1).millisecondsSinceEpoch;
      final t2 = DateTime.utc(2026, 4, 2).millisecondsSinceEpoch;
      final createdAt = DateTime.utc(2026, 4, 2, 10, 15, 0).millisecondsSinceEpoch;

      // 1. Ledger transactions (expense in CNY + income in CNY + expense in JPY)
      await db.ledgerDao.insertTransaction(
        LedgerTransactionsCompanion.insert(
          id: '00000000-0000-4000-8000-000000000001',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          subCategory: const Value('午饭'),
          amountMinor: 3550,
          currency: 'CNY',
          baseCurrency: 'CNY',
          convertedAmountMinor: 3550,
          account: const Value(PaymentAccount.wechat),
          occurredAt: t1,
          merchant: const Value('沙县小吃,总店'),
          notes: const Value('加了"卤蛋"\n很香'),
          isReimbursable: const Value(true),
          importSource: const Value(LedgerImportSource.wechat),
          externalTxId: const Value('WX-20260401-01'),
          createdAt: createdAt,
          updatedAt: createdAt,
        ),
      );
      await db.ledgerDao.insertTransaction(
        LedgerTransactionsCompanion.insert(
          id: '00000000-0000-4000-8000-000000000002',
          type: LedgerTransactionType.income,
          category: LedgerCategory.salary,
          amountMinor: 100000,
          currency: 'CNY',
          baseCurrency: 'CNY',
          convertedAmountMinor: 100000,
          account: const Value(PaymentAccount.wechat),
          occurredAt: t2,
          merchant: const Value('公司发薪'),
          createdAt: createdAt,
          updatedAt: createdAt,
        ),
      );
      await db.ledgerDao.insertTransaction(
        LedgerTransactionsCompanion.insert(
          id: '00000000-0000-4000-8000-000000000003',
          type: LedgerTransactionType.expense,
          category: LedgerCategory.travel,
          amountMinor: 1200,
          currency: 'JPY',
          baseCurrency: 'CNY',
          exchangeRateMicros: const Value(50000),
          convertedAmountMinor: 6000,
          account: const Value(PaymentAccount.creditCard),
          occurredAt: t2,
          merchant: const Value('Tokyo Metro'),
          createdAt: createdAt,
          updatedAt: createdAt,
        ),
      );

      // 2. Custom sub-category
      await db.ledgerDao.insertCustomSubCategory(
        CustomSubCategoriesCompanion.insert(
          id: '00000000-0000-4000-8000-000000000010',
          category: LedgerCategory.food,
          name: '咖啡',
          createdAt: createdAt,
        ),
      );

      // 3. Settlement + Claim Project + Claim Expense
      await db.settlementsDao.insertRecord(
        SettlementRecordsCompanion.insert(
          id: '00000000-0000-4000-8000-000000000020',
          kind: SettlementKind.lend,
          status: const Value(SettlementStatus.open),
          title: '垫付机票',
          counterparty: const Value('张三'),
          amountMinor: 50000,
          settledAmountMinor: const Value(20000),
          currency: 'CNY',
          occurredAt: t1,
          dueAt: Value(t2),
          notes: const Value('分两次还'),
          createdAt: createdAt,
          updatedAt: createdAt,
        ),
      );
      await db.claimsDao.insertProject(
        ReimbursementProjectsCompanion.insert(
          id: '00000000-0000-4000-8000-000000000030',
          title: '上海出差报销',
          status: const Value(ProjectStatus.submitted),
          baseCurrency: 'CNY',
          deadlineAt: Value(t2),
          notes: const Value('Q2 差旅'),
          createdAt: createdAt,
          updatedAt: createdAt,
        ),
      );
      await db.claimsDao.insertExpense(
        ExpenseItemsCompanion.insert(
          id: '00000000-0000-4000-8000-000000000031',
          projectId: '00000000-0000-4000-8000-000000000030',
          amountMinor: 12345,
          currency: 'KWD',
          exchangeRateMicros: const Value(23000000),
          convertedAmountMinor: 28394,
          incurredAt: t1,
          merchant: const Value('Kuwait Hotel'),
          category: const Value(ExpenseCategory.lodging),
          notes: const Value('含早餐'),
          createdAt: createdAt,
          updatedAt: createdAt,
        ),
      );

      // 4. Subscription
      await db.subscriptionsDao.insertSubscription(
        SubscriptionsCompanion.insert(
          id: '00000000-0000-4000-8000-000000000040',
          name: 'iCloud+',
          providerChannel: const Value(BillingChannel.appleIap),
          category: const Value(SubscriptionCategory.cloud),
          amountMinor: 2100,
          currency: 'CNY',
          billingCycle: BillingCycle.monthly,
          anchorDayOfMonth: 15,
          nextBillingAt: t2,
          isTrial: const Value(true),
          trialEndsAt: Value(t2),
          status: const Value(SubscriptionStatus.active),
          remindDaysJson: const Value(<int>[3, 1, 0]),
          notes: const Value('200GB 套餐'),
          createdAt: createdAt,
          updatedAt: createdAt,
        ),
      );

      // 5. Piggy bank jar + entries
      await db.piggyBankDao.insertJar(
        SavingsJarsCompanion.insert(
          id: '00000000-0000-4000-8000-000000000050',
          name: '日本旅行基金',
          targetAmountMinor: const Value(200000),
          currency: const Value('JPY'),
          archived: const Value(false),
          createdAt: createdAt,
          updatedAt: createdAt,
        ),
      );
      await db.piggyBankDao.insertEntry(
        SavingsJarEntriesCompanion.insert(
          id: '00000000-0000-4000-8000-000000000051',
          jarId: '00000000-0000-4000-8000-000000000050',
          kind: 'deposit',
          amountMinor: 50000,
          currency: 'JPY',
          occurredAt: t1,
          title: const Value('三月定投'),
          notes: const Value('发薪转入'),
          createdAt: createdAt,
        ),
      );
      await db.piggyBankDao.insertEntry(
        SavingsJarEntriesCompanion.insert(
          id: '00000000-0000-4000-8000-000000000052',
          jarId: '00000000-0000-4000-8000-000000000050',
          kind: 'withdraw',
          amountMinor: 10000,
          currency: 'JPY',
          occurredAt: t2,
          title: const Value('订酒店'),
          createdAt: createdAt,
        ),
      );

      final service = PlaintextCsvExportService(
        database: db,
        clockUtc: () => DateTime.utc(2026, 4, 18, 12, 0, 0),
      );
      final result = await service.exportAllToDirectory(tempRoot);

      expect(result.rowCountsByFile, <String, int>{
        'transactions.csv': 3,
        'accounts.csv': PaymentAccount.values.length,
        'categories.csv': LedgerCategory.values.length + 1,
        'reimbursements_and_loans.csv': 3,
        'subscriptions.csv': 1,
        'piggy_bank.csv': 3,
      });

      // Verify transactions.csv (escaping, BOM, CNY 2dp & JPY 0dp)
      final txCsv = _readCsvWithoutBom(
        p.join(result.outputDirectoryPath, 'transactions.csv'),
      );
      expect(
        txCsv,
        contains(
          '00000000-0000-4000-8000-000000000001,2026-04-01,expense,food,午饭,35.50,CNY,35.50,CNY,wechat,"沙县小吃,总店","加了""卤蛋""\n很香",true,false,wechat,WX-20260401-01,2026-04-02T10:15:00.000Z',
        ),
      );
      expect(
        txCsv,
        contains(
          '00000000-0000-4000-8000-000000000003,2026-04-02,expense,travel,,1200,JPY,60.00,CNY,credit_card,Tokyo Metro,,false,false,manual,,2026-04-02T10:15:00.000Z',
        ),
      );

      // Verify accounts.csv (wechat net = 1000.00 - 35.50 = 964.50; credit_card JPY net = -1200)
      final accountsCsv = _readCsvWithoutBom(
        p.join(result.outputDirectoryPath, 'accounts.csv'),
      );
      expect(accountsCsv, contains('wechat,CNY,2,35.50,1000.00,964.50'));
      expect(accountsCsv, contains('credit_card,JPY,1,1200,0,-1200'));
      expect(accountsCsv, contains('cash,CNY,0,0.00,0.00,0.00'));

      // Verify categories.csv (built-in + custom)
      final categoriesCsv = _readCsvWithoutBom(
        p.join(result.outputDirectoryPath, 'categories.csv'),
      );
      expect(categoriesCsv, contains('food,expense,,false,'));
      expect(
        categoriesCsv,
        contains('food,expense,咖啡,true,2026-04-02T10:15:00.000Z'),
      );

      // Verify reimbursements_and_loans.csv (settlement + claim_project + KWD 3dp claim_expense)
      final reimbCsv = _readCsvWithoutBom(
        p.join(result.outputDirectoryPath, 'reimbursements_and_loans.csv'),
      );
      expect(
        reimbCsv,
        contains(
          'settlement,00000000-0000-4000-8000-000000000020,lend:open,垫付机票 (张三),2026-04-01,500.00,200.00,300.00,CNY,2026-04-02,分两次还,2026-04-02T10:15:00.000Z',
        ),
      );
      expect(
        reimbCsv,
        contains(
          'claim_project,00000000-0000-4000-8000-000000000030,submitted,上海出差报销,2026-04-02,283.94,0.00,283.94,CNY,2026-04-02,Q2 差旅,2026-04-02T10:15:00.000Z',
        ),
      );
      expect(
        reimbCsv,
        contains(
          'claim_expense,00000000-0000-4000-8000-000000000031,lodging,Kuwait Hotel,2026-04-01,12.345,0.000,12.345,KWD,2026-04-02,含早餐,2026-04-02T10:15:00.000Z',
        ),
      );

      // Verify subscriptions.csv
      final subCsv = _readCsvWithoutBom(
        p.join(result.outputDirectoryPath, 'subscriptions.csv'),
      );
      expect(
        subCsv,
        contains(
          '00000000-0000-4000-8000-000000000040,iCloud+,cloud,active,21.00,CNY,monthly,,2026-04-02,true,2026-04-02,apple_iap,"3,1,0",200GB 套餐,2026-04-02T10:15:00.000Z',
        ),
      );

      // Verify piggy_bank.csv (jar balance = 50000 - 10000 = 40000 JPY)
      final piggyCsv = _readCsvWithoutBom(
        p.join(result.outputDirectoryPath, 'piggy_bank.csv'),
      );
      expect(
        piggyCsv,
        contains(
          'jar,00000000-0000-4000-8000-000000000050,日本旅行基金,,,2026-04-02,40000,200000,JPY,,,false,2026-04-02T10:15:00.000Z',
        ),
      );
      expect(
        piggyCsv,
        contains(
          'entry,00000000-0000-4000-8000-000000000050,日本旅行基金,00000000-0000-4000-8000-000000000051,deposit,2026-04-01,50000,,JPY,manual,三月定投 - 发薪转入,false,2026-04-02T10:15:00.000Z',
        ),
      );
    });

    test('cleans up .tmp file when atomic write fails', () async {
      final service = PlaintextCsvExportService(
        database: db,
        clockUtc: () => DateTime.utc(2026, 4, 18, 12, 0, 1),
        writeTempFile: (tempFile, bytes) async {
          await tempFile.writeAsBytes(bytes, flush: true);
          throw const FileSystemException('Simulated disk full');
        },
      );

      await expectLater(
        () => service.exportAllToDirectory(tempRoot),
        throwsA(isA<FileSystemException>()),
      );

      final dir = Directory(
        p.join(tempRoot.path, 'coinpouch_plaintext_20260418_120001'),
      );
      expect(
        File(p.join(dir.path, 'transactions.csv.tmp')).existsSync(),
        isFalse,
      );
      expect(
        File(p.join(dir.path, 'transactions.csv')).existsSync(),
        isFalse,
      );
    });
  });
}

String _readCsvWithoutBom(String path) {
  final bytes = File(path).readAsBytesSync();
  expect(bytes.sublist(0, 3), kUtf8Bom);
  return utf8.decode(bytes.sublist(3));
}
