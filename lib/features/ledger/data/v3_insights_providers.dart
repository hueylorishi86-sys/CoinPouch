/// Riverpod 3.5.0 reactive providers for v1.3.0 Feature A (Radar Calendar) and
/// Feature B (LeakGuard Money-Saved Shield & Monthly Thermal Receipt).
///
/// Strictly zero floating-point monetary arithmetic and zero DB schema changes:
/// every snapshot is derived reactively from existing offline Drift streams.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/domain/domain.dart';
import '../../../core/money/exchange_rate_repository.dart';
import '../../../core/money/money.dart';
import '../../bill_import/data/bill_import_providers.dart';
import '../../claims/data/claims_providers.dart';
import '../../claims/domain/claims_repository.dart';
import '../../dashboard/presentation/dashboard_providers.dart';
import '../../settings/presentation/settings_providers.dart'
    show appLockControllerProvider;
import '../../settlements/settlements.dart';
import '../../subscriptions/data/subscription_providers.dart';
import '../domain/leakguard_shield_service.dart';
import '../domain/radar_calendar_service.dart';
import 'ledger_providers.dart';

export '../domain/leakguard_shield_service.dart';
export '../domain/radar_calendar_service.dart';

/// Injectable local PNG share callback for the Monthly Thermal Receipt card
/// (overridable cleanly in widget tests).
typedef ReceiptImageShareHandler = Future<void> Function({
  required Uint8List pngBytes,
  required String filename,
  required String subject,
});

/// Default [ReceiptImageShareHandler] writing rendered receipt PNG bytes to
/// the app's temporary sandbox and opening the native share sheet with
/// biometric app-lock suppression (`docs/UI_V3_SPEC.md` §5.4).
final receiptImageShareHandlerProvider = Provider<ReceiptImageShareHandler>((ref) {
  return ({
    required Uint8List pngBytes,
    required String filename,
    required String subject,
  }) async {
    Future<void> performShare() async {
      final tempDir = await getTemporaryDirectory();
      final sanitized = p.basename(filename).trim();
      final safeName = sanitized.isEmpty ? 'leakguard_receipt.png' : sanitized;
      final file = File(p.join(tempDir.path, safeName));
      await file.writeAsBytes(pngBytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile(file.path, mimeType: 'image/png')],
          subject: subject,
        ),
      );
    }

    await ref
        .read(appLockControllerProvider.notifier)
        .runWithLockSuppressed(performShare);
  };
});

/// Pure-Dart integer [RadarCalendarService] provider.
final radarCalendarServiceProvider = Provider<RadarCalendarService>((ref) {
  final scheduler = ref.watch(renewalSchedulerProvider);
  return RadarCalendarService(scheduler: scheduler);
});

/// Pure-Dart integer [LeakGuardShieldService] provider.
final leakGuardShieldServiceProvider = Provider<LeakGuardShieldService>((ref) {
  final scheduler = ref.watch(renewalSchedulerProvider);
  final analytics = ref.watch(ledgerAnalyticsServiceProvider);
  final calendarService = ref.watch(radarCalendarServiceProvider);
  return LeakGuardShieldService(
    scheduler: scheduler,
    analytics: analytics,
    calendarService: calendarService,
  );
});

/// Reactive [RadarCalendarMonth] provider keyed by `({int year, int month})`.
///
/// Combines monthly ledger transactions, monthly budget, FX rates, all
/// subscriptions, and reimbursement projects (with reactive totals for projects
/// whose deadline or reimbursement milestone falls inside `(year, month)`).
final radarCalendarMonthProvider =
    Provider.family<AsyncValue<RadarCalendarMonth>, ({int year, int month})>((ref, key) {
      final displayCurrency = CurrencyRegistry.of(
        ref.watch(ledgerBaseCurrencyProvider),
      ).code;
      final todayUtc = toUtcCalendarDate(ref.watch(ledgerClockProvider)().toUtc());
      final yearMonth = MonthlyBudget.formatYearMonth(key.year, key.month);

      final txsAsync = ref.watch(ledgerMonthTransactionsProvider(key));
      final budgetsAsync = ref.watch(ledgerMonthBudgetsProvider(yearMonth));
      final ratesAsync = ref.watch(ledgerExchangeRatesProvider(displayCurrency));
      final subsAsync = ref.watch(subscriptionsStreamProvider);
      final projectsAsync = ref.watch(projectsStreamProvider);
      final service = ref.watch(radarCalendarServiceProvider);

      if (txsAsync.hasError) {
        return AsyncValue.error(txsAsync.error!, txsAsync.stackTrace ?? StackTrace.current);
      }
      if (budgetsAsync.hasError) {
        return AsyncValue.error(
          budgetsAsync.error!,
          budgetsAsync.stackTrace ?? StackTrace.current,
        );
      }
      if (ratesAsync.hasError) {
        return AsyncValue.error(ratesAsync.error!, ratesAsync.stackTrace ?? StackTrace.current);
      }
      if (subsAsync.hasError) {
        return AsyncValue.error(subsAsync.error!, subsAsync.stackTrace ?? StackTrace.current);
      }
      if (projectsAsync.hasError) {
        return AsyncValue.error(
          projectsAsync.error!,
          projectsAsync.stackTrace ?? StackTrace.current,
        );
      }

      final txs = txsAsync.value;
      final budgets = budgetsAsync.value;
      final rates = ratesAsync.value;
      final subs = subsAsync.value;
      final projects = projectsAsync.value;

      if (txs == null ||
          budgets == null ||
          rates == null ||
          subs == null ||
          projects == null) {
        return const AsyncValue.loading();
      }

      final monthStart = DateTime.utc(key.year, key.month, 1);
      final nextMonthStart = DateTime.utc(key.year, key.month + 1, 1);

      // Watch reactive project totals only for projects with a milestone in this month.
      final projectTotalsById = <String, Money>{};
      for (final project in projects) {
        if (!_projectHasMilestoneInMonth(project, monthStart, nextMonthStart)) {
          continue;
        }
        final detailAsync = ref.watch(projectDetailStreamProvider(project.id));
        if (detailAsync.hasError) {
          return AsyncValue.error(
            detailAsync.error!,
            detailAsync.stackTrace ?? StackTrace.current,
          );
        }
        final detail = detailAsync.value;
        if (detail == null) {
          if (detailAsync.isLoading) {
            return const AsyncValue.loading();
          }
          continue;
        }
        projectTotalsById[project.id] = detail.totalConverted;
      }

      final totalBudget = _extractTotalBudget(budgets);

      return AsyncValue.data(
        service.buildMonth(
          year: key.year,
          month: key.month,
          transactions: txs,
          subscriptions: subs,
          projects: projects,
          displayCurrency: displayCurrency,
          rateLookup: (from, to) => _resolveRate(rates, displayCurrency, from, to),
          todayUtc: todayUtc,
          totalMonthlyBudget: totalBudget,
          projectTotalsById: projectTotalsById,
        ),
      );
    });

/// Convenience provider tracking the Radar Calendar for the currently selected
/// Ledger month (`ledgerSelectedMonthProvider`).
final selectedMonthRadarCalendarProvider = Provider<AsyncValue<RadarCalendarMonth>>((ref) {
  final selectedMonth = ref.watch(ledgerSelectedMonthProvider);
  return ref.watch(radarCalendarMonthProvider(selectedMonth));
});

/// Reactive [LeakGuardShieldSummary] provider keyed by receipt month `({int year, int month})`.
///
/// Aggregates all-time ledger entries, receipt-month budget, FX rates,
/// subscriptions, all claim project details, and committed import batches.
final leakGuardShieldSummaryProvider =
    Provider.family<AsyncValue<LeakGuardShieldSummary>, ({int year, int month})>((ref, key) {
      final displayCurrency = CurrencyRegistry.of(
        ref.watch(ledgerBaseCurrencyProvider),
      ).code;
      final todayUtc = toUtcCalendarDate(ref.watch(ledgerClockProvider)().toUtc());
      final yearMonth = MonthlyBudget.formatYearMonth(key.year, key.month);

      final allTxsAsync = ref.watch(allLedgerTransactionsStreamProvider);
      final budgetsAsync = ref.watch(ledgerMonthBudgetsProvider(yearMonth));
      final ratesAsync = ref.watch(ledgerExchangeRatesProvider(displayCurrency));
      final subsAsync = ref.watch(subscriptionsStreamProvider);
      final projectsAsync = ref.watch(projectsStreamProvider);
      final batchesAsync = ref.watch(importBatchesStreamProvider);
      final service = ref.watch(leakGuardShieldServiceProvider);

      AsyncValue<List<SettlementRecord>>? settlementsAsync;
      try {
        settlementsAsync = ref.watch(settlementsStreamProvider);
      } on UnimplementedError {
        settlementsAsync = null;
      } catch (error) {
        if (error.toString().contains('UnimplementedError')) {
          settlementsAsync = null;
        } else {
          rethrow;
        }
      }

      final List<SettlementRecord> settlements;
      if (settlementsAsync == null) {
        settlements = const <SettlementRecord>[];
      } else if (settlementsAsync.hasError) {
        final err = settlementsAsync.error!;
        if (err is UnimplementedError ||
            err.toString().contains('UnimplementedError')) {
          settlements = const <SettlementRecord>[];
        } else {
          return AsyncValue.error(
            err,
            settlementsAsync.stackTrace ?? StackTrace.current,
          );
        }
      } else {
        settlements = settlementsAsync.value ?? const <SettlementRecord>[];
      }

      if (allTxsAsync.hasError) {
        return AsyncValue.error(
          allTxsAsync.error!,
          allTxsAsync.stackTrace ?? StackTrace.current,
        );
      }
      if (budgetsAsync.hasError) {
        return AsyncValue.error(
          budgetsAsync.error!,
          budgetsAsync.stackTrace ?? StackTrace.current,
        );
      }
      if (ratesAsync.hasError) {
        return AsyncValue.error(
          ratesAsync.error!,
          ratesAsync.stackTrace ?? StackTrace.current,
        );
      }
      if (subsAsync.hasError) {
        return AsyncValue.error(
          subsAsync.error!,
          subsAsync.stackTrace ?? StackTrace.current,
        );
      }
      if (projectsAsync.hasError) {
        return AsyncValue.error(
          projectsAsync.error!,
          projectsAsync.stackTrace ?? StackTrace.current,
        );
      }
      if (batchesAsync.hasError) {
        return AsyncValue.error(
          batchesAsync.error!,
          batchesAsync.stackTrace ?? StackTrace.current,
        );
      }

      final allTxs = allTxsAsync.value;
      final budgets = budgetsAsync.value;
      final rates = ratesAsync.value;
      final subs = subsAsync.value;
      final projects = projectsAsync.value;
      final batches = batchesAsync.value;

      if (allTxs == null ||
          budgets == null ||
          rates == null ||
          subs == null ||
          projects == null ||
          batches == null) {
        return const AsyncValue.loading();
      }

      final projectDetails = <ProjectDetail>[];
      for (final project in projects) {
        final detailAsync = ref.watch(projectDetailStreamProvider(project.id));
        if (detailAsync.hasError) {
          return AsyncValue.error(
            detailAsync.error!,
            detailAsync.stackTrace ?? StackTrace.current,
          );
        }
        final detail = detailAsync.value;
        if (detail == null) {
          if (detailAsync.isLoading) {
            return const AsyncValue.loading();
          }
          continue;
        }
        projectDetails.add(detail);
      }

      final totalBudget = _extractTotalBudget(budgets);

      return AsyncValue.data(
        service.compute(
          receiptYear: key.year,
          receiptMonth: key.month,
          allTransactions: allTxs,
          subscriptions: subs,
          projectDetails: projectDetails,
          importBatches: batches,
          displayCurrency: displayCurrency,
          rateLookup: (from, to) => _resolveRate(rates, displayCurrency, from, to),
          todayUtc: todayUtc,
          receiptMonthBudget: totalBudget,
          settlements: settlements,
        ),
      );
    });

/// Reactive [LeakGuardShieldSummary] for the active Dashboard month
/// (`dashboardSelectedMonthProvider`, matching `docs/UI_V3_SPEC.md` §5.4).
final currentMonthShieldSummaryProvider = Provider<AsyncValue<LeakGuardShieldSummary>>((ref) {
  final selectedMonth = ref.watch(dashboardSelectedMonthProvider);
  return ref.watch(leakGuardShieldSummaryProvider(selectedMonth));
});

/// Convenience alias referencing [currentMonthShieldSummaryProvider].
final leakGuardShieldProvider = currentMonthShieldSummaryProvider;

/// Reactive [ThermalReceiptSnapshot] provider keyed by `({int year, int month})`.
final monthlyThermalReceiptProvider =
    Provider.family<AsyncValue<ThermalReceiptSnapshot>, ({int year, int month})>((ref, key) {
      return ref
          .watch(leakGuardShieldSummaryProvider(key))
          .whenData((summary) => summary.monthlyReceipt);
    });

MonthlyBudget? _extractTotalBudget(List<MonthlyBudget> budgets) {
  for (final budget in budgets) {
    if (budget.isTotalBudget) {
      return budget;
    }
  }
  return null;
}

bool _projectHasMilestoneInMonth(
  ReimbursementProject project,
  DateTime monthStart,
  DateTime nextMonthStart,
) {
  if (project.status == ProjectStatus.draft || project.status == ProjectStatus.pending) {
    final deadline = project.deadlineAtUtc;
    if (deadline == null) return false;
    final date = toUtcCalendarDate(deadline);
    return !date.isBefore(monthStart) && date.isBefore(nextMonthStart);
  }
  if (project.status == ProjectStatus.reimbursed) {
    final reimbursedAt = project.reimbursedAtUtc;
    if (reimbursedAt == null) return false;
    final date = toUtcCalendarDate(reimbursedAt);
    return !date.isBefore(monthStart) && date.isBefore(nextMonthStart);
  }
  return false;
}

ExchangeRate? _resolveRate(
  Map<String, ExchangeRate> rates,
  String displayCurrency,
  String fromCurrency,
  String toCurrency,
) {
  final fromCode = CurrencyRegistry.of(fromCurrency).code;
  final toCode = CurrencyRegistry.of(toCurrency).code;
  if (fromCode == toCode) {
    return ExchangeRate.identity(fromCode);
  }
  if (toCode == displayCurrency) {
    return rates[fromCode] ??
        DriftExchangeRateRepository.defaultReferenceRate(fromCode, toCode);
  }
  return DriftExchangeRateRepository.defaultReferenceRate(fromCode, toCode);
}
