import 'package:flutter/foundation.dart' show immutable;

import '../../../core/money/money.dart';

/// Error classifications produced by [ArithmeticInputEvaluator.evaluate].
enum ArithmeticInputError {
  empty,
  negativeOrZero,
  overflow,
  invalidSyntax,
  tooManyDecimals,
}

/// Immutable evaluation snapshot for an inline `+` / `-` calculator expression.
@immutable
final class ArithmeticEvalResult {
  const ArithmeticEvalResult({
    required this.expression,
    required this.currencyCode,
    this.resultMinor,
    this.hasPendingOperator = false,
    this.hasTrailingOperator = false,
    this.error,
  });

  final String expression;
  final String currencyCode;

  /// Exact integer result in minor units (may be `<= 0` for e.g. `'5-10'`).
  /// `null` only when empty, syntax-invalid, tooManyDecimals, or overflow.
  final int? resultMinor;

  /// True if expression contains at least one `'+'` or `'-'` binary operator
  /// (drives keypad primary button label: `'='` vs `'✓ Save'`).
  final bool hasPendingOperator;

  /// True if expression currently ends with `'+'` or `'-'` (preview evaluates prefix).
  final bool hasTrailingOperator;

  final ArithmeticInputError? error;

  bool get isValidPositive => error == null && resultMinor != null && resultMinor! > 0;

  Money? get asPositiveMoney =>
      isValidPositive ? Money(amountMinor: resultMinor!, currencyCode: currencyCode) : null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ArithmeticEvalResult &&
          other.expression == expression &&
          other.currencyCode == currencyCode &&
          other.resultMinor == resultMinor &&
          other.hasPendingOperator == hasPendingOperator &&
          other.hasTrailingOperator == hasTrailingOperator &&
          other.error == error;

  @override
  int get hashCode => Object.hash(
    expression,
    currencyCode,
    resultMinor,
    hasPendingOperator,
    hasTrailingOperator,
    error,
  );

  @override
  String toString() =>
      'ArithmeticEvalResult(expr: "$expression", currency: $currencyCode, minor: $resultMinor, pendingOp: $hasPendingOperator, trailingOp: $hasTrailingOperator, error: $error)';
}

/// Pure-integer (`+` / `-`) calculator input evaluator & keypad state machine.
///
/// Strictly ZERO floating-point operations; all arithmetic is [BigInt]-checked
/// against [Money.maxSafeMinor].
final class ArithmeticInputEvaluator {
  const ArithmeticInputEvaluator({
    this.maxExpressionLength = 48,
    this.maxIntegerDigitsPerOperand = 11,
  });

  final int maxExpressionLength;
  final int maxIntegerDigitsPerOperand;

  static final BigInt _maxSafeMinorBig = BigInt.from(Money.maxSafeMinor);
  static final RegExp _whitespacePattern = RegExp(r'[\s\u00A0\u3000]+');
  static final RegExp _allowedCharsPattern = RegExp(r'^[0-9.+\-]+$');
  static final RegExp _digitsOnlyPattern = RegExp(r'^\d+$');
  static final RegExp _trailingZerosPattern = RegExp(r'0+$');

  /// Evaluates a chained `'+'` / `'-'` expression strictly in integer minor units.
  ArithmeticEvalResult evaluate(
    String expression, {
    required String currencyCode,
  }) {
    final info = CurrencyRegistry.of(currencyCode);
    final cleaned = expression.replaceAll(_whitespacePattern, '');
    if (cleaned.isEmpty) {
      return ArithmeticEvalResult(
        expression: '',
        currencyCode: info.code,
        error: ArithmeticInputError.empty,
      );
    }

    final hasPendingOperator = cleaned.contains('+') || cleaned.contains('-');
    final hasTrailingOperator = cleaned.endsWith('+') || cleaned.endsWith('-');

    if (!_allowedCharsPattern.hasMatch(cleaned)) {
      return ArithmeticEvalResult(
        expression: cleaned,
        currencyCode: info.code,
        hasPendingOperator: hasPendingOperator,
        hasTrailingOperator: hasTrailingOperator,
        error: ArithmeticInputError.invalidSyntax,
      );
    }

    if (cleaned.startsWith('+') || cleaned.startsWith('-')) {
      return ArithmeticEvalResult(
        expression: cleaned,
        currencyCode: info.code,
        hasPendingOperator: hasPendingOperator,
        hasTrailingOperator: hasTrailingOperator,
        error: ArithmeticInputError.invalidSyntax,
      );
    }

    final evalSource = hasTrailingOperator
        ? cleaned.substring(0, cleaned.length - 1)
        : cleaned;
    if (evalSource.isEmpty || evalSource.endsWith('+') || evalSource.endsWith('-')) {
      return ArithmeticEvalResult(
        expression: cleaned,
        currencyCode: info.code,
        hasPendingOperator: hasPendingOperator,
        hasTrailingOperator: hasTrailingOperator,
        error: ArithmeticInputError.invalidSyntax,
      );
    }

    final scaleBig = BigInt.from(info.scaleFactor);
    var accumulator = BigInt.zero;
    var pendingOp = '+';
    var tokenStart = 0;

    for (var i = 0; i <= evalSource.length; i++) {
      final isEnd = i == evalSource.length;
      final ch = isEnd ? '' : evalSource[i];
      if (!isEnd && ch != '+' && ch != '-') {
        continue;
      }

      final token = evalSource.substring(tokenStart, i);
      if (token.isEmpty) {
        return ArithmeticEvalResult(
          expression: cleaned,
          currencyCode: info.code,
          hasPendingOperator: hasPendingOperator,
          hasTrailingOperator: hasTrailingOperator,
          error: ArithmeticInputError.invalidSyntax,
        );
      }

      final parsed = _parseOperand(token, minorUnits: info.minorUnits, scaleBig: scaleBig);
      if (parsed.error != null) {
        return ArithmeticEvalResult(
          expression: cleaned,
          currencyCode: info.code,
          hasPendingOperator: hasPendingOperator,
          hasTrailingOperator: hasTrailingOperator,
          error: parsed.error,
        );
      }

      final operandMinor = parsed.minor!;
      if (operandMinor > _maxSafeMinorBig) {
        return ArithmeticEvalResult(
          expression: cleaned,
          currencyCode: info.code,
          hasPendingOperator: hasPendingOperator,
          hasTrailingOperator: hasTrailingOperator,
          error: ArithmeticInputError.overflow,
        );
      }

      accumulator = pendingOp == '+' ? accumulator + operandMinor : accumulator - operandMinor;
      if (accumulator.abs() > _maxSafeMinorBig) {
        return ArithmeticEvalResult(
          expression: cleaned,
          currencyCode: info.code,
          hasPendingOperator: hasPendingOperator,
          hasTrailingOperator: hasTrailingOperator,
          error: ArithmeticInputError.overflow,
        );
      }

      if (!isEnd) {
        pendingOp = ch;
        tokenStart = i + 1;
      }
    }

    final resultMinor = accumulator.toInt();
    if (resultMinor <= 0) {
      return ArithmeticEvalResult(
        expression: cleaned,
        currencyCode: info.code,
        resultMinor: resultMinor,
        hasPendingOperator: hasPendingOperator,
        hasTrailingOperator: hasTrailingOperator,
        error: ArithmeticInputError.negativeOrZero,
      );
    }

    return ArithmeticEvalResult(
      expression: cleaned,
      currencyCode: info.code,
      resultMinor: resultMinor,
      hasPendingOperator: hasPendingOperator,
      hasTrailingOperator: hasTrailingOperator,
    );
  }

  /// Keypad digit press (`'0'`..`'9'`) enforcing per-currency `minorUnits` cap,
  /// [maxIntegerDigitsPerOperand], [maxExpressionLength], and leading-zero cleanup.
  String appendDigit(
    String current,
    String digit, {
    required String currencyCode,
  }) {
    if (digit.length != 1 || !_digitsOnlyPattern.hasMatch(digit)) {
      return current;
    }
    final info = CurrencyRegistry.of(currencyCode);
    final trailing = _trailingOperand(current);
    final dotIndex = trailing.indexOf('.');

    if (dotIndex >= 0) {
      final fracLen = trailing.length - dotIndex - 1;
      if (fracLen >= info.minorUnits) {
        return current;
      }
      if (current.length + 1 > maxExpressionLength) {
        return current;
      }
      return '$current$digit';
    }

    if (trailing == '0') {
      if (digit == '0') {
        return current;
      }
      return '${current.substring(0, current.length - 1)}$digit';
    }

    if (trailing.length >= maxIntegerDigitsPerOperand) {
      return current;
    }
    if (current.length + 1 > maxExpressionLength) {
      return current;
    }
    return '$current$digit';
  }

  /// Keypad `'.'` press respecting zero-decimal currencies and active operand state.
  String appendDecimalPoint(
    String current, {
    required String currencyCode,
  }) {
    final info = CurrencyRegistry.of(currencyCode);
    if (info.minorUnits == 0) {
      return current;
    }

    final trailing = _trailingOperand(current);
    if (trailing.contains('.')) {
      return current;
    }

    if (trailing.isEmpty) {
      if (current.length + 2 > maxExpressionLength) {
        return current;
      }
      return '${current}0.';
    }

    if (current.length + 1 > maxExpressionLength) {
      return current;
    }
    return '$current.';
  }

  /// Keypad `'+'` or `'-'` press.
  String appendOperator(String current, String op) {
    if (op != '+' && op != '-') {
      return current;
    }
    if (current.isEmpty) {
      return current;
    }
    if (current.endsWith('+') || current.endsWith('-')) {
      return '${current.substring(0, current.length - 1)}$op';
    }
    if (current.endsWith('.')) {
      final stripped = current.substring(0, current.length - 1);
      if (stripped.isEmpty || stripped.endsWith('+') || stripped.endsWith('-')) {
        return stripped;
      }
      return '$stripped$op';
    }
    if (current.length + 1 > maxExpressionLength) {
      return current;
    }
    return '$current$op';
  }

  /// Deletes last character (empty stays empty).
  String backspace(String current) {
    if (current.isEmpty) {
      return '';
    }
    return current.substring(0, current.length - 1);
  }

  /// Clears entire expression to `''`.
  String clear() => '';

  /// Collapses a valid positive expression into a canonical editable decimal string.
  /// Returns [current] unchanged if evaluation fails or result `<= 0`.
  String collapseEquals(
    String current, {
    required String currencyCode,
    bool trimTrailingZeros = true,
  }) {
    final eval = evaluate(current, currencyCode: currencyCode);
    if (!eval.isValidPositive) {
      return current;
    }
    return formatMinorForInput(
      eval.resultMinor!,
      currencyCode: currencyCode,
      trimTrailingZeros: trimTrailingZeros,
    );
  }

  /// Formats integer minor units back to editable plain decimal text without
  /// symbols or thousands separators (strictly integer `~/` and `%`, ZERO floats).
  String formatMinorForInput(
    int amountMinor, {
    required String currencyCode,
    bool trimTrailingZeros = true,
  }) {
    final info = CurrencyRegistry.of(currencyCode);
    final sign = amountMinor < 0 ? '-' : '';
    final absBig = BigInt.from(amountMinor).abs();

    if (info.minorUnits == 0) {
      return '$sign$absBig';
    }

    final scaleBig = BigInt.from(info.scaleFactor);
    final whole = absBig ~/ scaleBig;
    var frac = (absBig % scaleBig).toString().padLeft(info.minorUnits, '0');
    if (trimTrailingZeros) {
      frac = frac.replaceFirst(_trailingZerosPattern, '');
      if (frac.isEmpty) {
        return '$sign$whole';
      }
    }
    return '$sign$whole.$frac';
  }

  ({BigInt? minor, ArithmeticInputError? error}) _parseOperand(
    String token, {
    required int minorUnits,
    required BigInt scaleBig,
  }) {
    final dotParts = token.split('.');
    if (dotParts.length > 2) {
      return (minor: null, error: ArithmeticInputError.invalidSyntax);
    }

    final intPart = dotParts[0];
    final fracPart = dotParts.length == 2 ? dotParts[1] : '';

    if (intPart.isEmpty && fracPart.isEmpty) {
      return (minor: null, error: ArithmeticInputError.invalidSyntax);
    }
    if (intPart.isNotEmpty && !_digitsOnlyPattern.hasMatch(intPart)) {
      return (minor: null, error: ArithmeticInputError.invalidSyntax);
    }
    if (fracPart.isNotEmpty && !_digitsOnlyPattern.hasMatch(fracPart)) {
      return (minor: null, error: ArithmeticInputError.invalidSyntax);
    }
    if (fracPart.length > minorUnits) {
      return (minor: null, error: ArithmeticInputError.tooManyDecimals);
    }

    final intBig = intPart.isEmpty ? BigInt.zero : BigInt.parse(intPart);
    final paddedFrac = fracPart.padRight(minorUnits, '0');
    final fracBig = paddedFrac.isEmpty ? BigInt.zero : BigInt.parse(paddedFrac);
    final minor = intBig * scaleBig + fracBig;
    return (minor: minor, error: null);
  }

  String _trailingOperand(String current) {
    final lastPlus = current.lastIndexOf('+');
    final lastMinus = current.lastIndexOf('-');
    final lastOp = lastPlus > lastMinus ? lastPlus : lastMinus;
    return lastOp < 0 ? current : current.substring(lastOp + 1);
  }
}
