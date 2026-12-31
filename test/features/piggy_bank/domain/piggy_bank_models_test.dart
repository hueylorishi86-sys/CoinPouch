import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/features/piggy_bank/domain/piggy_bank_models.dart';
import 'package:flutter_test/flutter_test.dart';

SavingsJarSummary _summary({
  required String id,
  required String currency,
  required int balanceMinor,
  int? targetAmountMinor,
}) {
  final now = DateTime.utc(2026, 12, 1);
  return SavingsJarSummary.compute(
    jar: SavingsJar(
      id: id,
      name: 'Jar $id',
      currency: currency,
      targetAmountMinor: targetAmountMinor,
      createdAtUtc: now,
      updatedAtUtc: now,
    ),
    balanceMinor: balanceMinor,
    totalDepositedMinor: balanceMinor,
    totalOutflowMinor: 0,
    entryCount: balanceMinor == 0 ? 0 : 1,
  );
}

ExchangeRate? _rates(String from, String to) {
  if (from == to) return ExchangeRate.identity(from);
  if (from == 'USD' && to == 'CNY') {
    return ExchangeRate(fromCurrency: 'USD', toCurrency: 'CNY', rateMicros: 7250000);
  }
  if (from == 'JPY' && to == 'CNY') {
    return ExchangeRate(fromCurrency: 'JPY', toCurrency: 'CNY', rateMicros: 48000);
  }
  return null;
}

void main() {
  group('PiggyBankOverview multi-currency helpers', () {
    test('totalSavedIn keeps backward-compatible single-currency lookup', () {
      final overview = PiggyBankOverview.fromSummaries([
        _summary(id: 'cny-1', currency: 'CNY', balanceMinor: 10000),
        _summary(id: 'usd-1', currency: 'USD', balanceMinor: 2000),
      ]);

      expect(overview.totalSavedIn('CNY'), equals(Money(amountMinor: 10000, currencyCode: 'CNY')));
      expect(overview.totalSavedIn('USD'), equals(Money(amountMinor: 2000, currencyCode: 'USD')));
      expect(overview.totalSavedIn('EUR'), equals(Money.zero('EUR')));
    });

    test('totalSavedConverted sums same and foreign currencies with exact integer math', () {
      final overview = PiggyBankOverview.fromSummaries([
        _summary(id: 'cny-1', currency: 'CNY', balanceMinor: 10000), // ¥100.00
        _summary(id: 'usd-1', currency: 'USD', balanceMinor: 1000), // $10.00 * 7.25 = ¥72.50
        _summary(id: 'jpy-1', currency: 'JPY', balanceMinor: 1000), // ¥1000 JPY * 0.048 = ¥48.00
      ]);

      expect(
        overview.totalSavedConverted('CNY', rateLookup: _rates),
        equals(Money(amountMinor: 22050, currencyCode: 'CNY')),
      );
      expect(
        overview.totalSavedConverted('cny', rateLookup: _rates),
        equals(Money(amountMinor: 22050, currencyCode: 'CNY')),
      );
    });

    test('totalSavedConverted skips foreign currencies when rateLookup is missing or returns null', () {
      final overview = PiggyBankOverview.fromSummaries([
        _summary(id: 'cny-1', currency: 'CNY', balanceMinor: 15000),
        _summary(id: 'usd-1', currency: 'USD', balanceMinor: 1000),
        _summary(id: 'eur-1', currency: 'EUR', balanceMinor: 5000), // no rate in _rates
      ]);

      expect(
        overview.totalSavedConverted('CNY', rateLookup: _rates),
        equals(Money(amountMinor: 22250, currencyCode: 'CNY')),
      );
      expect(
        overview.totalSavedConverted('CNY'),
        equals(Money(amountMinor: 15000, currencyCode: 'CNY')),
      );
    });

    test('hasForeignCurrencies ignores zero-balance foreign jars and detects non-zero ones', () {
      final sameCurrencyOnly = PiggyBankOverview.fromSummaries([
        _summary(id: 'cny-1', currency: 'CNY', balanceMinor: 10000),
      ]);
      expect(sameCurrencyOnly.hasForeignCurrencies('CNY'), isFalse);

      final zeroForeign = PiggyBankOverview.fromSummaries([
        _summary(id: 'cny-1', currency: 'CNY', balanceMinor: 10000),
        _summary(id: 'usd-empty', currency: 'USD', balanceMinor: 0),
      ]);
      expect(zeroForeign.hasForeignCurrencies('CNY'), isFalse);

      final nonZeroForeign = PiggyBankOverview.fromSummaries([
        _summary(id: 'cny-1', currency: 'CNY', balanceMinor: 10000),
        _summary(id: 'usd-1', currency: 'USD', balanceMinor: 1),
      ]);
      expect(nonZeroForeign.hasForeignCurrencies('CNY'), isTrue);
      expect(nonZeroForeign.hasForeignCurrencies('cny'), isTrue);
      expect(nonZeroForeign.hasForeignCurrencies('USD'), isTrue);
      expect(PiggyBankOverview.empty.hasForeignCurrencies('CNY'), isFalse);
    });
  });
}
