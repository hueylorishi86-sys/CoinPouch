import 'dart:io';

import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/features/ledger/data/ledger_providers.dart';
import 'package:coinpouch/features/ledger/data/monthly_goals_provider.dart';
import 'package:coinpouch/features/ledger/data/v3_insights_providers.dart';
import 'package:coinpouch/features/piggy_bank/domain/piggy_bank_models.dart';
import 'package:coinpouch/features/settings/domain/backup_reminder_state.dart';
import 'package:coinpouch/features/settings/presentation/backup_reminder_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

LedgerTransaction _tx({
  required String id,
  required DateTime occurredAtUtc,
  int amountMinor = 2500,
}) {
  final money = Money(amountMinor: amountMinor, currencyCode: 'CNY');
  return LedgerTransaction(
    id: id,
    type: LedgerTransactionType.expense,
    category: LedgerCategory.food,
    amount: money,
    exchangeRate: ExchangeRate.identity('CNY'),
    convertedAmount: money,
    account: PaymentAccount.wechat,
    occurredAtUtc: occurredAtUtc,
    createdAtUtc: occurredAtUtc,
    updatedAtUtc: occurredAtUtc,
  );
}

SavingsJarEntry _jarEntry({
  required String id,
  required SavingsJarKind kind,
  required DateTime occurredAtUtc,
  int amountMinor = 10000,
}) {
  return SavingsJarEntry(
    id: id,
    jarId: 'jar_1',
    kind: kind,
    amountMinor: amountMinor,
    currency: 'CNY',
    occurredAtUtc: occurredAtUtc,
    createdAtUtc: occurredAtUtc,
  );
}

void main() {
  group('MonthlyGoalDefinition', () {
    test('toJson / fromJson round-trip, copyWith, and equality', () {
      const def = MonthlyGoalDefinition(
        id: 'ledger_days_20',
        kind: MonthlyGoalKind.ledgerDaysLogged,
        targetValue: 20,
        enabled: true,
      );

      final roundTripped = MonthlyGoalDefinition.fromJson(def.toJson());
      expect(roundTripped, equals(def));
      expect(roundTripped.hashCode, equals(def.hashCode));

      final modified = def.copyWith(targetValue: 15, enabled: false);
      expect(modified.id, 'ledger_days_20');
      expect(modified.kind, MonthlyGoalKind.ledgerDaysLogged);
      expect(modified.targetValue, 15);
      expect(modified.enabled, isFalse);
      expect(modified, isNot(equals(def)));
    });

    test('fromJson clamps targetValue < 1 to 1', () {
      final parsed = MonthlyGoalDefinition.fromJson(<String, dynamic>{
        'id': 'custom_goal',
        'kind': 'savingsDepositCount',
        'targetValue': 0,
        'enabled': true,
      });
      expect(parsed.targetValue, 1);
    });

    test('kDefaultMonthlyGoalDefinitions has expected 4 defaults', () {
      expect(kDefaultMonthlyGoalDefinitions, hasLength(4));
      expect(
        kDefaultMonthlyGoalDefinitions.map((d) => d.id).toList(),
        equals(<String>[
          'ledger_days_20',
          'budget_streak_7',
          'monthly_backup_1',
          'piggy_deposits_3',
        ]),
      );
      expect(
        kDefaultMonthlyGoalDefinitions.map((d) => d.targetValue).toList(),
        equals(<int>[20, 7, 1, 3]),
      );
      expect(
        kDefaultMonthlyGoalDefinitions.every((d) => d.enabled),
        isTrue,
      );
    });
  });

  group('MonthlyGoalsService.evaluate', () {
    test('evaluates all 4 goal kinds with exact integer progressBps', () {
      // 10 distinct days in April 2026 (including duplicate transactions on day 1).
      final txs = <LedgerTransaction>[
        _tx(id: 't1a', occurredAtUtc: DateTime.utc(2026, 4, 1)),
        _tx(id: 't1b', occurredAtUtc: DateTime.utc(2026, 4, 1)),
        for (var day = 2; day <= 10; day++)
          _tx(id: 't$day', occurredAtUtc: DateTime.utc(2026, 4, day)),
      ];

      final jarEntries = <SavingsJarEntry>[
        _jarEntry(
          id: 'e1',
          kind: SavingsJarKind.deposit,
          occurredAtUtc: DateTime.utc(2026, 4, 3),
        ),
        _jarEntry(
          id: 'e2',
          kind: SavingsJarKind.deposit,
          occurredAtUtc: DateTime.utc(2026, 4, 9),
        ),
        // Withdraw and spend must NOT count as deposits.
        _jarEntry(
          id: 'e3',
          kind: SavingsJarKind.withdraw,
          occurredAtUtc: DateTime.utc(2026, 4, 10),
        ),
        _jarEntry(
          id: 'e4',
          kind: SavingsJarKind.spend,
          occurredAtUtc: DateTime.utc(2026, 4, 11),
        ),
      ];

      // Local midday in April 2026 converted to UTC guarantees local month == April.
      final backupUtc = DateTime(2026, 4, 15, 12, 0).toUtc();

      final summary = MonthlyGoalsService.evaluate(
        year: 2026,
        month: 4,
        todayLocal: DateTime(2026, 4, 20),
        definitions: kDefaultMonthlyGoalDefinitions,
        monthTransactions: txs,
        longestSafeStreakDaysInMonth: 7,
        lastBackupAtUtc: backupUtc,
        allJarEntries: jarEntries,
      );

      expect(summary.year, 2026);
      expect(summary.month, 4);
      expect(summary.totalCount, 4);
      expect(summary.completedCount, 2);
      expect(summary.isMonthSettled, isFalse);
      expect(summary.daysRemainingInMonth, 10); // April has 30 days; 30 - 20 = 10

      // Goal 1: ledgerDaysLogged 10/20 -> 5000 bps
      final gLedger = summary.goals[0];
      expect(gLedger.definition.kind, MonthlyGoalKind.ledgerDaysLogged);
      expect(gLedger.currentValue, 10);
      expect(gLedger.targetValue, 20);
      expect(gLedger.remainingValue, 10);
      expect(gLedger.progressBps, 5000);
      expect(gLedger.isCompleted, isFalse);

      // Goal 2: budgetSafeStreak 7/7 -> 10000 bps
      final gStreak = summary.goals[1];
      expect(gStreak.definition.kind, MonthlyGoalKind.budgetSafeStreak);
      expect(gStreak.currentValue, 7);
      expect(gStreak.remainingValue, 0);
      expect(gStreak.progressBps, 10000);
      expect(gStreak.isCompleted, isTrue);

      // Goal 3: monthlyBackupCompleted 1/1 -> 10000 bps
      final gBackup = summary.goals[2];
      expect(gBackup.definition.kind, MonthlyGoalKind.monthlyBackupCompleted);
      expect(gBackup.currentValue, 1);
      expect(gBackup.remainingValue, 0);
      expect(gBackup.progressBps, 10000);
      expect(gBackup.isCompleted, isTrue);

      // Goal 4: savingsDepositCount 2/3 -> 6666 bps
      final gPiggy = summary.goals[3];
      expect(gPiggy.definition.kind, MonthlyGoalKind.savingsDepositCount);
      expect(gPiggy.currentValue, 2);
      expect(gPiggy.remainingValue, 1);
      expect(gPiggy.progressBps, 6666);
      expect(gPiggy.isCompleted, isFalse);

      // Overall: (5000 + 10000 + 10000 + 6666) ~/ 4 = 7916
      expect(summary.overallProgressBps, 7916);
    });

    test('strictly scopes to (year, month) and resets cleanly to 0 next month', () {
      final aprilTxs = <LedgerTransaction>[
        _tx(id: 'apr1', occurredAtUtc: DateTime.utc(2026, 4, 2)),
        _tx(id: 'apr2', occurredAtUtc: DateTime.utc(2026, 4, 3)),
      ];
      final aprilDeposits = <SavingsJarEntry>[
        _jarEntry(
          id: 'dep1',
          kind: SavingsJarKind.deposit,
          occurredAtUtc: DateTime.utc(2026, 4, 5),
        ),
        _jarEntry(
          id: 'dep2',
          kind: SavingsJarKind.deposit,
          occurredAtUtc: DateTime.utc(2026, 4, 8),
        ),
        _jarEntry(
          id: 'dep3',
          kind: SavingsJarKind.deposit,
          occurredAtUtc: DateTime.utc(2026, 4, 12),
        ),
      ];
      final aprilBackupUtc = DateTime(2026, 4, 25, 12, 0).toUtc();

      // Past month (April) evaluated in May -> settled, 0 days remaining.
      final aprilSettled = MonthlyGoalsService.evaluate(
        year: 2026,
        month: 4,
        todayLocal: DateTime(2026, 5, 1),
        definitions: kDefaultMonthlyGoalDefinitions,
        monthTransactions: aprilTxs,
        longestSafeStreakDaysInMonth: 5,
        lastBackupAtUtc: aprilBackupUtc,
        allJarEntries: aprilDeposits,
      );
      expect(aprilSettled.isMonthSettled, isTrue);
      expect(aprilSettled.daysRemainingInMonth, 0);
      expect(aprilSettled.completedCount, 2); // backup + piggy deposits

      // Next month (May) evaluated on May 1 with April data passed in ->
      // strictly filtered out, starts fresh at 0 with zero penalty!
      final mayFresh = MonthlyGoalsService.evaluate(
        year: 2026,
        month: 5,
        todayLocal: DateTime(2026, 5, 1),
        definitions: kDefaultMonthlyGoalDefinitions,
        monthTransactions: aprilTxs,
        longestSafeStreakDaysInMonth: 0,
        lastBackupAtUtc: aprilBackupUtc,
        allJarEntries: aprilDeposits,
      );
      expect(mayFresh.isMonthSettled, isFalse);
      expect(mayFresh.daysRemainingInMonth, 30); // May has 31 days; 31 - 1 = 30
      expect(mayFresh.completedCount, 0);
      expect(mayFresh.overallProgressBps, 0);
      for (final goal in mayFresh.goals) {
        expect(goal.currentValue, 0);
        expect(goal.progressBps, 0);
        expect(goal.isCompleted, isFalse);
      }
    });

    test('includes only enabled definitions in order and clamps over-target bps', () {
      final defs = <MonthlyGoalDefinition>[
        kDefaultMonthlyGoalDefinitions[0].copyWith(enabled: false),
        kDefaultMonthlyGoalDefinitions[1].copyWith(targetValue: 5, enabled: true),
        kDefaultMonthlyGoalDefinitions[2].copyWith(enabled: false),
        kDefaultMonthlyGoalDefinitions[3].copyWith(targetValue: 2, enabled: true),
      ];

      final summary = MonthlyGoalsService.evaluate(
        year: 2026,
        month: 4,
        todayLocal: DateTime(2026, 4, 30),
        definitions: defs,
        monthTransactions: const <LedgerTransaction>[],
        longestSafeStreakDaysInMonth: 12, // exceeds target 5
        lastBackupAtUtc: null,
        allJarEntries: <SavingsJarEntry>[
          _jarEntry(
            id: 'd1',
            kind: SavingsJarKind.deposit,
            occurredAtUtc: DateTime.utc(2026, 4, 1),
          ),
          _jarEntry(
            id: 'd2',
            kind: SavingsJarKind.deposit,
            occurredAtUtc: DateTime.utc(2026, 4, 2),
          ),
          _jarEntry(
            id: 'd3',
            kind: SavingsJarKind.deposit,
            occurredAtUtc: DateTime.utc(2026, 4, 3),
          ),
        ],
      );

      expect(summary.totalCount, 2);
      expect(summary.completedCount, 2);
      expect(summary.overallProgressBps, 10000);
      expect(summary.daysRemainingInMonth, 0);
      expect(
        summary.goals.map((g) => g.definition.id).toList(),
        equals(<String>['budget_streak_7', 'piggy_deposits_3']),
      );
      expect(summary.goals[0].progressBps, 10000);
      expect(summary.goals[0].remainingValue, 0);
      expect(summary.goals[1].progressBps, 10000);
      expect(summary.goals[1].remainingValue, 0);
    });
  });

  group('MonthlyGoalConfigStorage & Controller', () {
    test('FileMonthlyGoalConfigStorage round-trip and clear', () async {
      final tempDir = await Directory.systemTemp.createTemp('monthly_goals_test_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final storage = FileMonthlyGoalConfigStorage(
        directoryProvider: () async => tempDir,
      );

      expect(await storage.read(), isNull);

      final custom = <MonthlyGoalDefinition>[
        kDefaultMonthlyGoalDefinitions[0].copyWith(targetValue: 15),
        kDefaultMonthlyGoalDefinitions[1].copyWith(enabled: false),
      ];
      await storage.write(custom);

      final loaded = await storage.read();
      expect(loaded, equals(custom));

      await storage.clear();
      expect(await storage.read(), isNull);
    });

    test('FileMonthlyGoalConfigStorage returns null safely when directory throws', () async {
      final storage = FileMonthlyGoalConfigStorage(
        directoryProvider: () async => throw StateError('plugin missing'),
      );
      expect(await storage.read(), isNull);
    });

    test('MonthlyGoalConfigController toggleGoal, updateTarget, resetDefaults', () async {
      final storage = InMemoryMonthlyGoalConfigStorage();
      final container = ProviderContainer(
        overrides: [
          monthlyGoalConfigStorageProvider.overrideWithValue(storage),
        ],
      );
      addTearDown(container.dispose);

      expect(
        container.read(monthlyGoalConfigProvider),
        equals(kDefaultMonthlyGoalDefinitions),
      );

      await container
          .read(monthlyGoalConfigProvider.notifier)
          .toggleGoal('monthly_backup_1', false);
      expect(
        container
            .read(monthlyGoalConfigProvider)
            .firstWhere((d) => d.id == 'monthly_backup_1')
            .enabled,
        isFalse,
      );
      expect(storage.definitionsSync, isNotNull);

      // Clamps target < 1 to 1.
      await container
          .read(monthlyGoalConfigProvider.notifier)
          .updateTarget('ledger_days_20', 0);
      expect(
        container
            .read(monthlyGoalConfigProvider)
            .firstWhere((d) => d.id == 'ledger_days_20')
            .targetValue,
        1,
      );

      await container
          .read(monthlyGoalConfigProvider.notifier)
          .updateTarget('ledger_days_20', 25);
      expect(
        container
            .read(monthlyGoalConfigProvider)
            .firstWhere((d) => d.id == 'ledger_days_20')
            .targetValue,
        25,
      );

      await container.read(monthlyGoalConfigProvider.notifier).resetDefaults();
      expect(
        container.read(monthlyGoalConfigProvider),
        equals(kDefaultMonthlyGoalDefinitions),
      );
    });

    test('currentMonthGoalsSummaryProvider aggregates overridden streams safely', () async {
      final backupStorage = InMemoryBackupReminderStorage(
        initialRecord: BackupReminderRecord(
          lastBackupAtUtc: DateTime(2026, 4, 10, 12, 0).toUtc(),
        ),
      );
      final goalsStorage = InMemoryMonthlyGoalConfigStorage();

      final container = ProviderContainer(
        overrides: [
          ledgerClockProvider.overrideWithValue(() => DateTime(2026, 4, 18)),
          monthlyGoalConfigStorageProvider.overrideWithValue(goalsStorage),
          backupReminderStorageProvider.overrideWithValue(backupStorage),
          backupReminderClockProvider.overrideWithValue(
            () => DateTime(2026, 4, 18, 12, 0).toUtc(),
          ),
          ledgerMonthTransactionsProvider((year: 2026, month: 4)).overrideWith(
            (ref) => Stream.value(<LedgerTransaction>[
              _tx(id: 'a', occurredAtUtc: DateTime.utc(2026, 4, 1)),
              _tx(id: 'b', occurredAtUtc: DateTime.utc(2026, 4, 2)),
            ]),
          ),
          radarCalendarMonthProvider((year: 2026, month: 4)).overrideWithValue(
            const AsyncValue.loading(),
          ),
          allSavingsJarEntriesProvider.overrideWith(
            (ref) => Stream.value(<SavingsJarEntry>[
              _jarEntry(
                id: 'd1',
                kind: SavingsJarKind.deposit,
                occurredAtUtc: DateTime.utc(2026, 4, 4),
              ),
            ]),
          ),
        ],
      );
      addTearDown(container.dispose);

      // Keep provider alive and let async stream/storage hydration settle.
      final sub = container.listen(
        currentMonthGoalsSummaryProvider,
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(sub.close);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final summaryAsync = container.read(currentMonthGoalsSummaryProvider);
      expect(summaryAsync.hasValue, isTrue);
      final summary = summaryAsync.requireValue;
      expect(summary.year, 2026);
      expect(summary.month, 4);
      expect(summary.goals[0].currentValue, 2); // ledgerDaysLogged
      expect(summary.goals[1].currentValue, 0); // radar fallback 0
      expect(summary.goals[2].currentValue, 1); // monthlyBackupCompleted
      expect(summary.goals[3].currentValue, 1); // savingsDepositCount
    });
  });
}
