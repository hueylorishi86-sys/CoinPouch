import 'dart:async';

import 'package:coinpouch/core/database/app_database.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/exchange_rate_repository.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../domain/claims_repository.dart';
import '../domain/duplicate_detector.dart';

/// Drift-backed offline-first implementation of [ClaimsRepository].
///
/// Enforces integer-only monetary storage, exact FX conversion via
/// [Money.convertTo], strict §2.6 project status transitions, `ON DELETE RESTRICT`
/// safety on projects with expenses, and indexed duplicate detection.
final class ClaimsRepositoryImpl implements ClaimsRepository {
  ClaimsRepositoryImpl({
    required AppDatabase db,
    required ExchangeRateRepository exchangeRateRepository,
    AttachmentVaultPort? vaultPort,
    NotificationSchedulerPort? notificationPort,
    Uuid? uuid,
  }) : this._(
         db,
         exchangeRateRepository,
         vaultPort,
         notificationPort,
         uuid ?? const Uuid(),
       );

  ClaimsRepositoryImpl._(
    this._db,
    this._exchangeRateRepository,
    this._vaultPort,
    this._notificationPort,
    this._uuid,
  );

  final AppDatabase _db;
  final ExchangeRateRepository _exchangeRateRepository;
  final AttachmentVaultPort? _vaultPort;
  final NotificationSchedulerPort? _notificationPort;
  final Uuid _uuid;

  // ---------------------------------------------------------------------------
  // Projects
  // ---------------------------------------------------------------------------

  @override
  Stream<List<ReimbursementProject>> watchProjects({ProjectStatus? status}) {
    return _db.claimsDao
        .watchProjects(status: status)
        .map(
          (rows) => rows.map(_mapProject).toList(growable: false),
        );
  }

  @override
  Future<List<ReimbursementProject>> getProjects({ProjectStatus? status}) async {
    final rows = await _db.claimsDao.getAllProjects(status: status);
    return rows.map(_mapProject).toList(growable: false);
  }

  @override
  Future<ReimbursementProject?> getProjectById(String projectId) async {
    final row = await _db.claimsDao.getProjectById(projectId);
    return row == null ? null : _mapProject(row);
  }

  @override
  Stream<ProjectDetail?> watchProjectDetail(String projectId) {
    final projectStream = _db.claimsDao.watchProjectById(projectId);
    final expensesStream = _db.claimsDao.watchExpensesForProject(projectId);
    final attachmentsStream = _watchAttachmentsForProject(projectId);

    return _combineLatest3<
      ReimbursementProjectRow?,
      List<ExpenseItemRow>,
      List<AttachmentFileRow>,
      ProjectDetail?
    >(
      projectStream,
      expensesStream,
      attachmentsStream,
      (projectRow, expenseRows, attachmentRows) {
        if (projectRow == null) {
          return null;
        }
        final project = _mapProject(projectRow);
        final attachmentsByExpense = <String, List<AttachmentFile>>{};
        for (final row in attachmentRows) {
          attachmentsByExpense
              .putIfAbsent(row.expenseId, () => <AttachmentFile>[])
              .add(_mapAttachment(row));
        }

        final expenses = expenseRows
            .map((row) {
              final expense = _mapExpense(
                row,
                projectBaseCurrency: project.baseCurrency,
              );
              final files = attachmentsByExpense[expense.id] ?? const <AttachmentFile>[];
              return ExpenseWithAttachments(
                expense: expense,
                attachments: List<AttachmentFile>.unmodifiable(files),
              );
            })
            .toList(growable: false);

        return ProjectDetail(
          project: project,
          expenses: List<ExpenseWithAttachments>.unmodifiable(expenses),
        );
      },
    );
  }

  @override
  Future<ReimbursementProject> createProject({
    required String title,
    String baseCurrency = 'CNY',
    Money? budget,
    DateTime? deadlineAtUtc,
    int deadlineRemindDays = 3,
    int unpaidFollowUpDays = 15,
    String notes = '',
    String? id,
    DateTime? nowUtc,
  }) async {
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty || trimmedTitle.length > 120) {
      throw ArgumentError.value(
        title,
        'title',
        'Project title must be between 1 and 120 characters.',
      );
    }

    final currencyInfo = CurrencyRegistry.of(baseCurrency);
    _validateBudget(budget, currencyInfo.code);

    final projectId = id ?? _uuid.v4();
    final now = (nowUtc ?? DateTime.now()).toUtc();
    final nowMs = now.millisecondsSinceEpoch;
    final normalizedDeadline = deadlineAtUtc == null ? null : toUtcCalendarDate(deadlineAtUtc);

    await _db.claimsDao.insertProject(
      ReimbursementProjectsCompanion.insert(
        id: projectId,
        title: trimmedTitle,
        status: const Value(ProjectStatus.draft),
        baseCurrency: currencyInfo.code,
        budgetMinor: Value(budget?.amountMinor),
        deadlineAt: Value(normalizedDeadline?.millisecondsSinceEpoch),
        deadlineRemindDays: Value(deadlineRemindDays),
        unpaidFollowUpDays: Value(unpaidFollowUpDays),
        notes: Value(notes),
        createdAt: nowMs,
        updatedAt: nowMs,
      ),
    );

    final saved = await _db.claimsDao.getProjectById(projectId);
    return _mapProject(saved!);
  }

  @override
  Future<ReimbursementProject> updateProject(
    ReimbursementProject project, {
    DateTime? nowUtc,
  }) async {
    final existingRow = await _db.claimsDao.getProjectById(project.id);
    if (existingRow == null) {
      throw EntityNotFoundException('ReimbursementProject', project.id);
    }
    if (project.status != existingRow.status) {
      throw InvalidProjectTransitionException(existingRow.status, project.status);
    }

    final trimmedTitle = project.title.trim();
    if (trimmedTitle.isEmpty || trimmedTitle.length > 120) {
      throw ArgumentError.value(
        project.title,
        'project.title',
        'Project title must be between 1 and 120 characters.',
      );
    }

    final currencyInfo = CurrencyRegistry.of(project.baseCurrency);
    _validateBudget(project.budget, currencyInfo.code);

    final now = (nowUtc ?? DateTime.now()).toUtc();
    final nowMs = now.millisecondsSinceEpoch;
    final normalizedDeadline = project.deadlineAtUtc == null
        ? null
        : toUtcCalendarDate(project.deadlineAtUtc!);

    await _db.transaction(() async {
      await _db.claimsDao.updateProjectById(
        project.id,
        ReimbursementProjectsCompanion(
          title: Value(trimmedTitle),
          baseCurrency: Value(currencyInfo.code),
          budgetMinor: Value(project.budget?.amountMinor),
          deadlineAt: Value(normalizedDeadline?.millisecondsSinceEpoch),
          deadlineRemindDays: Value(project.deadlineRemindDays),
          unpaidFollowUpDays: Value(project.unpaidFollowUpDays),
          notes: Value(project.notes),
          updatedAt: Value(nowMs),
        ),
      );

      // If project baseCurrency changed, recompute exact integer convertedAmountMinor
      // for all child expenses so SQL SUM(converted_amount_minor) remains exact.
      if (existingRow.baseCurrency != currencyInfo.code) {
        final childExpenses = await _db.claimsDao.getExpensesForProject(project.id);
        for (final row in childExpenses) {
          final originalMoney = Money(
            amountMinor: row.amountMinor,
            currencyCode: row.currency,
          );
          final rate = await _resolveExchangeRate(
            fromCurrency: row.currency,
            toCurrency: currencyInfo.code,
          );
          final converted = originalMoney.convertTo(currencyInfo.code, rate);
          await _db.claimsDao.updateExpenseById(
            row.id,
            ExpenseItemsCompanion(
              exchangeRateMicros: Value(rate.rateMicros),
              convertedAmountMinor: Value(converted.amountMinor),
              updatedAt: Value(nowMs),
            ),
          );
        }
      }
    });

    final updated = await _db.claimsDao.getProjectById(project.id);
    return _mapProject(updated!);
  }

  @override
  Future<ReimbursementProject> transitionProjectStatus(
    String projectId,
    ProjectStatus targetStatus, {
    DateTime? nowUtc,
  }) async {
    final existingRow = await _db.claimsDao.getProjectById(projectId);
    if (existingRow == null) {
      throw EntityNotFoundException('ReimbursementProject', projectId);
    }

    final currentStatus = existingRow.status;
    if (!currentStatus.canTransitionTo(targetStatus)) {
      throw InvalidProjectTransitionException(currentStatus, targetStatus);
    }

    final nowMs = (nowUtc ?? DateTime.now()).toUtc().millisecondsSinceEpoch;

    var submittedAtValue = const Value<int?>.absent();
    var reimbursedAtValue = const Value<int?>.absent();

    switch ((currentStatus, targetStatus)) {
      case (ProjectStatus.draft, ProjectStatus.submitted):
      case (ProjectStatus.pending, ProjectStatus.submitted):
        submittedAtValue = Value(nowMs);
      case (ProjectStatus.submitted, ProjectStatus.pending):
        submittedAtValue = const Value(null);
      case (ProjectStatus.submitted, ProjectStatus.reimbursed):
        reimbursedAtValue = Value(nowMs);
      case (ProjectStatus.reimbursed, ProjectStatus.submitted):
        reimbursedAtValue = const Value(null);
      case (ProjectStatus.draft, ProjectStatus.pending):
      case (ProjectStatus.pending, ProjectStatus.draft):
        break;
      default:
        throw InvalidProjectTransitionException(currentStatus, targetStatus);
    }

    await _db.claimsDao.updateProjectById(
      projectId,
      ReimbursementProjectsCompanion(
        status: Value(targetStatus),
        submittedAt: submittedAtValue,
        reimbursedAt: reimbursedAtValue,
        updatedAt: Value(nowMs),
      ),
    );

    final updated = await _db.claimsDao.getProjectById(projectId);
    return _mapProject(updated!);
  }

  @override
  Future<void> deleteProject(
    String projectId, {
    bool forceDeleteExpenses = false,
  }) async {
    final existingRow = await _db.claimsDao.getProjectById(projectId);
    if (existingRow == null) {
      throw EntityNotFoundException('ReimbursementProject', projectId);
    }

    final expenseCount = await _db.claimsDao.countExpensesForProject(projectId);
    if (expenseCount > 0 && !forceDeleteExpenses) {
      throw ProjectHasExpensesException(projectId, expenseCount: expenseCount);
    }

    final attachmentRelPaths = <String>[];
    final notificationIds = <int>[];

    await _db.transaction(() async {
      final attachments = await _db.claimsDao.getAttachmentsForProject(projectId);
      for (final att in attachments) {
        attachmentRelPaths.add(att.localRelPath);
      }

      final reminders = await _db.remindersDao.getRemindersForTarget(
        ReminderTargetType.project,
        projectId,
      );
      for (final reminder in reminders) {
        if (reminder.status == ReminderLogStatus.scheduled) {
          notificationIds.add(reminder.notificationId);
        }
      }

      if (expenseCount > 0 && forceDeleteExpenses) {
        // Cascading delete clears child attachment_files rows first so
        // reimbursement_projects deletion honors ON DELETE RESTRICT safely.
        await _db.claimsDao.deleteExpensesForProject(projectId);
      }

      await _db.claimsDao.deleteProjectById(projectId);
    });

    // Post-commit cleanup of private encrypted vault files & scheduled OS alarms.
    await _deleteVaultFilesBestEffort(attachmentRelPaths);
    await _cancelNotificationsBestEffort(notificationIds);
  }

  // ---------------------------------------------------------------------------
  // Expenses
  // ---------------------------------------------------------------------------

  @override
  Future<ExpenseItem> addExpense({
    required String projectId,
    required Money amount,
    ExchangeRate? exchangeRate,
    required DateTime incurredAtUtc,
    String merchant = '',
    ExpenseCategory category = ExpenseCategory.other,
    String? invoiceNumber,
    String? invoiceCode,
    String? ocrRawText,
    bool ocrVerified = false,
    bool duplicateWarningDismissed = false,
    String notes = '',
    String? id,
    DateTime? nowUtc,
  }) async {
    final projectRow = await _db.claimsDao.getProjectById(projectId);
    if (projectRow == null) {
      throw EntityNotFoundException('ReimbursementProject', projectId);
    }
    if (!amount.isPositive) {
      throw ArgumentError.value(
        amount.amountMinor,
        'amount',
        'Expense amountMinor must be strictly positive (> 0).',
      );
    }

    final rate =
        exchangeRate ??
        await _resolveExchangeRate(
          fromCurrency: amount.currencyCode,
          toCurrency: projectRow.baseCurrency,
        );
    final converted = amount.convertTo(projectRow.baseCurrency, rate);

    final expenseId = id ?? _uuid.v4();
    final nowMs = (nowUtc ?? DateTime.now()).toUtc().millisecondsSinceEpoch;
    final incurredMidnightMs = toUtcCalendarDate(incurredAtUtc).millisecondsSinceEpoch;
    final trimmedMerchant = merchant.trim();
    final merchantNorm = DuplicateDetector.normalizeMerchant(trimmedMerchant);
    final trimmedInvoiceNo = _trimToNull(invoiceNumber);
    final trimmedInvoiceCode = _trimToNull(invoiceCode);
    final invoiceNoNorm = DuplicateDetector.normalizeInvoiceNumber(trimmedInvoiceNo);

    await _db.transaction(() async {
      await _db.claimsDao.insertExpense(
        ExpenseItemsCompanion.insert(
          id: expenseId,
          projectId: projectId,
          amountMinor: amount.amountMinor,
          currency: amount.currencyCode,
          exchangeRateMicros: Value(rate.rateMicros),
          convertedAmountMinor: converted.amountMinor,
          incurredAt: incurredMidnightMs,
          merchant: Value(trimmedMerchant),
          merchantNormalized: Value(merchantNorm),
          category: Value(category),
          invoiceNumber: Value(trimmedInvoiceNo),
          invoiceCode: Value(trimmedInvoiceCode),
          invoiceNumberNormalized: Value(invoiceNoNorm),
          ocrRawText: Value(ocrRawText),
          ocrVerified: Value(ocrVerified),
          duplicateWarningDismissed: Value(duplicateWarningDismissed),
          notes: Value(notes),
          createdAt: nowMs,
          updatedAt: nowMs,
        ),
      );
      await _db.claimsDao.updateProjectById(
        projectId,
        ReimbursementProjectsCompanion(updatedAt: Value(nowMs)),
      );
    });

    final saved = await _db.claimsDao.getExpenseById(expenseId);
    return _mapExpense(saved!, projectBaseCurrency: projectRow.baseCurrency);
  }

  @override
  Future<ExpenseItem> updateExpense(
    ExpenseItem item, {
    DateTime? nowUtc,
  }) async {
    final existingRow = await _db.claimsDao.getExpenseById(item.id);
    if (existingRow == null) {
      throw EntityNotFoundException('ExpenseItem', item.id);
    }
    final projectRow = await _db.claimsDao.getProjectById(item.projectId);
    if (projectRow == null) {
      throw EntityNotFoundException('ReimbursementProject', item.projectId);
    }
    if (!item.amount.isPositive) {
      throw ArgumentError.value(
        item.amount.amountMinor,
        'item.amount',
        'Expense amountMinor must be strictly positive (> 0).',
      );
    }

    final converted = item.amount.convertTo(
      projectRow.baseCurrency,
      item.exchangeRate,
    );
    final nowMs = (nowUtc ?? DateTime.now()).toUtc().millisecondsSinceEpoch;
    final incurredMidnightMs = toUtcCalendarDate(item.incurredAtUtc).millisecondsSinceEpoch;
    final trimmedMerchant = item.merchant.trim();
    final merchantNorm = DuplicateDetector.normalizeMerchant(trimmedMerchant);
    final trimmedInvoiceNo = _trimToNull(item.invoiceNumber);
    final trimmedInvoiceCode = _trimToNull(item.invoiceCode);
    final invoiceNoNorm = DuplicateDetector.normalizeInvoiceNumber(trimmedInvoiceNo);

    await _db.transaction(() async {
      await _db.claimsDao.updateExpenseById(
        item.id,
        ExpenseItemsCompanion(
          projectId: Value(item.projectId),
          amountMinor: Value(item.amount.amountMinor),
          currency: Value(item.amount.currencyCode),
          exchangeRateMicros: Value(item.exchangeRate.rateMicros),
          convertedAmountMinor: Value(converted.amountMinor),
          incurredAt: Value(incurredMidnightMs),
          merchant: Value(trimmedMerchant),
          merchantNormalized: Value(merchantNorm),
          category: Value(item.category),
          invoiceNumber: Value(trimmedInvoiceNo),
          invoiceCode: Value(trimmedInvoiceCode),
          invoiceNumberNormalized: Value(invoiceNoNorm),
          ocrRawText: Value(item.ocrRawText),
          ocrVerified: Value(item.ocrVerified),
          duplicateWarningDismissed: Value(item.duplicateWarningDismissed),
          notes: Value(item.notes),
          updatedAt: Value(nowMs),
        ),
      );
      await _db.claimsDao.updateProjectById(
        item.projectId,
        ReimbursementProjectsCompanion(updatedAt: Value(nowMs)),
      );
    });

    final updated = await _db.claimsDao.getExpenseById(item.id);
    return _mapExpense(updated!, projectBaseCurrency: projectRow.baseCurrency);
  }

  @override
  Future<void> deleteExpense(String expenseId) async {
    final existingRow = await _db.claimsDao.getExpenseById(expenseId);
    if (existingRow == null) {
      throw EntityNotFoundException('ExpenseItem', expenseId);
    }

    final relPaths = <String>[];
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;

    await _db.transaction(() async {
      final attachments = await _db.claimsDao.getAttachmentsForExpense(expenseId);
      for (final att in attachments) {
        relPaths.add(att.localRelPath);
      }
      await _db.claimsDao.deleteExpenseById(expenseId);
      await _db.claimsDao.updateProjectById(
        existingRow.projectId,
        ReimbursementProjectsCompanion(updatedAt: Value(nowMs)),
      );
    });

    await _deleteVaultFilesBestEffort(relPaths);
  }

  // ---------------------------------------------------------------------------
  // Attachments
  // ---------------------------------------------------------------------------

  @override
  Future<AttachmentFile> attachFile({
    required String expenseId,
    required AttachmentFileType fileType,
    required VaultStoredFile storedFile,
    String originalFilename = '',
    int? sortOrder,
    String? id,
    DateTime? nowUtc,
  }) async {
    final expenseRow = await _db.claimsDao.getExpenseById(expenseId);
    if (expenseRow == null) {
      throw EntityNotFoundException('ExpenseItem', expenseId);
    }

    final existing = await _db.claimsDao.getAttachmentsForExpense(expenseId);
    final effectiveSortOrder =
        sortOrder ??
        (existing.isEmpty
            ? 0
            : existing.map((a) => a.sortOrder).reduce((a, b) => a > b ? a : b) + 1);

    final attachmentId = id ?? _uuid.v4();
    final nowMs = (nowUtc ?? DateTime.now()).toUtc().millisecondsSinceEpoch;

    await _db.transaction(() async {
      await _db.claimsDao.insertAttachment(
        AttachmentFilesCompanion.insert(
          id: attachmentId,
          expenseId: expenseId,
          fileType: fileType,
          mimeType: storedFile.mimeType,
          localRelPath: storedFile.localRelPath,
          originalFilename: Value(originalFilename),
          sha256Hash: storedFile.sha256Hash.toLowerCase(),
          fileSizeBytes: storedFile.fileSizeBytes,
          pageCount: Value(storedFile.pageCount),
          sortOrder: Value(effectiveSortOrder),
          createdAt: nowMs,
        ),
      );
      await _db.claimsDao.updateProjectById(
        expenseRow.projectId,
        ReimbursementProjectsCompanion(updatedAt: Value(nowMs)),
      );
    });

    final saved = await _db.claimsDao.getAttachmentById(attachmentId);
    return _mapAttachment(saved!);
  }

  @override
  Future<AttachmentFile> importAndAttachFile({
    required String expenseId,
    required String sourcePath,
    required AttachmentFileType fileType,
    String? originalFilename,
    int? sortOrder,
    String? id,
    DateTime? nowUtc,
  }) async {
    final vault = _vaultPort;
    if (vault == null) {
      throw const VaultStorageException(
        'AttachmentVaultPort is not configured on ClaimsRepositoryImpl.',
      );
    }

    final stored = await vault.importFile(sourcePath, fileType);
    try {
      return await attachFile(
        expenseId: expenseId,
        fileType: fileType,
        storedFile: stored,
        originalFilename: originalFilename ?? p.basename(sourcePath),
        sortOrder: sortOrder,
        id: id,
        nowUtc: nowUtc,
      );
    } catch (error) {
      // Avoid leaving orphan file in vault if DB insert fails.
      await _deleteVaultFilesBestEffort([stored.localRelPath]);
      rethrow;
    }
  }

  @override
  Future<void> deleteAttachment(String attachmentId) async {
    final row = await _db.claimsDao.getAttachmentById(attachmentId);
    if (row == null) {
      throw EntityNotFoundException('AttachmentFile', attachmentId);
    }

    final expenseRow = await _db.claimsDao.getExpenseById(row.expenseId);
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;

    await _db.transaction(() async {
      await _db.claimsDao.deleteAttachmentById(attachmentId);
      if (expenseRow != null) {
        await _db.claimsDao.updateProjectById(
          expenseRow.projectId,
          ReimbursementProjectsCompanion(updatedAt: Value(nowMs)),
        );
      }
    });

    await _deleteVaultFilesBestEffort([row.localRelPath]);
  }

  // ---------------------------------------------------------------------------
  // Duplicate Detection (Indexed O(log N) Drift Queries)
  // ---------------------------------------------------------------------------

  @override
  Future<List<DuplicateMatch>> findDuplicates({
    required DateTime incurredAtUtc,
    required Money amount,
    required String merchant,
    String? invoiceCode,
    String? invoiceNumber,
    List<String> incomingSha256Hashes = const [],
    String? excludeExpenseId,
  }) async {
    final incurredAtUtcMs = toUtcCalendarDate(incurredAtUtc).millisecondsSinceEpoch;
    final candidateRowsById = <String, ExpenseItemRow>{};

    // 1. Indexed SHA-256 lookup (idx_attachments_sha256).
    for (final rawHash in incomingSha256Hashes) {
      final hash = rawHash.trim().toLowerCase();
      if (hash.isEmpty) continue;
      final attRows = await _db.claimsDao.findAttachmentsBySha256(hash);
      for (final att in attRows) {
        if (att.expenseId == excludeExpenseId) continue;
        if (!candidateRowsById.containsKey(att.expenseId)) {
          final exp = await _db.claimsDao.getExpenseById(att.expenseId);
          if (exp != null) {
            candidateRowsById[exp.id] = exp;
          }
        }
      }
    }

    // 2. Indexed normalized invoice number lookup (idx_expenses_invoice_norm).
    final invNorm = DuplicateDetector.normalizeInvoiceNumber(invoiceNumber);
    if (invNorm != null) {
      final invRows = await _db.claimsDao.findExpensesByInvoiceNumberNormalized(invNorm);
      for (final row in invRows) {
        if (row.id != excludeExpenseId) {
          candidateRowsById[row.id] = row;
        }
      }
    }

    // 3. Indexed fingerprint lookup (idx_expenses_dup_fingerprint).
    final fingerprintRows = await _db.claimsDao.findExpensesByFingerprint(
      incurredAtUtcMs: incurredAtUtcMs,
      amountMinor: amount.amountMinor,
      currency: amount.currencyCode,
    );
    for (final row in fingerprintRows) {
      if (row.id != excludeExpenseId) {
        candidateRowsById[row.id] = row;
      }
    }

    if (candidateRowsById.isEmpty) {
      return const [];
    }

    final projectTitleCache = <String, String>{};
    final candidates = <DuplicateCandidate>[];

    for (final row in candidateRowsById.values) {
      final projectTitle = projectTitleCache[row.projectId] ??=
          (await _db.claimsDao.getProjectById(row.projectId))?.title ?? '';
      final attachments = await _db.claimsDao.getAttachmentsForExpense(row.id);

      candidates.add(
        DuplicateCandidate(
          expenseId: row.id,
          projectId: row.projectId,
          projectTitle: projectTitle,
          incurredAtUtcMs: row.incurredAt,
          amountMinor: row.amountMinor,
          currency: row.currency,
          merchantNormalized: row.merchantNormalized,
          invoiceCode: row.invoiceCode,
          invoiceNumberNormalized: row.invoiceNumberNormalized,
          attachmentSha256Hashes: attachments.map((a) => a.sha256Hash).toList(growable: false),
        ),
      );
    }

    return DuplicateDetector.detect(
      incurredAtUtcMs: incurredAtUtcMs,
      amountMinor: amount.amountMinor,
      currency: amount.currencyCode,
      merchant: merchant,
      invoiceCode: invoiceCode,
      invoiceNumber: invoiceNumber,
      incomingSha256Hashes: incomingSha256Hashes,
      excludeExpenseId: excludeExpenseId,
      candidates: candidates,
    );
  }

  // ---------------------------------------------------------------------------
  // Private Helpers & Mappers
  // ---------------------------------------------------------------------------

  Stream<List<AttachmentFileRow>> _watchAttachmentsForProject(String projectId) {
    final query =
        _db.select(_db.attachmentFiles).join([
            innerJoin(
              _db.expenseItems,
              _db.expenseItems.id.equalsExp(_db.attachmentFiles.expenseId),
            ),
          ])
          ..where(_db.expenseItems.projectId.equals(projectId))
          ..orderBy([
            OrderingTerm.asc(_db.attachmentFiles.sortOrder),
            OrderingTerm.asc(_db.attachmentFiles.createdAt),
          ]);

    return query.watch().map(
      (rows) => rows.map((r) => r.readTable(_db.attachmentFiles)).toList(growable: false),
    );
  }

  Future<ExchangeRate> _resolveExchangeRate({
    required String fromCurrency,
    required String toCurrency,
  }) async {
    final from = CurrencyRegistry.of(fromCurrency).code;
    final to = CurrencyRegistry.of(toCurrency).code;
    if (from == to) {
      return ExchangeRate.identity(from);
    }
    final rate = await _exchangeRateRepository.getRate(from, to);
    if (rate == null) {
      throw MissingExchangeRateException(
        fromCurrency: from,
        toCurrency: to,
      );
    }
    return rate;
  }

  void _validateBudget(Money? budget, String baseCurrency) {
    if (budget == null) {
      return;
    }
    if (budget.currencyCode != baseCurrency) {
      throw CurrencyMismatchException(
        expectedCurrency: baseCurrency,
        actualCurrency: budget.currencyCode,
        message:
            'Project budget currency (${budget.currencyCode}) must match baseCurrency ($baseCurrency).',
      );
    }
    if (budget.isNegative) {
      throw ArgumentError.value(
        budget.amountMinor,
        'budget',
        'Project budget cannot be negative.',
      );
    }
  }

  String? _trimToNull(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<void> _deleteVaultFilesBestEffort(List<String> relPaths) async {
    final vault = _vaultPort;
    if (vault == null || relPaths.isEmpty) {
      return;
    }
    for (final relPath in relPaths) {
      try {
        await vault.deleteFile(relPath);
      } catch (_) {
        // File might already be absent; never fail DB mutation post-commit.
      }
    }
  }

  Future<void> _cancelNotificationsBestEffort(List<int> notificationIds) async {
    final notifications = _notificationPort;
    if (notifications == null || notificationIds.isEmpty) {
      return;
    }
    for (final id in notificationIds) {
      try {
        await notifications.cancel(id);
      } catch (_) {
        // Best-effort OS alarm cancellation.
      }
    }
  }

  ReimbursementProject _mapProject(ReimbursementProjectRow row) {
    return ReimbursementProject(
      id: row.id,
      title: row.title,
      status: row.status,
      baseCurrency: row.baseCurrency,
      budget: row.budgetMinor == null
          ? null
          : Money(amountMinor: row.budgetMinor!, currencyCode: row.baseCurrency),
      deadlineAtUtc: row.deadlineAt == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(row.deadlineAt!, isUtc: true),
      submittedAtUtc: row.submittedAt == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(row.submittedAt!, isUtc: true),
      reimbursedAtUtc: row.reimbursedAt == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(row.reimbursedAt!, isUtc: true),
      deadlineRemindDays: row.deadlineRemindDays,
      unpaidFollowUpDays: row.unpaidFollowUpDays,
      notes: row.notes,
      createdAtUtc: DateTime.fromMillisecondsSinceEpoch(row.createdAt, isUtc: true),
      updatedAtUtc: DateTime.fromMillisecondsSinceEpoch(row.updatedAt, isUtc: true),
    );
  }

  ExpenseItem _mapExpense(
    ExpenseItemRow row, {
    required String projectBaseCurrency,
  }) {
    return ExpenseItem(
      id: row.id,
      projectId: row.projectId,
      amount: Money(amountMinor: row.amountMinor, currencyCode: row.currency),
      exchangeRate: ExchangeRate(
        fromCurrency: row.currency,
        toCurrency: projectBaseCurrency,
        rateMicros: row.exchangeRateMicros,
      ),
      convertedAmount: Money(
        amountMinor: row.convertedAmountMinor,
        currencyCode: projectBaseCurrency,
      ),
      incurredAtUtc: DateTime.fromMillisecondsSinceEpoch(row.incurredAt, isUtc: true),
      merchant: row.merchant,
      merchantNormalized: row.merchantNormalized,
      category: row.category,
      invoiceNumber: row.invoiceNumber,
      invoiceCode: row.invoiceCode,
      invoiceNumberNormalized: row.invoiceNumberNormalized,
      ocrRawText: row.ocrRawText,
      ocrVerified: row.ocrVerified,
      duplicateWarningDismissed: row.duplicateWarningDismissed,
      notes: row.notes,
      createdAtUtc: DateTime.fromMillisecondsSinceEpoch(row.createdAt, isUtc: true),
      updatedAtUtc: DateTime.fromMillisecondsSinceEpoch(row.updatedAt, isUtc: true),
    );
  }

  AttachmentFile _mapAttachment(AttachmentFileRow row) {
    return AttachmentFile(
      id: row.id,
      expenseId: row.expenseId,
      fileType: row.fileType,
      mimeType: row.mimeType,
      localRelPath: row.localRelPath,
      originalFilename: row.originalFilename,
      sha256Hash: row.sha256Hash,
      fileSizeBytes: row.fileSizeBytes,
      pageCount: row.pageCount,
      sortOrder: row.sortOrder,
      createdAtUtc: DateTime.fromMillisecondsSinceEpoch(row.createdAt, isUtc: true),
    );
  }
}

Stream<R> _combineLatest3<A, B, C, R>(
  Stream<A> streamA,
  Stream<B> streamB,
  Stream<C> streamC,
  R Function(A a, B b, C c) combiner,
) {
  late StreamController<R> controller;
  StreamSubscription<A>? subA;
  StreamSubscription<B>? subB;
  StreamSubscription<C>? subC;

  var hasA = false;
  var hasB = false;
  var hasC = false;
  late A latestA;
  late B latestB;
  late C latestC;
  var activeCount = 3;

  void emitIfReady() {
    if (hasA && hasB && hasC && !controller.isClosed) {
      try {
        controller.add(combiner(latestA, latestB, latestC));
      } catch (error, stackTrace) {
        controller.addError(error, stackTrace);
      }
    }
  }

  void handleDone() {
    activeCount--;
    if (activeCount == 0 && !controller.isClosed) {
      unawaited(controller.close());
    }
  }

  controller = StreamController<R>(
    onListen: () {
      subA = streamA.listen(
        (value) {
          latestA = value;
          hasA = true;
          emitIfReady();
        },
        onError: controller.addError,
        onDone: handleDone,
      );
      subB = streamB.listen(
        (value) {
          latestB = value;
          hasB = true;
          emitIfReady();
        },
        onError: controller.addError,
        onDone: handleDone,
      );
      subC = streamC.listen(
        (value) {
          latestC = value;
          hasC = true;
          emitIfReady();
        },
        onError: controller.addError,
        onDone: handleDone,
      );
    },
    onPause: () {
      subA?.pause();
      subB?.pause();
      subC?.pause();
    },
    onResume: () {
      subA?.resume();
      subB?.resume();
      subC?.resume();
    },
    onCancel: () async {
      await subA?.cancel();
      await subB?.cancel();
      await subC?.cancel();
    },
  );

  return controller.stream;
}
