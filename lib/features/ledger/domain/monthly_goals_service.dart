/// Pure-Dart integer domain models and evaluator for CoinPouch Monthly Goals
/// (`月度目标`).
///
/// Strictly zero floating-point math (`progressBps` in `0..10000` via [BigInt])
/// and zero network calls.
library;

import 'package:flutter/foundation.dart' show immutable, listEquals;

import '../../../core/domain/domain.dart';
import '../../piggy_bank/domain/piggy_bank_models.dart';

/// Supported monthly habit goal kinds.
enum MonthlyGoalKind {
  ledgerDaysLogged,
  budgetSafeStreak,
  monthlyBackupCompleted,
  savingsDepositCount,
}

/// Immutable definition of a single configurable monthly goal.
@immutable
final class MonthlyGoalDefinition {
  const MonthlyGoalDefinition({
    required this.id,
    required this.kind,
    required this.targetValue,
    required this.enabled,
  });

  final String id;
  final MonthlyGoalKind kind;
  final int targetValue;
  final bool enabled;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'kind': kind.name,
    'targetValue': targetValue,
    'enabled': enabled,
  };

  factory MonthlyGoalDefinition.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    if (rawId is! String || rawId.trim().isEmpty) {
      throw const FormatException('MonthlyGoalDefinition.id must be a non-empty String');
    }

    final rawKind = json['kind'];
    if (rawKind is! String) {
      throw const FormatException('MonthlyGoalDefinition.kind must be a String');
    }
    final kind = MonthlyGoalKind.values.byName(rawKind);

    final rawTarget = json['targetValue'];
    if (rawTarget is! int) {
      throw const FormatException('MonthlyGoalDefinition.targetValue must be an int');
    }
    final clampedTarget = rawTarget < 1 ? 1 : rawTarget;

    final rawEnabled = json['enabled'];
    if (rawEnabled is! bool) {
      throw const FormatException('MonthlyGoalDefinition.enabled must be a bool');
    }

    return MonthlyGoalDefinition(
      id: rawId.trim(),
      kind: kind,
      targetValue: clampedTarget,
      enabled: rawEnabled,
    );
  }

  MonthlyGoalDefinition copyWith({
    String? id,
    MonthlyGoalKind? kind,
    int? targetValue,
    bool? enabled,
  }) {
    return MonthlyGoalDefinition(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      targetValue: targetValue ?? this.targetValue,
      enabled: enabled ?? this.enabled,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MonthlyGoalDefinition &&
          other.id == id &&
          other.kind == kind &&
          other.targetValue == targetValue &&
          other.enabled == enabled;

  @override
  int get hashCode => Object.hash(id, kind, targetValue, enabled);

  @override
  String toString() =>
      'MonthlyGoalDefinition(id: $id, kind: ${kind.name}, targetValue: $targetValue, enabled: $enabled)';
}

/// Default monthly goal definitions shown on fresh installs or after reset.
const List<MonthlyGoalDefinition> kDefaultMonthlyGoalDefinitions =
    <MonthlyGoalDefinition>[
      MonthlyGoalDefinition(
        id: 'ledger_days_20',
        kind: MonthlyGoalKind.ledgerDaysLogged,
        targetValue: 20,
        enabled: true,
      ),
      MonthlyGoalDefinition(
        id: 'budget_streak_7',
        kind: MonthlyGoalKind.budgetSafeStreak,
        targetValue: 7,
        enabled: true,
      ),
      MonthlyGoalDefinition(
        id: 'monthly_backup_1',
        kind: MonthlyGoalKind.monthlyBackupCompleted,
        targetValue: 1,
        enabled: true,
      ),
      MonthlyGoalDefinition(
        id: 'piggy_deposits_3',
        kind: MonthlyGoalKind.savingsDepositCount,
        targetValue: 3,
        enabled: true,
      ),
    ];

/// Evaluated integer progress for a single enabled [MonthlyGoalDefinition].
@immutable
final class MonthlyGoalProgress {
  const MonthlyGoalProgress({
    required this.definition,
    required this.currentValue,
    required this.targetValue,
    required this.remainingValue,
    required this.progressBps,
    required this.isCompleted,
  });

  final MonthlyGoalDefinition definition;
  final int currentValue;
  final int targetValue;
  final int remainingValue;

  /// Exact integer completion progress in basis points (`0..10000`, where
  /// `10000` == `100.00%`), computed strictly without floating point.
  final int progressBps;
  final bool isCompleted;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MonthlyGoalProgress &&
          other.definition == definition &&
          other.currentValue == currentValue &&
          other.targetValue == targetValue &&
          other.remainingValue == remainingValue &&
          other.progressBps == progressBps &&
          other.isCompleted == isCompleted;

  @override
  int get hashCode => Object.hash(
    definition,
    currentValue,
    targetValue,
    remainingValue,
    progressBps,
    isCompleted,
  );

  @override
  String toString() =>
      'MonthlyGoalProgress(id: ${definition.id}, $currentValue/$targetValue, bps: $progressBps, done: $isCompleted)';
}

/// Aggregated monthly goals summary for a single calendar month `(year, month)`.
@immutable
final class MonthlyGoalsSummary {
  const MonthlyGoalsSummary({
    required this.year,
    required this.month,
    required this.goals,
    required this.completedCount,
    required this.totalCount,
    required this.overallProgressBps,
    required this.isMonthSettled,
    required this.daysRemainingInMonth,
  });

  final int year;
  final int month;
  final List<MonthlyGoalProgress> goals;
  final int completedCount;
  final int totalCount;

  /// Exact integer average progress across enabled [goals] in basis points
  /// (`0..10000`). Zero when [goals] is empty.
  final int overallProgressBps;

  /// True once the calendar month has passed relative to `todayLocal`
  /// (i.e. settled month-end snapshot; next month starts fresh at 0 with zero
  /// penalty).
  final bool isMonthSettled;

  /// Remaining calendar days after `todayLocal` inside `(year, month)`.
  /// `0` for settled past months or on the last day of the current month;
  /// full days-in-month for future months.
  final int daysRemainingInMonth;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MonthlyGoalsSummary &&
          other.year == year &&
          other.month == month &&
          listEquals(other.goals, goals) &&
          other.completedCount == completedCount &&
          other.totalCount == totalCount &&
          other.overallProgressBps == overallProgressBps &&
          other.isMonthSettled == isMonthSettled &&
          other.daysRemainingInMonth == daysRemainingInMonth;

  @override
  int get hashCode => Object.hash(
    year,
    month,
    Object.hashAll(goals),
    completedCount,
    totalCount,
    overallProgressBps,
    isMonthSettled,
    daysRemainingInMonth,
  );

  @override
  String toString() =>
      'MonthlyGoalsSummary($year-${month.toString().padLeft(2, '0')}, $completedCount/$totalCount, overallBps: $overallProgressBps, settled: $isMonthSettled)';
}

/// Pure-Dart evaluator for [MonthlyGoalsSummary].
abstract final class MonthlyGoalsService {
  /// Evaluates enabled [definitions] strictly scoped to `(year, month)` so
  /// every new calendar month automatically starts fresh at `0` with zero
  /// carryover penalty.
  ///
  /// Timezone conventions:
  /// - [monthTransactions] and [allJarEntries] use their stored calendar date
  ///   (`occurredAtUtc.year`, `occurredAtUtc.month`, `occurredAtUtc.day`).
  /// - [lastBackupAtUtc] is an instant timestamp and is converted via
  ///   `lastBackupAtUtc.toLocal()` to match the user's local calendar month
  ///   (consistent with local-timezone date statistics rule #8).
  static MonthlyGoalsSummary evaluate({
    required int year,
    required int month,
    required DateTime todayLocal,
    required List<MonthlyGoalDefinition> definitions,
    required List<LedgerTransaction> monthTransactions,
    required int longestSafeStreakDaysInMonth,
    DateTime? lastBackupAtUtc,
    required List<SavingsJarEntry> allJarEntries,
  }) {
    RangeError.checkValueInInterval(month, 1, 12, 'month');

    final distinctLedgerDays = <(int, int, int)>{};
    for (final tx in monthTransactions) {
      final d = tx.occurredAtUtc;
      if (d.year == year && d.month == month) {
        distinctLedgerDays.add((d.year, d.month, d.day));
      }
    }
    final ledgerDaysCount = distinctLedgerDays.length;

    final safeStreakDays = longestSafeStreakDaysInMonth.clamp(0, 31);

    final int backupCount;
    if (lastBackupAtUtc != null) {
      final backupLocal = lastBackupAtUtc.toLocal();
      backupCount = (backupLocal.year == year && backupLocal.month == month)
          ? 1
          : 0;
    } else {
      backupCount = 0;
    }

    var depositCount = 0;
    for (final entry in allJarEntries) {
      if (entry.kind == SavingsJarKind.deposit &&
          entry.occurredAtUtc.year == year &&
          entry.occurredAtUtc.month == month) {
        depositCount++;
      }
    }

    final goals = <MonthlyGoalProgress>[];
    var completedCount = 0;
    var sumBps = 0;

    for (final def in definitions) {
      if (!def.enabled) {
        continue;
      }
      final safeTarget = def.targetValue < 1 ? 1 : def.targetValue;
      final currentValue = switch (def.kind) {
        MonthlyGoalKind.ledgerDaysLogged => ledgerDaysCount,
        MonthlyGoalKind.budgetSafeStreak => safeStreakDays,
        MonthlyGoalKind.monthlyBackupCompleted => backupCount,
        MonthlyGoalKind.savingsDepositCount => depositCount,
      };
      final clampedCurrent = currentValue < 0 ? 0 : currentValue;
      final remaining = clampedCurrent >= safeTarget
          ? 0
          : safeTarget - clampedCurrent;
      final progressBps = _computeProgressBps(
        currentValue: clampedCurrent,
        targetValue: safeTarget,
      );
      final isCompleted = clampedCurrent >= safeTarget;
      if (isCompleted) {
        completedCount++;
      }
      sumBps += progressBps;

      goals.add(
        MonthlyGoalProgress(
          definition: def,
          currentValue: clampedCurrent,
          targetValue: safeTarget,
          remainingValue: remaining,
          progressBps: progressBps,
          isCompleted: isCompleted,
        ),
      );
    }

    final totalCount = goals.length;
    final overallProgressBps = totalCount == 0
        ? 0
        : (sumBps ~/ totalCount).clamp(0, 10000);

    final isMonthSettled =
        (year < todayLocal.year) ||
        (year == todayLocal.year && month < todayLocal.month);

    final daysInMonth = DateTime.utc(year, month + 1, 0).day;
    final int daysRemainingInMonth;
    if (isMonthSettled) {
      daysRemainingInMonth = 0;
    } else if (year > todayLocal.year ||
        (year == todayLocal.year && month > todayLocal.month)) {
      daysRemainingInMonth = daysInMonth;
    } else {
      daysRemainingInMonth = (daysInMonth - todayLocal.day).clamp(
        0,
        daysInMonth,
      );
    }

    return MonthlyGoalsSummary(
      year: year,
      month: month,
      goals: List<MonthlyGoalProgress>.unmodifiable(goals),
      completedCount: completedCount,
      totalCount: totalCount,
      overallProgressBps: overallProgressBps,
      isMonthSettled: isMonthSettled,
      daysRemainingInMonth: daysRemainingInMonth,
    );
  }

  static int _computeProgressBps({
    required int currentValue,
    required int targetValue,
  }) {
    if (targetValue <= 0 || currentValue <= 0) {
      return 0;
    }
    if (currentValue >= targetValue) {
      return 10000;
    }
    final bps =
        (BigInt.from(currentValue) * BigInt.from(10000)) ~/
        BigInt.from(targetValue);
    return bps.toInt().clamp(0, 10000);
  }
}
