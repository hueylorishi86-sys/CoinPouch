import 'package:coinpouch/core/money/money.dart';

const Map<String, int> _cnDigits = {
  '零': 0,
  '〇': 0,
  '壹': 1,
  '贰': 2,
  '貳': 2,
  '貮': 2,
  '叁': 3,
  '參': 3,
  '叄': 3,
  '参': 3,
  '肆': 4,
  '伍': 5,
  '陆': 6,
  '陸': 6,
  '柒': 7,
  '捌': 8,
  '玖': 9,
};

const Map<String, int> _cnSmallUnits = {
  '拾': 10,
  '佰': 100,
  '仟': 1000,
};

const Map<String, int> _cnSectionUnits = {
  '万': 10000,
  '萬': 10000,
  '亿': 100000000,
  '億': 100000000,
};

final BigInt _maxSafeMinorBig = BigInt.from(Money.maxSafeMinor);
final BigInt _hundred = BigInt.from(100);

/// Pure integer parser for Chinese formal uppercase currency text:
/// e.g. `'壹佰贰拾捌元伍角整'` -> `12850` (fen), `'零元伍角捌分'` -> `58`.
///
/// Strictly uses integer / [BigInt] arithmetic (ZERO `double`).
/// Returns `null` if [text] cannot be parsed cleanly or overflows [Money.maxSafeMinor].
int? parseChineseUppercaseAmountMinor(String text) {
  var cleaned = text.replaceAll(RegExp(r'[\s\u00A0\u3000]+'), '');
  if (cleaned.isEmpty) {
    return null;
  }

  // Strip optional formal currency prefix like '人民币' or '⊗'.
  if (cleaned.startsWith('人民币')) {
    cleaned = cleaned.substring(3);
  }
  if (cleaned.startsWith('⊗') || cleaned.startsWith('¥') || cleaned.startsWith('￥')) {
    cleaned = cleaned.substring(1);
  }

  if (cleaned.isEmpty) {
    return null;
  }

  // Must contain at least one Chinese currency unit (元/圆/圓/角/分).
  final hasYuanMarker = cleaned.contains('元') || cleaned.contains('圆') || cleaned.contains('圓');
  final hasSubMarker = cleaned.contains('角') || cleaned.contains('分');
  if (!hasYuanMarker && !hasSubMarker) {
    return null;
  }

  // Split integer yuan section and fractional jiao/fen section.
  final yuanMatches = RegExp(r'[元圆圓]').allMatches(cleaned).toList();
  if (yuanMatches.length > 1) {
    return null;
  }

  final String yuanPart;
  final String subPart;
  if (yuanMatches.length == 1) {
    final idx = yuanMatches.single.start;
    yuanPart = cleaned.substring(0, idx);
    subPart = cleaned.substring(idx + 1);
    if (yuanPart.isEmpty) {
      return null;
    }
  } else {
    yuanPart = '';
    subPart = cleaned;
  }

  var totalFen = BigInt.zero;

  if (yuanPart.isNotEmpty) {
    final yuanBig = _parseYuanSection(yuanPart);
    if (yuanBig == null) {
      return null;
    }
    totalFen += yuanBig * _hundred;
  }

  if (subPart.isNotEmpty) {
    final subFen = _parseSubYuanSection(subPart, hasYuanPart: yuanPart.isNotEmpty);
    if (subFen == null) {
      return null;
    }
    totalFen += BigInt.from(subFen);
  }

  if (totalFen < BigInt.zero || totalFen > _maxSafeMinorBig) {
    return null;
  }
  return totalFen.toInt();
}

BigInt? _parseYuanSection(String yuanPart) {
  var total = BigInt.zero;
  var section = BigInt.zero;
  int? currentDigit;
  var sawAnyValidToken = false;

  for (final codeUnit in yuanPart.runes) {
    final ch = String.fromCharCode(codeUnit);

    final digit = _cnDigits[ch];
    if (digit != null) {
      sawAnyValidToken = true;
      if (digit == 0) {
        if (currentDigit != null) {
          return null;
        }
        continue;
      }
      if (currentDigit != null) {
        return null;
      }
      currentDigit = digit;
      continue;
    }

    final smallUnit = _cnSmallUnits[ch];
    if (smallUnit != null) {
      sawAnyValidToken = true;
      if (currentDigit == null) {
        // Formal Chinese allows implicit 1 before '拾' (e.g. '拾元整' = 10, '拾万元整' = 100000),
        // but rejects bare '佰'/'仟' without a preceding digit.
        if (smallUnit != 10) {
          return null;
        }
        section += BigInt.from(smallUnit);
      } else {
        section += BigInt.from(currentDigit) * BigInt.from(smallUnit);
        currentDigit = null;
      }
      continue;
    }

    final sectionUnit = _cnSectionUnits[ch];
    if (sectionUnit != null) {
      sawAnyValidToken = true;
      if (currentDigit != null) {
        section += BigInt.from(currentDigit);
        currentDigit = null;
      }
      if (sectionUnit == 100000000) {
        if (section == BigInt.zero && total == BigInt.zero) {
          return null;
        }
        total = (total + section) * BigInt.from(sectionUnit);
        section = BigInt.zero;
      } else {
        // 万
        if (section == BigInt.zero) {
          return null;
        }
        total += section * BigInt.from(sectionUnit);
        section = BigInt.zero;
      }
      continue;
    }

    // Any unrecognized character in the yuan part invalidates parsing.
    return null;
  }

  if (!sawAnyValidToken) {
    return null;
  }

  if (currentDigit != null) {
    section += BigInt.from(currentDigit);
  }
  total += section;
  return total;
}

int? _parseSubYuanSection(String rawSubPart, {required bool hasYuanPart}) {
  var sub = rawSubPart;
  if (sub.endsWith('整') || sub.endsWith('正')) {
    sub = sub.substring(0, sub.length - 1);
  }

  if (sub.isEmpty) {
    return hasYuanPart ? 0 : null;
  }

  var jiao = 0;
  var fen = 0;
  var seenJiao = false;
  var seenFen = false;
  var sawZero = false;
  var sawUnit = false;
  int? pendingDigit;

  for (final codeUnit in sub.runes) {
    final ch = String.fromCharCode(codeUnit);

    final digit = _cnDigits[ch];
    if (digit != null) {
      if (digit == 0) {
        if (pendingDigit != null) {
          return null;
        }
        sawZero = true;
        continue;
      }
      if (pendingDigit != null) {
        return null;
      }
      pendingDigit = digit;
      sawZero = false;
      continue;
    }

    if (ch == '角') {
      if (seenJiao || seenFen) {
        return null;
      }
      if (pendingDigit == null && !sawZero) {
        return null;
      }
      jiao = pendingDigit ?? 0;
      pendingDigit = null;
      sawZero = false;
      seenJiao = true;
      sawUnit = true;
      continue;
    }

    if (ch == '分') {
      if (seenFen) {
        return null;
      }
      if (pendingDigit == null && !sawZero) {
        return null;
      }
      fen = pendingDigit ?? 0;
      pendingDigit = null;
      sawZero = false;
      seenFen = true;
      sawUnit = true;
      continue;
    }

    // Unrecognized trailing/interior symbol.
    return null;
  }

  // Reject dangling digit without 角/分 (e.g. '壹佰元伍').
  if (pendingDigit != null) {
    return null;
  }

  if (!hasYuanPart && !sawUnit) {
    return null;
  }

  return jiao * 10 + fen;
}
