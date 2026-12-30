/// Pure-Dart domain models and integer-only balance/progress summaries for the
/// Piggy Bank (`小钱兜` / 存钱罐) feature.
///
/// Strictly zero floating-point monetary arithmetic (`int amountMinor` +
/// [BigInt] + [Money]) and ZERO Flutter UI imports.
library;

import '../../../core/domain/domain.dart';
import '../../../core/money/money.dart';

const Object _unset = Object();

/// Persisted entry kind inside `savings_jar_entries.kind`.
enum SavingsJarKind {
  deposit('deposit'),
  withdraw('withdraw'),
  spend('spend');

  const SavingsJarKind(this.dbValue);

  final String dbValue;

  bool get isInflow => this == SavingsJarKind.deposit;
  bool get isOutflow =>
      this == SavingsJarKind.withdraw || this == SavingsJarKind.spend;

  static SavingsJarKind fromDbValue(String value) => switch (value) {
    'deposit' => SavingsJarKind.deposit,
    'withdraw' => SavingsJarKind.withdraw,
    'spend' => SavingsJarKind.spend,
    _ => throw ArgumentError.value(value, 'value', 'Unknown SavingsJarKind'),
  };
}

/// Thrown when a manual withdrawal or spend exceeds the jar's current integer
/// balance.
final class InsufficientJarBalanceException extends DomainException {
  const InsufficientJarBalanceException({
    required this.jarId,
    required this.availableMinor,
    required this.requestedMinor,
    required this.currency,
  }) : super('Insufficient savings jar balance.');

  final String jarId;
  final int availableMinor;
  final int requestedMinor;
  final String currency;

  Money get available => Money(amountMinor: availableMinor, currencyCode: currency);
  Money get requested => Money(amountMinor: requestedMinor, currencyCode: currency);

  @override
  String get message =>
      'Jar "$jarId" balance (${available.format()}) is less than requested (${requested.format()}).';
}

/// Immutable domain entity for a single savings jar (`savings_jars`).
final class SavingsJar {
  const SavingsJar({
    required this.id,
    required this.name,
    this.iconKey = 'piggy',
    this.colorKey = 'emerald',
    this.targetAmountMinor,
    this.currency = 'CNY',
    this.archived = false,
    this.sortOrder = 0,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });

  final String id;
  final String name;
  final String iconKey;
  final String colorKey;
  final int? targetAmountMinor;
  final String currency;
  final bool archived;
  final int sortOrder;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;

  Money? get targetAmount => targetAmountMinor == null
      ? null
      : Money(amountMinor: targetAmountMinor!, currencyCode: currency);

  SavingsJar copyWith({
    String? id,
    String? name,
    String? iconKey,
    String? colorKey,
    Object? targetAmountMinor = _unset,
    String? currency,
    bool? archived,
    int? sortOrder,
    DateTime? createdAtUtc,
    DateTime? updatedAtUtc,
  }) {
    return SavingsJar(
      id: id ?? this.id,
      name: name ?? this.name,
      iconKey: iconKey ?? this.iconKey,
      colorKey: colorKey ?? this.colorKey,
      targetAmountMinor: identical(targetAmountMinor, _unset)
          ? this.targetAmountMinor
          : targetAmountMinor as int?,
      currency: currency ?? this.currency,
      archived: archived ?? this.archived,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SavingsJar &&
          other.id == id &&
          other.name == name &&
          other.iconKey == iconKey &&
          other.colorKey == colorKey &&
          other.targetAmountMinor == targetAmountMinor &&
          other.currency == currency &&
          other.archived == archived &&
          other.sortOrder == sortOrder &&
          other.createdAtUtc == createdAtUtc &&
          other.updatedAtUtc == updatedAtUtc;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    iconKey,
    colorKey,
    targetAmountMinor,
    currency,
    archived,
    sortOrder,
    createdAtUtc,
    updatedAtUtc,
  );

  @override
  String toString() =>
      'SavingsJar(id: $id, name: $name, currency: $currency, target: $targetAmountMinor, archived: $archived)';
}

/// Immutable domain entity for a single savings jar transaction
/// (`savings_jar_entries`).
final class SavingsJarEntry {
  const SavingsJarEntry({
    required this.id,
    required this.jarId,
    required this.kind,
    required this.amountMinor,
    required this.currency,
    required this.occurredAtUtc,
    this.title = '',
    this.notes = '',
    this.linkedLedgerTxId,
    this.importBatchId,
    this.externalTxId,
    this.importFingerprint,
    required this.createdAtUtc,
  });

  final String id;
  final String jarId;
  final SavingsJarKind kind;
  final int amountMinor;
  final String currency;
  final DateTime occurredAtUtc;
  final String title;
  final String notes;
  final String? linkedLedgerTxId;
  final String? importBatchId;
  final String? externalTxId;
  final String? importFingerprint;
  final DateTime createdAtUtc;

  Money get amount => Money(amountMinor: amountMinor, currencyCode: currency);

  SavingsJarEntry copyWith({
    String? id,
    String? jarId,
    SavingsJarKind? kind,
    int? amountMinor,
    String? currency,
    DateTime? occurredAtUtc,
    String? title,
    String? notes,
    Object? linkedLedgerTxId = _unset,
    Object? importBatchId = _unset,
    Object? externalTxId = _unset,
    Object? importFingerprint = _unset,
    DateTime? createdAtUtc,
  }) {
    return SavingsJarEntry(
      id: id ?? this.id,
      jarId: jarId ?? this.jarId,
      kind: kind ?? this.kind,
      amountMinor: amountMinor ?? this.amountMinor,
      currency: currency ?? this.currency,
      occurredAtUtc: occurredAtUtc ?? this.occurredAtUtc,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      linkedLedgerTxId: identical(linkedLedgerTxId, _unset)
          ? this.linkedLedgerTxId
          : linkedLedgerTxId as String?,
      importBatchId: identical(importBatchId, _unset)
          ? this.importBatchId
          : importBatchId as String?,
      externalTxId: identical(externalTxId, _unset)
          ? this.externalTxId
          : externalTxId as String?,
      importFingerprint: identical(importFingerprint, _unset)
          ? this.importFingerprint
          : importFingerprint as String?,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SavingsJarEntry &&
          other.id == id &&
          other.jarId == jarId &&
          other.kind == kind &&
          other.amountMinor == amountMinor &&
          other.currency == currency &&
          other.occurredAtUtc == occurredAtUtc &&
          other.title == title &&
          other.notes == notes &&
          other.linkedLedgerTxId == linkedLedgerTxId &&
          other.importBatchId == importBatchId &&
          other.externalTxId == externalTxId &&
          other.importFingerprint == importFingerprint &&
          other.createdAtUtc == createdAtUtc;

  @override
  int get hashCode => Object.hash(
    id,
    jarId,
    kind,
    amountMinor,
    currency,
    occurredAtUtc,
    title,
    notes,
    linkedLedgerTxId,
    importBatchId,
    externalTxId,
    importFingerprint,
    createdAtUtc,
  );

  @override
  String toString() =>
      'SavingsJarEntry(id: $id, jarId: $jarId, kind: ${kind.dbValue}, amount: $amountMinor $currency)';
}

/// Exact integer balance & goal-progress snapshot for a single [SavingsJar].
///
/// Strictly zero `double` math: [progressPermille] (`0..1000`) is computed via
/// [BigInt] integer division.
final class SavingsJarSummary {
  const SavingsJarSummary({
    required this.jar,
    required this.balanceMinor,
    required this.totalDepositedMinor,
    required this.totalOutflowMinor,
    required this.entryCount,
    required this.progressPermille,
  });

  factory SavingsJarSummary.compute({
    required SavingsJar jar,
    required int balanceMinor,
    required int totalDepositedMinor,
    required int totalOutflowMinor,
    required int entryCount,
  }) {
    return SavingsJarSummary(
      jar: jar,
      balanceMinor: balanceMinor,
      totalDepositedMinor: totalDepositedMinor,
      totalOutflowMinor: totalOutflowMinor,
      entryCount: entryCount,
      progressPermille: computeProgressPermille(
        balanceMinor: balanceMinor,
        targetAmountMinor: jar.targetAmountMinor,
      ),
    );
  }

  final SavingsJar jar;
  final int balanceMinor;
  final int totalDepositedMinor;
  final int totalOutflowMinor;
  final int entryCount;

  /// Goal progress in permille (`0..1000`, where `1000` == `100.0%`).
  final int progressPermille;

  Money get balance => Money(amountMinor: balanceMinor, currencyCode: jar.currency);
  Money get totalDeposited =>
      Money(amountMinor: totalDepositedMinor, currencyCode: jar.currency);
  Money get totalOutflow =>
      Money(amountMinor: totalOutflowMinor, currencyCode: jar.currency);
  Money? get targetAmount => jar.targetAmount;

  bool get hasGoal =>
      jar.targetAmountMinor != null && jar.targetAmountMinor! > 0;

  bool get isGoalReached =>
      hasGoal && balanceMinor >= jar.targetAmountMinor!;

  Money? get remainingToTarget {
    final target = jar.targetAmountMinor;
    if (target == null || target <= 0) {
      return null;
    }
    final remaining = target - balanceMinor;
    return Money(
      amountMinor: remaining > 0 ? remaining : 0,
      currencyCode: jar.currency,
    );
  }

  /// Pure [BigInt] goal progress calculation (`0..1000`), ZERO floating point.
  static int computeProgressPermille({
    required int balanceMinor,
    required int? targetAmountMinor,
  }) {
    if (targetAmountMinor == null || targetAmountMinor <= 0 || balanceMinor <= 0) {
      return 0;
    }
    final permille =
        (BigInt.from(balanceMinor) * BigInt.from(1000)) ~/
        BigInt.from(targetAmountMinor);
    if (permille >= BigInt.from(1000)) {
      return 1000;
    }
    return permille.toInt();
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SavingsJarSummary &&
          other.jar == jar &&
          other.balanceMinor == balanceMinor &&
          other.totalDepositedMinor == totalDepositedMinor &&
          other.totalOutflowMinor == totalOutflowMinor &&
          other.entryCount == entryCount &&
          other.progressPermille == progressPermille;

  @override
  int get hashCode => Object.hash(
    jar,
    balanceMinor,
    totalDepositedMinor,
    totalOutflowMinor,
    entryCount,
    progressPermille,
  );

  @override
  String toString() =>
      'SavingsJarSummary(jar: ${jar.name}, balance: $balanceMinor ${jar.currency}, progress: $progressPermille‰)';
}

/// Aggregated Piggy Bank overview across all jars.
final class PiggyBankOverview {
  const PiggyBankOverview({
    required this.jars,
    required this.totalSavedByCurrency,
    required this.totalEntryCount,
  });

  factory PiggyBankOverview.fromSummaries(List<SavingsJarSummary> summaries) {
    final totals = Money.sumByCurrency(summaries.map((s) => s.balance));
    var entryCount = 0;
    for (final summary in summaries) {
      entryCount += summary.entryCount;
    }
    return PiggyBankOverview(
      jars: List<SavingsJarSummary>.unmodifiable(summaries),
      totalSavedByCurrency: totals,
      totalEntryCount: entryCount,
    );
  }

  static const PiggyBankOverview empty = PiggyBankOverview(
    jars: <SavingsJarSummary>[],
    totalSavedByCurrency: <String, Money>{},
    totalEntryCount: 0,
  );

  final List<SavingsJarSummary> jars;
  final Map<String, Money> totalSavedByCurrency;
  final int totalEntryCount;

  int get totalJarCount => jars.length;

  Money totalSavedIn(String currencyCode) {
    final code = CurrencyRegistry.of(currencyCode).code;
    return totalSavedByCurrency[code] ?? Money.zero(code);
  }

  /// Sums all saved jar balances converted into [targetCurrency] using pure
  /// integer [Money.convertTo] and [BigInt] accumulation (ZERO floating point).
  ///
  /// Same-currency balances are added directly. Foreign-currency balances are
  /// converted via [rateLookup]; currencies with no available rate (or zero
  /// balance) are skipped instead of throwing.
  Money totalSavedConverted(
    String targetCurrency, {
    ExchangeRate? Function(String from, String to)? rateLookup,
  }) {
    final targetCode = CurrencyRegistry.of(targetCurrency).code;
    var totalMinor = BigInt.zero;
    final maxMinor = BigInt.from(Money.maxSafeMinor);

    for (final entry in totalSavedByCurrency.entries) {
      final money = entry.value;
      if (money.isZero) {
        continue;
      }
      final sourceCode = CurrencyRegistry.of(entry.key).code;
      if (sourceCode == targetCode) {
        totalMinor += BigInt.from(money.amountMinor);
      } else {
        final rate = rateLookup?.call(sourceCode, targetCode);
        if (rate == null) {
          continue;
        }
        final converted = money.convertTo(targetCode, rate);
        totalMinor += BigInt.from(converted.amountMinor);
      }
      if (totalMinor.abs() > maxMinor) {
        throw const MoneyOverflowException();
      }
    }

    return Money(amountMinor: totalMinor.toInt(), currencyCode: targetCode);
  }

  /// Returns `true` if any jar has a non-zero balance in a currency other than
  /// [targetCurrency].
  bool hasForeignCurrencies(String targetCurrency) {
    final targetCode = CurrencyRegistry.of(targetCurrency).code;
    return jars.any(
      (summary) =>
          summary.balanceMinor != 0 &&
          CurrencyRegistry.of(summary.jar.currency).code != targetCode,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! PiggyBankOverview ||
        other.totalEntryCount != totalEntryCount ||
        other.jars.length != jars.length ||
        other.totalSavedByCurrency.length != totalSavedByCurrency.length) {
      return false;
    }
    for (var i = 0; i < jars.length; i++) {
      if (other.jars[i] != jars[i]) {
        return false;
      }
    }
    for (final entry in totalSavedByCurrency.entries) {
      if (other.totalSavedByCurrency[entry.key] != entry.value) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    Object.hashAll(jars),
    Object.hashAll(
      totalSavedByCurrency.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    totalEntryCount,
  );

  @override
  String toString() =>
      'PiggyBankOverview(jars: ${jars.length}, totals: $totalSavedByCurrency, entries: $totalEntryCount)';
}
