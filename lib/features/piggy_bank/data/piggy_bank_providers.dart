/// Riverpod 3.5.0 providers for Piggy Bank (`小钱兜` / 存钱罐).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/money/exchange_rate_repository.dart';
import '../../ledger/data/ledger_providers.dart'
    show ledgerBaseCurrencyProvider, ledgerClockProvider;
import '../domain/piggy_bank_models.dart';
import '../domain/piggy_bank_repository.dart';
import 'piggy_bank_repository_impl.dart';

/// Drift-backed offline-first [PiggyBankService] provider.
final piggyBankServiceProvider = Provider<PiggyBankService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final exchangeRateRepo = ref.watch(exchangeRateRepositoryProvider);
  final baseCurrency = ref.watch(ledgerBaseCurrencyProvider);
  final clockUtc = ref.watch(ledgerClockProvider);

  return PiggyBankRepositoryImpl(
    db: db,
    exchangeRateRepository: exchangeRateRepo,
    defaultBaseCurrency: baseCurrency,
    clockUtc: clockUtc,
  );
});

/// Convenience alias referencing the exact same [piggyBankServiceProvider].
final piggyBankRepositoryProvider = piggyBankServiceProvider;

/// Reactive overview of all active savings jars, integer balances, and
/// currency-grouped totals.
final piggyBankOverviewProvider = StreamProvider<PiggyBankOverview>((ref) {
  final service = ref.watch(piggyBankServiceProvider);
  return service.watchOverview();
});

/// Reactive entry timeline for a single savings jar (`jarId`), ordered
/// `occurredAt DESC, createdAt DESC`.
final jarEntriesStreamProvider =
    StreamProvider.family<List<SavingsJarEntry>, String>((ref, jarId) {
      final service = ref.watch(piggyBankServiceProvider);
      return service.watchEntriesForJar(jarId);
    });
