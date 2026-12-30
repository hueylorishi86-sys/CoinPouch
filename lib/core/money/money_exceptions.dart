/// Sealed hierarchy of domain exceptions thrown by currency, money, and
/// exchange rate operations.
sealed class MoneyException implements Exception {
  const MoneyException(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// Thrown when an ISO 4217 currency code is not in `CurrencyRegistry`.
final class UnsupportedCurrencyException extends MoneyException {
  const UnsupportedCurrencyException(this.currencyCode)
    : super('Unsupported ISO 4217 currency code: "$currencyCode".');

  final String currencyCode;
}

/// Thrown when two operands or an exchange rate do not match currencies.
final class CurrencyMismatchException extends MoneyException {
  const CurrencyMismatchException({
    required this.expectedCurrency,
    required this.actualCurrency,
    String? message,
  }) : super(
         message ?? 'Currency mismatch: expected $expectedCurrency, got $actualCurrency.',
       );

  final String expectedCurrency;
  final String actualCurrency;
}

/// Thrown when a decimal money or exchange-rate string cannot be parsed cleanly.
final class InvalidMoneyInputException extends MoneyException {
  const InvalidMoneyInputException(this.input, [String? reason])
    : super(
        reason == null
            ? 'Invalid monetary input: "$input".'
            : 'Invalid monetary input "$input": $reason',
      );

  final String input;
}

/// Thrown when an arithmetic operation exceeds safe integer bounds.
final class MoneyOverflowException extends MoneyException {
  const MoneyOverflowException([
    super.message = 'Monetary value exceeds safe integer bounds.',
  ]);
}

/// Thrown when a required currency pair exchange rate is unavailable.
final class MissingExchangeRateException extends MoneyException {
  const MissingExchangeRateException({
    required this.fromCurrency,
    required this.toCurrency,
  }) : super('Missing exchange rate from $fromCurrency to $toCurrency.');

  final String fromCurrency;
  final String toCurrency;
}
