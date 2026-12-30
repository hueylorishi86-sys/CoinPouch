/// Pure-Dart matcher recognizing savings-jar transactions (Alipay 小荷包,
/// WeChat 存钱罐 / 零钱通, Bank 小荷包-自动攒/转入/转出) across imported bill
/// statements.
///
/// Strictly zero Flutter UI imports and zero floating-point arithmetic.
library;

import '../../../core/domain/enums.dart';

/// How an imported bill row interacts with Piggy Bank (`小钱兜`).
enum PiggyBankImportKind {
  /// Savings transfer INTO a jar (e.g. `支付宝小荷包-自动攒`, `小荷包-转入`).
  /// Commits to `savings_jar_entries(kind: 'deposit')` and does NOT inflate
  /// daily ledger expenses.
  deposit,

  /// Withdrawal OUT of a jar (e.g. `支付宝小荷包-转出`, `转出到银行卡`).
  /// Commits to `savings_jar_entries(kind: 'withdraw')` and does NOT inflate
  /// daily ledger income.
  withdraw,

  /// Real consumption paid directly FROM a savings jar (e.g. Alipay `不计收支`
  /// + `交易成功` with `收/付款方式` = `支付宝小荷包(?私房钱)&...`).
  /// Commits BOTH as a real `LedgerTransaction` expense AND a linked
  /// `savings_jar_entries(kind: 'spend')` deduction!
  spendFromJar,
}

/// Deterministic match result produced by [PiggyBankBillMatcher].
final class PiggyBankBillMatch {
  const PiggyBankBillMatch({
    required this.kind,
    required this.jarName,
  });

  final PiggyBankImportKind kind;
  final String jarName;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PiggyBankBillMatch &&
          other.kind == kind &&
          other.jarName == jarName;

  @override
  int get hashCode => Object.hash(kind, jarName);

  @override
  String toString() => 'PiggyBankBillMatch(kind: ${kind.name}, jarName: $jarName)';
}

/// Stateless pure-Dart recognizer for savings-jar rows in Alipay, WeChat, and
/// Bank statements.
abstract final class PiggyBankBillMatcher {
  static const String defaultAlipayJarName = '支付宝小荷包';
  static const String defaultWeChatJarName = '存钱罐';
  static const String defaultLingqiantongJarName = '零钱通';

  static final RegExp _xiaohebaoParenRegex = RegExp(
    r'(?:支付宝)?小荷包\s*[(（]\s*([^)）]+?)\s*[)）]',
  );

  static final RegExp _piggyParenRegex = RegExp(
    r'(?:存钱罐|心愿储蓄|蚂蚁星愿)\s*[(（]\s*([^)）]+?)\s*[)）]',
  );

  /// Leading/trailing corrupted emoji placeholders (`?`, `？`, `\uFFFD`) and
  /// whitespace left behind when GBK CSV exports strip emoji bytes.
  static final RegExp _leadingCorruptionRegex = RegExp(
    r'^[\s\u00A0\u3000?？\uFFFD·・\-_]+',
  );
  static final RegExp _trailingCorruptionRegex = RegExp(
    r'[\s\u00A0\u3000?？\uFFFD]+$',
  );

  static const List<String> _closedOrRefundedStatuses = <String>[
    '交易关闭',
    '订单关闭',
    '已关闭',
    '退款成功',
    '已全额退款',
    '全额退款',
    '已退款',
    '已撤销',
    '已退还',
    '对方已退还',
  ];

  static const List<String> _withdrawKeywords = <String>[
    '小荷包-转出',
    '小荷包转出',
    '存钱罐-转出',
    '存钱罐转出',
    '零钱通-转出',
    '零钱通转出',
    '转出到银行卡',
    '转出到余额',
  ];

  static const List<String> _depositKeywords = <String>[
    '小荷包-自动攒',
    '小荷包自动攒',
    '小荷包-转入',
    '小荷包转入',
    '存钱罐-转入',
    '存钱罐转入',
    '存钱罐-自动攒',
    '零钱通-转入',
    '零钱通转入',
    '心愿储蓄-转入',
    '蚂蚁星愿-转入',
  ];

  /// Cleans corrupted GBK emoji placeholders (e.g. `'??攒钱去旅行'` -> `'攒钱去旅行'`,
  /// `'?私房钱'` -> `'私房钱'`) and safely truncates to <= 80 code units.
  static String cleanJarName(
    String raw, {
    String fallback = defaultAlipayJarName,
  }) {
    var cleaned = raw.trim();
    cleaned = cleaned.replaceFirst(_leadingCorruptionRegex, '');
    cleaned = cleaned.replaceFirst(_trailingCorruptionRegex, '');
    cleaned = cleaned.trim();
    if (cleaned.isEmpty) {
      return fallback;
    }
    return _truncate(cleaned, 80);
  }

  /// Extracts a cleaned jar name from strings like
  /// `'支付宝小荷包(??攒钱去旅行)'` or `'支付宝小荷包(?私房钱)&闪购支付红包'`.
  static String? extractXiaohebaoJarName(String text) {
    final match = _xiaohebaoParenRegex.firstMatch(text);
    if (match != null) {
      final cleaned = cleanJarName(match.group(1)!, fallback: '');
      if (cleaned.isNotEmpty) {
        return cleaned;
      }
    }
    final piggyMatch = _piggyParenRegex.firstMatch(text);
    if (piggyMatch != null) {
      final cleaned = cleanJarName(piggyMatch.group(1)!, fallback: '');
      if (cleaned.isNotEmpty) {
        return cleaned;
      }
    }
    return null;
  }

  /// Evaluates a single Alipay statement row for Piggy Bank auto-recognition.
  static PiggyBankBillMatch? matchAlipayRow({
    required String counterparty,
    required String product,
    required String direction,
    required String paymentMethod,
    required String status,
    String category = '',
    String notes = '',
  }) {
    final trimmedStatus = status.trim();
    if (category.trim() == '退款' || _isClosedOrRefunded(trimmedStatus)) {
      return null;
    }

    final trimmedDir = direction.trim();
    final cp = counterparty.trim();
    final prod = product.trim();
    final pay = paymentMethod.trim();
    final combinedTarget = '$cp $prod $notes';

    final isJarTransferTarget =
        cp.contains('小荷包') ||
        prod.contains('小荷包') ||
        cp.contains('存钱罐') ||
        prod.contains('存钱罐');

    if (isJarTransferTarget) {
      // Skip yield/interest payouts so they remain normal investment income.
      if ((prod.contains('收益') || prod.contains('利息')) &&
          !prod.contains('转入') &&
          !prod.contains('转出') &&
          !prod.contains('自动攒')) {
        return null;
      }

      final jarName =
          extractXiaohebaoJarName('$cp $prod $pay') ??
          (combinedTarget.contains('存钱罐')
              ? defaultWeChatJarName
              : defaultAlipayJarName);

      // 1. Explicit withdraw from jar.
      if (_containsAny(prod, _withdrawKeywords) ||
          _containsAny(combinedTarget, _withdrawKeywords) ||
          (trimmedDir == '收入' &&
              (cp.contains('小荷包') || cp.contains('存钱罐')))) {
        return PiggyBankBillMatch(
          kind: PiggyBankImportKind.withdraw,
          jarName: jarName,
        );
      }

      // 2. Explicit deposit / auto-save into jar.
      if (_containsAny(prod, _depositKeywords) ||
          _containsAny(combinedTarget, _depositKeywords) ||
          prod.contains('自动攒') ||
          ((trimmedDir == '支出' || trimmedDir == '不计收支') &&
              (cp.contains('小荷包') || cp.contains('存钱罐')))) {
        return PiggyBankBillMatch(
          kind: PiggyBankImportKind.deposit,
          jarName: jarName,
        );
      }
    }

    // 3. Direct purchase funded by a savings jar (often marked `不计收支` + `交易成功`).
    if (pay.contains('小荷包') &&
        (trimmedDir == '不计收支' || trimmedDir == '支出') &&
        (trimmedStatus.isEmpty ||
            trimmedStatus.contains('成功') ||
            trimmedStatus.contains('完成'))) {
      final jarName =
          extractXiaohebaoJarName(pay) ?? defaultAlipayJarName;
      return PiggyBankBillMatch(
        kind: PiggyBankImportKind.spendFromJar,
        jarName: jarName,
      );
    }

    return null;
  }

  /// Evaluates a single Bank statement row (CSV/XLSX/PDF) for Piggy Bank
  /// deposit or withdrawal patterns.
  static PiggyBankBillMatch? matchBankRow({
    required String summary,
    String merchant = '',
    String notes = '',
    LedgerTransactionType? direction,
  }) {
    final combined = '$summary $merchant $notes'.trim();
    if (combined.isEmpty) {
      return null;
    }

    final fallbackJar = combined.contains('零钱通')
        ? defaultLingqiantongJarName
        : (combined.contains('存钱罐')
              ? defaultWeChatJarName
              : defaultAlipayJarName);

    // 1. Explicit withdraw keywords.
    if (_containsAny(combined, _withdrawKeywords)) {
      final jarName = extractXiaohebaoJarName(combined) ?? fallbackJar;
      return PiggyBankBillMatch(
        kind: PiggyBankImportKind.withdraw,
        jarName: jarName,
      );
    }

    // 2. Explicit deposit / auto-save keywords.
    if (_containsAny(combined, _depositKeywords)) {
      final jarName = extractXiaohebaoJarName(combined) ?? fallbackJar;
      return PiggyBankBillMatch(
        kind: PiggyBankImportKind.deposit,
        jarName: jarName,
      );
    }

    // 3. Generic `小荷包` / `存钱罐` row on bank statement with clear sign.
    if (combined.contains('小荷包') || combined.contains('存钱罐')) {
      final jarName = extractXiaohebaoJarName(combined) ?? fallbackJar;
      if (direction == LedgerTransactionType.income) {
        return PiggyBankBillMatch(
          kind: PiggyBankImportKind.withdraw,
          jarName: jarName,
        );
      }
      if (direction == LedgerTransactionType.expense) {
        return PiggyBankBillMatch(
          kind: PiggyBankImportKind.deposit,
          jarName: jarName,
        );
      }
    }

    return null;
  }

  /// Evaluates a WeChat Pay statement row for savings-jar patterns.
  static PiggyBankBillMatch? matchWeChatRow({
    required String txType,
    required String counterparty,
    required String product,
    required String direction,
    required String status,
  }) {
    if (_isClosedOrRefunded(status.trim())) {
      return null;
    }
    final combined = '$txType $counterparty $product';
    if (!combined.contains('存钱罐') && !combined.contains('小荷包')) {
      return null;
    }
    final fallback =
        combined.contains('小荷包') ? defaultAlipayJarName : defaultWeChatJarName;
    final jarName = extractXiaohebaoJarName(combined) ?? fallback;
    if (_containsAny(combined, _withdrawKeywords) || direction.trim() == '收入') {
      return PiggyBankBillMatch(
        kind: PiggyBankImportKind.withdraw,
        jarName: jarName,
      );
    }
    if (_containsAny(combined, _depositKeywords) ||
        combined.contains('自动攒') ||
        direction.trim() == '支出') {
      return PiggyBankBillMatch(
        kind: PiggyBankImportKind.deposit,
        jarName: jarName,
      );
    }
    return null;
  }

  static bool _isClosedOrRefunded(String status) {
    for (final keyword in _closedOrRefundedStatuses) {
      if (status.contains(keyword)) {
        return true;
      }
    }
    return false;
  }

  static bool _containsAny(String haystack, List<String> needles) {
    for (final needle in needles) {
      if (haystack.contains(needle)) {
        return true;
      }
    }
    return false;
  }

  static String _truncate(String input, int maxCodeUnits) {
    if (input.length <= maxCodeUnits) {
      return input;
    }
    final buffer = StringBuffer();
    var codeUnits = 0;
    for (final rune in input.runes) {
      final char = String.fromCharCode(rune);
      if (codeUnits + char.length > maxCodeUnits) {
        break;
      }
      buffer.write(char);
      codeUnits += char.length;
    }
    return buffer.toString();
  }
}
