import 'package:flutter/foundation.dart' show immutable;

import 'currency.dart';
import 'exchange_rate.dart';

export 'currency.dart';
export 'exchange_rate.dart';
export 'money_exceptions.dart';

/// Deterministic integer rounding modes for rational scaling and FX conversion.
enum RoundingMode {
  /// Half away from zero: +2.5 -> +3, -2.5 -> -3 (default for tax/accounting).
  halfUp,

  /// Banker's rounding: 2.5 -> 2, 3.5 -> 4, -2.5 -> -2, -3.5 -> -4.
  halfEven,

  /// Always round toward -infinity.
  floor,

  /// Always round toward +infinity.
  ceil,
}

/// Zero-floating-point monetary value stored strictly in integer minor units.
@immutable
final class Money implements Comparable<Money> {
  const Money._(this.amountMinor, this.currencyCode);

  /// Validates [currencyCode] via [CurrencyRegistry.of] and checks
  /// `|amountMinor| <= maxSafeMinor`.
  factory Money({
    required int amountMinor,
    required String currencyCode,
  }) {
    final info = CurrencyRegistry.of(currencyCode);
    if (amountMinor < -maxSafeMinor || amountMinor > maxSafeMinor) {
      throw const MoneyOverflowException();
    }
    return Money._(amountMinor, info.code);
  }

  factory Money.zero(String currencyCode) {
    final info = CurrencyRegistry.of(currencyCode);
    return Money._(0, info.code);
  }

  /// Pure integer decimal parser — STRICTLY NO `double.parse`!
  ///
  /// - Trims whitespace, strips leading/trailing known currency symbols & commas.
  /// - Supports leading `'-'` or `'+'` before or immediately after a leading
  ///   symbol (e.g. `'-¥12.30'` or `'¥-12.30'`).
  /// - Rejects fractional digits exceeding `CurrencyInfo.minorUnits` unless
  ///   [allowTruncatingZeroFraction] is `true` and all excess digits are `'0'`.
  factory Money.parse(
    String input, {
    required String currencyCode,
    bool allowTruncatingZeroFraction = false,
  }) {
    final info = CurrencyRegistry.of(currencyCode);
    var s = _trimSpaces(input);
    if (s.isEmpty) {
      throw InvalidMoneyInputException(input, 'Input is empty.');
    }

    var sign = 0;
    if (s.startsWith('-')) {
      sign = -1;
      s = _trimSpaces(s.substring(1));
    } else if (s.startsWith('+')) {
      sign = 1;
      s = _trimSpaces(s.substring(1));
    }

    s = _stripLeadingSymbolOrCode(s);
    s = _trimSpaces(s);

    if (s.startsWith('-') || s.startsWith('+')) {
      if (sign != 0) {
        throw InvalidMoneyInputException(input, 'Duplicate sign.');
      }
      sign = s.startsWith('-') ? -1 : 1;
      s = _trimSpaces(s.substring(1));
    }

    s = _stripTrailingSymbolOrCode(s);
    s = _trimSpaces(s);

    if (s.isEmpty) {
      throw InvalidMoneyInputException(input, 'Missing numeric digits.');
    }

    final dotParts = s.split('.');
    if (dotParts.length > 2) {
      throw InvalidMoneyInputException(input, 'Multiple decimal points.');
    }

    final rawIntPart = dotParts[0];
    final rawFracPart = dotParts.length == 2 ? dotParts[1] : null;

    if (rawFracPart != null) {
      if (rawFracPart.isEmpty || !_digitsOnly.hasMatch(rawFracPart)) {
        throw InvalidMoneyInputException(
          input,
          'Invalid fractional digits "$rawFracPart".',
        );
      }
    }

    if (rawIntPart.contains(',')) {
      if (rawIntPart.startsWith(',') || rawIntPart.endsWith(',') || rawIntPart.contains(',,')) {
        throw InvalidMoneyInputException(
          input,
          'Malformed thousands separator.',
        );
      }
    }
    final cleanIntPart = rawIntPart.replaceAll(',', '');
    if (cleanIntPart.isNotEmpty && !_digitsOnly.hasMatch(cleanIntPart)) {
      throw InvalidMoneyInputException(
        input,
        'Invalid integer digits "$rawIntPart".',
      );
    }
    if (cleanIntPart.isEmpty && (rawFracPart == null || rawFracPart.isEmpty)) {
      throw InvalidMoneyInputException(input, 'Missing numeric digits.');
    }

    var frac = rawFracPart ?? '';
    if (frac.length > info.minorUnits) {
      final excess = frac.substring(info.minorUnits);
      if (allowTruncatingZeroFraction && _zerosOnly.hasMatch(excess)) {
        frac = frac.substring(0, info.minorUnits);
      } else {
        throw InvalidMoneyInputException(
          input,
          '${info.code} allows at most ${info.minorUnits} fractional digits.',
        );
      }
    }

    final paddedFrac = frac.padRight(info.minorUnits, '0');
    final intVal = cleanIntPart.isEmpty ? BigInt.zero : BigInt.parse(cleanIntPart);
    final fracVal = paddedFrac.isEmpty ? BigInt.zero : BigInt.parse(paddedFrac);
    var minorBig = intVal * BigInt.from(info.scaleFactor) + fracVal;
    if (sign == -1 && minorBig != BigInt.zero) {
      minorBig = -minorBig;
    }

    return _fromBigIntChecked(minorBig, info.code);
  }

  /// Non-throwing parser; returns `null` if currency or input is invalid.
  static Money? tryParse(
    String input, {
    required String currencyCode,
    bool allowTruncatingZeroFraction = false,
  }) {
    try {
      return Money.parse(
        input,
        currencyCode: currencyCode,
        allowTruncatingZeroFraction: allowTruncatingZeroFraction,
      );
    } on MoneyException {
      return null;
    }
  }

  /// Safe upper/lower magnitude cap (`99,999,999,999.99` for 2-decimal
  /// currencies), preventing signed 64-bit overflow and keeping Dart/SQLite/JSON exact.
  static const int maxSafeMinor = 9999999999999;

  static final BigInt _maxSafeMinorBig = BigInt.from(maxSafeMinor);
  static final RegExp _digitsOnly = RegExp(r'^\d+$');
  static final RegExp _zerosOnly = RegExp(r'^0+$');

  /// Ordered longest-first so multi-character symbols match before `$`.
  static const List<String> _knownSymbols = [
    r'HK$',
    r'NT$',
    'CHF',
    r'S$',
    r'A$',
    r'C$',
    'RM',
    'KD',
    '￥',
    '¥',
    r'$',
    '€',
    '£',
    '₩',
    '฿',
    '₫',
  ];

  final int amountMinor;
  final String currencyCode; // guaranteed uppercase ISO 4217

  CurrencyInfo get currency => CurrencyRegistry.of(currencyCode);

  bool get isZero => amountMinor == 0;
  bool get isPositive => amountMinor > 0;
  bool get isNegative => amountMinor < 0;

  Money abs() => amountMinor < 0 ? Money._(-amountMinor, currencyCode) : this;

  Money operator -() => amountMinor == 0 ? this : Money._(-amountMinor, currencyCode);

  /// Same-currency safe addition (uses [BigInt] bounds check).
  Money operator +(Money other) {
    _assertSameCurrency(other);
    final result = BigInt.from(amountMinor) + BigInt.from(other.amountMinor);
    return _fromBigIntChecked(result, currencyCode);
  }

  /// Same-currency safe subtraction (uses [BigInt] bounds check).
  Money operator -(Money other) {
    _assertSameCurrency(other);
    final result = BigInt.from(amountMinor) - BigInt.from(other.amountMinor);
    return _fromBigIntChecked(result, currencyCode);
  }

  /// Exact integer scaling (e.g. monthly * 12).
  Money multiplyInt(int factor) {
    final result = BigInt.from(amountMinor) * BigInt.from(factor);
    return _fromBigIntChecked(result, currencyCode);
  }

  /// Exact rational scaling via [BigInt] (NO `double`).
  ///
  /// Throws [ArgumentError] if [denominator] == 0.
  Money multiplyRational(
    int numerator,
    int denominator, {
    RoundingMode rounding = RoundingMode.halfUp,
  }) {
    if (denominator == 0) {
      throw ArgumentError.value(
        denominator,
        'denominator',
        'Denominator cannot be zero.',
      );
    }
    var num = BigInt.from(amountMinor) * BigInt.from(numerator);
    var den = BigInt.from(denominator);
    if (den.isNegative) {
      num = -num;
      den = -den;
    }
    final result = _divideAndRound(num, den, rounding);
    return _fromBigIntChecked(result, currencyCode);
  }

  /// Exact cross-currency & cross-exponent conversion via [BigInt]:
  ///
  /// `numerator   = BigInt(amountMinor) * BigInt(rate.rateMicros) * 10^(target.minorUnits)`
  /// `denominator = 10^(source.minorUnits) * 1_000_000`
  Money convertTo(
    String targetCurrencyCode,
    ExchangeRate rate, {
    RoundingMode rounding = RoundingMode.halfUp,
  }) {
    final targetInfo = CurrencyRegistry.of(targetCurrencyCode);
    if (rate.fromCurrency != currencyCode) {
      throw CurrencyMismatchException(
        expectedCurrency: currencyCode,
        actualCurrency: rate.fromCurrency,
        message:
            'ExchangeRate.fromCurrency (${rate.fromCurrency}) does not match source currency ($currencyCode).',
      );
    }
    if (rate.toCurrency != targetInfo.code) {
      throw CurrencyMismatchException(
        expectedCurrency: targetInfo.code,
        actualCurrency: rate.toCurrency,
        message:
            'ExchangeRate.toCurrency (${rate.toCurrency}) does not match target currency (${targetInfo.code}).',
      );
    }

    final sourceInfo = currency;
    final numerator =
        BigInt.from(amountMinor) *
        BigInt.from(rate.rateMicros) *
        BigInt.from(targetInfo.scaleFactor);
    final denominator = BigInt.from(sourceInfo.scaleFactor) * BigInt.from(ExchangeRate.scale);
    final result = _divideAndRound(numerator, denominator, rounding);
    return _fromBigIntChecked(result, targetInfo.code);
  }

  /// Sums homogeneous iterable; returns `Money.zero(currencyCode)` when empty.
  static Money sum(Iterable<Money> items, {required String currencyCode}) {
    final info = CurrencyRegistry.of(currencyCode);
    var total = BigInt.zero;
    for (final item in items) {
      if (item.currencyCode != info.code) {
        throw CurrencyMismatchException(
          expectedCurrency: info.code,
          actualCurrency: item.currencyCode,
        );
      }
      total += BigInt.from(item.amountMinor);
    }
    return _fromBigIntChecked(total, info.code);
  }

  /// Aggregates heterogeneous currencies into a deterministic alphabetically-ordered
  /// `currencyCode -> Money` map.
  static Map<String, Money> sumByCurrency(Iterable<Money> items) {
    final totals = <String, BigInt>{};
    for (final item in items) {
      totals[item.currencyCode] =
          (totals[item.currencyCode] ?? BigInt.zero) + BigInt.from(item.amountMinor);
    }
    final sortedCodes = totals.keys.toList()..sort();
    final result = <String, Money>{};
    for (final code in sortedCodes) {
      result[code] = _fromBigIntChecked(totals[code]!, code);
    }
    return Map<String, Money>.unmodifiable(result);
  }

  @override
  int compareTo(Money other) {
    _assertSameCurrency(other);
    return amountMinor.compareTo(other.amountMinor);
  }

  /// Plain exact decimal string without symbol or thousands separator.
  /// Built strictly via integer division & remainder (`~/` and `%`).
  String toDecimalString() {
    final info = currency;
    final sign = amountMinor < 0 ? '-' : '';
    final absMinor = amountMinor.abs();
    if (info.minorUnits == 0) {
      return '$sign$absMinor';
    }
    final whole = absMinor ~/ info.scaleFactor;
    final frac = (absMinor % info.scaleFactor).toString().padLeft(
      info.minorUnits,
      '0',
    );
    return '$sign$whole.$frac';
  }

  /// Display formatting with thousands grouping & optional symbol/code.
  /// UI widgets rendering this output MUST set `FontFeature.tabularFigures()`.
  String format({
    String locale = 'zh_CN',
    bool includeSymbol = true,
    bool showCode = false,
    bool forcePlusSign = false,
  }) {
    final info = currency;
    final sign = amountMinor < 0 ? '-' : (forcePlusSign && amountMinor > 0 ? '+' : '');
    final absMinor = amountMinor.abs();

    final String numberText;
    if (info.minorUnits == 0) {
      numberText = _groupThousands(absMinor.toString());
    } else {
      final whole = absMinor ~/ info.scaleFactor;
      final frac = (absMinor % info.scaleFactor).toString().padLeft(
        info.minorUnits,
        '0',
      );
      numberText = '${_groupThousands(whole.toString())}.$frac';
    }

    final symbolPrefix = includeSymbol ? info.symbol : '';
    final shouldAppendCode = showCode && (!includeSymbol || info.symbol != info.code);
    final codeSuffix = shouldAppendCode ? ' ${info.code}' : '';
    return '$sign$symbolPrefix$numberText$codeSuffix';
  }

  void _assertSameCurrency(Money other) {
    if (currencyCode != other.currencyCode) {
      throw CurrencyMismatchException(
        expectedCurrency: currencyCode,
        actualCurrency: other.currencyCode,
      );
    }
  }

  static Money _fromBigIntChecked(BigInt value, String currencyCode) {
    if (value.abs() > _maxSafeMinorBig) {
      throw const MoneyOverflowException();
    }
    return Money._(value.toInt(), currencyCode);
  }

  static BigInt _divideAndRound(
    BigInt numerator,
    BigInt denominator,
    RoundingMode rounding,
  ) {
    assert(denominator > BigInt.zero);
    final quotient = numerator ~/ denominator;
    final remainder = numerator.remainder(denominator);
    if (remainder == BigInt.zero) {
      return quotient;
    }

    final cmp = (remainder.abs() * BigInt.two).compareTo(denominator);
    return switch (rounding) {
      RoundingMode.halfUp =>
        cmp >= 0
            ? (numerator.isNegative ? quotient - BigInt.one : quotient + BigInt.one)
            : quotient,
      RoundingMode.halfEven =>
        cmp > 0
            ? (numerator.isNegative ? quotient - BigInt.one : quotient + BigInt.one)
            : (cmp < 0
                  ? quotient
                  : (quotient.isOdd
                        ? (numerator.isNegative ? quotient - BigInt.one : quotient + BigInt.one)
                        : quotient)),
      RoundingMode.floor => numerator.isNegative ? quotient - BigInt.one : quotient,
      RoundingMode.ceil => numerator.isNegative ? quotient : quotient + BigInt.one,
    };
  }

  static String _groupThousands(String digits) {
    if (digits.length <= 3) {
      return digits;
    }
    final buffer = StringBuffer();
    final firstGroupLen = digits.length % 3;
    var index = 0;
    if (firstGroupLen > 0) {
      buffer.write(digits.substring(0, firstGroupLen));
      index = firstGroupLen;
    }
    while (index < digits.length) {
      if (index > 0) {
        buffer.write(',');
      }
      buffer.write(digits.substring(index, index + 3));
      index += 3;
    }
    return buffer.toString();
  }

  static String _trimSpaces(String value) =>
      value.replaceAll(RegExp(r'^[\s\u00A0\u3000]+|[\s\u00A0\u3000]+$'), '');

  static String _stripLeadingSymbolOrCode(String s) {
    for (final symbol in _knownSymbols) {
      if (s.startsWith(symbol)) {
        return s.substring(symbol.length);
      }
    }
    if (s.length >= 3) {
      final candidateCode = s.substring(0, 3).toUpperCase();
      if (CurrencyRegistry.all.containsKey(candidateCode)) {
        final rest = s.substring(3);
        if (rest.isEmpty || RegExp(r'^[\s\u00A0\u3000+\-\d.]').hasMatch(rest)) {
          return rest;
        }
      }
    }
    return s;
  }

  static String _stripTrailingSymbolOrCode(String s) {
    for (final symbol in _knownSymbols) {
      if (s.endsWith(symbol)) {
        return s.substring(0, s.length - symbol.length);
      }
    }
    if (s.length >= 3) {
      final candidateCode = s.substring(s.length - 3).toUpperCase();
      if (CurrencyRegistry.all.containsKey(candidateCode)) {
        final prefix = s.substring(0, s.length - 3);
        if (prefix.isEmpty || RegExp(r'[\s\u00A0\u3000\d]$').hasMatch(prefix)) {
          return prefix;
        }
      }
    }
    return s;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Money && other.amountMinor == amountMinor && other.currencyCode == currencyCode;

  @override
  int get hashCode => Object.hash(amountMinor, currencyCode);

  @override
  String toString() => 'Money($amountMinor $currencyCode)';
}
