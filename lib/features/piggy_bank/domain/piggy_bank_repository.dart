/// Pure-Dart repository/service contract for Piggy Bank (`小钱兜`) savings jars
/// and atomic jar entries.
library;

import '../../../core/domain/domain.dart';
import 'piggy_bank_models.dart';

/// Offline-first repository & transactional service contract for savings jars.
abstract interface class PiggyBankService {
  /// Watches all savings jars along with their exact integer balances, goal
  /// progress permilles, and currency-grouped totals.
  Stream<PiggyBankOverview> watchOverview({bool includeArchived = false});

  Future<PiggyBankOverview> getOverview({bool includeArchived = false});

  /// Watches all entries for [jarId] ordered `occurredAt DESC, createdAt DESC`.
  Stream<List<SavingsJarEntry>> watchEntriesForJar(String jarId);

  Future<List<SavingsJarEntry>> getEntriesForJar(String jarId);

  Future<SavingsJar?> getJarById(String jarId);

  Future<SavingsJar> createJar({
    required String name,
    String iconKey = 'piggy',
    String colorKey = 'emerald',
    int? targetAmountMinor,
    String currency = 'CNY',
    int? sortOrder,
  });

  Future<SavingsJar> updateJar({
    required String jarId,
    String? name,
    String? iconKey,
    String? colorKey,
    int? targetAmountMinor,
    bool clearTargetAmount = false,
    bool? archived,
    int? sortOrder,
  });

  /// Deletes [jarId] and cascades removal of all its `savings_jar_entries`.
  Future<void> deleteJar(String jarId);

  /// Deposits a strictly positive integer [amountMinor] into [jarId].
  Future<SavingsJarEntry> depositToJar({
    required String jarId,
    required int amountMinor,
    required String currency,
    required DateTime occurredAtUtc,
    String title = '',
    String notes = '',
  });

  /// Withdraws a strictly positive integer [amountMinor] from [jarId].
  /// Throws [InsufficientJarBalanceException] if integer balance < [amountMinor].
  Future<SavingsJarEntry> withdrawFromJar({
    required String jarId,
    required int amountMinor,
    required String currency,
    required DateTime occurredAtUtc,
    String title = '',
    String notes = '',
  });

  /// Atomically deducts [amountMinor] from [jarId] (throwing
  /// [InsufficientJarBalanceException] if insufficient) and optionally inserts
  /// a linked [LedgerTransaction] expense when [alsoLogExpense] is `true`.
  Future<({SavingsJarEntry entry, LedgerTransaction? ledgerTransaction})>
  spendFromJar({
    required String jarId,
    required int amountMinor,
    required String currency,
    required DateTime occurredAtUtc,
    required LedgerCategory category,
    required String merchant,
    String notes = '',
    bool alsoLogExpense = true,
    PaymentAccount account = PaymentAccount.alipay,
    String? baseCurrency,
  });

  Future<void> deleteEntry(String entryId);
}

/// Convenience alias matching repository naming convention.
typedef PiggyBankRepository = PiggyBankService;
