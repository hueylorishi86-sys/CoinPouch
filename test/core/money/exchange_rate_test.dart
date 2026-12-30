import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leakguard/core/database/app_database.dart';
import 'package:leakguard/core/money/exchange_rate.dart';
import 'package:leakguard/core/money/exchange_rate_repository.dart';
import 'package:leakguard/core/money/money.dart';

void main() {
  group('ExchangeRate TDD Matrix (MON-16)', () {
    test(
      'MON-16: parses exact 10^-6 fixed-point rates without double and rejects invalid inputs',
      () {
        final usdCny = ExchangeRate.parse(
          '7.245',
          fromCurrency: 'usd',
          toCurrency: 'cny',
        );
        expect(usdCny.fromCurrency, equals('USD'));
        expect(usdCny.toCurrency, equals('CNY'));
        expect(usdCny.rateMicros, equals(7245000));
        expect(usdCny.toDecimalString(), equals('7.245000'));
        expect(usdCny.toDecimalString(fractionDigits: 2), equals('7.25'));

        final jpyCny = ExchangeRate.parse(
          '0.048500',
          fromCurrency: 'JPY',
          toCurrency: 'CNY',
        );
        expect(jpyCny.rateMicros, equals(48500));
        expect(jpyCny.toDecimalString(), equals('0.048500'));

        final whole = ExchangeRate.parse(
          '1',
          fromCurrency: 'CNY',
          toCurrency: 'CNY',
        );
        expect(whole, equals(ExchangeRate.identity('CNY')));
        expect(whole.rateMicros, equals(1000000));
        expect(whole.toDecimalString(), equals('1.000000'));

        // Reject <= 0, empty, non-numeric, and > 6 fractional digits by default
        for (final bad in ['0', '0.000000', '-1.2', '', '   ', 'abc', '1.1234567', '1.2.3']) {
          expect(
            () => ExchangeRate.parse(bad, fromCurrency: 'USD', toCurrency: 'CNY'),
            throwsA(isA<InvalidMoneyInputException>()),
            reason: 'Expected InvalidMoneyInputException for "$bad"',
          );
        }

        // allowRounding=true rounds >6 fractional digits half-up purely with integer math
        final rounded = ExchangeRate.parse(
          '1.1234567',
          fromCurrency: 'USD',
          toCurrency: 'CNY',
          allowRounding: true,
        );
        expect(rounded.rateMicros, equals(1123457));
        expect(rounded.toDecimalString(), equals('1.123457'));

        // Direct constructor validation
        expect(
          () => ExchangeRate(fromCurrency: 'USD', toCurrency: 'CNY', rateMicros: 0),
          throwsA(isA<ArgumentError>()),
        );
        expect(
          () => ExchangeRate(fromCurrency: 'USD', toCurrency: 'CNY', rateMicros: -10),
          throwsA(isA<ArgumentError>()),
        );
        expect(
          () => ExchangeRate(fromCurrency: 'BAD', toCurrency: 'CNY', rateMicros: 1000000),
          throwsA(isA<UnsupportedCurrencyException>()),
        );
      },
    );
  });

  group('DriftExchangeRateRepository', () {
    late AppDatabase db;
    late ProviderContainer container;
    late ExchangeRateRepository repo;

    setUp(() {
      db = AppDatabase.inMemory();
      container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
        ],
      );
      repo = container.read(exchangeRateRepositoryProvider);
    });

    tearDown(() async {
      container.dispose();
      await db.close();
    });

    test(
      'returns identity rate and offline defaults, and persists user overrides reactively',
      () async {
        final identity = await repo.getRate('CNY', 'CNY');
        expect(identity, equals(ExchangeRate.identity('CNY')));

        final defaultUsdCny = await repo.getRate('USD', 'CNY');
        expect(defaultUsdCny, isNotNull);
        expect(defaultUsdCny!.rateMicros, greaterThan(0));

        final stream = repo.watchRatesForBase('CNY');
        final initialRates = await stream.first;
        expect(initialRates['CNY'], equals(ExchangeRate.identity('CNY')));
        expect(initialRates['USD'], isNotNull);

        final customRate = ExchangeRate.parse(
          '7.350000',
          fromCurrency: 'USD',
          toCurrency: 'CNY',
        );
        await repo.upsertUserRate(
          customRate,
          nowUtc: DateTime.utc(2026, 12, 28, 10, 0),
        );

        final fetched = await repo.getRate('USD', 'CNY');
        expect(fetched, equals(customRate));

        // Inverse pair also reflects user override when no direct reverse row exists
        final inverse = await repo.getRate('CNY', 'USD');
        expect(inverse, equals(customRate.inverse()));

        final updatedRates = await repo.watchRatesForBase('CNY').first;
        expect(updatedRates['USD'], equals(customRate));
      },
    );
  });
}
