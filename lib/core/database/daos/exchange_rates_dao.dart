import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/exchange_rates_table.dart';

part 'exchange_rates_dao.g.dart';

@DriftAccessor(tables: [ExchangeRates])
class ExchangeRatesDao extends DatabaseAccessor<AppDatabase> with _$ExchangeRatesDaoMixin {
  ExchangeRatesDao(super.db);

  Future<ExchangeRateRow?> getRate(String fromCurrency, String toCurrency) {
    return (select(exchangeRates)..where(
          (t) => t.fromCurrency.equals(fromCurrency) & t.toCurrency.equals(toCurrency),
        ))
        .getSingleOrNull();
  }

  Future<void> upsertRate(ExchangeRatesCompanion entry) =>
      into(exchangeRates).insertOnConflictUpdate(entry);

  Future<int> deleteRate(String fromCurrency, String toCurrency) {
    return (delete(exchangeRates)..where(
          (t) => t.fromCurrency.equals(fromCurrency) & t.toCurrency.equals(toCurrency),
        ))
        .go();
  }

  Stream<List<ExchangeRateRow>> watchAllRates() => select(exchangeRates).watch();

  Future<List<ExchangeRateRow>> getAllRates() => select(exchangeRates).get();
}
