import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/features/ledger/domain/arithmetic_input_evaluator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const evaluator = ArithmeticInputEvaluator();

  group('ArithmeticInputEvaluator (ARITH-01..ARITH-10)', () {
    test('ARITH-01: parses pure integers and decimals in CNY without floats', () {
      final r1 = evaluator.evaluate('42', currencyCode: 'CNY');
      expect(r1.resultMinor, equals(4200));
      expect(r1.hasPendingOperator, isFalse);
      expect(r1.hasTrailingOperator, isFalse);
      expect(r1.error, isNull);
      expect(r1.isValidPositive, isTrue);
      expect(r1.asPositiveMoney, equals(Money(amountMinor: 4200, currencyCode: 'CNY')));

      final r2 = evaluator.evaluate('18.5', currencyCode: 'CNY');
      expect(r2.resultMinor, equals(1850));
      expect(r2.hasPendingOperator, isFalse);
      expect(r2.isValidPositive, isTrue);

      final r3 = evaluator.evaluate('0.05', currencyCode: 'cny');
      expect(r3.currencyCode, equals('CNY'));
      expect(r3.resultMinor, equals(5));
      expect(r3.hasPendingOperator, isFalse);
      expect(r3.isValidPositive, isTrue);
    });

    test('ARITH-02: evaluates chained +/- expressions and collapses equals cleanly', () {
      final r = evaluator.evaluate('18.5+12-3.5', currencyCode: 'CNY');
      expect(r.resultMinor, equals(2700));
      expect(r.hasPendingOperator, isTrue);
      expect(r.hasTrailingOperator, isFalse);
      expect(r.error, isNull);
      expect(r.isValidPositive, isTrue);
      expect(r.asPositiveMoney, equals(Money(amountMinor: 2700, currencyCode: 'CNY')));

      expect(
        evaluator.collapseEquals('18.5+12-3.5', currencyCode: 'CNY'),
        equals('27'),
      );
      expect(
        evaluator.collapseEquals(
          '18.5+12-3.5',
          currencyCode: 'CNY',
          trimTrailingZeros: false,
        ),
        equals('27.00'),
      );
      expect(
        evaluator.collapseEquals('18.5+0.25', currencyCode: 'CNY'),
        equals('18.75'),
      );
    });

    test('ARITH-03: avoids classic binary floating-point precision traps', () {
      final trap1 = evaluator.evaluate('0.1+0.2', currencyCode: 'USD');
      expect(trap1.resultMinor, equals(30));
      expect(trap1.error, isNull);
      expect(trap1.asPositiveMoney, equals(Money(amountMinor: 30, currencyCode: 'USD')));

      final trap2 = evaluator.evaluate('19.99+0.01-10.05', currencyCode: 'USD');
      expect(trap2.resultMinor, equals(995));
      expect(trap2.error, isNull);
      expect(trap2.asPositiveMoney, equals(Money(amountMinor: 995, currencyCode: 'USD')));
    });

    test('ARITH-04: trailing operator previews completed prefix without flickering error', () {
      final r1 = evaluator.evaluate('18.5+', currencyCode: 'CNY');
      expect(r1.resultMinor, equals(1850));
      expect(r1.hasPendingOperator, isTrue);
      expect(r1.hasTrailingOperator, isTrue);
      expect(r1.error, isNull);
      expect(r1.isValidPositive, isTrue);

      final r2 = evaluator.evaluate('10+5-', currencyCode: 'CNY');
      expect(r2.resultMinor, equals(1500));
      expect(r2.hasPendingOperator, isTrue);
      expect(r2.hasTrailingOperator, isTrue);
      expect(r2.error, isNull);
      expect(r2.isValidPositive, isTrue);
    });

    test('ARITH-05: trailing decimal points are tolerated as whole numbers', () {
      final r1 = evaluator.evaluate('18.', currencyCode: 'CNY');
      expect(r1.resultMinor, equals(1800));
      expect(r1.error, isNull);
      expect(r1.isValidPositive, isTrue);

      final r2 = evaluator.evaluate('18.+2.', currencyCode: 'CNY');
      expect(r2.resultMinor, equals(2000));
      expect(r2.hasPendingOperator, isTrue);
      expect(r2.error, isNull);
      expect(r2.isValidPositive, isTrue);
    });

    test('ARITH-06: rejects zero and negative results while exposing exact resultMinor', () {
      final rZero = evaluator.evaluate('5-5', currencyCode: 'CNY');
      expect(rZero.resultMinor, equals(0));
      expect(rZero.isValidPositive, isFalse);
      expect(rZero.asPositiveMoney, isNull);
      expect(rZero.error, equals(ArithmeticInputError.negativeOrZero));

      final rNeg = evaluator.evaluate('5-10', currencyCode: 'CNY');
      expect(rNeg.resultMinor, equals(-500));
      expect(rNeg.isValidPositive, isFalse);
      expect(rNeg.asPositiveMoney, isNull);
      expect(rNeg.error, equals(ArithmeticInputError.negativeOrZero));

      final rZeroLit = evaluator.evaluate('0.00', currencyCode: 'CNY');
      expect(rZeroLit.resultMinor, equals(0));
      expect(rZeroLit.isValidPositive, isFalse);
      expect(rZeroLit.error, equals(ArithmeticInputError.negativeOrZero));

      // collapseEquals returns current unchanged when result <= 0
      expect(evaluator.collapseEquals('5-10', currencyCode: 'CNY'), equals('5-10'));
    });

    test('ARITH-07: enforces zero-decimal currencies (JPY / KRW)', () {
      final jpy = evaluator.evaluate('1500+300', currencyCode: 'JPY');
      expect(jpy.resultMinor, equals(1800));
      expect(jpy.isValidPositive, isTrue);
      expect(jpy.asPositiveMoney, equals(Money(amountMinor: 1800, currencyCode: 'JPY')));

      final jpyFrac = evaluator.evaluate('15.5', currencyCode: 'JPY');
      expect(jpyFrac.resultMinor, isNull);
      expect(jpyFrac.error, equals(ArithmeticInputError.tooManyDecimals));

      expect(evaluator.appendDecimalPoint('150', currencyCode: 'JPY'), equals('150'));
      expect(evaluator.appendDecimalPoint('', currencyCode: 'KRW'), equals(''));
      expect(evaluator.formatMinorForInput(1800, currencyCode: 'JPY'), equals('1800'));
    });

    test('ARITH-08: supports 3-decimal currencies (KWD) and caps extra digits', () {
      final kwd = evaluator.evaluate('1.255+0.005', currencyCode: 'KWD');
      expect(kwd.resultMinor, equals(1260));
      expect(kwd.error, isNull);
      expect(kwd.isValidPositive, isTrue);
      expect(evaluator.collapseEquals('1.255+0.005', currencyCode: 'KWD'), equals('1.26'));
      expect(
        evaluator.collapseEquals(
          '1.255+0.005',
          currencyCode: 'KWD',
          trimTrailingZeros: false,
        ),
        equals('1.260'),
      );

      final cnyExcess = evaluator.evaluate('12.345', currencyCode: 'CNY');
      expect(cnyExcess.resultMinor, isNull);
      expect(cnyExcess.error, equals(ArithmeticInputError.tooManyDecimals));

      expect(evaluator.appendDigit('12.34', '5', currencyCode: 'CNY'), equals('12.34'));
      expect(evaluator.appendDigit('12.34', '5', currencyCode: 'KWD'), equals('12.345'));
      expect(evaluator.appendDigit('12.345', '6', currencyCode: 'KWD'), equals('12.345'));
    });

    test('ARITH-09: guards against overflow, empty input, and invalid syntax', () {
      final overflow = evaluator.evaluate('99999999999.99+1', currencyCode: 'CNY');
      expect(overflow.resultMinor, isNull);
      expect(overflow.isValidPositive, isFalse);
      expect(overflow.error, equals(ArithmeticInputError.overflow));

      // Intermediate overflow even if final sum would fit
      final midOverflow = evaluator.evaluate('99999999999.99+10-10', currencyCode: 'CNY');
      expect(midOverflow.resultMinor, isNull);
      expect(midOverflow.error, equals(ArithmeticInputError.overflow));

      final empty = evaluator.evaluate('   ', currencyCode: 'CNY');
      expect(empty.resultMinor, isNull);
      expect(empty.error, equals(ArithmeticInputError.empty));

      for (final bad in ['+5', '-5', '10++2', '10+-2', '12a', '1.2.3', '.', '10++']) {
        final res = evaluator.evaluate(bad, currencyCode: 'CNY');
        expect(
          res.error,
          equals(ArithmeticInputError.invalidSyntax),
          reason: 'Expected invalidSyntax for "$bad"',
        );
        expect(res.resultMinor, isNull, reason: 'Expected null resultMinor for "$bad"');
      }
    });

    test('ARITH-10: keypad state machine handles decimal, leading zeros, operators, backspace & clear', () {
      expect(evaluator.appendDecimalPoint('', currencyCode: 'CNY'), equals('0.'));
      expect(evaluator.appendDecimalPoint('10+', currencyCode: 'CNY'), equals('10+0.'));
      expect(evaluator.appendDecimalPoint('0.5', currencyCode: 'CNY'), equals('0.5'));

      expect(evaluator.appendDigit('0', '5', currencyCode: 'CNY'), equals('5'));
      expect(evaluator.appendDigit('0', '0', currencyCode: 'CNY'), equals('0'));
      expect(evaluator.appendDigit('10+0', '3', currencyCode: 'CNY'), equals('10+3'));
      expect(evaluator.appendDigit('0.', '5', currencyCode: 'CNY'), equals('0.5'));

      expect(evaluator.appendOperator('', '+'), equals(''));
      expect(evaluator.appendOperator('18.', '+'), equals('18+'));
      expect(evaluator.appendOperator('18+', '-'), equals('18-'));
      expect(evaluator.appendOperator('18', '+'), equals('18+'));

      expect(evaluator.backspace('18+'), equals('18'));
      expect(evaluator.backspace(''), equals(''));
      expect(evaluator.clear(), equals(''));

      expect(evaluator.formatMinorForInput(2750, currencyCode: 'CNY'), equals('27.5'));
      expect(
        evaluator.formatMinorForInput(2750, currencyCode: 'CNY', trimTrailingZeros: false),
        equals('27.50'),
      );
      expect(evaluator.formatMinorForInput(2700, currencyCode: 'CNY'), equals('27'));
      expect(evaluator.formatMinorForInput(5, currencyCode: 'CNY'), equals('0.05'));
    });
  });
}
