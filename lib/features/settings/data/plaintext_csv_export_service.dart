import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/piggy_bank_dao.dart';
import '../../../core/domain/enums.dart';
import '../domain/plaintext_csv_exporter.dart';

/// Callback type for writing bytes to the atomic `.tmp` target file.
typedef PlaintextCsvTempFileWriter =
    Future<void> Function(File tempFile, Uint8List bytes);

/// Exports all CoinPouch user data into 6 UTF-8 BOM RFC 4180 CSV files inside a
/// timestamped directory, with zero floating-point currency math and atomic
/// `.tmp` -> rename writes.
final class PlaintextCsvExportService {
  const PlaintextCsvExportService({
    required this.database,
    this.clockUtc,
    @visibleForTesting this.writeTempFile,
  });

  final AppDatabase database;
  final DateTime Function()? clockUtc;
  final PlaintextCsvTempFileWriter? writeTempFile;

  static const String transactionsFileName = 'transactions.csv';
  static const String accountsFileName = 'accounts.csv';
  static const String categoriesFileName = 'categories.csv';
  static const String reimbursementsAndLoansFileName =
      'reimbursements_and_loans.csv';
  static const String subscriptionsFileName = 'subscriptions.csv';
  static const String piggyBankFileName = 'piggy_bank.csv';

  static const String _defaultAccountCurrency = 'CNY';

  static const List<String> _transactionsHeaders = <String>[
    'id',
    'date',
    'type',
    'category',
    'sub_category',
    'amount',
    'currency',
    'converted_amount',
    'base_currency',
    'account',
    'merchant',
    'notes',
    'is_reimbursable',
    'is_from_subscription',
    'import_source',
    'external_tx_id',
    'created_at',
  ];

  static const List<String> _accountsHeaders = <String>[
    'account_code',
    'currency',
    'transaction_count',
    'total_expense',
    'total_income',
    'net_amount',
  ];

  static const List<String> _categoriesHeaders = <String>[
    'category_code',
    'transaction_type',
    'sub_category_name',
    'is_custom',
    'created_at',
  ];

  static const List<String> _reimbursementsAndLoansHeaders = <String>[
    'record_source',
    'id',
    'kind_or_status',
    'title_or_counterparty',
    'date',
    'amount',
    'settled_amount',
    'remaining_amount',
    'currency',
    'due_date',
    'notes',
    'created_at',
  ];

  static const List<String> _subscriptionsHeaders = <String>[
    'id',
    'name',
    'category',
    'status',
    'amount',
    'currency',
    'billing_cycle',
    'custom_cycle_days',
    'next_billing_date',
    'is_trial',
    'trial_ends_date',
    'provider_channel',
    'remind_days',
    'notes',
    'created_at',
  ];

  static const List<String> _piggyBankHeaders = <String>[
    'record_type',
    'jar_id',
    'jar_name',
    'entry_id',
    'direction',
    'date',
    'amount',
    'target_amount',
    'currency',
    'source',
    'notes',
    'is_archived',
    'created_at',
  ];

  /// Exports all 6 plaintext CSV datasets into
  /// `<parentDir>/coinpouch_plaintext_<YYYYMMDD_HHmmss>/`.
  Future<PlaintextCsvExportResult> exportAllToDirectory(
    Directory parentDir,
  ) async {
    final exportedAtUtc = (clockUtc?.call() ?? DateTime.now()).toUtc();
    final folderName =
        'coinpouch_plaintext_${_formatFolderTimestampUtc(exportedAtUtc)}';
    final outputDir = Directory(p.join(parentDir.path, folderName));
    await outputDir.create(recursive: true);

    final transactions = await database.ledgerDao.getAllTransactions();
    final customSubCategories =
        await database.ledgerDao.getCustomSubCategories();
    final settlements = await database.settlementsDao.getAll();
    final projects = await database.claimsDao.getAllProjects();
    final expensesByProjectId = <String, List<ExpenseItemRow>>{};
    for (final project in projects) {
      expensesByProjectId[project.id] =
          await database.claimsDao.getExpensesForProject(project.id);
    }
    final subscriptions =
        await database.subscriptionsDao.getAllSubscriptions();
    final jars = await database.piggyBankDao.getAllJars();
    final jarEntries = await database.piggyBankDao.getAllEntries();

    final txRows = _buildTransactionRows(transactions);
    final accountRows = _buildAccountRows(transactions);
    final categoryRows = _buildCategoryRows(customSubCategories);
    final reimbursementRows = _buildReimbursementAndLoanRows(
      settlements: settlements,
      projects: projects,
      expensesByProjectId: expensesByProjectId,
    );
    final subscriptionRows = _buildSubscriptionRows(subscriptions);
    final piggyBankRows = _buildPiggyBankRows(jars: jars, entries: jarEntries);

    final filesSpec = <({
      String fileName,
      List<String> headers,
      List<List<String>> rows,
    })>[
      (
        fileName: transactionsFileName,
        headers: _transactionsHeaders,
        rows: txRows,
      ),
      (
        fileName: accountsFileName,
        headers: _accountsHeaders,
        rows: accountRows,
      ),
      (
        fileName: categoriesFileName,
        headers: _categoriesHeaders,
        rows: categoryRows,
      ),
      (
        fileName: reimbursementsAndLoansFileName,
        headers: _reimbursementsAndLoansHeaders,
        rows: reimbursementRows,
      ),
      (
        fileName: subscriptionsFileName,
        headers: _subscriptionsHeaders,
        rows: subscriptionRows,
      ),
      (
        fileName: piggyBankFileName,
        headers: _piggyBankHeaders,
        rows: piggyBankRows,
      ),
    ];

    final filePaths = <String>[];
    final rowCountsByFile = <String, int>{};
    var totalFileSizeBytes = 0;

    for (final spec in filesSpec) {
      final bytes = encodeCsvWithBom(spec.headers, spec.rows);
      final targetPath = p.join(outputDir.path, spec.fileName);
      await _writeFileAtomically(targetPath, bytes);
      filePaths.add(targetPath);
      rowCountsByFile[spec.fileName] = spec.rows.length;
      totalFileSizeBytes += bytes.length;
    }

    return PlaintextCsvExportResult(
      outputDirectoryPath: outputDir.path,
      filePaths: List<String>.unmodifiable(filePaths),
      totalFileSizeBytes: totalFileSizeBytes,
      exportedAtUtc: exportedAtUtc,
      rowCountsByFile: Map<String, int>.unmodifiable(rowCountsByFile),
    );
  }

  Future<void> _writeFileAtomically(String targetPath, Uint8List bytes) async {
    final targetFile = File(targetPath);
    final tempFile = File('$targetPath.tmp');
    await targetFile.parent.create(recursive: true);

    try {
      if (writeTempFile != null) {
        await writeTempFile!(tempFile, bytes);
      } else {
        await tempFile.writeAsBytes(bytes, flush: true);
      }
      await tempFile.rename(targetFile.path);
    } catch (_) {
      if (await tempFile.exists()) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }
      rethrow;
    }
  }

  List<List<String>> _buildTransactionRows(
    List<LedgerTransactionRow> transactions,
  ) {
    return transactions
        .map(
          (tx) => <String>[
            tx.id,
            formatIsoDateUtc(tx.occurredAt),
            tx.type.dbValue,
            tx.category.dbValue,
            tx.subCategory,
            formatMinorAmount(tx.amountMinor, tx.currency),
            tx.currency,
            formatMinorAmount(tx.convertedAmountMinor, tx.baseCurrency),
            tx.baseCurrency,
            tx.account.dbValue,
            tx.merchant,
            tx.notes,
            tx.isReimbursable ? 'true' : 'false',
            tx.linkedSubscriptionId != null ? 'true' : 'false',
            tx.importSource?.dbValue ?? LedgerImportSource.manual.dbValue,
            tx.externalTxId ?? '',
            formatIsoDateTimeUtc(tx.createdAt),
          ],
        )
        .toList(growable: false);
  }

  List<List<String>> _buildAccountRows(
    List<LedgerTransactionRow> transactions,
  ) {
    final totalsByAccount = <PaymentAccount, Map<String, _AccountTotals>>{};
    for (final tx in transactions) {
      final byCurrency = totalsByAccount.putIfAbsent(
        tx.account,
        () => <String, _AccountTotals>{},
      );
      final agg = byCurrency.putIfAbsent(tx.currency, _AccountTotals.new);
      agg.count++;
      if (tx.type == LedgerTransactionType.expense) {
        agg.expenseMinor += BigInt.from(tx.amountMinor);
      } else {
        agg.incomeMinor += BigInt.from(tx.amountMinor);
      }
    }

    final rows = <List<String>>[];
    for (final account in PaymentAccount.values) {
      final byCurrency = totalsByAccount[account];
      if (byCurrency == null || byCurrency.isEmpty) {
        rows.add(<String>[
          account.dbValue,
          _defaultAccountCurrency,
          '0',
          formatMinorAmount(0, _defaultAccountCurrency),
          formatMinorAmount(0, _defaultAccountCurrency),
          formatMinorAmount(0, _defaultAccountCurrency),
        ]);
        continue;
      }

      final sortedCurrencies = byCurrency.keys.toList()..sort();
      for (final currency in sortedCurrencies) {
        final agg = byCurrency[currency]!;
        final expenseMinor = agg.expenseMinor.toInt();
        final incomeMinor = agg.incomeMinor.toInt();
        final netMinor = (agg.incomeMinor - agg.expenseMinor).toInt();
        rows.add(<String>[
          account.dbValue,
          currency,
          agg.count.toString(),
          formatMinorAmount(expenseMinor, currency),
          formatMinorAmount(incomeMinor, currency),
          formatMinorAmount(netMinor, currency),
        ]);
      }
    }
    return rows;
  }

  List<List<String>> _buildCategoryRows(
    List<CustomSubCategoryRow> customSubCategories,
  ) {
    final rows = <List<String>>[];
    for (final category in LedgerCategory.values) {
      rows.add(<String>[
        category.dbValue,
        category.transactionType.dbValue,
        '',
        'false',
        '',
      ]);
    }
    for (final sub in customSubCategories) {
      rows.add(<String>[
        sub.category.dbValue,
        sub.category.transactionType.dbValue,
        sub.name,
        'true',
        formatIsoDateTimeUtc(sub.createdAt),
      ]);
    }
    return rows;
  }

  List<List<String>> _buildReimbursementAndLoanRows({
    required List<SettlementRecordRow> settlements,
    required List<ReimbursementProjectRow> projects,
    required Map<String, List<ExpenseItemRow>> expensesByProjectId,
  }) {
    final rows = <List<String>>[];

    for (final s in settlements) {
      final remainingMinor = s.amountMinor - s.settledAmountMinor;
      final titleOrCounterparty = s.counterparty.isEmpty
          ? s.title
          : '${s.title} (${s.counterparty})';
      rows.add(<String>[
        'settlement',
        s.id,
        '${s.kind.dbValue}:${s.status.dbValue}',
        titleOrCounterparty,
        formatIsoDateUtc(s.occurredAt),
        formatMinorAmount(s.amountMinor, s.currency),
        formatMinorAmount(s.settledAmountMinor, s.currency),
        formatMinorAmount(remainingMinor, s.currency),
        s.currency,
        s.dueAt != null ? formatIsoDateUtc(s.dueAt!) : '',
        s.notes,
        formatIsoDateTimeUtc(s.createdAt),
      ]);
    }

    for (final project in projects) {
      final expenses =
          expensesByProjectId[project.id] ?? const <ExpenseItemRow>[];
      var projectTotalBig = BigInt.zero;
      for (final expense in expenses) {
        projectTotalBig += BigInt.from(expense.convertedAmountMinor);
      }
      final projectTotalMinor = projectTotalBig.toInt();
      final isReimbursed = project.status == ProjectStatus.reimbursed;
      final settledMinor = isReimbursed ? projectTotalMinor : 0;
      final remainingMinor = projectTotalMinor - settledMinor;
      final dueDate =
          project.deadlineAt != null ? formatIsoDateUtc(project.deadlineAt!) : '';

      rows.add(<String>[
        'claim_project',
        project.id,
        project.status.dbValue,
        project.title,
        formatIsoDateUtc(project.createdAt),
        formatMinorAmount(projectTotalMinor, project.baseCurrency),
        formatMinorAmount(settledMinor, project.baseCurrency),
        formatMinorAmount(remainingMinor, project.baseCurrency),
        project.baseCurrency,
        dueDate,
        project.notes,
        formatIsoDateTimeUtc(project.createdAt),
      ]);

      for (final expense in expenses) {
        final expSettledMinor = isReimbursed ? expense.amountMinor : 0;
        final expRemainingMinor = expense.amountMinor - expSettledMinor;
        rows.add(<String>[
          'claim_expense',
          expense.id,
          expense.category.dbValue,
          expense.merchant.isNotEmpty ? expense.merchant : project.title,
          formatIsoDateUtc(expense.incurredAt),
          formatMinorAmount(expense.amountMinor, expense.currency),
          formatMinorAmount(expSettledMinor, expense.currency),
          formatMinorAmount(expRemainingMinor, expense.currency),
          expense.currency,
          dueDate,
          expense.notes,
          formatIsoDateTimeUtc(expense.createdAt),
        ]);
      }
    }

    return rows;
  }

  List<List<String>> _buildSubscriptionRows(
    List<SubscriptionRow> subscriptions,
  ) {
    return subscriptions
        .map(
          (sub) => <String>[
            sub.id,
            sub.name,
            sub.category.dbValue,
            sub.status.dbValue,
            formatMinorAmount(sub.amountMinor, sub.currency),
            sub.currency,
            sub.billingCycle.dbValue,
            sub.customCycleDays?.toString() ?? '',
            formatIsoDateUtc(sub.nextBillingAt),
            sub.isTrial ? 'true' : 'false',
            sub.trialEndsAt != null ? formatIsoDateUtc(sub.trialEndsAt!) : '',
            sub.providerChannel.dbValue,
            sub.remindDaysJson.join(','),
            sub.notes,
            formatIsoDateTimeUtc(sub.createdAt),
          ],
        )
        .toList(growable: false);
  }

  List<List<String>> _buildPiggyBankRows({
    required List<SavingsJarRow> jars,
    required List<SavingsJarEntryRow> entries,
  }) {
    final jarById = <String, SavingsJarRow>{
      for (final jar in jars) jar.id: jar,
    };
    final entriesByJarId = <String, List<SavingsJarEntryRow>>{};
    for (final entry in entries) {
      entriesByJarId
          .putIfAbsent(entry.jarId, () => <SavingsJarEntryRow>[])
          .add(entry);
    }

    final rows = <List<String>>[];

    for (final jar in jars) {
      final totals = PiggyBankDao.accumulateEntriesTotals(
        entriesByJarId[jar.id] ?? const <SavingsJarEntryRow>[],
      );
      rows.add(<String>[
        'jar',
        jar.id,
        jar.name,
        '',
        '',
        formatIsoDateUtc(jar.createdAt),
        formatMinorAmount(totals.balanceMinor, jar.currency),
        jar.targetAmountMinor != null
            ? formatMinorAmount(jar.targetAmountMinor!, jar.currency)
            : '',
        jar.currency,
        '',
        '',
        jar.archived ? 'true' : 'false',
        formatIsoDateTimeUtc(jar.createdAt),
      ]);
    }

    for (final entry in entries) {
      final jar = jarById[entry.jarId];
      final source = entry.importBatchId != null
          ? 'import'
          : (entry.linkedLedgerTxId != null ? 'ledger' : 'manual');
      final combinedNotes = entry.title.isEmpty
          ? entry.notes
          : (entry.notes.isEmpty
              ? entry.title
              : '${entry.title} - ${entry.notes}');
      rows.add(<String>[
        'entry',
        entry.jarId,
        jar?.name ?? '',
        entry.id,
        entry.kind,
        formatIsoDateUtc(entry.occurredAt),
        formatMinorAmount(entry.amountMinor, entry.currency),
        '',
        entry.currency,
        source,
        combinedNotes,
        jar != null ? (jar.archived ? 'true' : 'false') : 'false',
        formatIsoDateTimeUtc(entry.createdAt),
      ]);
    }

    return rows;
  }

  static String _formatFolderTimestampUtc(DateTime utc) {
    final y = utc.year.toString().padLeft(4, '0');
    final m = utc.month.toString().padLeft(2, '0');
    final d = utc.day.toString().padLeft(2, '0');
    final h = utc.hour.toString().padLeft(2, '0');
    final min = utc.minute.toString().padLeft(2, '0');
    final s = utc.second.toString().padLeft(2, '0');
    return '$y$m${d}_$h$min$s';
  }
}

final class _AccountTotals {
  int count = 0;
  BigInt expenseMinor = BigInt.zero;
  BigInt incomeMinor = BigInt.zero;
}

/// Riverpod provider exposing [PlaintextCsvExportService].
final plaintextCsvExportServiceProvider = Provider<PlaintextCsvExportService>(
  (ref) => PlaintextCsvExportService(database: ref.watch(appDatabaseProvider)),
);
