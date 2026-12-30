import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/app_localizations.dart';
import '../../../app/l10n/l10n_extensions.dart';
import '../../../app/theme/leakguard_theme.dart';
import '../../../core/domain/domain.dart';
import '../../../core/money/exchange_rate_repository.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/widgets.dart';

/// Injectable UTC clock for deterministic Subscriptions UI & widget tests.
final subscriptionsClockProvider = Provider<DateTime Function()>(
  (ref) => () => DateTime.now().toUtc(),
);

/// Default display currency for normalized subscription totals.
final subscriptionsBaseCurrencyProvider = Provider<String>((ref) => 'CNY');

/// Reactive exchange rates map converting supported currencies to [baseCurrency].
final subscriptionsExchangeRatesProvider =
    StreamProvider.family<Map<String, ExchangeRate>, String>((ref, baseCurrency) {
      final repo = ref.watch(exchangeRateRepositoryProvider);
      return repo.watchRatesForBase(baseCurrency);
    });

/// Safely checks Android exact-alarm permission for Subscriptions Radar banner.
final subscriptionsExactAlarmPermissionProvider = FutureProvider<bool>(
  (ref) async {
    final NotificationSchedulerPort port;
    try {
      port = ref.watch(notificationSchedulerProvider);
    } on UnimplementedError {
      return true;
    } catch (error) {
      if (error.toString().contains('UnimplementedError')) {
        return true;
      }
      rethrow;
    }
    return port.hasExactAlarmPermission();
  },
  retry: (retryCount, error) => null,
);

/// Effective UTC midnight charge date (`trialEndsAtUtc` when active trial, else
/// `nextBillingAtUtc`).
DateTime effectiveBillingDateUtc(Subscription subscription) {
  if (subscription.isTrial && subscription.trialEndsAtUtc != null) {
    return toUtcCalendarDate(subscription.trialEndsAtUtc!);
  }
  return toUtcCalendarDate(subscription.nextBillingAtUtc);
}

/// Whole calendar days from [todayUtc] until [subscription]'s next billing/trial date.
int daysUntilEffectiveBilling(Subscription subscription, DateTime todayUtc) {
  final effective = effectiveBillingDateUtc(subscription);
  return effective.difference(toUtcCalendarDate(todayUtc)).inDays;
}

/// Formats a calendar date strictly as `YYYY-MM-DD`.
String formatCalendarDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Formats a [LocalWallTime] as `YYYY-MM-DD HH:mm`.
String formatLocalWallTime(LocalWallTime time) => time.toString();

/// Converts [money] into [targetCurrency] using [rates] or built-in offline
/// fixed-point reference rates (ZERO floating-point arithmetic).
Money convertMoneyExact({
  required Money money,
  required String targetCurrency,
  required Map<String, ExchangeRate> rates,
}) {
  final target = CurrencyRegistry.of(targetCurrency).code;
  if (money.currencyCode == target) {
    return money;
  }
  final rate =
      rates[money.currencyCode] ??
      DriftExchangeRateRepository.defaultReferenceRate(money.currencyCode, target);
  if (rate == null) {
    return Money.zero(target);
  }
  return money.convertTo(target, rate);
}

/// Safely triggers [NotificationSchedulerPort.reconcileAllReminders] after
/// subscription mutations without crashing when the platform scheduler port is
/// not wired in tests.
///
/// Returns `true` on success (or when scheduler is unconfigured), `false` if a
/// concrete scheduler threw an operational error.
Future<bool> reconcileSubscriptionRemindersSafely(WidgetRef ref) async {
  final NotificationSchedulerPort port;
  try {
    port = ref.read(notificationSchedulerProvider);
  } on UnimplementedError {
    return true;
  } catch (error) {
    if (error.toString().contains('UnimplementedError')) {
      return true;
    }
    return false;
  }

  try {
    final nowUtc = ref.read(subscriptionsClockProvider)().toUtc();
    final nowLocalDt = nowUtc.toLocal();
    final nowLocal = LocalWallTime(
      year: nowLocalDt.year,
      month: nowLocalDt.month,
      day: nowLocalDt.day,
      hour: nowLocalDt.hour,
      minute: nowLocalDt.minute,
    );
    await port.reconcileAllReminders(
      nowLocal: nowLocal,
      todayUtc: toUtcCalendarDate(nowUtc),
    );
    return true;
  } catch (_) {
    return false;
  }
}

/// Localized label for [SubscriptionCategory].
String subscriptionCategoryLabel(
  SubscriptionCategory category,
  AppLocalizations l10n,
) {
  return switch (category) {
    SubscriptionCategory.ai => l10n.subCategoryAi,
    SubscriptionCategory.streaming => l10n.subCategoryStreaming,
    SubscriptionCategory.cloud => l10n.subCategoryCloud,
    SubscriptionCategory.productivity => l10n.subCategoryProductivity,
    SubscriptionCategory.music => l10n.subCategoryMusic,
    SubscriptionCategory.telecom => l10n.subCategoryTelecom,
    SubscriptionCategory.fitness => l10n.subCategoryFitness,
    SubscriptionCategory.reading => l10n.subCategoryReading,
    SubscriptionCategory.other => l10n.subCategoryOther,
  };
}

/// Material Rounded vector icon for [SubscriptionCategory] (`docs/UI_SPECS.md` §7.4).
IconData subscriptionCategoryIcon(SubscriptionCategory category) {
  return switch (category) {
    SubscriptionCategory.ai => Icons.auto_awesome_rounded,
    SubscriptionCategory.streaming => Icons.play_circle_outline_rounded,
    SubscriptionCategory.cloud => Icons.cloud_outlined,
    SubscriptionCategory.productivity => Icons.apps_rounded,
    SubscriptionCategory.music => Icons.music_note_rounded,
    SubscriptionCategory.telecom => Icons.router_rounded,
    SubscriptionCategory.fitness => Icons.fitness_center_rounded,
    SubscriptionCategory.reading => Icons.menu_book_rounded,
    SubscriptionCategory.other => Icons.subscriptions_outlined,
  };
}

/// Localized label for [BillingCycle].
String billingCycleLabel(
  BillingCycle cycle,
  AppLocalizations l10n, {
  int? customDays,
}) {
  return switch (cycle) {
    BillingCycle.weekly => l10n.billingCycleWeekly,
    BillingCycle.monthly => l10n.billingCycleMonthly,
    BillingCycle.quarterly => l10n.billingCycleQuarterly,
    BillingCycle.yearly => l10n.billingCycleYearly,
    BillingCycle.customDays =>
      customDays != null ? l10n.billingCycleCustomDays(customDays) : l10n.billingCycleCustomLabel,
  };
}

/// Localized label for [BillingChannel].
String billingChannelLabel(
  BillingChannel channel,
  AppLocalizations l10n,
) {
  return switch (channel) {
    BillingChannel.alipay => l10n.billingChannelAlipay,
    BillingChannel.wechatPay => l10n.billingChannelWechatPay,
    BillingChannel.googlePlay => l10n.billingChannelGooglePlay,
    BillingChannel.appleIap => l10n.billingChannelAppleIap,
    BillingChannel.creditCard => l10n.billingChannelCreditCard,
    BillingChannel.bankDebit => l10n.billingChannelBankDebit,
    BillingChannel.paypal => l10n.billingChannelPaypal,
    BillingChannel.webStripe => l10n.billingChannelWebStripe,
    BillingChannel.other => l10n.billingChannelOther,
  };
}

/// Localized label for [PaymentAccount] (used in logged subscription history).
String paymentAccountLabel(
  PaymentAccount account,
  AppLocalizations l10n,
) {
  return switch (account) {
    PaymentAccount.wechat => l10n.ledgerAccountWechat,
    PaymentAccount.alipay => l10n.ledgerAccountAlipay,
    PaymentAccount.bankCard => l10n.ledgerAccountBankCard,
    PaymentAccount.creditCard => l10n.ledgerAccountCreditCard,
    PaymentAccount.cash => l10n.ledgerAccountCash,
    PaymentAccount.other => l10n.ledgerAccountOther,
  };
}

/// Formats integer basis points (`0..10000`) into a clean numeric percentage
/// string without a trailing `%` (e.g. `2000 -> '20'`, `1310 -> '13.1'`) using
/// strictly integer arithmetic (ZERO floating-point math).
String formatShareBpsWithoutSymbol(int shareBps) {
  final safeBps = shareBps < 0 ? 0 : shareBps;
  final tenths = (safeBps + 5) ~/ 10;
  final whole = tenths ~/ 10;
  final frac = tenths % 10;
  return frac == 0 ? '$whole' : '$whole.$frac';
}

/// Localized label for a single reminder offset in days.
String remindOffsetLabel(int offsetDays, AppLocalizations l10n) {
  if (offsetDays == 0) {
    return l10n.subsReminderSameDay;
  }
  return l10n.subsReminderOffsetDays(offsetDays);
}

/// Compact summary of reminder offsets (e.g. `3d · 1d · Same day`).
String formatRemindOffsets(List<int> offsets, AppLocalizations l10n) {
  final sorted = offsets.where((d) => d >= 0).toSet().toList()
    ..sort((a, b) => b.compareTo(a));
  return sorted.map((d) => remindOffsetLabel(d, l10n)).join(' · ');
}

/// Inline cancellation-path callout well (`docs/UI_SPECS.md` §7.4) with a
/// `48×48dp` copy-to-clipboard button.
class CancelGuideCallout extends StatelessWidget {
  const CancelGuideCallout({
    super.key,
    required this.note,
    this.maxLines,
  });

  final String note;
  final int? maxLines;

  Future<void> _copyNote(BuildContext context) async {
    final l10n = context.l10n;
    await Clipboard.setData(ClipboardData(text: note));
    if (!context.mounted) return;
    showLeakGuardSnackBar(
      context,
      message: l10n.feedbackCopied,
      duration: const Duration(seconds: 2),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.fromLTRB(
        LeakGuardSpacing.sm,
        LeakGuardSpacing.xs,
        LeakGuardSpacing.xxs,
        LeakGuardSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: const BorderRadius.all(Radius.circular(LeakGuardRadius.sm)),
        border: isDark ? Border.all(color: colorScheme.outlineVariant) : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ExcludeSemantics(
            child: Icon(
              Icons.route_rounded,
              size: LeakGuardIconSize.xs,
              color: colorScheme.secondary,
            ),
          ),
          const SizedBox(width: LeakGuardSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.subsCancelGuideLabel,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.secondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  note,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurface,
                  ),
                  maxLines: maxLines,
                  overflow: maxLines != null ? TextOverflow.ellipsis : null,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: l10n.actionCopy,
            onPressed: () => _copyNote(context),
            icon: Icon(
              Icons.copy_rounded,
              size: LeakGuardIconSize.sm,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Confirmation dialog before permanently deleting a subscription.
Future<bool> showDeleteSubscriptionDialog(
  BuildContext context,
  Subscription subscription,
) async {
  final l10n = context.l10n;
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: Text(l10n.actionDelete),
        content: Text(subscription.name),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.actionDelete),
          ),
        ],
      );
    },
  );
  return result ?? false;
}
