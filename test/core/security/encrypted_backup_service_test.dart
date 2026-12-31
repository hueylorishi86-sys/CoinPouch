import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:coinpouch/core/database/app_database.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/security/pbkdf2.dart';
import 'package:coinpouch/core/security/security_providers.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tempDir;
  late AppDatabase sourceDb;
  late AppDatabase targetDb;
  late AttachmentVaultImpl sourceVault;
  late AttachmentVaultImpl targetVault;
  late EncryptedBackupService sourceBackup;
  late EncryptedBackupService targetBackup;

  const projectId = '11111111-1111-4111-8111-111111111111';
  const expenseId = '22222222-2222-4222-8222-222222222222';
  const attachImgId = '33333333-3333-4333-8333-333333333331';
  const attachPdfId = '33333333-3333-4333-8333-333333333332';
  const subscriptionId = '44444444-4444-4444-8444-444444444444';
  const reminderId = '55555555-5555-4555-8555-555555555555';
  const ledgerTxSubId = '66666666-6666-4666-8666-666666666661';
  const ledgerTxClaimId = '66666666-6666-4666-8666-666666666662';
  const ledgerTxImportedId = '66666666-6666-4666-8666-666666666663';
  const importBatchId = '77777777-7777-4777-8777-777777777771';
  const customSubCatId = '88888888-8888-4888-8888-888888888801';
  const settlementId = '99999999-9999-4999-8999-999999999901';
  const settlementPaymentId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaa01';
  final importFingerprintHex = 'f' * 64;

  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('coinpouch_backup_test_');
    sourceDb = AppDatabase.inMemory();
    targetDb = AppDatabase.inMemory();

    var srcCounter = 0;
    sourceVault = AttachmentVaultImpl(
      baseDirectoryProvider: () async => Directory(p.join(tempDir.path, 'src_docs')),
      clockUtc: () => DateTime.utc(2026, 12, 27),
      idGenerator: () => 'aaaaaaaa-aaaa-4aaa-8aaa-${(++srcCounter).toString().padLeft(12, '0')}',
    );
    targetVault = AttachmentVaultImpl(
      baseDirectoryProvider: () async => Directory(p.join(tempDir.path, 'dst_docs')),
      clockUtc: () => DateTime.utc(2026, 12, 27),
    );

    sourceBackup = EncryptedBackupService(
      database: sourceDb,
      attachmentVault: sourceVault,
      clockUtc: () => DateTime.utc(2026, 12, 27, 12, 0, 0),
      pbkdf2Iterations: 1500,
    );
    targetBackup = EncryptedBackupService(
      database: targetDb,
      attachmentVault: targetVault,
      clockUtc: () => DateTime.utc(2026, 12, 27, 13, 0, 0),
      pbkdf2Iterations: 1500,
    );
  });

  tearDown(() async {
    await sourceDb.close();
    await targetDb.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<({Uint8List jpegBytes, Uint8List pdfBytes, VaultStoredFile img, VaultStoredFile pdf})>
  seedCompleteSourceState() async {
    final incomingDir = Directory(p.join(tempDir.path, 'incoming'));
    await incomingDir.create(recursive: true);

    final jpegBytes = Uint8List.fromList([
      0xFF,
      0xD8,
      0xFF,
      0xE0,
      0x00,
      0x10,
      0x4A,
      0x46,
      0x49,
      0x46,
      0x11,
      0x22,
      0x33,
      0xFF,
      0xD9,
    ]);
    final pdfBytes = Uint8List.fromList(
      utf8.encode(
        '%PDF-1.4\n1 0 obj << /Type /Page >> endobj\nSECRET_INVOICE_PAYLOAD_92000\n%%EOF',
      ),
    );

    final srcImgFile = File(p.join(incomingDir.path, 'hotel.jpg'))
      ..writeAsBytesSync(jpegBytes, flush: true);
    final srcPdfFile = File(p.join(incomingDir.path, 'einvoice.pdf'))
      ..writeAsBytesSync(pdfBytes, flush: true);

    final storedImg = await sourceVault.importFile(srcImgFile.path, AttachmentFileType.image);
    final storedPdf = await sourceVault.importFile(srcPdfFile.path, AttachmentFileType.pdf);

    final nowMs = DateTime.utc(2026, 12, 24).millisecondsSinceEpoch;
    final deadlineMs = DateTime.utc(2026, 12, 31).millisecondsSinceEpoch;

    await sourceDb.claimsDao.insertProject(
      ReimbursementProjectsCompanion.insert(
        id: projectId,
        title: '上海出差报销单 SecretProject',
        status: const Value(ProjectStatus.pending),
        baseCurrency: 'CNY',
        budgetMinor: const Value(500000),
        deadlineAt: Value(deadlineMs),
        deadlineRemindDays: const Value(3),
        unpaidFollowUpDays: const Value(15),
        notes: const Value('Q4 client visit'),
        createdAt: nowMs,
        updatedAt: nowMs,
      ),
    );

    await sourceDb.claimsDao.insertExpense(
      ExpenseItemsCompanion.insert(
        id: expenseId,
        projectId: projectId,
        amountMinor: 92000,
        currency: 'CNY',
        exchangeRateMicros: const Value(1000000),
        convertedAmountMinor: 92000,
        incurredAt: DateTime.utc(2026, 12, 23).millisecondsSinceEpoch,
        merchant: const Value('上海全季虹桥酒店管理有限公司'),
        merchantNormalized: const Value('上海全季虹桥酒店管理'),
        category: const Value(ExpenseCategory.lodging),
        invoiceNumber: const Value('26312000000188219402'),
        invoiceCode: const Value('031002300211'),
        invoiceNumberNormalized: const Value('26312000000188219402'),
        ocrRawText: const Value('价税合计 ¥920.00'),
        ocrVerified: const Value(true),
        duplicateWarningDismissed: const Value(false),
        notes: const Value('2 nights'),
        createdAt: nowMs,
        updatedAt: nowMs,
      ),
    );

    await sourceDb.claimsDao.insertAttachment(
      AttachmentFilesCompanion.insert(
        id: attachImgId,
        expenseId: expenseId,
        fileType: AttachmentFileType.image,
        mimeType: storedImg.mimeType,
        localRelPath: storedImg.localRelPath,
        originalFilename: const Value('hotel.jpg'),
        sha256Hash: storedImg.sha256Hash,
        fileSizeBytes: storedImg.fileSizeBytes,
        pageCount: Value(storedImg.pageCount),
        sortOrder: const Value(0),
        createdAt: nowMs,
      ),
    );

    await sourceDb.claimsDao.insertAttachment(
      AttachmentFilesCompanion.insert(
        id: attachPdfId,
        expenseId: expenseId,
        fileType: AttachmentFileType.pdf,
        mimeType: storedPdf.mimeType,
        localRelPath: storedPdf.localRelPath,
        originalFilename: const Value('einvoice.pdf'),
        sha256Hash: storedPdf.sha256Hash,
        fileSizeBytes: storedPdf.fileSizeBytes,
        pageCount: Value(storedPdf.pageCount),
        sortOrder: const Value(1),
        createdAt: nowMs,
      ),
    );

    await sourceDb.subscriptionsDao.insertSubscription(
      SubscriptionsCompanion.insert(
        id: subscriptionId,
        name: 'ChatGPT Plus SecretSub',
        templateKey: const Value('chatgpt_plus'),
        providerChannel: const Value(BillingChannel.webStripe),
        category: const Value(SubscriptionCategory.ai),
        amountMinor: 2000,
        currency: 'USD',
        billingCycle: BillingCycle.monthly,
        anchorDayOfMonth: 28,
        nextBillingAt: DateTime.utc(2026, 12, 28).millisecondsSinceEpoch,
        isTrial: const Value(true),
        trialEndsAt: Value(DateTime.utc(2026, 12, 28).millisecondsSinceEpoch),
        status: const Value(SubscriptionStatus.pendingCancel),
        remindDaysJson: const Value([3, 1, 0]),
        reminderHour: const Value(9),
        reminderMinute: const Value(30),
        cancelGuideNote: const Value('Cancel via web settings'),
        notes: const Value('Trial check'),
        createdAt: nowMs,
        updatedAt: nowMs,
      ),
    );

    await sourceDb.remindersDao.upsertReminderLog(
      ReminderLogsCompanion.insert(
        id: reminderId,
        notificationId: 123456,
        targetType: ReminderTargetType.subscription,
        targetId: subscriptionId,
        reminderKind: ReminderKind.subscriptionTrialEnd,
        offsetDays: 1,
        cycleAnchorAt: DateTime.utc(2026, 12, 28).millisecondsSinceEpoch,
        scheduledAt: DateTime.utc(2026, 12, 27, 1, 30).millisecondsSinceEpoch,
        status: const Value(ReminderLogStatus.scheduled),
        createdAt: nowMs,
      ),
    );

    await sourceDb.exchangeRatesDao.upsertRate(
      ExchangeRatesCompanion.insert(
        fromCurrency: 'USD',
        toCurrency: 'CNY',
        rateMicros: 7245000,
        isUserOverride: const Value(true),
        updatedAt: nowMs,
      ),
    );

    final subCycleMs = DateTime.utc(2026, 12, 28).millisecondsSinceEpoch;
    final expDayMs = DateTime.utc(2026, 12, 23).millisecondsSinceEpoch;

    await sourceDb.ledgerDao.insertTransaction(
      LedgerTransactionsCompanion.insert(
        id: ledgerTxSubId,
        type: LedgerTransactionType.expense,
        category: LedgerCategory.subscription,
        amountMinor: 2000,
        currency: 'USD',
        baseCurrency: 'CNY',
        exchangeRateMicros: const Value(7245000),
        convertedAmountMinor: 14490,
        account: const Value(PaymentAccount.creditCard),
        occurredAt: subCycleMs,
        merchant: const Value('OpenAI SecretLedgerMerchant'),
        notes: const Value('Monthly AI billing'),
        linkedSubscriptionId: const Value(subscriptionId),
        subscriptionCycleDateUtc: Value(subCycleMs),
        createdAt: nowMs,
        updatedAt: nowMs,
      ),
    );

    await sourceDb.ledgerDao.insertTransaction(
      LedgerTransactionsCompanion.insert(
        id: ledgerTxClaimId,
        type: LedgerTransactionType.expense,
        category: LedgerCategory.travel,
        amountMinor: 92000,
        currency: 'CNY',
        baseCurrency: 'CNY',
        convertedAmountMinor: 92000,
        account: const Value(PaymentAccount.wechat),
        occurredAt: expDayMs,
        merchant: const Value('上海全季虹桥酒店管理有限公司'),
        notes: const Value('Linked reimbursable hotel'),
        isReimbursable: const Value(true),
        linkedExpenseId: const Value(expenseId),
        createdAt: nowMs + 1,
        updatedAt: nowMs + 1,
      ),
    );

    await sourceDb.ledgerDao.insertImportBatch(
      ImportBatchesCompanion.insert(
        id: importBatchId,
        source: LedgerImportSource.wechat,
        filename: 'wechat_2026_12_secret.xlsx',
        importedCount: 1,
        skippedCount: const Value(4),
        duplicateCount: const Value(2),
        createdAt: nowMs + 2,
      ),
    );

    await sourceDb.ledgerDao.insertTransaction(
      LedgerTransactionsCompanion.insert(
        id: ledgerTxImportedId,
        type: LedgerTransactionType.expense,
        category: LedgerCategory.food,
        subCategory: const Value('咖啡奶茶'),
        amountMinor: 3580,
        currency: 'CNY',
        baseCurrency: 'CNY',
        convertedAmountMinor: 3580,
        account: const Value(PaymentAccount.wechat),
        occurredAt: expDayMs,
        merchant: const Value('瑞幸咖啡 ImportedSecret'),
        notes: const Value('Imported from WeChat statement'),
        importSource: const Value(LedgerImportSource.wechat),
        externalTxId: const Value('4200002310202612280001'),
        importBatchId: const Value(importBatchId),
        importFingerprint: Value(importFingerprintHex),
        createdAt: nowMs + 3,
        updatedAt: nowMs + 3,
      ),
    );

    await sourceDb.ledgerDao.insertCustomSubCategory(
      CustomSubCategoriesCompanion.insert(
        id: customSubCatId,
        category: LedgerCategory.food,
        name: '深夜食堂SecretSub',
        sortOrder: const Value(2),
        createdAt: nowMs + 4,
      ),
    );

    await sourceDb.settlementsDao.insertRecord(
      SettlementRecordsCompanion.insert(
        id: settlementId,
        kind: SettlementKind.lend,
        status: const Value(SettlementStatus.open),
        title: '借给好友SecretLoan',
        counterparty: const Value('张三'),
        amountMinor: 50000,
        settledAmountMinor: const Value(20000),
        currency: 'CNY',
        occurredAt: expDayMs,
        notes: const Value('下月归还'),
        linkedProjectId: const Value(projectId),
        createdAt: nowMs + 5,
        updatedAt: nowMs + 5,
      ),
    );

    await sourceDb.settlementsDao.insertPayment(
      SettlementPaymentsCompanion.insert(
        id: settlementPaymentId,
        settlementId: settlementId,
        amountMinor: 20000,
        occurredAt: expDayMs,
        notes: const Value('首笔归还SecretPayment'),
        createdAt: nowMs + 6,
      ),
    );

    await sourceDb.ledgerDao.upsertBudget(
      MonthlyBudgetsCompanion.insert(
        yearMonth: '2026-12',
        currency: 'CNY',
        budgetMinor: 350000,
        excludeReimbursable: const Value(true),
        createdAt: nowMs,
        updatedAt: nowMs,
      ),
    );

    return (jpegBytes: jpegBytes, pdfBytes: pdfBytes, img: storedImg, pdf: storedPdf);
  }

  Uint8List encryptRawBackupJson(String passphrase, Map<String, Object?> payloadJson) {
    final plaintextJson = utf8.encode(jsonEncode(payloadJson));
    final compressed = Uint8List.fromList(gzip.encode(plaintextJson));
    final salt = generateSecureRandomBytes(16);
    final nonce = generateSecureRandomBytes(16);
    const iterations = 1500;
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

  group('EncryptedBackupService export & restore', () {
    test('roundtrips all 9 DB tables + vault attachments with zero plaintext leakage', () async {
      final seeded = await seedCompleteSourceState();

      // Seed stale target data to verify clean transactional replacement.
      await targetDb.claimsDao.insertProject(
        ReimbursementProjectsCompanion.insert(
          id: '99999999-9999-4999-8999-999999999999',
          title: 'Stale Old Project',
          baseCurrency: 'USD',
          createdAt: 1000,
          updatedAt: 1000,
        ),
      );

      final backupPath = p.join(tempDir.path, 'exports', 'coinpouch_backup.lgbk');
      const passphrase = 'Correct-Horse-Battery-Staple-2026!';

      final exportResult = await sourceBackup.exportEncryptedBackup(passphrase, backupPath);

      expect(exportResult.outputPath, backupPath);
      expect(exportResult.attachmentCount, 2);
      expect(exportResult.fileSizeBytes, greaterThan(100));
      expect(exportResult.exportedAtUtc, DateTime.utc(2026, 12, 27, 12, 0, 0));
      expect(File(backupPath).existsSync(), isTrue);
      expect(File('$backupPath.tmp').existsSync(), isFalse);

      // Verify zero plaintext leakage inside backup ciphertext.
      final rawBytes = await File(backupPath).readAsBytes();
      final latin1View = latin1.decode(rawBytes);
      expect(latin1View, isNot(contains('SecretProject')));
      expect(latin1View, isNot(contains('26312000000188219402')));
      expect(latin1View, isNot(contains('ChatGPT Plus')));
      expect(latin1View, isNot(contains('SECRET_INVOICE_PAYLOAD_92000')));
      expect(latin1View, isNot(contains('reimbursement_projects')));
      expect(latin1View, isNot(contains('ledger_transactions')));
      expect(latin1View, isNot(contains('SecretLedgerMerchant')));
      expect(latin1View, isNot(contains('import_batches')));
      expect(latin1View, isNot(contains('wechat_2026_12_secret.xlsx')));
      expect(latin1View, isNot(contains('4200002310202612280001')));
      expect(latin1View, isNot(contains(importFingerprintHex)));
      expect(latin1View, isNot(contains('custom_sub_categories')));
      expect(latin1View, isNot(contains('settlement_records')));
      expect(latin1View, isNot(contains('settlement_payments')));
      expect(latin1View, isNot(contains('SecretSub')));
      expect(latin1View, isNot(contains('SecretLoan')));
      expect(latin1View, isNot(contains('SecretPayment')));

      // Restore into target DB + target vault.
      final restoreResult = await targetBackup.restoreEncryptedBackup(passphrase, backupPath);

      expect(restoreResult.restoredAttachmentCount, 2);
      expect(restoreResult.schemaVersion, 6);
      expect(restoreResult.restoredAtUtc, DateTime.utc(2026, 12, 27, 13, 0, 0));

      // Verify all 9 tables match source identically and stale rows are gone.
      final projects = await targetDb.claimsDao.getAllProjects();
      expect(projects, hasLength(1));
      expect(projects.single.id, projectId);
      expect(projects.single.title, '上海出差报销单 SecretProject');
      expect(projects.single.budgetMinor, 500000);
      expect(projects.single.status, ProjectStatus.pending);

      final expenses = await targetDb.claimsDao.getExpensesForProject(projectId);
      expect(expenses, hasLength(1));
      expect(expenses.single.amountMinor, 92000);
      expect(expenses.single.invoiceNumber, '26312000000188219402');
      expect(expenses.single.ocrVerified, isTrue);

      final attachments = await targetDb.claimsDao.getAttachmentsForExpense(expenseId);
      expect(attachments, hasLength(2));
      expect(attachments.map((a) => a.sha256Hash), [seeded.img.sha256Hash, seeded.pdf.sha256Hash]);

      final subs = await targetDb.subscriptionsDao.getAllSubscriptions();
      expect(subs, hasLength(1));
      expect(subs.single.name, 'ChatGPT Plus SecretSub');
      expect(subs.single.remindDaysJson, [3, 1, 0]);
      expect(subs.single.status, SubscriptionStatus.pendingCancel);
      expect(subs.single.isTrial, isTrue);

      final reminders = await targetDb.remindersDao.getScheduledReminders();
      expect(reminders, hasLength(1));
      expect(reminders.single.notificationId, 123456);
      expect(reminders.single.reminderKind, ReminderKind.subscriptionTrialEnd);

      final rate = await targetDb.exchangeRatesDao.getRate('USD', 'CNY');
      expect(rate, isNotNull);
      expect(rate!.rateMicros, 7245000);
      expect(rate.isUserOverride, isTrue);

      final ledgerTxs = await targetDb.ledgerDao.getAllTransactions();
      expect(ledgerTxs, hasLength(3));
      final restoredSubTx = ledgerTxs.firstWhere((t) => t.id == ledgerTxSubId);
      expect(restoredSubTx.amountMinor, 2000);
      expect(restoredSubTx.convertedAmountMinor, 14490);
      expect(restoredSubTx.account, PaymentAccount.creditCard);
      expect(restoredSubTx.linkedSubscriptionId, subscriptionId);
      expect(
        restoredSubTx.subscriptionCycleDateUtc,
        DateTime.utc(2026, 12, 28).millisecondsSinceEpoch,
      );

      final restoredClaimTx = ledgerTxs.firstWhere((t) => t.id == ledgerTxClaimId);
      expect(restoredClaimTx.amountMinor, 92000);
      expect(restoredClaimTx.isReimbursable, isTrue);
      expect(restoredClaimTx.linkedExpenseId, expenseId);

      final restoredImportedTx = ledgerTxs.firstWhere((t) => t.id == ledgerTxImportedId);
      expect(restoredImportedTx.amountMinor, 3580);
      expect(restoredImportedTx.subCategory, '咖啡奶茶');
      expect(restoredImportedTx.importSource, LedgerImportSource.wechat);
      expect(restoredImportedTx.externalTxId, '4200002310202612280001');
      expect(restoredImportedTx.importBatchId, importBatchId);
      expect(restoredImportedTx.importFingerprint, importFingerprintHex);

      final restoredCustomSubs = await targetDb.ledgerDao.getCustomSubCategories();
      expect(restoredCustomSubs, hasLength(1));
      expect(restoredCustomSubs.single.id, customSubCatId);
      expect(restoredCustomSubs.single.category, LedgerCategory.food);
      expect(restoredCustomSubs.single.name, '深夜食堂SecretSub');
      expect(restoredCustomSubs.single.sortOrder, 2);

      final restoredSettlements = await targetDb.settlementsDao.getAll();
      expect(restoredSettlements, hasLength(1));
      expect(restoredSettlements.single.id, settlementId);
      expect(restoredSettlements.single.kind, SettlementKind.lend);
      expect(restoredSettlements.single.status, SettlementStatus.open);
      expect(restoredSettlements.single.title, '借给好友SecretLoan');
      expect(restoredSettlements.single.counterparty, '张三');
      expect(restoredSettlements.single.amountMinor, 50000);
      expect(restoredSettlements.single.settledAmountMinor, 20000);
      expect(restoredSettlements.single.linkedProjectId, projectId);

      final restoredPayments = await targetDb.settlementsDao.getAllPayments();
      expect(restoredPayments, hasLength(1));
      expect(restoredPayments.single.id, settlementPaymentId);
      expect(restoredPayments.single.settlementId, settlementId);
      expect(restoredPayments.single.amountMinor, 20000);
      expect(restoredPayments.single.notes, '首笔归还SecretPayment');

      final restoredBatches = await targetDb.ledgerDao.getImportBatches();
      expect(restoredBatches, hasLength(1));
      expect(restoredBatches.single.id, importBatchId);
      expect(restoredBatches.single.source, LedgerImportSource.wechat);
      expect(restoredBatches.single.filename, 'wechat_2026_12_secret.xlsx');
      expect(restoredBatches.single.importedCount, 1);
      expect(restoredBatches.single.skippedCount, 4);
      expect(restoredBatches.single.duplicateCount, 2);

      final restoredBudget = await targetDb.ledgerDao.getBudget(
        '2026-12',
        MonthlyBudget.totalCategoryKey,
      );
      expect(restoredBudget, isNotNull);
      expect(restoredBudget!.budgetMinor, 350000);
      expect(restoredBudget.excludeReimbursable, isTrue);

      final fkErrors = await targetDb.customSelect('PRAGMA foreign_key_check;').get();
      expect(fkErrors, isEmpty);

      // Verify restored vault files byte-for-byte.
      final restoredImgPath = await targetVault.resolveAbsolutePath(seeded.img.localRelPath);
      final restoredPdfPath = await targetVault.resolveAbsolutePath(seeded.pdf.localRelPath);
      expect(await File(restoredImgPath).readAsBytes(), seeded.jpegBytes);
      expect(await File(restoredPdfPath).readAsBytes(), seeded.pdfBytes);
    });

    test('wrong passphrase ALWAYS throws BackupException and leaves target DB untouched', () async {
      await seedCompleteSourceState();
      await targetDb.claimsDao.insertProject(
        ReimbursementProjectsCompanion.insert(
          id: '88888888-8888-4888-8888-888888888888',
          title: 'Must Survive Failed Restore',
          baseCurrency: 'CNY',
          createdAt: 1000,
          updatedAt: 1000,
        ),
      );

      final backupPath = p.join(tempDir.path, 'protected.lgbk');
      await sourceBackup.exportEncryptedBackup('right-passphrase', backupPath);

      await expectLater(
        () => targetBackup.restoreEncryptedBackup('wrong-passphrase', backupPath),
        throwsA(isA<BackupException>()),
      );

      final existingProjects = await targetDb.claimsDao.getAllProjects();
      expect(existingProjects, hasLength(1));
      expect(existingProjects.single.title, 'Must Survive Failed Restore');
    });

    test('tampered ciphertext, header, or MAC tag ALWAYS throws BackupException', () async {
      await seedCompleteSourceState();
      final backupPath = p.join(tempDir.path, 'tamper.lgbk');
      const passphrase = 'tamper-test-passphrase';
      await sourceBackup.exportEncryptedBackup(passphrase, backupPath);

      final originalBytes = await File(backupPath).readAsBytes();

      // 1. Flip 1 bit in ciphertext body.
      final bodyTampered = Uint8List.fromList(originalBytes);
      bodyTampered[45] ^= 0x01;
      final bodyTamperedPath = p.join(tempDir.path, 'body_tampered.lgbk');
      await File(bodyTamperedPath).writeAsBytes(bodyTampered, flush: true);
      await expectLater(
        () => targetBackup.restoreEncryptedBackup(passphrase, bodyTamperedPath),
        throwsA(isA<BackupException>()),
      );

      // 2. Flip 1 bit in HMAC tag (last byte).
      final macTampered = Uint8List.fromList(originalBytes);
      macTampered[macTampered.length - 1] ^= 0x80;
      final macTamperedPath = p.join(tempDir.path, 'mac_tampered.lgbk');
      await File(macTamperedPath).writeAsBytes(macTampered, flush: true);
      await expectLater(
        () => targetBackup.restoreEncryptedBackup(passphrase, macTamperedPath),
        throwsA(isA<BackupException>()),
      );

      // 3. Flip 1 bit in header / salt.
      final saltTampered = Uint8List.fromList(originalBytes);
      saltTampered[12] ^= 0x40;
      final saltTamperedPath = p.join(tempDir.path, 'salt_tampered.lgbk');
      await File(saltTamperedPath).writeAsBytes(saltTampered, flush: true);
      await expectLater(
        () => targetBackup.restoreEncryptedBackup(passphrase, saltTamperedPath),
        throwsA(isA<BackupException>()),
      );

      // 4. Truncated archive.
      final truncatedPath = p.join(tempDir.path, 'truncated.lgbk');
      await File(truncatedPath).writeAsBytes(originalBytes.sublist(0, 30), flush: true);
      await expectLater(
        () => targetBackup.restoreEncryptedBackup(passphrase, truncatedPath),
        throwsA(isA<BackupException>()),
      );
    });

    test(
      'uses fresh random salt/nonce per export so identical data produces distinct ciphertext',
      () async {
        await seedCompleteSourceState();
        final path1 = p.join(tempDir.path, 'export1.lgbk');
        final path2 = p.join(tempDir.path, 'export2.lgbk');

        await sourceBackup.exportEncryptedBackup('same-pass', path1);
        await sourceBackup.exportEncryptedBackup('same-pass', path2);

        final bytes1 = await File(path1).readAsBytes();
        final bytes2 = await File(path2).readAsBytes();
        expect(bytes1, isNot(equals(bytes2)));
      },
    );

    test('rejects empty passphrase and missing backup files cleanly', () async {
      final outPath = p.join(tempDir.path, 'never_created.lgbk');

      await expectLater(
        () => sourceBackup.exportEncryptedBackup('   ', outPath),
        throwsA(isA<BackupException>()),
      );
      expect(File(outPath).existsSync(), isFalse);
      expect(File('$outPath.tmp').existsSync(), isFalse);

      await expectLater(
        () => targetBackup.restoreEncryptedBackup('pass', p.join(tempDir.path, 'missing.lgbk')),
        throwsA(isA<BackupException>()),
      );
    });

    test('cleans up atomic .tmp file when export target cannot be overwritten', () async {
      await seedCompleteSourceState();
      // Create a directory at the target output path so rename fails cleanly.
      final dirAtOutputPath = Directory(p.join(tempDir.path, 'blocked_target'));
      await dirAtOutputPath.create(recursive: true);

      await expectLater(
        () => sourceBackup.exportEncryptedBackup('valid-pass', dirAtOutputPath.path),
        throwsA(isA<BackupException>()),
      );
      expect(File('${dirAtOutputPath.path}.tmp').existsSync(), isFalse);
    });

    test('removes stale vault files in target vault upon restore', () async {
      await seedCompleteSourceState();
      await targetVault.writeBytesAtRelativePath(
        'vault/2025/01/stale.jpg',
        Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]),
      );
      final staleAbs = await targetVault.resolveAbsolutePath('vault/2025/01/stale.jpg');
      expect(File(staleAbs).existsSync(), isTrue);

      final backupPath = p.join(tempDir.path, 'clean_restore.lgbk');
      await sourceBackup.exportEncryptedBackup('clean-pass', backupPath);
      await targetBackup.restoreEncryptedBackup('clean-pass', backupPath);

      expect(File(staleAbs).existsSync(), isFalse);
    });

    test('restores legacy v1 archive (missing ledger/budget/import_batches keys) cleanly into v3 DB', () async {
      final nowMs = DateTime.utc(2026, 12, 24).millisecondsSinceEpoch;
      // Seed stale v2 ledger & budget rows on targetDb to confirm they are cleared.
      await targetDb.ledgerDao.insertTransaction(
        LedgerTransactionsCompanion.insert(
          id: ledgerTxSubId,
          type: LedgerTransactionType.expense,
          category: LedgerCategory.food,
          amountMinor: 5000,
          currency: 'CNY',
          baseCurrency: 'CNY',
          convertedAmountMinor: 5000,
          occurredAt: nowMs,
          createdAt: nowMs,
          updatedAt: nowMs,
        ),
      );
      await targetDb.ledgerDao.upsertBudget(
        MonthlyBudgetsCompanion.insert(
          yearMonth: '2026-12',
          currency: 'CNY',
          budgetMinor: 100000,
          createdAt: nowMs,
          updatedAt: nowMs,
        ),
      );

      const pass = 'v1-compat-pass';
      final legacyArchive = encryptRawBackupJson(pass, {
        'format': 'leakguard_backup_v1',
        'schemaVersion': 1,
        'exportedAtUtcMs': nowMs,
        'tables': {
          'reimbursement_projects': [
            {
              'id': projectId,
              'title': 'V1 Backup Project',
              'status': 'draft',
              'baseCurrency': 'CNY',
              'budgetMinor': null,
              'deadlineAt': null,
              'submittedAt': null,
              'reimbursedAt': null,
              'deadlineRemindDays': 3,
              'unpaidFollowUpDays': 15,
              'notes': '',
              'createdAt': nowMs,
              'updatedAt': nowMs,
            },
          ],
          'expense_items': <Object?>[],
          'attachment_files': <Object?>[],
          'subscriptions': <Object?>[],
          'reminder_logs': <Object?>[],
          'exchange_rates': <Object?>[],
        },
        'attachments': <Object?>[],
      });

      final legacyPath = p.join(tempDir.path, 'v1_compat.lgbk');
      await File(legacyPath).writeAsBytes(legacyArchive, flush: true);

      final result = await targetBackup.restoreEncryptedBackup(pass, legacyPath);
      expect(result.schemaVersion, 1);
      expect(result.restoredAttachmentCount, 0);

      final projects = await targetDb.claimsDao.getAllProjects();
      expect(projects, hasLength(1));
      expect(projects.single.title, 'V1 Backup Project');
      expect(await targetDb.ledgerDao.getAllTransactions(), isEmpty);
      expect(await targetDb.ledgerDao.getBudgetsForMonth('2026-12'), isEmpty);
      expect(await targetDb.ledgerDao.getImportBatches(), isEmpty);
    });

    test('restores legacy v2 archive (missing import_batches and v3 ledger provenance keys) cleanly into v3 DB', () async {
      final nowMs = DateTime.utc(2026, 12, 24).millisecondsSinceEpoch;
      // Seed stale v3 import_batches row on targetDb to confirm clean transactional replacement.
      await targetDb.ledgerDao.insertImportBatch(
        ImportBatchesCompanion.insert(
          id: importBatchId,
          source: LedgerImportSource.alipay,
          filename: 'stale_v3.csv',
          importedCount: 3,
          createdAt: nowMs,
        ),
      );

      const pass = 'v2-compat-pass';
      final legacyV2Archive = encryptRawBackupJson(pass, {
        'format': 'leakguard_backup_v1',
        'schemaVersion': 2,
        'exportedAtUtcMs': nowMs,
        'tables': {
          'reimbursement_projects': <Object?>[],
          'expense_items': <Object?>[],
          'attachment_files': <Object?>[],
          'subscriptions': <Object?>[],
          'reminder_logs': <Object?>[],
          'exchange_rates': <Object?>[],
          'ledger_transactions': [
            {
              'id': ledgerTxSubId,
              'type': 'expense',
              'category': 'food',
              'amountMinor': 4200,
              'currency': 'CNY',
              'baseCurrency': 'CNY',
              'exchangeRateMicros': 1000000,
              'convertedAmountMinor': 4200,
              'account': 'wechat',
              'occurredAt': nowMs,
              'merchant': 'V2 Diner',
              'notes': 'v2 entry',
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
              'budgetMinor': 250000,
              'excludeReimbursable': true,
              'createdAt': nowMs,
              'updatedAt': nowMs,
            },
          ],
        },
        'attachments': <Object?>[],
      });

      final legacyV2Path = p.join(tempDir.path, 'v2_compat.lgbk');
      await File(legacyV2Path).writeAsBytes(legacyV2Archive, flush: true);

      final result = await targetBackup.restoreEncryptedBackup(pass, legacyV2Path);
      expect(result.schemaVersion, 2);
      expect(result.restoredAttachmentCount, 0);

      expect(await targetDb.ledgerDao.getImportBatches(), isEmpty);
      final restoredTxs = await targetDb.ledgerDao.getAllTransactions();
      expect(restoredTxs, hasLength(1));
      expect(restoredTxs.single.merchant, 'V2 Diner');
      expect(restoredTxs.single.importSource, isNull);
      expect(restoredTxs.single.externalTxId, isNull);
      expect(restoredTxs.single.importBatchId, isNull);
      expect(restoredTxs.single.importFingerprint, isNull);
      expect(
        (await targetDb.ledgerDao.getBudget('2026-12', MonthlyBudget.totalCategoryKey))!
            .budgetMinor,
        250000,
      );
    });

    test('restores legacy v5 archive (missing settledAmountMinor and settlement_payments) cleanly into v6 DB', () async {
      final nowMs = DateTime.utc(2026, 12, 24).millisecondsSinceEpoch;
      const openId = '99999999-9999-4999-8999-999999999921';
      const settledId = '99999999-9999-4999-8999-999999999922';
      const pass = 'v5-compat-pass';

      final legacyV5Archive = encryptRawBackupJson(pass, {
        'format': 'leakguard_backup_v1',
        'schemaVersion': 5,
        'exportedAtUtcMs': nowMs,
        'tables': {
          'reimbursement_projects': <Object?>[],
          'expense_items': <Object?>[],
          'attachment_files': <Object?>[],
          'subscriptions': <Object?>[],
          'reminder_logs': <Object?>[],
          'exchange_rates': <Object?>[],
          'import_batches': <Object?>[],
          'ledger_transactions': <Object?>[],
          'monthly_budgets': <Object?>[],
          'savings_jars': <Object?>[],
          'savings_jar_entries': <Object?>[],
          'custom_sub_categories': <Object?>[],
          'settlement_records': [
            {
              'id': openId,
              'kind': 'lend',
              'status': 'open',
              'title': 'V5 Open Loan',
              'counterparty': 'Alice',
              'amountMinor': 30000,
              'currency': 'CNY',
              'occurredAt': nowMs,
              'dueAt': null,
              'settledAt': null,
              'notes': '',
              'linkedProjectId': null,
              'createdAt': nowMs,
              'updatedAt': nowMs,
            },
            {
              'id': settledId,
              'kind': 'reimburse',
              'status': 'settled',
              'title': 'V5 Settled Claim',
              'counterparty': 'Corp',
              'amountMinor': 15500,
              'currency': 'CNY',
              'occurredAt': nowMs,
              'dueAt': null,
              'settledAt': nowMs,
              'notes': '',
              'linkedProjectId': null,
              'createdAt': nowMs,
              'updatedAt': nowMs,
            },
          ],
        },
        'attachments': <Object?>[],
      });

      final legacyV5Path = p.join(tempDir.path, 'v5_compat.lgbk');
      await File(legacyV5Path).writeAsBytes(legacyV5Archive, flush: true);

      final result = await targetBackup.restoreEncryptedBackup(pass, legacyV5Path);
      expect(result.schemaVersion, 5);

      final openRow = await targetDb.settlementsDao.getById(openId);
      expect(openRow, isNotNull);
      expect(openRow!.settledAmountMinor, 0);

      final settledRow = await targetDb.settlementsDao.getById(settledId);
      expect(settledRow, isNotNull);
      expect(settledRow!.settledAmountMinor, 15500);

      expect(await targetDb.settlementsDao.getAllPayments(), isEmpty);
    });

    test('rejects v2/v3/v5/v6 archives missing required table keys and future schemaVersion 7', () async {
      final nowMs = DateTime.utc(2026, 12, 24).millisecondsSinceEpoch;
      const pass = 'strict-v5-pass';

      final missingV2TablesArchive = encryptRawBackupJson(pass, {
        'format': 'leakguard_backup_v1',
        'schemaVersion': 2,
        'exportedAtUtcMs': nowMs,
        'tables': {
          'reimbursement_projects': <Object?>[],
          'expense_items': <Object?>[],
          'attachment_files': <Object?>[],
          'subscriptions': <Object?>[],
          'reminder_logs': <Object?>[],
          'exchange_rates': <Object?>[],
        },
        'attachments': <Object?>[],
      });
      final missingPath = p.join(tempDir.path, 'missing_v2.lgbk');
      await File(missingPath).writeAsBytes(missingV2TablesArchive, flush: true);
      await expectLater(
        () => targetBackup.restoreEncryptedBackup(pass, missingPath),
        throwsA(isA<BackupException>()),
      );

      final missingV3TablesArchive = encryptRawBackupJson(pass, {
        'format': 'leakguard_backup_v1',
        'schemaVersion': 3,
        'exportedAtUtcMs': nowMs,
        'tables': {
          'reimbursement_projects': <Object?>[],
          'expense_items': <Object?>[],
          'attachment_files': <Object?>[],
          'subscriptions': <Object?>[],
          'reminder_logs': <Object?>[],
          'exchange_rates': <Object?>[],
          'ledger_transactions': <Object?>[],
          'monthly_budgets': <Object?>[],
        },
        'attachments': <Object?>[],
      });
      final missingV3Path = p.join(tempDir.path, 'missing_v3.lgbk');
      await File(missingV3Path).writeAsBytes(missingV3TablesArchive, flush: true);
      await expectLater(
        () => targetBackup.restoreEncryptedBackup(pass, missingV3Path),
        throwsA(isA<BackupException>()),
      );

      final missingV5TablesArchive = encryptRawBackupJson(pass, {
        'format': 'leakguard_backup_v1',
        'schemaVersion': 5,
        'exportedAtUtcMs': nowMs,
        'tables': {
          'reimbursement_projects': <Object?>[],
          'expense_items': <Object?>[],
          'attachment_files': <Object?>[],
          'subscriptions': <Object?>[],
          'reminder_logs': <Object?>[],
          'exchange_rates': <Object?>[],
          'import_batches': <Object?>[],
          'ledger_transactions': <Object?>[],
          'monthly_budgets': <Object?>[],
          'savings_jars': <Object?>[],
          'savings_jar_entries': <Object?>[],
        },
        'attachments': <Object?>[],
      });
      final missingV5Path = p.join(tempDir.path, 'missing_v5.lgbk');
      await File(missingV5Path).writeAsBytes(missingV5TablesArchive, flush: true);
      await expectLater(
        () => targetBackup.restoreEncryptedBackup(pass, missingV5Path),
        throwsA(isA<BackupException>()),
      );

      final missingV6TablesArchive = encryptRawBackupJson(pass, {
        'format': 'leakguard_backup_v1',
        'schemaVersion': 6,
        'exportedAtUtcMs': nowMs,
        'tables': {
          'reimbursement_projects': <Object?>[],
          'expense_items': <Object?>[],
          'attachment_files': <Object?>[],
          'subscriptions': <Object?>[],
          'reminder_logs': <Object?>[],
          'exchange_rates': <Object?>[],
          'import_batches': <Object?>[],
          'ledger_transactions': <Object?>[],
          'monthly_budgets': <Object?>[],
          'savings_jars': <Object?>[],
          'savings_jar_entries': <Object?>[],
          'custom_sub_categories': <Object?>[],
          'settlement_records': <Object?>[],
        },
        'attachments': <Object?>[],
      });
      final missingV6Path = p.join(tempDir.path, 'missing_v6.lgbk');
      await File(missingV6Path).writeAsBytes(missingV6TablesArchive, flush: true);
      await expectLater(
        () => targetBackup.restoreEncryptedBackup(pass, missingV6Path),
        throwsA(isA<BackupException>()),
      );

      final futureArchive = encryptRawBackupJson(pass, {
        'format': 'leakguard_backup_v1',
        'schemaVersion': 7,
        'exportedAtUtcMs': nowMs,
        'tables': <String, Object?>{},
        'attachments': <Object?>[],
      });
      final futurePath = p.join(tempDir.path, 'future_v7.lgbk');
      await File(futurePath).writeAsBytes(futureArchive, flush: true);
      await expectLater(
        () => targetBackup.restoreEncryptedBackup(pass, futurePath),
        throwsA(isA<BackupException>()),
      );
    });
  });

  group('EncryptedBackupService v2 AES-GCM, v1 compat, snapshot & atomic swap', () {
    test('defaultPbkdf2Iterations matches OWASP 600000 baseline', () {
      expect(EncryptedBackupService.defaultPbkdf2Iterations, 600000);
    });

    test('exports v2 (0x02) header and decrypts encrypted CPVF vault blobs cleanly', () async {
      const vaultKeyHex = 'abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789';
      var encId = 0;
      final encSrcVault = AttachmentVaultImpl(
        baseDirectoryProvider: () async => Directory(p.join(tempDir.path, 'enc_src')),
        keyProvider: () async => vaultKeyHex,
        clockUtc: () => DateTime.utc(2026, 12, 27),
        idGenerator: () => 'bbbbbbbb-bbbb-4bbb-8bbb-${(++encId).toString().padLeft(12, '0')}',
      );
      final encDstVault = AttachmentVaultImpl(
        baseDirectoryProvider: () async => Directory(p.join(tempDir.path, 'enc_dst')),
        keyProvider: () async => vaultKeyHex,
        clockUtc: () => DateTime.utc(2026, 12, 27),
      );
      final encSrcBackup = EncryptedBackupService(
        database: sourceDb,
        attachmentVault: encSrcVault,
        clockUtc: () => DateTime.utc(2026, 12, 30, 10, 0),
        pbkdf2Iterations: 1500,
      );
      final encDstBackup = EncryptedBackupService(
        database: targetDb,
        attachmentVault: encDstVault,
        clockUtc: () => DateTime.utc(2026, 12, 30, 11, 0),
        pbkdf2Iterations: 1500,
      );

      final imgBytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4, 0xFF, 0xD9]);
      final srcImg = File(p.join(tempDir.path, 'enc_in.jpg'))..writeAsBytesSync(imgBytes);
      final stored = await encSrcVault.importFile(srcImg.path, AttachmentFileType.image);
      // Confirm on-disk file is encrypted with CPVF.
      final srcDisk = await File(await encSrcVault.resolveAbsolutePath(stored.localRelPath)).readAsBytes();
      expect(ascii.decode(srcDisk.sublist(0, 4)), 'CPVF');

      final archivePath = p.join(tempDir.path, 'v2_backup.lgbk');
      await encSrcBackup.exportEncryptedBackup('Strong-Pass-2026!', archivePath);

      final archiveBytes = await File(archivePath).readAsBytes();
      expect(ascii.decode(archiveBytes.sublist(0, 4)), 'LGBK');
      expect(archiveBytes[4], 0x02);

      // Tampering v2 AAD/header throws BackupException.
      final tampered = Uint8List.fromList(archiveBytes);
      tampered[6] ^= 0x01;
      final tamperedPath = p.join(tempDir.path, 'v2_tampered.lgbk');
      await File(tamperedPath).writeAsBytes(tampered, flush: true);
      await expectLater(
        () => encDstBackup.restoreEncryptedBackup('Strong-Pass-2026!', tamperedPath),
        throwsA(isA<BackupException>()),
      );

      // Seed existing DB row + live vault file in target to verify pre-restore snapshot.
      await targetDb.claimsDao.insertProject(
        ReimbursementProjectsCompanion.insert(
          id: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
          title: 'PreRestoreProject',
          baseCurrency: 'CNY',
          createdAt: 1000,
          updatedAt: 1000,
        ),
      );
      const oldRel = 'vault/2026/01/old.jpg';
      await encDstVault.writeBytesAtRelativePath(oldRel, Uint8List.fromList([9, 8, 7]));

      final snapshotPath = p.join(tempDir.path, 'custom_backups', 'pre-restore.lgbk');
      final res = await encDstBackup.restoreEncryptedBackup(
        'Strong-Pass-2026!',
        archivePath,
        preRestoreSnapshotPath: snapshotPath,
      );
      expect(res.restoredAttachmentCount, 1);
      expect(File(snapshotPath).existsSync(), isTrue);

      // Restored file exists encrypted on disk AND decrypts back to original bytes.
      final dstDisk = await File(await encDstVault.resolveAbsolutePath(stored.localRelPath)).readAsBytes();
      expect(ascii.decode(dstDisk.sublist(0, 4)), 'CPVF');
      expect(await encDstVault.readDecryptedBytes(stored.localRelPath), equals(imgBytes));
      // Old vault file removed atomically by directory swap.
      expect(File(await encDstVault.resolveAbsolutePath(oldRel)).existsSync(), isFalse);
    });

    test('leaves live vault untouched when DB restore fails FK integrity check', () async {
      final liveBytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 4, 3, 2, 1]);
      const liveRel = 'vault/2026/05/live_keep.jpg';
      await targetVault.writeBytesAtRelativePath(liveRel, liveBytes);

      final nowMs = DateTime.utc(2026, 12, 30).millisecondsSinceEpoch;
      final badArchive = encryptRawBackupJson('pass-123', {
        'format': 'leakguard_backup_v1',
        'schemaVersion': 6,
        'exportedAtUtcMs': nowMs,
        'tables': {
          'reimbursement_projects': <Object?>[],
          'expense_items': [
            {
              'id': 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee',
              'projectId': 'non-existent-project-id',
              'amountMinor': 100,
              'currency': 'CNY',
              'exchangeRateMicros': 1000000,
              'convertedAmountMinor': 100,
              'incurredAt': nowMs,
              'merchant': 'Test',
              'merchantNormalized': 'test',
              'category': 'other',
              'ocrVerified': false,
              'duplicateWarningDismissed': false,
              'notes': '',
              'createdAt': nowMs,
              'updatedAt': nowMs,
            },
          ],
          'attachment_files': <Object?>[],
          'subscriptions': <Object?>[],
          'reminder_logs': <Object?>[],
          'exchange_rates': <Object?>[],
          'import_batches': <Object?>[],
          'ledger_transactions': <Object?>[],
          'monthly_budgets': <Object?>[],
          'savings_jars': <Object?>[],
          'savings_jar_entries': <Object?>[],
          'custom_sub_categories': <Object?>[],
          'settlement_records': <Object?>[],
          'settlement_payments': <Object?>[],
        },
        'attachments': [
          {
            'localRelPath': 'vault/2026/12/should_not_land.jpg',
            'sha256': sha256.convert([1, 2, 3]).toString(),
            'dataBase64': base64Encode([1, 2, 3]),
          },
        ],
      });
      final badPath = p.join(tempDir.path, 'bad_fk.lgbk');
      await File(badPath).writeAsBytes(badArchive, flush: true);

      await expectLater(
        () => targetBackup.restoreEncryptedBackup('pass-123', badPath),
        throwsA(isA<BackupException>()),
      );

      // Live vault MUST remain intact, and staged file must NOT land.
      expect(await targetVault.readDecryptedBytes(liveRel), equals(liveBytes));
      expect(
        File(await targetVault.resolveAbsolutePath('vault/2026/12/should_not_land.jpg')).existsSync(),
        isFalse,
      );
      // No leftover vault_staging_* directories.
      final dstDocs = await targetVault.getVaultBaseDirectory();
      final leftovers = dstDocs
          .listSync()
          .where((e) => p.basename(e.path).startsWith('vault_staging_'))
          .toList();
      expect(leftovers, isEmpty);
    });
  });

  group('securityProviderOverrides backup wiring', () {
    test('overrides backupPortProvider with EncryptedBackupService', () {
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(sourceDb),
          ...securityProviderOverrides(),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(backupPortProvider), isA<EncryptedBackupService>());
    });
  });
}
