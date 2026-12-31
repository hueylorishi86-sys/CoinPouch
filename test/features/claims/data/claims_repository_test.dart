import 'dart:typed_data';

import 'package:coinpouch/core/database/app_database.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/exchange_rate_repository.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/features/claims/data/claims_providers.dart';
import 'package:coinpouch/features/claims/data/claims_repository_impl.dart';
import 'package:coinpouch/features/claims/domain/claims_repository.dart';
import 'package:coinpouch/features/claims/domain/duplicate_detector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final class _FakeVaultPort implements AttachmentVaultPort {
  final List<String> deletedPaths = [];
  int _importCounter = 0;

  @override
  Future<VaultStoredFile> importFile(
    String sourcePath,
    AttachmentFileType type,
  ) async {
    _importCounter++;
    final hexTail = _importCounter.toString().padLeft(4, '0');
    return VaultStoredFile(
      localRelPath: 'vault/2026/12/file_$_importCounter.jpg',
      sha256Hash: 'a' * 60 + hexTail,
      fileSizeBytes: 1024,
      mimeType: type == AttachmentFileType.pdf ? 'application/pdf' : 'image/jpeg',
      pageCount: 1,
    );
  }

  @override
  Future<String> resolveAbsolutePath(String localRelPath) async => '/sandbox/$localRelPath';

  @override
  Future<Uint8List> readDecryptedBytes(String localRelPath) async => Uint8List(0);

  @override
  Future<void> deleteFile(String localRelPath) async {
    deletedPaths.add(localRelPath);
  }
}

final class _FakeNotificationPort implements NotificationSchedulerPort {
  final List<int> cancelledIds = [];

  @override
  Future<bool> requestPermissions() async => true;

  @override
  Future<bool> hasExactAlarmPermission() async => true;

  @override
  Future<void> schedule(
    ScheduledReminderPlan plan,
    String localizedTitle,
    String localizedBody, {
    String? payload,
  }) async {}

  @override
  Future<void> cancel(int notificationId) async {
    cancelledIds.add(notificationId);
  }

  @override
  Future<void> cancelAll() async {}

  @override
  Future<void> reconcileAllReminders({
    required LocalWallTime nowLocal,
    required DateTime todayUtc,
  }) async {}
}

void main() {
  late AppDatabase db;
  late _FakeVaultPort fakeVault;
  late _FakeNotificationPort fakeNotifications;
  late ClaimsRepositoryImpl repo;

  setUp(() {
    db = AppDatabase.inMemory();
    fakeVault = _FakeVaultPort();
    fakeNotifications = _FakeNotificationPort();
    repo = ClaimsRepositoryImpl(
      db: db,
      exchangeRateRepository: DriftExchangeRateRepository(db),
      vaultPort: fakeVault,
      notificationPort: fakeNotifications,
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('ClaimsRepository project CRUD & state machine (§2.6)', () {
    test('creates, updates, and watches reimbursement projects', () async {
      final t0 = DateTime.utc(2026, 12, 20, 10, 0);
      final created = await repo.createProject(
        title: '上海出差报销',
        baseCurrency: 'CNY',
        budget: Money(amountMinor: 500000, currencyCode: 'CNY'),
        deadlineAtUtc: DateTime.utc(2026, 12, 31, 18, 30),
        notes: 'Q4 客户拜访',
        nowUtc: t0,
      );

      expect(created.status, equals(ProjectStatus.draft));
      expect(created.baseCurrency, equals('CNY'));
      expect(created.budget, equals(Money(amountMinor: 500000, currencyCode: 'CNY')));
      // Business calendar date must be normalized to UTC midnight.
      expect(created.deadlineAtUtc, equals(DateTime.utc(2026, 12, 31)));

      final list = await repo.watchProjects().first;
      expect(list, hasLength(1));
      expect(list.single.id, equals(created.id));

      final t1 = DateTime.utc(2026, 12, 21, 9, 0);
      final updated = await repo.updateProject(
        created.copyWith(title: '上海 Q4 差旅报销', notes: '更新备注'),
        nowUtc: t1,
      );
      expect(updated.title, equals('上海 Q4 差旅报销'));
      expect(updated.updatedAtUtc, equals(t1));
    });

    test('enforces all legal ProjectStatus transitions and timestamp side effects', () async {
      final t0 = DateTime.utc(2026, 12, 20, 8, 0);
      final t1 = DateTime.utc(2026, 12, 21, 9, 0);
      final t2 = DateTime.utc(2026, 12, 22, 10, 0);
      final t3 = DateTime.utc(2026, 12, 23, 11, 0);
      final t4 = DateTime.utc(2026, 12, 24, 12, 0);
      final t5 = DateTime.utc(2026, 12, 25, 13, 0);
      final t6 = DateTime.utc(2026, 12, 26, 14, 0);

      final p = await repo.createProject(title: '状态机测试', nowUtc: t0);
      expect(p.status, equals(ProjectStatus.draft));
      expect(p.submittedAtUtc, isNull);
      expect(p.reimbursedAtUtc, isNull);

      // draft -> pending
      final pPending = await repo.transitionProjectStatus(p.id, ProjectStatus.pending, nowUtc: t1);
      expect(pPending.status, equals(ProjectStatus.pending));
      expect(pPending.submittedAtUtc, isNull);

      // pending -> draft
      final pBackDraft = await repo.transitionProjectStatus(p.id, ProjectStatus.draft, nowUtc: t2);
      expect(pBackDraft.status, equals(ProjectStatus.draft));

      // draft -> submitted (sets submittedAt)
      final pSubmitted = await repo.transitionProjectStatus(
        p.id,
        ProjectStatus.submitted,
        nowUtc: t3,
      );
      expect(pSubmitted.status, equals(ProjectStatus.submitted));
      expect(pSubmitted.submittedAtUtc, equals(t3));
      expect(pSubmitted.reimbursedAtUtc, isNull);

      // submitted -> pending (clears submittedAt!)
      final pReverted = await repo.transitionProjectStatus(
        p.id,
        ProjectStatus.pending,
        nowUtc: t4,
      );
      expect(pReverted.status, equals(ProjectStatus.pending));
      expect(pReverted.submittedAtUtc, isNull);

      // pending -> submitted -> reimbursed (sets submittedAt then reimbursedAt)
      await repo.transitionProjectStatus(p.id, ProjectStatus.submitted, nowUtc: t4);
      final pReimbursed = await repo.transitionProjectStatus(
        p.id,
        ProjectStatus.reimbursed,
        nowUtc: t5,
      );
      expect(pReimbursed.status, equals(ProjectStatus.reimbursed));
      expect(pReimbursed.submittedAtUtc, equals(t4));
      expect(pReimbursed.reimbursedAtUtc, equals(t5));

      // reimbursed -> submitted (clears reimbursedAt, PRESERVES submittedAt!)
      final pUndone = await repo.transitionProjectStatus(
        p.id,
        ProjectStatus.submitted,
        nowUtc: t6,
      );
      expect(pUndone.status, equals(ProjectStatus.submitted));
      expect(pUndone.submittedAtUtc, equals(t4));
      expect(pUndone.reimbursedAtUtc, isNull);
    });

    test(
      'rejects illegal ProjectStatus transitions with InvalidProjectTransitionException',
      () async {
        final p = await repo.createProject(title: '非法流转测试');

        // draft -> reimbursed (illegal!)
        await expectLater(
          () => repo.transitionProjectStatus(p.id, ProjectStatus.reimbursed),
          throwsA(
            isA<InvalidProjectTransitionException>()
                .having((e) => e.from, 'from', ProjectStatus.draft)
                .having((e) => e.to, 'to', ProjectStatus.reimbursed),
          ),
        );

        // draft -> draft (self-transition illegal)
        await expectLater(
          () => repo.transitionProjectStatus(p.id, ProjectStatus.draft),
          throwsA(isA<InvalidProjectTransitionException>()),
        );

        // pending -> reimbursed (illegal)
        await repo.transitionProjectStatus(p.id, ProjectStatus.pending);
        await expectLater(
          () => repo.transitionProjectStatus(p.id, ProjectStatus.reimbursed),
          throwsA(isA<InvalidProjectTransitionException>()),
        );

        // reimbursed -> draft & reimbursed -> pending (illegal)
        await repo.transitionProjectStatus(p.id, ProjectStatus.submitted);
        await repo.transitionProjectStatus(p.id, ProjectStatus.reimbursed);
        await expectLater(
          () => repo.transitionProjectStatus(p.id, ProjectStatus.draft),
          throwsA(isA<InvalidProjectTransitionException>()),
        );
        await expectLater(
          () => repo.transitionProjectStatus(p.id, ProjectStatus.pending),
          throwsA(isA<InvalidProjectTransitionException>()),
        );
      },
    );

    test('deleteProject respects ON DELETE RESTRICT unless forceDeleteExpenses is true, and cleans vault/notifications', () async {
      final p = await repo.createProject(title: '删除护栏测试');
      final exp = await repo.addExpense(
        projectId: p.id,
        amount: Money(amountMinor: 92000, currencyCode: 'CNY'),
        incurredAtUtc: DateTime.utc(2026, 12, 23),
        merchant: '全季酒店',
        category: ExpenseCategory.lodging,
      );
      final att = await repo.importAndAttachFile(
        expenseId: exp.id,
        sourcePath: '/tmp/receipt.jpg',
        fileType: AttachmentFileType.image,
      );

      // Insert a scheduled reminder for this project to verify trigger + notification cancel.
      await db.remindersDao.upsertReminderLog(
        ReminderLogsCompanion.insert(
          id: '11111111-1111-4111-8111-111111111111',
          notificationId: 424242,
          targetType: ReminderTargetType.project,
          targetId: p.id,
          reminderKind: ReminderKind.projectDeadline,
          offsetDays: 3,
          cycleAnchorAt: DateTime.utc(2026, 12, 31).millisecondsSinceEpoch,
          scheduledAt: DateTime.utc(2026, 12, 28, 9).millisecondsSinceEpoch,
          createdAt: DateTime.utc(2026, 12, 20).millisecondsSinceEpoch,
        ),
      );

      // Default deleteProject must fail when expenses exist.
      await expectLater(
        () => repo.deleteProject(p.id),
        throwsA(
          isA<ProjectHasExpensesException>()
              .having((e) => e.projectId, 'projectId', p.id)
              .having((e) => e.expenseCount, 'expenseCount', 1),
        ),
      );
      expect(fakeVault.deletedPaths, isEmpty);

      // Force delete must remove project, expenses, attachments, reminders, and notify ports.
      await repo.deleteProject(p.id, forceDeleteExpenses: true);

      expect(await repo.getProjectById(p.id), isNull);
      expect(await db.claimsDao.getExpensesForProject(p.id), isEmpty);
      expect(await db.claimsDao.getAttachmentsForExpense(exp.id), isEmpty);
      expect(
        await db.remindersDao.getRemindersForTarget(ReminderTargetType.project, p.id),
        isEmpty,
      );
      expect(fakeVault.deletedPaths, contains(att.localRelPath));
      expect(fakeNotifications.cancelledIds, contains(424242));
    });
  });

  group('ClaimsRepository expenses, exact FX conversion & attachments', () {
    test('computes exact integer convertedAmount via Money.convertTo across currencies and minor exponents', () async {
      final p = await repo.createProject(title: '东京差旅', baseCurrency: 'CNY');

      // 1,000 JPY * 0.048500 -> exact 4850 CNY fen (¥48.50)
      final jpyExp = await repo.addExpense(
        projectId: p.id,
        amount: Money(amountMinor: 1000, currencyCode: 'JPY'),
        exchangeRate: ExchangeRate(
          fromCurrency: 'JPY',
          toCurrency: 'CNY',
          rateMicros: 48500,
        ),
        incurredAtUtc: DateTime.utc(2026, 12, 22, 15, 30),
        merchant: 'JR EAST',
        category: ExpenseCategory.transport,
      );

      expect(jpyExp.convertedAmount, equals(Money(amountMinor: 4850, currencyCode: 'CNY')));
      expect(jpyExp.incurredAtUtc, equals(DateTime.utc(2026, 12, 22)));

      // $48.75 USD * 7.250000 -> exact 35344 CNY fen (353.4375 halfUp -> 353.44)
      final usdExp = await repo.addExpense(
        projectId: p.id,
        amount: Money(amountMinor: 4875, currencyCode: 'USD'),
        exchangeRate: ExchangeRate(
          fromCurrency: 'USD',
          toCurrency: 'CNY',
          rateMicros: 7250000,
        ),
        incurredAtUtc: DateTime.utc(2026, 12, 23),
        merchant: 'Blue Bottle Coffee',
        category: ExpenseCategory.meal,
      );
      expect(usdExp.convertedAmount, equals(Money(amountMinor: 35344, currencyCode: 'CNY')));

      // Verify reactive ProjectDetail totals.
      final detail = await repo.watchProjectDetail(p.id).first;
      expect(detail, isNotNull);
      expect(detail!.expenses, hasLength(2));
      expect(detail.totalConverted, equals(Money(amountMinor: 40194, currencyCode: 'CNY')));
      expect(detail.missingReceiptCount, equals(2));

      // Attach file to first expense and verify detail reflects it.
      final att = await repo.importAndAttachFile(
        expenseId: jpyExp.id,
        sourcePath: '/tmp/shinkansen.pdf',
        fileType: AttachmentFileType.pdf,
      );
      final detailAfterAttach = await repo.watchProjectDetail(p.id).first;
      expect(detailAfterAttach!.missingReceiptCount, equals(1));
      expect(detailAfterAttach.totalAttachmentCount, equals(1));

      // Delete attachment and verify vault cleanup.
      await repo.deleteAttachment(att.id);
      expect(fakeVault.deletedPaths, contains(att.localRelPath));
    });

    test('updateExpense recalculates convertedAmount and normalized duplicate fields', () async {
      final p = await repo.createProject(title: '更新费用测试', baseCurrency: 'CNY');
      final exp = await repo.addExpense(
        projectId: p.id,
        amount: Money(amountMinor: 1000, currencyCode: 'USD'),
        exchangeRate: ExchangeRate(fromCurrency: 'USD', toCurrency: 'CNY', rateMicros: 7000000),
        incurredAtUtc: DateTime.utc(2026, 12, 20),
        merchant: 'Old Corp Inc.',
        invoiceNumber: 'INV-0001',
      );
      expect(exp.convertedAmount, equals(Money(amountMinor: 7000, currencyCode: 'CNY')));

      final updated = await repo.updateExpense(
        exp.copyWith(
          amount: Money(amountMinor: 2000, currencyCode: 'USD'),
          exchangeRate: ExchangeRate(fromCurrency: 'USD', toCurrency: 'CNY', rateMicros: 7250000),
          merchant: '滴滴出行科技有限公司',
          invoiceNumber: ' 2631-2000-0001-8821-9402 ',
        ),
      );

      expect(updated.convertedAmount, equals(Money(amountMinor: 14500, currencyCode: 'CNY')));
      expect(updated.merchantNormalized, equals('滴滴出行科技'));
      expect(updated.invoiceNumberNormalized, equals('26312000000188219402'));
    });

    test('findDuplicates uses Drift indexes for SHA-256, invoice number, legacy invoiceCode, and probable matches', () async {
      final p = await repo.createProject(title: '上海差旅', baseCurrency: 'CNY');
      final exp = await repo.addExpense(
        projectId: p.id,
        amount: Money(amountMinor: 92000, currencyCode: 'CNY'),
        incurredAtUtc: DateTime.utc(2026, 12, 23),
        merchant: '上海全季虹桥酒店管理有限公司',
        invoiceNumber: '26312000000188219402',
        category: ExpenseCategory.lodging,
      );
      final stored = await repo.importAndAttachFile(
        expenseId: exp.id,
        sourcePath: '/tmp/hotel.pdf',
        fileType: AttachmentFileType.pdf,
      );

      // 1. Exact SHA-256 match
      final hashMatches = await repo.findDuplicates(
        incurredAtUtc: DateTime.utc(2026, 12, 25),
        amount: Money(amountMinor: 100, currencyCode: 'CNY'),
        merchant: '其他',
        incomingSha256Hashes: [stored.sha256Hash],
      );
      expect(hashMatches, hasLength(1));
      expect(hashMatches.single.severity, equals(DuplicateSeverity.exactFileHash));
      expect(hashMatches.single.existingProjectTitle, equals('上海差旅'));

      // 2. Exact invoice number match with formatting noise
      final invMatches = await repo.findDuplicates(
        incurredAtUtc: DateTime.utc(2026, 12, 25),
        amount: Money(amountMinor: 92000, currencyCode: 'CNY'),
        merchant: '全季酒店',
        invoiceNumber: '2631 2000 0001 8821 9402',
      );
      expect(invMatches, hasLength(1));
      expect(invMatches.single.severity, equals(DuplicateSeverity.exactInvoiceNumber));

      // 3. Probable same expense (same day, amount, currency, substring merchant)
      final probMatches = await repo.findDuplicates(
        incurredAtUtc: DateTime.utc(2026, 12, 23),
        amount: Money(amountMinor: 92000, currencyCode: 'CNY'),
        merchant: '上海全季虹桥酒店',
      );
      expect(probMatches, hasLength(1));
      expect(probMatches.single.severity, equals(DuplicateSeverity.probableSameExpense));

      // 4. Self-exclusion during edit
      final selfExcluded = await repo.findDuplicates(
        incurredAtUtc: DateTime.utc(2026, 12, 23),
        amount: Money(amountMinor: 92000, currencyCode: 'CNY'),
        merchant: '上海全季虹桥酒店管理有限公司',
        invoiceNumber: '26312000000188219402',
        incomingSha256Hashes: [stored.sha256Hash],
        excludeExpenseId: exp.id,
      );
      expect(selfExcluded, isEmpty);
    });
  });

  group('Riverpod claims_providers wiring', () {
    test(
      'provides claimsRepository, receiptParser, duplicateDetector, ocrEngine, and streams',
      () async {
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            attachmentVaultProvider.overrideWithValue(fakeVault),
            notificationSchedulerProvider.overrideWithValue(fakeNotifications),
          ],
        );
        addTearDown(container.dispose);

        final claimsRepo = container.read(claimsRepositoryProvider);
        final parser = container.read(receiptParserProvider);
        final detector = container.read(duplicateDetectorProvider);
        final ocrEngine = container.read(ocrEngineProvider);

        expect(claimsRepo, isA<ClaimsRepository>());
        expect(parser, isNotNull);
        expect(detector, isA<DuplicateDetector>());
        expect(ocrEngine, isNotNull);

        final created = await claimsRepo.createProject(title: 'Provider 集成测试');

        final projectsSub = container.listen(projectsStreamProvider, (_, _) {});
        final detailSub = container.listen(
          projectDetailStreamProvider(created.id),
          (_, _) {},
        );
        addTearDown(projectsSub.close);
        addTearDown(detailSub.close);

        final projects = await container.read(projectsStreamProvider.future);
        expect(projects.map((p) => p.id), contains(created.id));

        final detail = await container.read(projectDetailStreamProvider(created.id).future);
        expect(detail?.project.id, equals(created.id));
      },
    );
  });
}
