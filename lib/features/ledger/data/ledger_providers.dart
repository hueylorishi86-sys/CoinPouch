import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/domain/domain.dart';
import '../../../core/money/exchange_rate_repository.dart';
import '../../../core/money/money.dart';
import '../../../core/security/app_lock_service.dart'
    show FlutterSecureKeyValueStore, SecureKeyValueStore;
import '../../subscriptions/data/subscription_providers.dart';
import '../domain/arithmetic_input_evaluator.dart';
import '../domain/ledger_analytics_service.dart';
import '../domain/ledger_repository.dart';
import '../domain/ledger_subscription_bridge.dart';
import 'drift_ledger_repository.dart';
import 'ledger_subscription_bridge_impl.dart';

/// Injectable local-or-UTC clock for deterministic ledger streams, analytics, and tests.
///
/// Defaults to local [DateTime.now] so calendar-date calculations in UTC+ timezones
/// do not shift back to yesterday between 00:00 and 07:59 local time. Write
/// timestamps passed into repositories are converted via `.toUtc()` for standard
/// UTC epoch storage.
final ledgerClockProvider = Provider<DateTime Function()>(
  (ref) => () => DateTime.now(),
);

/// Active base display currency for Ledger summaries and subscription syncing.
final ledgerBaseCurrencyProvider = Provider<String>((ref) => 'CNY');

/// Reactive exchange rates map converting supported currencies into [baseCurrency].
final ledgerExchangeRatesProvider =
    StreamProvider.family<Map<String, ExchangeRate>, String>((ref, baseCurrency) {
      final repo = ref.watch(exchangeRateRepositoryProvider);
      return repo.watchRatesForBase(baseCurrency);
    });

/// Pure-integer calculator keypad evaluator provider.
final arithmeticInputEvaluatorProvider = Provider<ArithmeticInputEvaluator>(
  (ref) => const ArithmeticInputEvaluator(),
);

/// Drift-backed [LedgerRepository] provider.
final ledgerRepositoryProvider = Provider<LedgerRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final exchangeRateRepo = ref.watch(exchangeRateRepositoryProvider);
  final baseCurrency = ref.watch(ledgerBaseCurrencyProvider);
  final clockUtc = ref.watch(ledgerClockProvider);
  return DriftLedgerRepository(
    db: db,
    exchangeRateRepository: exchangeRateRepo,
    defaultBaseCurrency: baseCurrency,
    clockUtc: () => clockUtc().toUtc(),
  );
});

/// Pure-Dart integer [LedgerAnalyticsService] provider.
final ledgerAnalyticsServiceProvider = Provider<LedgerAnalyticsService>((ref) {
  final scheduler = ref.watch(renewalSchedulerProvider);
  return LedgerAnalyticsService(scheduler: scheduler);
});

/// Transactional [LedgerSubscriptionBridgeService] provider (`LEDGER_AND_UI_V2_SPEC.md` §3.5).
final ledgerSubscriptionBridgeProvider = Provider<LedgerSubscriptionBridgeService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final exchangeRateRepo = ref.watch(exchangeRateRepositoryProvider);
  final scheduler = ref.watch(renewalSchedulerProvider);
  final clockUtc = ref.watch(ledgerClockProvider);
  return LedgerSubscriptionBridgeServiceImpl(
    db: db,
    exchangeRateRepository: exchangeRateRepo,
    scheduler: scheduler,
    clockUtc: () => clockUtc().toUtc(),
  );
});

/// Convenience alias referencing the exact same [ledgerSubscriptionBridgeProvider] instance.
final ledgerBridgeProvider = ledgerSubscriptionBridgeProvider;

/// Tracks the active calendar month (`year`, `month`) displayed on the Ledger tab.
class LedgerSelectedMonthNotifier extends Notifier<({int year, int month})> {
  @override
  ({int year, int month}) build() {
    final now = ref.watch(ledgerClockProvider)();
    return (year: now.year, month: now.month);
  }

  void setMonth(int year, int month) {
    RangeError.checkValueInInterval(month, 1, 12, 'month');
    state = (year: year, month: month);
  }

  void previousMonth() {
    final prev = DateTime.utc(state.year, state.month - 1, 1);
    state = (year: prev.year, month: prev.month);
  }

  void nextMonth() {
    final next = DateTime.utc(state.year, state.month + 1, 1);
    state = (year: next.year, month: next.month);
  }
}

final ledgerSelectedMonthProvider =
    NotifierProvider<LedgerSelectedMonthNotifier, ({int year, int month})>(
      LedgerSelectedMonthNotifier.new,
    );

/// Optional persistence store backing [lastUsedPaymentAccountProvider].
/// Defaults to [FlutterSecureKeyValueStore]; platform/test exceptions are caught
/// gracefully so unit and widget tests never hang or throw.
final paymentAccountStorageProvider = Provider<SecureKeyValueStore?>(
  (ref) => const FlutterSecureKeyValueStore(),
);

/// Remembers the last used [PaymentAccount] across app restarts (with safe
/// in-memory fallback when platform secure storage is unavailable in tests).
/// Defaults to [PaymentAccount.wechat] only if never chosen before.
class LastUsedPaymentAccountNotifier extends Notifier<PaymentAccount> {
  static const String storageKey = 'coinpouch_last_payment_account_v1';

  bool _hasExplicitSelection = false;

  @override
  PaymentAccount build() {
    _hasExplicitSelection = false;
    final store = ref.watch(paymentAccountStorageProvider);
    if (store != null) {
      unawaited(_hydrateFromStorage(store));
    }
    return PaymentAccount.wechat;
  }

  Future<void> _hydrateFromStorage(SecureKeyValueStore store) async {
    try {
      final raw = await store.read(storageKey);
      if (!ref.mounted || _hasExplicitSelection || raw == null || raw.isEmpty) {
        return;
      }
      state = PaymentAccount.fromDbValue(raw);
    } catch (_) {
      // Gracefully ignore MissingPluginException / PlatformException / corrupt value.
    }
  }

  void setAccount(PaymentAccount account) {
    _hasExplicitSelection = true;
    state = account;
    final store = ref.read(paymentAccountStorageProvider);
    if (store != null) {
      unawaited(_persistToStorage(store, account));
    }
  }

  Future<void> _persistToStorage(
    SecureKeyValueStore store,
    PaymentAccount account,
  ) async {
    try {
      await store.write(storageKey, account.dbValue);
    } catch (_) {
      // In-memory state already updated; swallow platform channel failures cleanly.
    }
  }
}

final lastUsedPaymentAccountProvider =
    NotifierProvider<LastUsedPaymentAccountNotifier, PaymentAccount>(
      LastUsedPaymentAccountNotifier.new,
    );

/// Reactive stream of user-defined custom sub-categories for a given [LedgerCategory].
final customSubCategoriesStreamProvider =
    StreamProvider.family<List<CustomSubCategory>, LedgerCategory>((ref, category) {
      final repo = ref.watch(ledgerRepositoryProvider);
      return repo.watchCustomSubCategories(category: category);
    });

/// Reactive stream of all user-defined custom sub-categories across all categories.
final allCustomSubCategoriesStreamProvider =
    StreamProvider<List<CustomSubCategory>>((ref) {
      final repo = ref.watch(ledgerRepositoryProvider);
      return repo.watchCustomSubCategories();
    });

/// Convenience helper adding a custom sub-category via [LedgerRepository].
Future<CustomSubCategory> addCustomSubCategory(
  LedgerRepository repository, {
  required LedgerCategory category,
  required String name,
  int sortOrder = 0,
  String? id,
  DateTime? nowUtc,
}) {
  return repository.addCustomSubCategory(
    category: category,
    name: name,
    sortOrder: sortOrder,
    id: id,
    nowUtc: nowUtc,
  );
}

/// Convenience helper deleting a custom sub-category by [id] via [LedgerRepository].
Future<void> deleteCustomSubCategory(
  LedgerRepository repository,
  String id,
) {
  return repository.deleteCustomSubCategory(id);
}

/// Reactive stream of all ledger transactions ordered `occurredAt DESC, createdAt DESC`.
final allLedgerTransactionsStreamProvider = StreamProvider<List<LedgerTransaction>>((ref) {
  final repo = ref.watch(ledgerRepositoryProvider);
  return repo.watchTransactions();
});

/// Reactive stream of ledger transactions for a calendar month `({int year, int month})`.
final ledgerMonthTransactionsProvider =
    StreamProvider.family<List<LedgerTransaction>, ({int year, int month})>((ref, key) {
      final repo = ref.watch(ledgerRepositoryProvider);
      return repo.watchTransactionsForMonth(key.year, key.month);
    });

/// Convenience alias referencing the exact same [ledgerMonthTransactionsProvider] instance.
final monthTransactionsStreamProvider = ledgerMonthTransactionsProvider;

/// Reactive stream of monthly budgets for a `'YYYY-MM'` month key.
final ledgerMonthBudgetsProvider = StreamProvider.family<List<MonthlyBudget>, String>((
  ref,
  yearMonth,
) {
  final repo = ref.watch(ledgerRepositoryProvider);
  return repo.watchBudgetsForMonth(yearMonth);
});

/// Convenience alias referencing the exact same [ledgerMonthBudgetsProvider] instance.
final monthBudgetsStreamProvider = ledgerMonthBudgetsProvider;

/// Reactive integer monthly summary + Daily Safe-Spend budget health for `({int year, int month})`.
final ledgerMonthSummaryProvider =
    Provider.family<AsyncValue<MonthlyLedgerSummary>, ({int year, int month})>((ref, key) {
      final displayCurrency = CurrencyRegistry.of(ref.watch(ledgerBaseCurrencyProvider)).code;
      final todayUtc = toUtcCalendarDate(ref.watch(ledgerClockProvider)());
      final yearMonth = MonthlyBudget.formatYearMonth(key.year, key.month);

      final txsAsync = ref.watch(ledgerMonthTransactionsProvider(key));
      final budgetsAsync = ref.watch(ledgerMonthBudgetsProvider(yearMonth));
      final ratesAsync = ref.watch(ledgerExchangeRatesProvider(displayCurrency));
      final analytics = ref.watch(ledgerAnalyticsServiceProvider);

      // During days 1..6 of the current month, non-blockingly read the previous
      // month's transactions so the 7-day rolling trend seamlessly spans the
      // month boundary without showing artificial zero bars.
      final needsPrevMonth =
          key.year == todayUtc.year && key.month == todayUtc.month && todayUtc.day <= 6;
      final prevTxs = needsPrevMonth
          ? (() {
              final prevMonthDate = DateTime.utc(key.year, key.month - 1, 1);
              return ref
                      .watch(
                        ledgerMonthTransactionsProvider((
                          year: prevMonthDate.year,
                          month: prevMonthDate.month,
                        )),
                      )
                      .value ??
                  const <LedgerTransaction>[];
            })()
          : const <LedgerTransaction>[];

      if (txsAsync.hasError) {
        return AsyncValue.error(txsAsync.error!, txsAsync.stackTrace ?? StackTrace.current);
      }
      if (budgetsAsync.hasError) {
        return AsyncValue.error(budgetsAsync.error!, budgetsAsync.stackTrace ?? StackTrace.current);
      }
      if (ratesAsync.hasError) {
        return AsyncValue.error(ratesAsync.error!, ratesAsync.stackTrace ?? StackTrace.current);
      }

      final txs = txsAsync.value;
      final budgets = budgetsAsync.value;
      final rates = ratesAsync.value;
      if (txs == null || budgets == null || rates == null) {
        return const AsyncValue.loading();
      }

      final List<LedgerTransaction> analyticsTxs;
      if (prevTxs.isEmpty) {
        analyticsTxs = txs;
      } else {
        final seenIds = <String>{for (final tx in txs) tx.id};
        analyticsTxs = <LedgerTransaction>[
          for (final tx in prevTxs)
            if (seenIds.add(tx.id)) tx,
          ...txs,
        ];
      }

      MonthlyBudget? totalBudget;
      for (final b in budgets) {
        if (b.isTotalBudget) {
          totalBudget = b;
          break;
        }
      }

      ExchangeRate? rateLookup(String fromCurrency, String toCurrency) {
        final fromCode = CurrencyRegistry.of(fromCurrency).code;
        final toCode = CurrencyRegistry.of(toCurrency).code;
        if (fromCode == toCode) {
          return ExchangeRate.identity(fromCode);
        }
        if (toCode == displayCurrency) {
          return rates[fromCode] ??
              DriftExchangeRateRepository.defaultReferenceRate(fromCode, toCode);
        }
        return DriftExchangeRateRepository.defaultReferenceRate(fromCode, toCode);
      }

      return AsyncValue.data(
        analytics.summarizeMonth(
          year: key.year,
          month: key.month,
          transactions: analyticsTxs,
          displayCurrency: displayCurrency,
          rateLookup: rateLookup,
          todayUtc: todayUtc,
          totalMonthlyBudget: totalBudget,
        ),
      );
    });

/// Reactive list of due/overdue subscriptions not yet logged to the ledger
/// (shared between Dashboard sync banner and Ledger sync banner).
final pendingDueSubscriptionsProvider = StreamProvider<List<PendingSubscriptionCharge>>((ref) {
  final bridge = ref.watch(ledgerSubscriptionBridgeProvider);
  final todayUtc = toUtcCalendarDate(ref.watch(ledgerClockProvider)());
  return bridge.watchPendingDueSubscriptionsForSync(todayUtc: todayUtc);
});

/// Reactive billing history list for a single subscription (`LEDGER_AND_UI_V2_SPEC.md` §3.5).
final subscriptionBillingHistoryProvider =
    StreamProvider.family<List<LedgerTransaction>, String>((ref, subscriptionId) {
      final bridge = ref.watch(ledgerSubscriptionBridgeProvider);
      return bridge.watchLoggedHistoryForSubscription(subscriptionId);
    });

/// Reactive billing history + cumulative integer spend total in [ledgerBaseCurrencyProvider]
/// for `SubscriptionDetailScreen`.
final subscriptionLoggedHistoryProvider =
    StreamProvider.family<SubscriptionLoggedHistory, String>((ref, subscriptionId) {
      final bridge = ref.watch(ledgerSubscriptionBridgeProvider);
      final baseCurrency = ref.watch(ledgerBaseCurrencyProvider);
      return bridge.watchLoggedHistorySummaryForSubscription(
        subscriptionId,
        baseCurrency: baseCurrency,
      );
    });
