import 'package:drift/drift.dart';

@DataClassName('ExchangeRateRow')
class ExchangeRates extends Table {
  @override
  String get tableName => 'exchange_rates';

  /// Source ISO 4217 code (e.g. 'USD').
  TextColumn get fromCurrency => text().withLength(min: 3, max: 3)();

  /// Target ISO 4217 code (e.g. 'CNY').
  TextColumn get toCurrency => text().withLength(min: 3, max: 3)();

  /// 1 unit of fromCurrency = (rateMicros / 1_000_000) units of toCurrency.
  IntColumn get rateMicros => integer()();

  BoolColumn get isUserOverride => boolean().withDefault(const Constant(false))();

  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {fromCurrency, toCurrency};

  @override
  List<String> get customConstraints => const [
    'CHECK (length(from_currency) = 3)',
    'CHECK (length(to_currency) = 3)',
    'CHECK (rate_micros > 0)',
  ];
}
