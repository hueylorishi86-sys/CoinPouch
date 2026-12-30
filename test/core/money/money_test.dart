import 'package:flutter_test/flutter_test.dart';
import 'package:leakguard/core/money/money.dart';

void main() {
  group('CurrencyRegistry', () {
    test('supports all 16 ISO 4217 currencies with case-insensitive lookup', () {
      expect(CurrencyRegistry.all.length, equals(16));
      expect(CurrencyRegistry.isSupported('cny'), isTrue);
      expect(CurrencyRegistry.isSupported('USD'), isTrue);
      expect(CurrencyRegistry.isSupported('jpy'), isTrue);
      expect(CurrencyRegistry.isSupported('KWD'), isTrue);
      expect(CurrencyRegistry.isSupported('ZZZ'), isFalse);
      expect(CurrencyRegistry.tryOf('ZZZ'), isNull);

      final cny = CurrencyRegistry.of(' cny ');
      expect(cny.code, equals('CNY'));
      expect(cny.symbol, equals('¥'));
      expect(cny.minorUnits, equals(2));
      expect(cny.scaleFactor, equals(100));

      expect(CurrencyRegistry.of('JPY').scaleFactor, equals(1));
      expect(CurrencyRegistry.of('KWD').scaleFactor, equals(1000));
      expect(
        () => CurrencyRegistry.of('XXX'),
        throwsA(isA<UnsupportedCurrencyException>()),
      );
    });
  });

  group('Money TDD Matrix (MON-01..MON-15)', () {
    test('MON-01: avoids binary floating-point 0.10 + 0.20 error', () {
      final a = Money.parse('0.10', currencyCode: 'USD');
      final b = Money.parse('0.20', currencyCode: 'USD');
      final sum = a + b;

      expect(sum.amountMinor, equals(30));
      expect(sum.currencyCode, equals('USD'));
      expect(sum.toDecimalString(), equals('0.30'));
    });

    test('MON-02: formats zero-minor-unit currencies (JPY, KRW) without dividing by 100', () {
      final jpy = Money(amountMinor: 1500, currencyCode: 'JPY');
      final krw = Money(amountMinor: 12000, currencyCode: 'KRW');

      expect(jpy.toDecimalString(), equals('1500'));
      expect(jpy.format(), equals('¥1,500'));
      expect(krw.toDecimalString(), equals('12000'));
      expect(krw.format(), equals('₩12,000'));
    });

    test('MON-03: rejects non-zero fractional digits for zero-minor-unit currencies', () {
      expect(
        () => Money.parse('100.5', currencyCode: 'JPY'),
        throwsA(isA<InvalidMoneyInputException>()),
      );
      expect(
        () => Money.parse('100.50', currencyCode: 'JPY', allowTruncatingZeroFraction: true),
        throwsA(isA<InvalidMoneyInputException>()),
      );
    });

    test('MON-04: allows truncating zero fraction for JPY when explicitly enabled', () {
      final jpy = Money.parse(
        '100.00',
        currencyCode: 'JPY',
        allowTruncatingZeroFraction: true,
      );
      expect(jpy.amountMinor, equals(100));
      expect(jpy.toDecimalString(), equals('100'));
    });

    test('MON-05: preserves negative sign and leading zero for sub-unit negative amounts', () {
      final neg = Money(amountMinor: -5, currencyCode: 'USD');

      expect(neg.isNegative, isTrue);
      expect(neg.toDecimalString(), equals('-0.05'));
      expect(neg.format(), equals(r'-$0.05'));
    });

    test('MON-06: preserves leading zero for positive sub-unit amounts', () {
      final pos = Money(amountMinor: 5, currencyCode: 'CNY');

      expect(pos.isPositive, isTrue);
      expect(pos.toDecimalString(), equals('0.05'));
      expect(pos.format(), equals('¥0.05'));
    });

    test('MON-07: supports 3-decimal currencies such as KWD', () {
      final kwd = Money.parse('1.005', currencyCode: 'KWD');

      expect(kwd.amountMinor, equals(1005));
      expect(kwd.toDecimalString(), equals('1.005'));
      expect(kwd.format(includeSymbol: false), equals('1.005'));
    });

    test('MON-08: parses dirty strings with whitespace, commas, symbols, and sign placement', () {
      final a = Money.parse('  -¥1,234.50 ', currencyCode: 'CNY');
      final b = Money.parse('¥-1,234.50', currencyCode: 'CNY');
      final c = Money.parse('HK\$ 2,480.50', currencyCode: 'HKD');
      final d = Money.parse('1,234.50 €', currencyCode: 'EUR');

      expect(a.amountMinor, equals(-123450));
      expect(b.amountMinor, equals(-123450));
      expect(c.amountMinor, equals(248050));
      expect(d.amountMinor, equals(123450));
      expect(
        Money(amountMinor: 248050, currencyCode: 'CNY').format(),
        equals('¥2,480.50'),
      );
    });

    test('MON-09: rejects excess fractional digits and malformed strings', () {
      for (final invalid in [
        '12.345',
        '',
        '   ',
        '12.3.4',
        'abc',
        '-¥-12.30',
        '12.',
        '.',
        '12,,34.00',
      ]) {
        expect(
          () => Money.parse(invalid, currencyCode: 'CNY'),
          throwsA(isA<InvalidMoneyInputException>()),
          reason: 'Expected InvalidMoneyInputException for "$invalid"',
        );
        expect(
          Money.tryParse(invalid, currencyCode: 'CNY'),
          isNull,
          reason: 'Expected tryParse to return null for "$invalid"',
        );
      }
    });

    test('MON-10: blocks cross-currency arithmetic and comparison', () {
      final cny = Money(amountMinor: 100, currencyCode: 'CNY');
      final usd = Money(amountMinor: 100, currencyCode: 'USD');

      expect(() => cny + usd, throwsA(isA<CurrencyMismatchException>()));
      expect(() => cny - usd, throwsA(isA<CurrencyMismatchException>()));
      expect(() => cny.compareTo(usd), throwsA(isA<CurrencyMismatchException>()));
    });

    test('MON-11: sums empty iterable to zero and aggregates heterogeneous currencies deterministically', () {
      final emptySum = Money.sum(const [], currencyCode: 'CNY');
      expect(emptySum, equals(Money.zero('CNY')));
      expect(emptySum.isZero, isTrue);

      final grouped = Money.sumByCurrency([
        Money(amountMinor: 10050, currencyCode: 'USD'),
        Money(amountMinor: 6850, currencyCode: 'CNY'),
        Money(amountMinor: 2000, currencyCode: 'USD'),
        Money(amountMinor: 3150, currencyCode: 'CNY'),
      ]);

      expect(grouped.keys.toList(), equals(['CNY', 'USD']));
      expect(grouped['CNY'], equals(Money(amountMinor: 10000, currencyCode: 'CNY')));
      expect(grouped['USD'], equals(Money(amountMinor: 12050, currencyCode: 'USD')));
    });

    test('MON-12: guards against signed integer overflow past maxSafeMinor', () {
      final maxMoney = Money(amountMinor: Money.maxSafeMinor, currencyCode: 'CNY');
      final oneCent = Money(amountMinor: 1, currencyCode: 'CNY');

      expect(() => maxMoney + oneCent, throwsA(isA<MoneyOverflowException>()));
      expect(() => (-maxMoney) - oneCent, throwsA(isA<MoneyOverflowException>()));
      expect(() => maxMoney.multiplyInt(2), throwsA(isA<MoneyOverflowException>()));
      expect(
        () => Money(amountMinor: Money.maxSafeMinor + 1, currencyCode: 'CNY'),
        throwsA(isA<MoneyOverflowException>()),
      );
    });

    test('MON-13: converts JPY (0 decimals) to CNY (2 decimals) with exact BigInt scaling', () {
      final jpy = Money(amountMinor: 1000, currencyCode: 'JPY');
      final rate = ExchangeRate(
        fromCurrency: 'JPY',
        toCurrency: 'CNY',
        rateMicros: 48500,
      );

      final converted = jpy.convertTo('CNY', rate);
      expect(converted.currencyCode, equals('CNY'));
      expect(converted.amountMinor, equals(4850));
      expect(converted.format(), equals('¥48.50'));
    });

    test('MON-14: converts CNY (2 decimals) to JPY (0 decimals) with halfUp rounding', () {
      final cny = Money(amountMinor: 10000, currencyCode: 'CNY');
      final rate = ExchangeRate.parse(
        '20.618557',
        fromCurrency: 'CNY',
        toCurrency: 'JPY',
      );

      final converted = cny.convertTo('JPY', rate, rounding: RoundingMode.halfUp);
      expect(converted.currencyCode, equals('JPY'));
      expect(converted.amountMinor, equals(2062));
      expect(converted.toDecimalString(), equals('2062'));

      // Wrong rate currencies must throw CurrencyMismatchException
      final wrongRate = ExchangeRate.identity('USD');
      expect(
        () => cny.convertTo('JPY', wrongRate),
        throwsA(isA<CurrencyMismatchException>()),
      );
    });

    test('MON-15: implements exact halfUp, halfEven, floor, and ceil rational rounding', () {
      final posFive = Money(amountMinor: 5, currencyCode: 'CNY');
      final negFive = Money(amountMinor: -5, currencyCode: 'CNY');
      final posSeven = Money(amountMinor: 7, currencyCode: 'CNY');
      final negSeven = Money(amountMinor: -7, currencyCode: 'CNY');

      expect(
        posFive.multiplyRational(1, 2, rounding: RoundingMode.halfUp).amountMinor,
        equals(3),
      );
      expect(
        negFive.multiplyRational(1, 2, rounding: RoundingMode.halfUp).amountMinor,
        equals(-3),
      );

      expect(
        posFive.multiplyRational(1, 2, rounding: RoundingMode.halfEven).amountMinor,
        equals(2),
      );
      expect(
        negFive.multiplyRational(1, 2, rounding: RoundingMode.halfEven).amountMinor,
        equals(-2),
      );
      expect(
        posSeven.multiplyRational(1, 2, rounding: RoundingMode.halfEven).amountMinor,
        equals(4),
      );
      expect(
        negSeven.multiplyRational(1, 2, rounding: RoundingMode.halfEven).amountMinor,
        equals(-4),
      );

      expect(
        posFive.multiplyRational(1, 2, rounding: RoundingMode.floor).amountMinor,
        equals(2),
      );
      expect(
        negFive.multiplyRational(1, 2, rounding: RoundingMode.floor).amountMinor,
        equals(-3),
      );
      expect(
        posFive.multiplyRational(1, 2, rounding: RoundingMode.ceil).amountMinor,
        equals(3),
      );
      expect(
        negFive.multiplyRational(1, 2, rounding: RoundingMode.ceil).amountMinor,
        equals(-2),
      );

      expect(
        () => posFive.multiplyRational(1, 0),
        throwsA(isA<ArgumentError>()),
      );
    });
  });
}
