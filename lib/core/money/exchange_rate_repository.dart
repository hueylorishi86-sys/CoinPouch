import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import 'currency.dart';
import 'exchange_rate.dart';

/// Offline-first repository for fixed-point currency exchange rates.
///
/// User-configured overrides persisted in `exchange_rates` take precedence over
/// built-in static reference rates (anchored strictly via integer micros).
abstract interface class ExchangeRateRepository {
  Future<ExchangeRate?> getRate(String fromCurrency, String toCurrency);

  Future<void> upsertUserRate(ExchangeRate rate, {DateTime? nowUtc});

  Future<void> resetUserRate(String fromCurrency, String toCurrency);

  /// Reactively watches a deterministic `fromCurrency -> ExchangeRate` map
  /// converting every supported currency into [baseCurrency].
  Stream<Map<String, ExchangeRate>> watchRatesForBase(String baseCurrency);
}

/// Drift-backed implementation of [ExchangeRateRepository].
final class DriftExchangeRateRepository implements ExchangeRateRepository {
  DriftExchangeRateRepository(this._db);

  final AppDatabase _db;

  /// Offline static reference rates: units of currency per 1 USD, scaled by 10^6.
  /// Strictly integer micros — ZERO floating-point literals.
  static const Map<String, int> defaultPerUsdMicros = {
    'USD': 1000000,
    'CNY': 7250000,
    'EUR': 920000,
    'GBP': 790000,
    'JPY': 150000000,
    'KRW': 1380000000,
    'HKD': 7800000,
    'TWD': 32000000,
    'SGD': 1340000,
    'AUD': 1530000,
    'CAD': 1380000,
    'CHF': 880000,
    'MYR': 4450000,
    'THB': 34500000,
    'VND': 25400000000,
    'KWD': 307000,
  };

  /// Computes an exact offline static reference rate via USD pivot using BigInt.
  static ExchangeRate? defaultReferenceRate(
    String fromCurrency,
    String toCurrency,
  ) {
    final fromInfo = CurrencyRegistry.tryOf(fromCurrency);
    final toInfo = CurrencyRegistry.tryOf(toCurrency);
    if (fromInfo == null || toInfo == null) {
      return null;
    }
    if (fromInfo.code == toInfo.code) {
      return ExchangeRate.identity(fromInfo.code);
    }

    final fromPerUsd = defaultPerUsdMicros[fromInfo.code];
    final toPerUsd = defaultPerUsdMicros[toInfo.code];
    if (fromPerUsd == null || toPerUsd == null) {
      return null;
    }

    final numerator = BigInt.from(toPerUsd) * BigInt.from(ExchangeRate.scale);
    final denominator = BigInt.from(fromPerUsd);
    final quotient = numerator ~/ denominator;
    final remainder = numerator % denominator;
    var rateBig = remainder * BigInt.two >= denominator ? quotient + BigInt.one : quotient;
    if (rateBig <= BigInt.zero) {
      rateBig = BigInt.one;
    }
    return ExchangeRate(
      fromCurrency: fromInfo.code,
      toCurrency: toInfo.code,
      rateMicros: rateBig.toInt(),
    );
  }

  @override
  Future<ExchangeRate?> getRate(String fromCurrency, String toCurrency) async {
    final from = CurrencyRegistry.of(fromCurrency).code;
    final to = CurrencyRegistry.of(toCurrency).code;
    if (from == to) {
      return ExchangeRate.identity(from);
    }

    final directRow = await _db.exchangeRatesDao.getRate(from, to);
    if (directRow != null) {
      return ExchangeRate(
        fromCurrency: directRow.fromCurrency,
        toCurrency: directRow.toCurrency,
        rateMicros: directRow.rateMicros,
      );
    }

    final inverseRow = await _db.exchangeRatesDao.getRate(to, from);
    if (inverseRow != null) {
      return ExchangeRate(
        fromCurrency: inverseRow.fromCurrency,
        toCurrency: inverseRow.toCurrency,
        rateMicros: inverseRow.rateMicros,
      ).inverse();
    }

    return defaultReferenceRate(from, to);
  }

  @override
  Future<void> upsertUserRate(ExchangeRate rate, {DateTime? nowUtc}) async {
    final timestampMs = (nowUtc ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    await _db.exchangeRatesDao.upsertRate(
      ExchangeRatesCompanion(
        fromCurrency: Value(rate.fromCurrency),
        toCurrency: Value(rate.toCurrency),
        rateMicros: Value(rate.rateMicros),
        isUserOverride: const Value(true),
        updatedAt: Value(timestampMs),
      ),
    );
  }

  @override
  Future<void> resetUserRate(String fromCurrency, String toCurrency) async {
    final from = CurrencyRegistry.of(fromCurrency).code;
    final to = CurrencyRegistry.of(toCurrency).code;
    await _db.exchangeRatesDao.deleteRate(from, to);
  }

  @override
  Stream<Map<String, ExchangeRate>> watchRatesForBase(String baseCurrency) {
    final base = CurrencyRegistry.of(baseCurrency).code;
    return _db.exchangeRatesDao.watchAllRates().map((rows) {
      final directByFrom = <String, ExchangeRate>{};
      final reverseByTo = <String, ExchangeRate>{};

      for (final row in rows) {
        if (row.toCurrency == base) {
          directByFrom[row.fromCurrency] = ExchangeRate(
            fromCurrency: row.fromCurrency,
            toCurrency: row.toCurrency,
            rateMicros: row.rateMicros,
          );
        } else if (row.fromCurrency == base) {
          reverseByTo[row.toCurrency] = ExchangeRate(
            fromCurrency: row.fromCurrency,
            toCurrency: row.toCurrency,
            rateMicros: row.rateMicros,
          );
        }
      }

      final result = <String, ExchangeRate>{};
      final codes = CurrencyRegistry.all.keys.toList()..sort();
      for (final code in codes) {
        if (code == base) {
          result[code] = ExchangeRate.identity(base);
          continue;
        }
        final direct = directByFrom[code];
        if (direct != null) {
          result[code] = direct;
          continue;
        }
        final reverse = reverseByTo[code];
        if (reverse != null) {
          result[code] = reverse.inverse();
          continue;
        }
        final fallback = defaultReferenceRate(code, base);
        if (fallback != null) {
          result[code] = fallback;
        }
      }
      return Map<String, ExchangeRate>.unmodifiable(result);
    });
  }
}

/// Riverpod provider for [ExchangeRateRepository].
final exchangeRateRepositoryProvider = Provider<ExchangeRateRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return DriftExchangeRateRepository(db);
});
