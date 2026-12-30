import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/domain/enums.dart';
import '../../core/money/exchange_rate_repository.dart';
import '../../core/money/money.dart';
import '../ledger/data/ledger_providers.dart';
import 'drift_settlement_repository.dart';
import 'settlement_models.dart';
import 'settlement_repository.dart';

/// Injectable UTC clock for deterministic settlement operations and tests.
final settlementClockProvider = Provider<DateTime Function()>(
  (ref) => () => DateTime.now().toUtc(),
);

/// Drift-backed [SettlementRepository] provider.
final settlementRepositoryProvider = Provider<SettlementRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final clockUtc = ref.watch(settlementClockProvider);
  return DriftSettlementRepository(
    db: db,
    clockUtc: clockUtc,
  );
});

/// Reactive stream of all settlement records ordered `occurredAt DESC, createdAt DESC`.
final settlementsStreamProvider = StreamProvider<List<SettlementRecord>>((ref) {
  final repo = ref.watch(settlementRepositoryProvider);
  return repo.watchAll();
});

/// Reactive stream of filtered settlement records by optional [status] and [kind].
final filteredSettlementsStreamProvider =
    StreamProvider.family<
      List<SettlementRecord>,
      ({SettlementStatus? status, SettlementKind? kind})
    >((ref, filter) {
      final repo = ref.watch(settlementRepositoryProvider);
      return repo.watchFiltered(status: filter.status, kind: filter.kind);
    });

/// Reactive stream of partial/full repayment entries for a settlement record.
final settlementPaymentsStreamProvider =
    StreamProvider.family<List<SettlementPayment>, String>((ref, settlementId) {
      final repo = ref.watch(settlementRepositoryProvider);
      return repo.watchPayments(settlementId);
    });

/// Reactive integer totals summary across all settlement records in base currency.
final settlementTotalsProvider = Provider<AsyncValue<SettlementTotals>>((ref) {
  final baseCurrency = CurrencyRegistry.of(
    ref.watch(ledgerBaseCurrencyProvider),
  ).code;
  final recordsAsync = ref.watch(settlementsStreamProvider);
  final ratesAsync = ref.watch(ledgerExchangeRatesProvider(baseCurrency));

  if (recordsAsync.hasError) {
    return AsyncValue.error(
      recordsAsync.error!,
      recordsAsync.stackTrace ?? StackTrace.current,
    );
  }
  final records = recordsAsync.value;
  if (records == null) {
    return const AsyncValue.loading();
  }
  final rates = ratesAsync.value ?? const <String, ExchangeRate>{};

  return AsyncValue.data(
    SettlementTotals.compute(
      records,
      currencyCode: baseCurrency,
      rateLookup: (from, to) {
        if (from == to) {
          return ExchangeRate.identity(from);
        }
        return rates[from] ??
            DriftExchangeRateRepository.defaultReferenceRate(from, to);
      },
    ),
  );
});
