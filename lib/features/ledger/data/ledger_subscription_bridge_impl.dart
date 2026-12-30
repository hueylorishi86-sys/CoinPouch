import 'dart:async';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/domain/domain.dart';
import '../../../core/money/exchange_rate_repository.dart';
import '../../../core/money/money.dart';
import '../../claims/domain/duplicate_detector.dart';
import '../../subscriptions/domain/renewal_scheduler.dart';
import '../../subscriptions/domain/subscription_repository.dart';
import '../domain/ledger_subscription_bridge.dart';
import 'drift_ledger_repository.dart';

/// Type alias matching brief terminology.
typedef LedgerSubscriptionBridgeImpl = LedgerSubscriptionBridgeServiceImpl;

/// Drift/SQLite transactional implementation of [LedgerSubscriptionBridgeService].
///
/// Guarantees single-transaction atomicity, cycle-level idempotency via
/// `ux_ledger_sub_cycle`, 1:1 claim promotion via `ux_ledger_linked_expense`,
/// and zero floating-point monetary arithmetic.
final class LedgerSubscriptionBridgeServiceImpl implements LedgerSubscriptionBridgeService {
  LedgerSubscriptionBridgeServiceImpl({
    required AppDatabase db,
    required ExchangeRateRepository exchangeRateRepository,
    RenewalScheduler scheduler = const DefaultRenewalScheduler(),
    DateTime Function()? clockUtc,
    Uuid? uuid,
  }) : this._(
         db,
         exchangeRateRepository,
         scheduler,
         clockUtc ?? _defaultClockUtc,
         uuid ?? const Uuid(),
       );

  LedgerSubscriptionBridgeServiceImpl._(
    this._db,
    this._exchangeRateRepository,
    this._scheduler,
    this._clockUtc,
    this._uuid,
  );

  final AppDatabase _db;
  final ExchangeRateRepository _exchangeRateRepository;
  final RenewalScheduler _scheduler;
  final DateTime Function() _clockUtc;
  final Uuid _uuid;

  static DateTime _defaultClockUtc() => DateTime.now().toUtc();

  @override
  Future<AdvanceAndLogResult> advanceAndLogSubscriptionBilling({
    required String subscriptionId,
    required String baseCurrency,
    DateTime? cycleDateUtc,
    PaymentAccount? accountOverride,
    LedgerCategory? categoryOverride,
    DateTime? occurredAtOverrideUtc,
    DateTime? occurredAtUtc,
    String? notesOverride,
    DateTime? nowUtc,
  }) async {
    final targetBaseCurrency = CurrencyRegistry.of(baseCurrency).code;
    final effectiveCategory = categoryOverride ?? LedgerCategory.subscription;
    if (!effectiveCategory.isExpense) {
      throw ArgumentError.value(
        categoryOverride,
        'categoryOverride',
        'Synced subscription billing category must be an expense LedgerCategory.',
      );
    }

    final nowMs = (nowUtc ?? _clockUtc()).toUtc().millisecondsSinceEpoch;

    return _db.transaction(() async {
      final subRow = await _db.subscriptionsDao.getSubscriptionById(subscriptionId);
      if (subRow == null) {
        throw EntityNotFoundException('Subscription', subscriptionId);
      }

      final sub = _mapSubscriptionRow(subRow);
      if (sub.status == SubscriptionStatus.cancelled) {
        throw InvalidSubscriptionSyncException(
          'Cannot sync billing for cancelled subscription "${sub.name}".',
        );
      }
      if (sub.amount.amountMinor <= 0) {
        throw InvalidSubscriptionSyncException(
          'Cannot log zero-amount subscription "${sub.name}" to ledger.',
        );
      }

      final currentAnchorUtc = _effectiveCycleAnchorUtc(sub);
      final targetCycleUtc = cycleDateUtc == null
          ? currentAnchorUtc
          : toUtcCalendarDate(cycleDateUtc);
      final targetCycleMs = targetCycleUtc.millisecondsSinceEpoch;

      final existingLedgerRow = await _db.ledgerDao.findBySubscriptionCycle(
        subscriptionId,
        targetCycleMs,
      );

      if (existingLedgerRow != null) {
        var resultSub = sub;
        if (currentAnchorUtc == targetCycleUtc) {
          resultSub = await _advanceSubscriptionInTx(
            sub,
            fromCycleDateUtc: targetCycleUtc,
            updatedAtMs: nowMs,
          );
        }
        return AdvanceAndLogResult(
          updatedSubscription: resultSub,
          ledgerTransaction: mapLedgerTransactionRow(existingLedgerRow),
          wasAlreadyLogged: true,
        );
      }

      final rate = await _resolveExchangeRate(
        fromCurrency: sub.amount.currencyCode,
        toCurrency: targetBaseCurrency,
      );
      final converted = sub.amount.convertTo(targetBaseCurrency, rate);
      final effectiveOccurredUtc = toUtcCalendarDate(
        occurredAtOverrideUtc ?? occurredAtUtc ?? targetCycleUtc,
      );
      final effectiveAccount =
          accountOverride ?? mapBillingChannelToPaymentAccount(sub.providerChannel);
      final effectiveNotes = notesOverride ?? sub.notes;
      final ledgerId = _uuid.v4().toLowerCase();

      await _db.ledgerDao.insertTransaction(
        LedgerTransactionsCompanion.insert(
          id: ledgerId,
          type: LedgerTransactionType.expense,
          category: effectiveCategory,
          amountMinor: sub.amount.amountMinor,
          currency: sub.amount.currencyCode,
          baseCurrency: targetBaseCurrency,
          exchangeRateMicros: Value(rate.rateMicros),
          convertedAmountMinor: converted.amountMinor,
          account: Value(effectiveAccount),
          occurredAt: effectiveOccurredUtc.millisecondsSinceEpoch,
          merchant: Value(sub.name),
          notes: Value(effectiveNotes),
          isReimbursable: const Value(false),
          linkedExpenseId: const Value(null),
          linkedSubscriptionId: Value(sub.id),
          subscriptionCycleDateUtc: Value(targetCycleMs),
          createdAt: nowMs,
          updatedAt: nowMs,
        ),
      );

      var updatedSub = sub;
      if (currentAnchorUtc == targetCycleUtc) {
        updatedSub = await _advanceSubscriptionInTx(
          sub,
          fromCycleDateUtc: targetCycleUtc,
          updatedAtMs: nowMs,
        );
      }

      final insertedRow = await _db.ledgerDao.getTransactionById(ledgerId);
      return AdvanceAndLogResult(
        updatedSubscription: updatedSub,
        ledgerTransaction: mapLedgerTransactionRow(insertedRow!),
        wasAlreadyLogged: false,
      );
    });
  }

  @override
  Future<BatchSubscriptionSyncResult> syncAllDueSubscriptions({
    required DateTime todayUtc,
    required String baseCurrency,
    int lookaheadDays = 0,
    DateTime? nowUtc,
  }) async {
    final targetBase = CurrencyRegistry.of(baseCurrency).code;
    final pending = await findPendingDueSubscriptionsForSync(
      todayUtc: todayUtc,
      lookaheadDays: lookaheadDays,
    );

    final results = <AdvanceAndLogResult>[];
    final newlyLoggedAmounts = <Money>[];
    var newlyLoggedCount = 0;
    var alreadyLoggedCount = 0;

    for (final charge in pending) {
      final result = await advanceAndLogSubscriptionBilling(
        subscriptionId: charge.subscription.id,
        baseCurrency: targetBase,
        cycleDateUtc: charge.cycleDateUtc,
        nowUtc: nowUtc,
      );
      results.add(result);
      if (result.wasAlreadyLogged) {
        alreadyLoggedCount++;
      } else {
        newlyLoggedCount++;
        newlyLoggedAmounts.add(result.ledgerTransaction.convertedAmount);
      }
    }

    return BatchSubscriptionSyncResult(
      results: List<AdvanceAndLogResult>.unmodifiable(results),
      newlyLoggedCount: newlyLoggedCount,
      alreadyLoggedCount: alreadyLoggedCount,
      totalConvertedLogged: Money.sum(newlyLoggedAmounts, currencyCode: targetBase),
    );
  }

  @override
  Future<List<PendingSubscriptionCharge>> findPendingDueSubscriptionsForSync({
    required DateTime todayUtc,
    int lookaheadDays = 0,
  }) async {
    final today = toUtcCalendarDate(todayUtc);
    final cutoff = DateTime.utc(today.year, today.month, today.day + lookaheadDays);
    final subRows = await _db.subscriptionsDao.getAllSubscriptions();

    final candidates = <({Subscription sub, DateTime cycleDateUtc})>[];
    for (final row in subRows) {
      final sub = _mapSubscriptionRow(row);
      if (sub.status == SubscriptionStatus.cancelled || sub.amount.amountMinor <= 0) {
        continue;
      }
      final cycleDateUtc = _effectiveCycleAnchorUtc(sub);
      if (!cycleDateUtc.isAfter(cutoff)) {
        candidates.add((sub: sub, cycleDateUtc: cycleDateUtc));
      }
    }

    if (candidates.isEmpty) {
      return const [];
    }

    final loggedKeys = await _db.ledgerDao.getLoggedSubscriptionCycleKeys(
      candidates.map((c) => c.sub.id),
    );

    return _buildSortedPendingCharges(
      candidates: candidates,
      loggedKeys: loggedKeys,
      todayUtc: today,
    );
  }

  @override
  Stream<List<PendingSubscriptionCharge>> watchPendingDueSubscriptionsForSync({
    required DateTime todayUtc,
    int lookaheadDays = 0,
  }) {
    final today = toUtcCalendarDate(todayUtc);
    final cutoff = DateTime.utc(today.year, today.month, today.day + lookaheadDays);

    return _combineLatest2<
      List<SubscriptionRow>,
      List<LedgerTransactionRow>,
      List<PendingSubscriptionCharge>
    >(
      _db.subscriptionsDao.watchAllSubscriptions(),
      _db.ledgerDao.watchAllTransactions(),
      (subRows, txRows) {
        final loggedKeys = <(String, int)>{};
        for (final txRow in txRows) {
          final subId = txRow.linkedSubscriptionId;
          final cycleMs = txRow.subscriptionCycleDateUtc;
          if (subId != null && cycleMs != null) {
            loggedKeys.add((subId, cycleMs));
          }
        }

        final candidates = <({Subscription sub, DateTime cycleDateUtc})>[];
        for (final row in subRows) {
          final sub = _mapSubscriptionRow(row);
          if (sub.status == SubscriptionStatus.cancelled || sub.amount.amountMinor <= 0) {
            continue;
          }
          final cycleDateUtc = _effectiveCycleAnchorUtc(sub);
          if (!cycleDateUtc.isAfter(cutoff)) {
            candidates.add((sub: sub, cycleDateUtc: cycleDateUtc));
          }
        }

        return _buildSortedPendingCharges(
          candidates: candidates,
          loggedKeys: loggedKeys,
          todayUtc: today,
        );
      },
    );
  }

  @override
  Future<PromoteToClaimResult> promoteExpenseToClaim({
    required String ledgerTransactionId,
    required String targetProjectId,
    ExpenseCategory? categoryOverride,
    bool rejectIfAlreadyLinked = false,
    DateTime? nowUtc,
  }) async {
    final nowMs = (nowUtc ?? _clockUtc()).toUtc().millisecondsSinceEpoch;

    return _db.transaction(() async {
      final txRow = await _db.ledgerDao.getTransactionById(ledgerTransactionId);
      if (txRow == null) {
        throw EntityNotFoundException('LedgerTransaction', ledgerTransactionId);
      }

      final tx = mapLedgerTransactionRow(txRow);
      if (tx.type != LedgerTransactionType.expense) {
        throw const InvalidLedgerPromotionException(
          'Only expense ledger transactions can be promoted to a reimbursement claim.',
        );
      }

      final projectRow = await _db.claimsDao.getProjectById(targetProjectId);
      if (projectRow == null) {
        throw EntityNotFoundException('ReimbursementProject', targetProjectId);
      }

      if (tx.linkedExpenseId != null) {
        final existingExpRow = await _db.claimsDao.getExpenseById(tx.linkedExpenseId!);
        if (existingExpRow != null) {
          if (rejectIfAlreadyLinked || existingExpRow.projectId != targetProjectId) {
            throw InvalidLedgerPromotionException(
              'Ledger transaction "$ledgerTransactionId" is already linked to expense "${existingExpRow.id}".',
            );
          }
          return PromoteToClaimResult(
            updatedLedgerTransaction: tx,
            expenseItem: _mapExpenseRow(
              existingExpRow,
              projectBaseCurrency: projectRow.baseCurrency,
            ),
            wasAlreadyLinked: true,
          );
        }
      }

      final rate = await _resolveExchangeRate(
        fromCurrency: tx.amount.currencyCode,
        toCurrency: projectRow.baseCurrency,
      );
      final converted = tx.amount.convertTo(projectRow.baseCurrency, rate);
      final expenseCategory =
          categoryOverride ?? mapLedgerCategoryToExpenseCategory(tx.category);
      final expenseId = _uuid.v4().toLowerCase();
      final trimmedMerchant = tx.merchant.trim();
      final merchantNormalized = DuplicateDetector.normalizeMerchant(trimmedMerchant);
      final incurredMs = toUtcCalendarDate(tx.occurredAtUtc).millisecondsSinceEpoch;

      await _db.claimsDao.insertExpense(
        ExpenseItemsCompanion.insert(
          id: expenseId,
          projectId: targetProjectId,
          amountMinor: tx.amount.amountMinor,
          currency: tx.amount.currencyCode,
          exchangeRateMicros: Value(rate.rateMicros),
          convertedAmountMinor: converted.amountMinor,
          incurredAt: incurredMs,
          merchant: Value(trimmedMerchant),
          merchantNormalized: Value(merchantNormalized),
          category: Value(expenseCategory),
          notes: Value(tx.notes),
          createdAt: nowMs,
          updatedAt: nowMs,
        ),
      );

      await _db.claimsDao.updateProjectById(
        targetProjectId,
        ReimbursementProjectsCompanion(updatedAt: Value(nowMs)),
      );

      await _db.ledgerDao.updateTransactionById(
        tx.id,
        LedgerTransactionsCompanion(
          isReimbursable: const Value(true),
          linkedExpenseId: Value(expenseId),
          updatedAt: Value(nowMs),
        ),
      );

      final updatedLedgerRow = await _db.ledgerDao.getTransactionById(tx.id);
      final savedExpenseRow = await _db.claimsDao.getExpenseById(expenseId);

      return PromoteToClaimResult(
        updatedLedgerTransaction: mapLedgerTransactionRow(updatedLedgerRow!),
        expenseItem: _mapExpenseRow(
          savedExpenseRow!,
          projectBaseCurrency: projectRow.baseCurrency,
        ),
        wasAlreadyLinked: false,
      );
    });
  }

  @override
  Future<PromoteToClaimResult> promoteTransactionToClaim({
    required String transactionId,
    required String projectId,
    ExpenseCategory? categoryOverride,
    bool rejectIfAlreadyLinked = false,
    DateTime? nowUtc,
  }) => promoteExpenseToClaim(
    ledgerTransactionId: transactionId,
    targetProjectId: projectId,
    categoryOverride: categoryOverride,
    rejectIfAlreadyLinked: rejectIfAlreadyLinked,
    nowUtc: nowUtc,
  );

  @override
  Stream<List<LedgerTransaction>> watchLoggedHistoryForSubscription(
    String subscriptionId,
  ) {
    return _db.ledgerDao
        .watchBySubscriptionId(subscriptionId)
        .map(
          (rows) => List<LedgerTransaction>.unmodifiable(rows.map(mapLedgerTransactionRow)),
        );
  }

  @override
  Stream<SubscriptionLoggedHistory> watchLoggedHistorySummaryForSubscription(
    String subscriptionId, {
    required String baseCurrency,
  }) {
    final targetBase = CurrencyRegistry.of(baseCurrency).code;
    return _combineLatest2<
      List<LedgerTransactionRow>,
      Map<String, ExchangeRate>,
      SubscriptionLoggedHistory
    >(
      _db.ledgerDao.watchBySubscriptionId(subscriptionId),
      _exchangeRateRepository.watchRatesForBase(targetBase),
      (rows, rates) {
        final txs = List<LedgerTransaction>.unmodifiable(rows.map(mapLedgerTransactionRow));
        final convertedAmounts = <Money>[];
        for (final tx in txs) {
          if (tx.amount.currencyCode == targetBase) {
            convertedAmounts.add(tx.amount);
          } else if (tx.convertedAmount.currencyCode == targetBase) {
            convertedAmounts.add(tx.convertedAmount);
          } else {
            final rate =
                rates[tx.amount.currencyCode] ??
                DriftExchangeRateRepository.defaultReferenceRate(
                  tx.amount.currencyCode,
                  targetBase,
                );
            if (rate == null) {
              throw MissingExchangeRateException(
                fromCurrency: tx.amount.currencyCode,
                toCurrency: targetBase,
              );
            }
            convertedAmounts.add(tx.amount.convertTo(targetBase, rate));
          }
        }
        return SubscriptionLoggedHistory(
          subscriptionId: subscriptionId,
          baseCurrency: targetBase,
          transactions: txs,
          cumulativeTotal: Money.sum(convertedAmounts, currencyCode: targetBase),
        );
      },
    );
  }

  @override
  SubscriptionPrefillFromLedger buildSubscriptionPrefill(LedgerTransaction tx) {
    if (tx.type != LedgerTransactionType.expense) {
      throw const InvalidLedgerPromotionException(
        'Only expense ledger transactions can be promoted to a subscription.',
      );
    }

    final occurredDate = toUtcCalendarDate(tx.occurredAtUtc);
    final anchorDay = occurredDate.day;
    final nextBilling = _scheduler.calculateNextBillingDate(
      currentBillingDateUtc: occurredDate,
      cycle: BillingCycle.monthly,
      anchorDayOfMonth: anchorDay,
    );
    final name = tx.merchant.trim().isNotEmpty ? tx.merchant.trim() : tx.notes.trim();

    return SubscriptionPrefillFromLedger(
      sourceLedgerTransactionId: tx.id,
      sourceOccurredAtUtc: occurredDate,
      name: name,
      amount: tx.amount,
      category: mapLedgerCategoryToSubscriptionCategory(tx.category),
      providerChannel: mapPaymentAccountToBillingChannel(tx.account),
      anchorDayOfMonth: anchorDay,
      nextBillingAtUtc: nextBilling,
      notes: tx.notes,
    );
  }

  @override
  SubscriptionDraft buildSubscriptionDraftFromTransaction(LedgerTransaction tx) =>
      buildSubscriptionPrefill(tx).toSubscriptionDraft();

  @override
  Future<void> linkExistingTransactionToSubscription({
    required String ledgerTransactionId,
    required String subscriptionId,
    required DateTime cycleDateUtc,
    DateTime? nowUtc,
  }) async {
    final nowMs = (nowUtc ?? _clockUtc()).toUtc().millisecondsSinceEpoch;
    final cycleMs = toUtcCalendarDate(cycleDateUtc).millisecondsSinceEpoch;

    await _db.transaction(() async {
      final txRow = await _db.ledgerDao.getTransactionById(ledgerTransactionId);
      if (txRow == null) {
        throw EntityNotFoundException('LedgerTransaction', ledgerTransactionId);
      }
      if (txRow.type != LedgerTransactionType.expense) {
        throw const InvalidLedgerPromotionException(
          'Only expense ledger transactions can be linked to a subscription.',
        );
      }

      final subRow = await _db.subscriptionsDao.getSubscriptionById(subscriptionId);
      if (subRow == null) {
        throw EntityNotFoundException('Subscription', subscriptionId);
      }

      final existingCycle = await _db.ledgerDao.findBySubscriptionCycle(
        subscriptionId,
        cycleMs,
      );
      if (existingCycle != null) {
        return;
      }

      await _db.ledgerDao.updateTransactionById(
        ledgerTransactionId,
        LedgerTransactionsCompanion(
          linkedSubscriptionId: Value(subscriptionId),
          subscriptionCycleDateUtc: Value(cycleMs),
          updatedAt: Value(nowMs),
        ),
      );
    });
  }

  // ---------------------------------------------------------------------------
  // Private Helpers
  // ---------------------------------------------------------------------------

  Future<Subscription> _advanceSubscriptionInTx(
    Subscription sub, {
    required DateTime fromCycleDateUtc,
    required int updatedAtMs,
  }) async {
    final newNextBilling = _scheduler.calculateNextBillingDate(
      currentBillingDateUtc: fromCycleDateUtc,
      cycle: sub.billingCycle,
      anchorDayOfMonth: sub.anchorDayOfMonth,
      customCycleDays: sub.customCycleDays,
    );

    await _db.subscriptionsDao.updateSubscriptionById(
      sub.id,
      SubscriptionsCompanion(
        nextBillingAt: Value(newNextBilling.millisecondsSinceEpoch),
        isTrial: const Value(false),
        trialEndsAt: const Value(null),
        updatedAt: Value(updatedAtMs),
      ),
    );

    return sub.copyWith(
      nextBillingAtUtc: newNextBilling,
      isTrial: false,
      trialEndsAtUtc: null,
      updatedAtUtc: DateTime.fromMillisecondsSinceEpoch(updatedAtMs, isUtc: true),
    );
  }

  DateTime _effectiveCycleAnchorUtc(Subscription sub) {
    if (sub.isTrial && sub.trialEndsAtUtc != null) {
      return toUtcCalendarDate(sub.trialEndsAtUtc!);
    }
    return toUtcCalendarDate(sub.nextBillingAtUtc);
  }

  List<PendingSubscriptionCharge> _buildSortedPendingCharges({
    required List<({Subscription sub, DateTime cycleDateUtc})> candidates,
    required Set<(String, int)> loggedKeys,
    required DateTime todayUtc,
  }) {
    final charges = <PendingSubscriptionCharge>[];
    for (final candidate in candidates) {
      final cycleMs = candidate.cycleDateUtc.millisecondsSinceEpoch;
      if (loggedKeys.contains((candidate.sub.id, cycleMs))) {
        continue;
      }
      charges.add(
        PendingSubscriptionCharge(
          subscription: candidate.sub,
          cycleDateUtc: candidate.cycleDateUtc,
          daysOverdue: todayUtc.difference(candidate.cycleDateUtc).inDays,
          isTrialConversion: candidate.sub.isTrial,
          suggestedAccount: mapBillingChannelToPaymentAccount(
            candidate.sub.providerChannel,
          ),
        ),
      );
    }

    charges.sort((a, b) {
      final byDate = a.cycleDateUtc.compareTo(b.cycleDateUtc);
      if (byDate != 0) return byDate;
      final byName = a.subscription.name.compareTo(b.subscription.name);
      if (byName != 0) return byName;
      return a.subscription.id.compareTo(b.subscription.id);
    });

    return List<PendingSubscriptionCharge>.unmodifiable(charges);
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

  Subscription _mapSubscriptionRow(SubscriptionRow row) {
    return Subscription(
      id: row.id,
      name: row.name,
      templateKey: row.templateKey,
      providerChannel: row.providerChannel,
      category: row.category,
      amount: Money(
        amountMinor: row.amountMinor,
        currencyCode: row.currency,
      ),
      billingCycle: row.billingCycle,
      customCycleDays: row.customCycleDays,
      anchorDayOfMonth: row.anchorDayOfMonth,
      nextBillingAtUtc: DateTime.fromMillisecondsSinceEpoch(
        row.nextBillingAt,
        isUtc: true,
      ),
      isTrial: row.isTrial,
      trialEndsAtUtc: row.trialEndsAt == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(row.trialEndsAt!, isUtc: true),
      status: row.status,
      remindDays: List<int>.unmodifiable(row.remindDaysJson),
      reminderHour: row.reminderHour,
      reminderMinute: row.reminderMinute,
      cancelGuideNote: row.cancelGuideNote,
      notes: row.notes,
      createdAtUtc: DateTime.fromMillisecondsSinceEpoch(
        row.createdAt,
        isUtc: true,
      ),
      updatedAtUtc: DateTime.fromMillisecondsSinceEpoch(
        row.updatedAt,
        isUtc: true,
      ),
    );
  }

  ExpenseItem _mapExpenseRow(
    ExpenseItemRow row, {
    required String projectBaseCurrency,
  }) {
    return ExpenseItem(
      id: row.id,
      projectId: row.projectId,
      amount: Money(
        amountMinor: row.amountMinor,
        currencyCode: row.currency,
      ),
      exchangeRate: ExchangeRate(
        fromCurrency: row.currency,
        toCurrency: projectBaseCurrency,
        rateMicros: row.exchangeRateMicros,
      ),
      convertedAmount: Money(
        amountMinor: row.convertedAmountMinor,
        currencyCode: projectBaseCurrency,
      ),
      incurredAtUtc: DateTime.fromMillisecondsSinceEpoch(
        row.incurredAt,
        isUtc: true,
      ),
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
      createdAtUtc: DateTime.fromMillisecondsSinceEpoch(
        row.createdAt,
        isUtc: true,
      ),
      updatedAtUtc: DateTime.fromMillisecondsSinceEpoch(
        row.updatedAt,
        isUtc: true,
      ),
    );
  }
}

Stream<R> _combineLatest2<A, B, R>(
  Stream<A> streamA,
  Stream<B> streamB,
  R Function(A a, B b) combiner,
) {
  late StreamController<R> controller;
  StreamSubscription<A>? subA;
  StreamSubscription<B>? subB;

  var hasA = false;
  var hasB = false;
  late A latestA;
  late B latestB;
  var activeCount = 2;

  void emitIfReady() {
    if (hasA && hasB && !controller.isClosed) {
      try {
        controller.add(combiner(latestA, latestB));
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
    },
    onPause: () {
      subA?.pause();
      subB?.pause();
    },
    onResume: () {
      subA?.resume();
      subB?.resume();
    },
    onCancel: () async {
      await subA?.cancel();
      await subB?.cancel();
    },
  );

  return controller.stream;
}
