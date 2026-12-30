/// Drift/SQLite transactional implementation of [PiggyBankService].
///
/// Strictly zero floating-point monetary arithmetic: all balances, checks, and
/// FX conversions use exact integer [Money] and [BigInt].
library;

import 'dart:async';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/piggy_bank_dao.dart';
import '../../../core/domain/domain.dart';
import '../../../core/money/exchange_rate_repository.dart';
import '../../../core/money/money.dart';
import '../domain/piggy_bank_models.dart';
import '../domain/piggy_bank_repository.dart';

/// Maps a Drift [SavingsJarRow] into an immutable domain [SavingsJar].
SavingsJar mapSavingsJarRow(SavingsJarRow row) {
  return SavingsJar(
    id: row.id,
    name: row.name,
    iconKey: row.iconKey,
    colorKey: row.colorKey,
    targetAmountMinor: row.targetAmountMinor,
    currency: row.currency,
    archived: row.archived,
    sortOrder: row.sortOrder,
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

/// Maps a Drift [SavingsJarEntryRow] into an immutable domain [SavingsJarEntry].
SavingsJarEntry mapSavingsJarEntryRow(SavingsJarEntryRow row) {
  return SavingsJarEntry(
    id: row.id,
    jarId: row.jarId,
    kind: SavingsJarKind.fromDbValue(row.kind),
    amountMinor: row.amountMinor,
    currency: row.currency,
    occurredAtUtc: DateTime.fromMillisecondsSinceEpoch(
      row.occurredAt,
      isUtc: true,
    ),
    title: row.title,
    notes: row.notes,
    linkedLedgerTxId: row.linkedLedgerTxId,
    importBatchId: row.importBatchId,
    externalTxId: row.externalTxId,
    importFingerprint: row.importFingerprint,
    createdAtUtc: DateTime.fromMillisecondsSinceEpoch(
      row.createdAt,
      isUtc: true,
    ),
  );
}

/// Offline-first Drift implementation of [PiggyBankService].
final class PiggyBankRepositoryImpl implements PiggyBankService {
  PiggyBankRepositoryImpl({
    required this._db,
    required this._exchangeRateRepository,
    String defaultBaseCurrency = 'CNY',
    DateTime Function()? clockUtc,
    Uuid? uuid,
  }) : _defaultBaseCurrency = CurrencyRegistry.of(defaultBaseCurrency).code,
       _clockUtc = clockUtc ?? _defaultClockUtc,
       _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final ExchangeRateRepository _exchangeRateRepository;
  final String _defaultBaseCurrency;
  final DateTime Function() _clockUtc;
  final Uuid _uuid;

  static const int _maxNameLength = 80;
  static const int _maxTitleLength = 200;
  static const int _maxNotesLength = 500;

  static DateTime _defaultClockUtc() => DateTime.now().toUtc();

  @override
  Stream<PiggyBankOverview> watchOverview({bool includeArchived = false}) {
    return _combineLatest2(
      _db.piggyBankDao.watchJars(includeArchived: includeArchived),
      _db.piggyBankDao.watchAllEntries(),
      _buildOverview,
    );
  }

  @override
  Future<PiggyBankOverview> getOverview({bool includeArchived = false}) async {
    final jars = await _db.piggyBankDao.getJars(
      includeArchived: includeArchived,
    );
    final entries = await _db.piggyBankDao.getAllEntries();
    return _buildOverview(jars, entries);
  }

  @override
  Stream<List<SavingsJarEntry>> watchEntriesForJar(String jarId) {
    return _db.piggyBankDao
        .watchEntriesForJar(jarId)
        .map(
          (rows) =>
              List<SavingsJarEntry>.unmodifiable(rows.map(mapSavingsJarEntryRow)),
        );
  }

  @override
  Future<List<SavingsJarEntry>> getEntriesForJar(String jarId) async {
    final rows = await _db.piggyBankDao.getEntriesForJar(jarId);
    return List<SavingsJarEntry>.unmodifiable(rows.map(mapSavingsJarEntryRow));
  }

  @override
  Future<SavingsJar?> getJarById(String jarId) async {
    final row = await _db.piggyBankDao.getJarById(jarId);
    return row == null ? null : mapSavingsJarRow(row);
  }

  @override
  Future<SavingsJar> createJar({
    required String name,
    String iconKey = 'piggy',
    String colorKey = 'emerald',
    int? targetAmountMinor,
    String currency = 'CNY',
    int? sortOrder,
  }) async {
    final cleanedName = _validateJarName(name);
    final normalizedCurrency = CurrencyRegistry.of(currency).code;
    if (targetAmountMinor != null && targetAmountMinor < 0) {
      throw ArgumentError.value(
        targetAmountMinor,
        'targetAmountMinor',
        'Target amount minor units must be >= 0.',
      );
    }

    final nowMs = _clockUtc().toUtc().millisecondsSinceEpoch;
    final id = _uuid.v4().toLowerCase();
    final effectiveSortOrder =
        sortOrder ?? (await _db.piggyBankDao.getAllJars()).length;

    await _db.piggyBankDao.insertJar(
      SavingsJarsCompanion.insert(
        id: id,
        name: cleanedName,
        iconKey: Value(iconKey.trim().isEmpty ? 'piggy' : iconKey.trim()),
        colorKey: Value(colorKey.trim().isEmpty ? 'emerald' : colorKey.trim()),
        targetAmountMinor: Value(targetAmountMinor),
        currency: Value(normalizedCurrency),
        archived: const Value(false),
        sortOrder: Value(effectiveSortOrder),
        createdAt: nowMs,
        updatedAt: nowMs,
      ),
    );

    final row = await _db.piggyBankDao.getJarById(id);
    return mapSavingsJarRow(row!);
  }

  @override
  Future<SavingsJar> updateJar({
    required String jarId,
    String? name,
    String? iconKey,
    String? colorKey,
    int? targetAmountMinor,
    bool clearTargetAmount = false,
    bool? archived,
    int? sortOrder,
  }) async {
    final existing = await _db.piggyBankDao.getJarById(jarId);
    if (existing == null) {
      throw EntityNotFoundException('SavingsJar', jarId);
    }

    if (targetAmountMinor != null && targetAmountMinor < 0) {
      throw ArgumentError.value(
        targetAmountMinor,
        'targetAmountMinor',
        'Target amount minor units must be >= 0.',
      );
    }

    final nowMs = _clockUtc().toUtc().millisecondsSinceEpoch;
    await _db.piggyBankDao.updateJarById(
      jarId,
      SavingsJarsCompanion(
        name: name == null ? const Value.absent() : Value(_validateJarName(name)),
        iconKey: iconKey == null
            ? const Value.absent()
            : Value(iconKey.trim().isEmpty ? 'piggy' : iconKey.trim()),
        colorKey: colorKey == null
            ? const Value.absent()
            : Value(colorKey.trim().isEmpty ? 'emerald' : colorKey.trim()),
        targetAmountMinor: clearTargetAmount
            ? const Value(null)
            : (targetAmountMinor == null
                  ? const Value.absent()
                  : Value(targetAmountMinor)),
        archived: archived == null ? const Value.absent() : Value(archived),
        sortOrder: sortOrder == null ? const Value.absent() : Value(sortOrder),
        updatedAt: Value(nowMs),
      ),
    );

    final updated = await _db.piggyBankDao.getJarById(jarId);
    return mapSavingsJarRow(updated!);
  }

  @override
  Future<void> deleteJar(String jarId) async {
    final deleted = await _db.piggyBankDao.deleteJarById(jarId);
    if (deleted == 0) {
      throw EntityNotFoundException('SavingsJar', jarId);
    }
  }

  @override
  Future<SavingsJarEntry> depositToJar({
    required String jarId,
    required int amountMinor,
    required String currency,
    required DateTime occurredAtUtc,
    String title = '',
    String notes = '',
  }) async {
    _validatePositiveAmount(amountMinor);
    final normalizedCurrency = CurrencyRegistry.of(currency).code;
    final nowMs = _clockUtc().toUtc().millisecondsSinceEpoch;
    final occurredMidnightMs =
        toUtcCalendarDate(occurredAtUtc).millisecondsSinceEpoch;
    final entryId = _uuid.v4().toLowerCase();

    return _db.transaction(() async {
      final jar = await _db.piggyBankDao.getJarById(jarId);
      if (jar == null) {
        throw EntityNotFoundException('SavingsJar', jarId);
      }
      _assertCurrencyMatchesJar(jar, normalizedCurrency);

      await _db.piggyBankDao.insertEntry(
        SavingsJarEntriesCompanion.insert(
          id: entryId,
          jarId: jarId,
          kind: SavingsJarKind.deposit.dbValue,
          amountMinor: amountMinor,
          currency: normalizedCurrency,
          occurredAt: occurredMidnightMs,
          title: Value(_truncate(title.trim(), _maxTitleLength)),
          notes: Value(_truncate(notes.trim(), _maxNotesLength)),
          createdAt: nowMs,
        ),
      );

      final saved = await _db.piggyBankDao.getEntryById(entryId);
      return mapSavingsJarEntryRow(saved!);
    });
  }

  @override
  Future<SavingsJarEntry> withdrawFromJar({
    required String jarId,
    required int amountMinor,
    required String currency,
    required DateTime occurredAtUtc,
    String title = '',
    String notes = '',
  }) async {
    _validatePositiveAmount(amountMinor);
    final normalizedCurrency = CurrencyRegistry.of(currency).code;
    final nowMs = _clockUtc().toUtc().millisecondsSinceEpoch;
    final occurredMidnightMs =
        toUtcCalendarDate(occurredAtUtc).millisecondsSinceEpoch;
    final entryId = _uuid.v4().toLowerCase();

    return _db.transaction(() async {
      final jar = await _db.piggyBankDao.getJarById(jarId);
      if (jar == null) {
        throw EntityNotFoundException('SavingsJar', jarId);
      }
      _assertCurrencyMatchesJar(jar, normalizedCurrency);

      final totals = await _db.piggyBankDao.computeJarTotals(jarId);
      if (totals.balanceMinor < amountMinor) {
        throw InsufficientJarBalanceException(
          jarId: jarId,
          availableMinor: totals.balanceMinor,
          requestedMinor: amountMinor,
          currency: jar.currency,
        );
      }

      await _db.piggyBankDao.insertEntry(
        SavingsJarEntriesCompanion.insert(
          id: entryId,
          jarId: jarId,
          kind: SavingsJarKind.withdraw.dbValue,
          amountMinor: amountMinor,
          currency: normalizedCurrency,
          occurredAt: occurredMidnightMs,
          title: Value(_truncate(title.trim(), _maxTitleLength)),
          notes: Value(_truncate(notes.trim(), _maxNotesLength)),
          createdAt: nowMs,
        ),
      );

      final saved = await _db.piggyBankDao.getEntryById(entryId);
      return mapSavingsJarEntryRow(saved!);
    });
  }

  @override
  Future<({SavingsJarEntry entry, LedgerTransaction? ledgerTransaction})>
  spendFromJar({
    required String jarId,
    required int amountMinor,
    required String currency,
    required DateTime occurredAtUtc,
    required LedgerCategory category,
    required String merchant,
    String notes = '',
    bool alsoLogExpense = true,
    PaymentAccount account = PaymentAccount.alipay,
    String? baseCurrency,
  }) async {
    _validatePositiveAmount(amountMinor);
    if (!category.isExpense) {
      throw ArgumentError.value(
        category,
        'category',
        'spendFromJar requires an expense LedgerCategory.',
      );
    }

    final normalizedCurrency = CurrencyRegistry.of(currency).code;
    final targetBaseCurrency = CurrencyRegistry.of(
      baseCurrency ?? _defaultBaseCurrency,
    ).code;
    final money = Money(
      amountMinor: amountMinor,
      currencyCode: normalizedCurrency,
    );

    ExchangeRate? rate;
    Money? converted;
    if (alsoLogExpense) {
      rate = await _resolveExchangeRate(
        fromCurrency: normalizedCurrency,
        toCurrency: targetBaseCurrency,
      );
      converted = money.convertTo(targetBaseCurrency, rate);
    }

    final nowMs = _clockUtc().toUtc().millisecondsSinceEpoch;
    final occurredMidnightMs =
        toUtcCalendarDate(occurredAtUtc).millisecondsSinceEpoch;
    final entryId = _uuid.v4().toLowerCase();
    final txId = alsoLogExpense ? _uuid.v4().toLowerCase() : null;
    final cleanMerchant = _truncate(merchant.trim(), _maxTitleLength);
    final cleanNotes = _truncate(notes.trim(), _maxNotesLength);

    return _db.transaction(() async {
      final jar = await _db.piggyBankDao.getJarById(jarId);
      if (jar == null) {
        throw EntityNotFoundException('SavingsJar', jarId);
      }
      _assertCurrencyMatchesJar(jar, normalizedCurrency);

      final totals = await _db.piggyBankDao.computeJarTotals(jarId);
      if (totals.balanceMinor < amountMinor) {
        throw InsufficientJarBalanceException(
          jarId: jarId,
          availableMinor: totals.balanceMinor,
          requestedMinor: amountMinor,
          currency: jar.currency,
        );
      }

      LedgerTransaction? createdTx;
      if (alsoLogExpense && txId != null && rate != null && converted != null) {
        await _db.ledgerDao.insertTransaction(
          LedgerTransactionsCompanion.insert(
            id: txId,
            type: LedgerTransactionType.expense,
            category: category,
            amountMinor: amountMinor,
            currency: normalizedCurrency,
            baseCurrency: targetBaseCurrency,
            exchangeRateMicros: Value(rate.rateMicros),
            convertedAmountMinor: converted.amountMinor,
            account: Value(account),
            occurredAt: occurredMidnightMs,
            merchant: Value(cleanMerchant),
            notes: Value(cleanNotes),
            importSource: const Value(LedgerImportSource.manual),
            createdAt: nowMs,
            updatedAt: nowMs,
          ),
        );
        final txRow = await _db.ledgerDao.getTransactionById(txId);
        if (txRow != null) {
          createdTx = _mapLedgerRow(txRow);
        }
      }

      await _db.piggyBankDao.insertEntry(
        SavingsJarEntriesCompanion.insert(
          id: entryId,
          jarId: jarId,
          kind: SavingsJarKind.spend.dbValue,
          amountMinor: amountMinor,
          currency: normalizedCurrency,
          occurredAt: occurredMidnightMs,
          title: Value(cleanMerchant),
          notes: Value(cleanNotes),
          linkedLedgerTxId: Value(txId),
          createdAt: nowMs,
        ),
      );

      final savedEntry = await _db.piggyBankDao.getEntryById(entryId);
      return (
        entry: mapSavingsJarEntryRow(savedEntry!),
        ledgerTransaction: createdTx,
      );
    });
  }

  @override
  Future<void> deleteEntry(String entryId) async {
    final deleted = await _db.piggyBankDao.deleteEntryById(entryId);
    if (deleted == 0) {
      throw EntityNotFoundException('SavingsJarEntry', entryId);
    }
  }

  // ---------------------------------------------------------------------------
  // Private Helpers
  // ---------------------------------------------------------------------------

  static PiggyBankOverview _buildOverview(
    List<SavingsJarRow> jarRows,
    List<SavingsJarEntryRow> entryRows,
  ) {
    final entriesByJar = <String, List<SavingsJarEntryRow>>{};
    for (final entry in entryRows) {
      entriesByJar.putIfAbsent(entry.jarId, () => <SavingsJarEntryRow>[]).add(
        entry,
      );
    }

    final summaries = <SavingsJarSummary>[];
    for (final jarRow in jarRows) {
      final jar = mapSavingsJarRow(jarRow);
      final totals = PiggyBankDao.accumulateEntriesTotals(
        entriesByJar[jar.id] ?? const <SavingsJarEntryRow>[],
      );
      summaries.add(
        SavingsJarSummary.compute(
          jar: jar,
          balanceMinor: totals.balanceMinor,
          totalDepositedMinor: totals.totalDepositedMinor,
          totalOutflowMinor: totals.totalOutflowMinor,
          entryCount: totals.entryCount,
        ),
      );
    }

    return PiggyBankOverview.fromSummaries(summaries);
  }

  Future<ExchangeRate> _resolveExchangeRate({
    required String fromCurrency,
    required String toCurrency,
  }) async {
    if (fromCurrency == toCurrency) {
      return ExchangeRate.identity(fromCurrency);
    }
    final rate = await _exchangeRateRepository.getRate(
      fromCurrency,
      toCurrency,
    );
    if (rate != null) {
      return rate;
    }
    final fallback = DriftExchangeRateRepository.defaultReferenceRate(
      fromCurrency,
      toCurrency,
    );
    if (fallback != null) {
      return fallback;
    }
    throw MissingExchangeRateException(
      fromCurrency: fromCurrency,
      toCurrency: toCurrency,
    );
  }

  static void _validatePositiveAmount(int amountMinor) {
    if (amountMinor <= 0) {
      throw ArgumentError.value(
        amountMinor,
        'amountMinor',
        'Amount minor units must be strictly positive.',
      );
    }
    if (amountMinor > Money.maxSafeMinor) {
      throw const MoneyOverflowException();
    }
  }

  static String _validateJarName(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(raw, 'name', 'Jar name must not be empty.');
    }
    return _truncate(trimmed, _maxNameLength);
  }

  static void _assertCurrencyMatchesJar(SavingsJarRow jar, String currency) {
    if (jar.currency != currency) {
      throw CurrencyMismatchException(
        expectedCurrency: jar.currency,
        actualCurrency: currency,
      );
    }
  }

  static LedgerTransaction _mapLedgerRow(LedgerTransactionRow row) {
    return LedgerTransaction(
      id: row.id,
      type: row.type,
      category: row.category,
      amount: Money(amountMinor: row.amountMinor, currencyCode: row.currency),
      exchangeRate: ExchangeRate(
        fromCurrency: row.currency,
        toCurrency: row.baseCurrency,
        rateMicros: row.exchangeRateMicros,
      ),
      convertedAmount: Money(
        amountMinor: row.convertedAmountMinor,
        currencyCode: row.baseCurrency,
      ),
      account: row.account,
      occurredAtUtc: DateTime.fromMillisecondsSinceEpoch(
        row.occurredAt,
        isUtc: true,
      ),
      merchant: row.merchant,
      notes: row.notes,
      isReimbursable: row.isReimbursable,
      linkedExpenseId: row.linkedExpenseId,
      linkedSubscriptionId: row.linkedSubscriptionId,
      subscriptionCycleDateUtc: row.subscriptionCycleDateUtc == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              row.subscriptionCycleDateUtc!,
              isUtc: true,
            ),
      importSource: row.importSource,
      externalTxId: row.externalTxId,
      importBatchId: row.importBatchId,
      importFingerprint: row.importFingerprint,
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

  static String _truncate(String input, int maxCodeUnits) {
    if (input.length <= maxCodeUnits) {
      return input;
    }
    final buffer = StringBuffer();
    var codeUnits = 0;
    for (final rune in input.runes) {
      final char = String.fromCharCode(rune);
      if (codeUnits + char.length > maxCodeUnits) {
        break;
      }
      buffer.write(char);
      codeUnits += char.length;
    }
    return buffer.toString();
  }
}

/// Pure-Dart combineLatest2 stream helper so [PiggyBankRepositoryImpl] emits
/// immediately whenever either `savings_jars` or `savings_jar_entries` changes.
Stream<R> _combineLatest2<A, B, R>(
  Stream<A> streamA,
  Stream<B> streamB,
  R Function(A a, B b) combiner,
) {
  late StreamController<R> controller;
  StreamSubscription<A>? subA;
  StreamSubscription<B>? subB;
  A? latestA;
  B? latestB;
  var hasA = false;
  var hasB = false;

  void emitIfReady() {
    if (hasA && hasB && !controller.isClosed) {
      controller.add(combiner(latestA as A, latestB as B));
    }
  }

  var doneA = false;
  var doneB = false;

  void maybeClose() {
    if (doneA && doneB && !controller.isClosed) {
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
        onDone: () {
          doneA = true;
          maybeClose();
        },
      );
      subB = streamB.listen(
        (value) {
          latestB = value;
          hasB = true;
          emitIfReady();
        },
        onError: controller.addError,
        onDone: () {
          doneB = true;
          maybeClose();
        },
      );
    },
    onCancel: () async {
      await subA?.cancel();
      await subB?.cancel();
    },
  );

  return controller.stream;
}
