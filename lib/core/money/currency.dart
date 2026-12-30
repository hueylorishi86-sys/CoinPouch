import 'package:flutter/foundation.dart' show immutable;

import 'money_exceptions.dart';

export 'money_exceptions.dart';

/// Immutable ISO 4217 currency metadata.
@immutable
final class CurrencyInfo {
  const CurrencyInfo({
    required this.code,
    required this.symbol,
    required this.minorUnits,
    required this.englishName,
    required this.chineseName,
  });

  /// Uppercase 3-letter ISO 4217 code.
  final String code;
  final String symbol;

  /// Decimal exponent: 0 (JPY/KRW/VND), 2 (CNY/USD/EUR/GBP/...), 3 (KWD).
  final int minorUnits;
  final String englishName;
  final String chineseName;

  /// Integer scale factor 10^minorUnits (1, 100, or 1000). Never double.
  int get scaleFactor => switch (minorUnits) {
    0 => 1,
    2 => 100,
    3 => 1000,
    _ => throw StateError('Unsupported minorUnits: $minorUnits'),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CurrencyInfo &&
          other.code == code &&
          other.symbol == symbol &&
          other.minorUnits == minorUnits &&
          other.englishName == englishName &&
          other.chineseName == chineseName;

  @override
  int get hashCode => Object.hash(code, symbol, minorUnits, englishName, chineseName);

  @override
  String toString() => 'CurrencyInfo($code, minorUnits: $minorUnits)';
}

/// Registry of supported ISO 4217 currencies.
abstract final class CurrencyRegistry {
  static const Map<String, CurrencyInfo> all = {
    'CNY': CurrencyInfo(
      code: 'CNY',
      symbol: '¥',
      minorUnits: 2,
      englishName: 'Chinese Yuan',
      chineseName: '人民币',
    ),
    'USD': CurrencyInfo(
      code: 'USD',
      symbol: r'$',
      minorUnits: 2,
      englishName: 'US Dollar',
      chineseName: '美元',
    ),
    'EUR': CurrencyInfo(
      code: 'EUR',
      symbol: '€',
      minorUnits: 2,
      englishName: 'Euro',
      chineseName: '欧元',
    ),
    'GBP': CurrencyInfo(
      code: 'GBP',
      symbol: '£',
      minorUnits: 2,
      englishName: 'British Pound',
      chineseName: '英镑',
    ),
    'JPY': CurrencyInfo(
      code: 'JPY',
      symbol: '¥',
      minorUnits: 0,
      englishName: 'Japanese Yen',
      chineseName: '日元',
    ),
    'KRW': CurrencyInfo(
      code: 'KRW',
      symbol: '₩',
      minorUnits: 0,
      englishName: 'South Korean Won',
      chineseName: '韩元',
    ),
    'HKD': CurrencyInfo(
      code: 'HKD',
      symbol: r'HK$',
      minorUnits: 2,
      englishName: 'Hong Kong Dollar',
      chineseName: '港币',
    ),
    'TWD': CurrencyInfo(
      code: 'TWD',
      symbol: r'NT$',
      minorUnits: 2,
      englishName: 'New Taiwan Dollar',
      chineseName: '新台币',
    ),
    'SGD': CurrencyInfo(
      code: 'SGD',
      symbol: r'S$',
      minorUnits: 2,
      englishName: 'Singapore Dollar',
      chineseName: '新加坡元',
    ),
    'AUD': CurrencyInfo(
      code: 'AUD',
      symbol: r'A$',
      minorUnits: 2,
      englishName: 'Australian Dollar',
      chineseName: '澳元',
    ),
    'CAD': CurrencyInfo(
      code: 'CAD',
      symbol: r'C$',
      minorUnits: 2,
      englishName: 'Canadian Dollar',
      chineseName: '加元',
    ),
    'CHF': CurrencyInfo(
      code: 'CHF',
      symbol: 'CHF',
      minorUnits: 2,
      englishName: 'Swiss Franc',
      chineseName: '瑞士法郎',
    ),
    'MYR': CurrencyInfo(
      code: 'MYR',
      symbol: 'RM',
      minorUnits: 2,
      englishName: 'Malaysian Ringgit',
      chineseName: '马来西亚林吉特',
    ),
    'THB': CurrencyInfo(
      code: 'THB',
      symbol: '฿',
      minorUnits: 2,
      englishName: 'Thai Baht',
      chineseName: '泰铢',
    ),
    'VND': CurrencyInfo(
      code: 'VND',
      symbol: '₫',
      minorUnits: 0,
      englishName: 'Vietnamese Dong',
      chineseName: '越南盾',
    ),
    'KWD': CurrencyInfo(
      code: 'KWD',
      symbol: 'KD',
      minorUnits: 3,
      englishName: 'Kuwaiti Dinar',
      chineseName: '科威特第纳尔',
    ),
  };

  /// Case-insensitive lookup; throws [UnsupportedCurrencyException] if unknown.
  static CurrencyInfo of(String code) {
    final info = tryOf(code);
    if (info == null) {
      throw UnsupportedCurrencyException(code);
    }
    return info;
  }

  /// Case-insensitive lookup returning `null` if [code] is unsupported.
  static CurrencyInfo? tryOf(String code) {
    final normalized = code.trim().toUpperCase();
    return all[normalized];
  }

  /// Returns `true` if [code] is supported (case-insensitive).
  static bool isSupported(String code) => tryOf(code) != null;
}
