import 'package:flutter/foundation.dart' show immutable;

import 'currency.dart';

export 'money_exceptions.dart';

/// Fixed-point exchange rate scaled by `10^6` (`1_000_000 == 1.000000`).
///
/// Represents: `1 major unit of [fromCurrency] = (rateMicros / 1_000_000) major
/// units of [toCurrency]`. Never uses floating-point arithmetic.
@immutable
final class ExchangeRate {
  const ExchangeRate._({
    required this.fromCurrency,
    required this.toCurrency,
    required this.rateMicros,
  });

  /// Throws [UnsupportedCurrencyException] or [ArgumentError] if [rateMicros] <= 0.
  factory ExchangeRate({
    required String fromCurrency,
    required String toCurrency,
    required int rateMicros,
  }) {
    final fromInfo = CurrencyRegistry.of(fromCurrency);
    final toInfo = CurrencyRegistry.of(toCurrency);
    if (rateMicros <= 0) {
      throw ArgumentError.value(
        rateMicros,
        'rateMicros',
        'Exchange rate micros must be strictly positive.',
      );
    }
    if (rateMicros > maxSafeRateMicros) {
      throw const MoneyOverflowException(
        'Exchange rate micros exceeds safe integer bounds.',
      );
    }
    return ExchangeRate._(
      fromCurrency: fromInfo.code,
      toCurrency: toInfo.code,
      rateMicros: rateMicros,
    );
  }

  factory ExchangeRate.identity(String currencyCode) {
    final info = CurrencyRegistry.of(currencyCode);
    return ExchangeRate._(
      fromCurrency: info.code,
      toCurrency: info.code,
      rateMicros: scale,
    );
  }

  /// Pure string decimal parser (NO `double.parse`).
  ///
  /// Accepts up to 6 fractional digits (e.g. `'7.245'`, `'0.048500'`, `'1'`).
  /// Rejects `<= 0`, empty, non-numeric, or `> 6` fractional digits unless
  /// [allowRounding] is `true`.
  factory ExchangeRate.parse(
    String input, {
    required String fromCurrency,
    required String toCurrency,
    bool allowRounding = false,
  }) {
    final fromInfo = CurrencyRegistry.of(fromCurrency);
    final toInfo = CurrencyRegistry.of(toCurrency);

    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      throw InvalidMoneyInputException(input, 'Exchange rate cannot be empty.');
    }

    final match = _ratePattern.firstMatch(trimmed);
    if (match == null) {
      throw InvalidMoneyInputException(
        input,
        'Expected a positive decimal string.',
      );
    }

    final String intPart;
    final String fracPart;
    if (match.group(3) != null) {
      // Matched leading-dot format like '.5'
      intPart = '0';
      fracPart = match.group(3)!;
    } else {
      intPart = match.group(1)!;
      fracPart = match.group(2) ?? '';
    }

    final BigInt microsBig;
    if (fracPart.length > scaleDigits) {
      if (!allowRounding) {
        throw InvalidMoneyInputException(
          input,
          'Exceeds maximum $scaleDigits fractional digits.',
        );
      }
      final unscaled = BigInt.parse('$intPart$fracPart');
      final divisor = BigInt.from(10).pow(fracPart.length - scaleDigits);
      microsBig = _divideHalfUpPositive(unscaled, divisor);
    } else {
      final paddedFrac = fracPart.padRight(scaleDigits, '0');
      microsBig = BigInt.parse(intPart) * _scaleBig + BigInt.parse(paddedFrac);
    }

    if (microsBig <= BigInt.zero) {
      throw InvalidMoneyInputException(
        input,
        'Exchange rate must be strictly positive.',
      );
    }
    if (microsBig > _maxSafeRateMicrosBig) {
      throw const MoneyOverflowException(
        'Parsed exchange rate exceeds safe integer bounds.',
      );
    }

    return ExchangeRate._(
      fromCurrency: fromInfo.code,
      toCurrency: toInfo.code,
      rateMicros: microsBig.toInt(),
    );
  }

  static const int scale = 1000000; // 10^6
  static const int scaleDigits = 6;
  static const int maxSafeRateMicros = 9999999999999;

  static final BigInt _scaleBig = BigInt.from(scale);
  static final BigInt _maxSafeRateMicrosBig = BigInt.from(maxSafeRateMicros);
  static final RegExp _ratePattern = RegExp(
    r'^\+?(?:(\d+)(?:\.(\d+))?|\.(\d+))$',
  );

  final String fromCurrency; // uppercase ISO 4217
  final String toCurrency; // uppercase ISO 4217
  final int rateMicros; // > 0

  /// Returns the exact integer-rounded inverse rate (`toCurrency -> fromCurrency`).
  ExchangeRate inverse() {
    if (fromCurrency == toCurrency && rateMicros == scale) {
      return this;
    }
    final numerator = _scaleBig * _scaleBig;
    final inverted = _divideHalfUpPositive(numerator, BigInt.from(rateMicros));
    final clamped = inverted <= BigInt.zero ? BigInt.one : inverted;
    if (clamped > _maxSafeRateMicrosBig) {
      throw const MoneyOverflowException(
        'Inverse exchange rate exceeds safe integer bounds.',
      );
    }
    return ExchangeRate._(
      fromCurrency: toCurrency,
      toCurrency: fromCurrency,
      rateMicros: clamped.toInt(),
    );
  }

  /// Exact plain decimal string with [fractionDigits] fractional digits
  /// (default 6, e.g. `'7.245000'`). Strictly integer/BigInt arithmetic.
  String toDecimalString({int fractionDigits = 6}) {
    if (fractionDigits < 0) {
      throw ArgumentError.value(
        fractionDigits,
        'fractionDigits',
        'fractionDigits must be >= 0.',
      );
    }

    if (fractionDigits == scaleDigits) {
      final whole = rateMicros ~/ scale;
      final frac = (rateMicros % scale).toString().padLeft(scaleDigits, '0');
      return '$whole.$frac';
    }

    if (fractionDigits > scaleDigits) {
      final whole = rateMicros ~/ scale;
      final frac = (rateMicros % scale).toString().padLeft(scaleDigits, '0');
      final trailing = '0' * (fractionDigits - scaleDigits);
      return '$whole.$frac$trailing';
    }

    // Round half-up to fewer than 6 fractional digits purely via BigInt.
    final factor = BigInt.from(10).pow(scaleDigits - fractionDigits);
    final rounded = _divideHalfUpPositive(BigInt.from(rateMicros), factor);
    if (fractionDigits == 0) {
      return rounded.toString();
    }
    final outScale = BigInt.from(10).pow(fractionDigits);
    final whole = rounded ~/ outScale;
    final frac = (rounded % outScale).toString().padLeft(fractionDigits, '0');
    return '$whole.$frac';
  }

  static BigInt _divideHalfUpPositive(BigInt numerator, BigInt denominator) {
    final quotient = numerator ~/ denominator;
    final remainder = numerator % denominator;
    if (remainder * BigInt.two >= denominator) {
      return quotient + BigInt.one;
    }
    return quotient;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ExchangeRate &&
          other.fromCurrency == fromCurrency &&
          other.toCurrency == toCurrency &&
          other.rateMicros == rateMicros;

  @override
  int get hashCode => Object.hash(fromCurrency, toCurrency, rateMicros);

  @override
  String toString() => 'ExchangeRate($fromCurrency->$toCurrency: ${toDecimalString()})';
}
