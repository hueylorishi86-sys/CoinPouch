import 'dart:async';
import 'dart:io';

import 'package:coinpouch/app/l10n/l10n_extensions.dart';
import 'package:coinpouch/app/platform/app_permissions_channel.dart';
import 'package:coinpouch/app/platform/platform_capabilities.dart';
import 'package:coinpouch/app/platform/speech_input_channel.dart';
import 'package:coinpouch/app/providers/visual_preferences_provider.dart';
import 'package:coinpouch/app/router/app_router.dart';
import 'package:coinpouch/app/theme/coinpouch_icons.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/core/domain/domain.dart';
import 'package:coinpouch/core/money/money.dart';
import 'package:coinpouch/core/widgets/widgets.dart';
import 'package:coinpouch/features/bill_import/bill_import.dart';
import 'package:coinpouch/features/claims/presentation/claims_ui_helpers.dart';
import 'package:coinpouch/features/dashboard/presentation/dashboard_providers.dart'
    show dashboardExactAlarmPermissionProvider;
import 'package:coinpouch/features/ledger/data/ledger_providers.dart';
import 'package:coinpouch/features/ledger/data/monthly_goals_provider.dart';
import 'package:coinpouch/features/ledger/data/v3_insights_providers.dart';
import 'package:coinpouch/features/ledger/presentation/ledger_ui_helpers.dart';
import 'package:coinpouch/features/ledger/presentation/monthly_budget_sheet.dart';
import 'package:coinpouch/features/ledger/presentation/voice_guide_sheet.dart';
import 'package:coinpouch/features/subscriptions/presentation/subscription_ui_helpers.dart'
    show subscriptionsExactAlarmPermissionProvider;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../data/plaintext_csv_export_service.dart';
import '../domain/backup_reminder_state.dart';
import 'backup_reminder_provider.dart';
import 'settings_providers.dart';
import 'work_mode_provider.dart';

const Duration _kFluidMotionDuration = Duration(milliseconds: 280);

/// Application settings screen (`/settings`) covering base currency, bilingual
/// language toggle, Material 3 light/dark/system theme, Biometric/PIN App Lock,
/// encrypted local backup export & restore, notification health check, and
/// local-first privacy guarantee.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({
    super.key,
    this.initialAction,
    this.onNavigate,
  });

  /// Optional deep-link action (e.g. `'backup'`) to auto-open the corresponding
  /// flow once when entering the screen.
  final String? initialAction;

  /// Optional navigation override for isolated widget tests; defaults to GoRouter.
  final void Function(String location)? onNavigate;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen>
    with AutomaticKeepAliveClientMixin<SettingsScreen>, WidgetsBindingObserver {
  final ScrollController _scrollController = ScrollController();
  bool? _hasExactAlarmPermission;
  bool _checkingNotifications = false;
  bool _exportingPlaintext = false;
  String? _handledInitialAction;
  SpeechAvailability _voiceAvailability = const SpeechAvailability(
    available: false,
    hasPermission: false,
  );

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future<void>.microtask(_refreshNotificationHealth);
    Future<void>.microtask(_refreshVoiceAvailability);
    if (widget.initialAction == 'backup') {
      _scheduleInitialBackupAction();
    }
  }

  @override
  void didUpdateWidget(covariant SettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialAction != oldWidget.initialAction) {
      if (widget.initialAction == 'backup' &&
          _handledInitialAction != 'backup') {
        _scheduleInitialBackupAction();
      } else if (widget.initialAction == null ||
          widget.initialAction!.isEmpty) {
        _handledInitialAction = null;
      }
    }
  }

  void _scheduleInitialBackupAction() {
    _handledInitialAction = 'backup';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      unawaited(_showBackupExportDialog());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(_refreshOnResume());
    }
  }

  Future<void> _refreshOnResume() async {
    try {
      await ref.read(appPermissionsControllerProvider.notifier).refresh();
    } catch (_) {
      // Safe guard for isolated widget tests without native channels.
    }
    if (!mounted) {
      return;
    }
    await Future.wait<void>(<Future<void>>[
      _refreshNotificationHealth(),
      _refreshVoiceAvailability(),
    ]);
  }

  Future<SpeechAvailability> _refreshVoiceAvailabilityAndReturn() async {
    await _refreshVoiceAvailability();
    return _voiceAvailability;
  }

  Future<void> _refreshVoiceAvailability() async {
    final speechChannel = tryReadOptionalProvider(
      ref,
      speechInputChannelProvider,
    );
    if (speechChannel == null) {
      if (mounted) {
        setState(() {
          _voiceAvailability = const SpeechAvailability(
            available: false,
            hasPermission: false,
          );
        });
      }
      return;
    }
    try {
      final availability = await speechChannel.checkAvailability();
      if (mounted) {
        setState(() {
          _voiceAvailability = availability;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _voiceAvailability = const SpeechAvailability(
            available: false,
            hasPermission: false,
          );
        });
      }
    }
  }

  Future<void> _openVoiceGuide() async {
    unawaited(CoinPouchHaptics.selection());
    AppPermissionSnapshot permissions = AppPermissionSnapshot.unknown;
    try {
      permissions = ref.read(appPermissionsControllerProvider);
    } catch (_) {
      permissions = AppPermissionSnapshot.unknown;
    }
    final availability = permissions.isLoaded && _voiceAvailability.available
        ? SpeechAvailability(
            available: _voiceAvailability.available,
            hasPermission: permissions.microphoneGranted,
            hasRecognitionService: _voiceAvailability.hasRecognitionService,
            isOfflineEngine: _voiceAvailability.isOfflineEngine,
          )
        : _voiceAvailability;
    await showVoiceGuideSheet(
      context,
      availability: availability,
      onRefreshAvailability: _refreshVoiceAvailabilityAndReturn,
      onOpenSettings: () async {
        await ref
            .read(appLockControllerProvider.notifier)
            .runWithLockSuppressed(
              () => ref.read(speechInputChannelProvider).openVoiceSettings(),
            );
        if (mounted) {
          await _refreshVoiceAvailability();
          try {
            await ref.read(appPermissionsControllerProvider.notifier).refresh();
          } catch (_) {}
        }
      },
    );
  }

  Future<void> _showPaymentAccountPicker(PaymentAccount currentAccount) async {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final categoryColors = theme.categoryColors;

    final selected = await showModalBottomSheet<PaymentAccount>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) {
        final sheetTheme = Theme.of(sheetContext);
        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: CoinPouchSpacing.lg,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.settingsDefaultAccountTitle,
                            style: sheetTheme.textTheme.headlineSmall,
                          ),
                          const SizedBox(height: CoinPouchSpacing.xxs),
                          Text(
                            l10n.settingsDefaultAccountSub,
                            style: sheetTheme.textTheme.bodySmall?.copyWith(
                              color: sheetTheme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.actionClose,
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: CoinPouchSpacing.xs),
              const Divider(height: 1),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final account in PaymentAccount.values)
                      ListTile(
                        key: ValueKey(
                          'payment_account_option_${account.dbValue}',
                        ),
                        leading: CategorySquircle(
                          token: _paymentAccountToken(
                            categoryColors,
                            account,
                          ),
                          size: CategorySquircleSize.compact,
                          iconBuilder:
                              account == PaymentAccount.wechat ||
                                  account == PaymentAccount.alipay
                              ? (iconSize, iconColor) =>
                                    PaymentAccountBrandIcon(
                                      account: account,
                                      size: iconSize,
                                      iconColor: iconColor,
                                      showBadge: false,
                                    )
                              : null,
                        ),
                        title: Text(paymentAccountLabel(l10n, account)),
                        trailing: account == currentAccount
                            ? Icon(
                                Icons.check_rounded,
                                color: sheetTheme.colorScheme.primary,
                              )
                            : null,
                        onTap: () => Navigator.of(sheetContext).pop(account),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: CoinPouchSpacing.sm),
            ],
          ),
        );
      },
    );

    if (selected != null && mounted) {
      unawaited(CoinPouchHaptics.selection());
      ref.read(lastUsedPaymentAccountProvider.notifier).setAccount(selected);
    }
  }

  CategoryStyleToken _paymentAccountToken(
    CoinPouchCategoryColors categoryColors,
    PaymentAccount account,
  ) {
    final base = switch (account) {
      PaymentAccount.wechat => categoryColors.salary,
      PaymentAccount.alipay => categoryColors.transport,
      PaymentAccount.bankCard => categoryColors.education,
      PaymentAccount.creditCard => categoryColors.subscription,
      PaymentAccount.cash => categoryColors.food,
      PaymentAccount.other => categoryColors.otherExpense,
    };
    return base.copyWith(icon: paymentAccountIcon(account));
  }

  Future<void> _refreshNotificationHealth() async {
    final scheduler = tryReadOptionalProvider(ref, notificationSchedulerProvider);
    if (scheduler == null) {
      if (mounted) {
        setState(() => _hasExactAlarmPermission = false);
      }
      return;
    }
    setState(() => _checkingNotifications = true);
    try {
      final exact = await scheduler.hasExactAlarmPermission();
      if (mounted) {
        setState(() {
          _hasExactAlarmPermission = exact;
          _checkingNotifications = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _hasExactAlarmPermission = false;
          _checkingNotifications = false;
        });
      }
    }
  }

  Future<void> _requestSinglePermission(AppPermissionType type) async {
    unawaited(CoinPouchHaptics.selection());
    try {
      await ref.read(appPermissionsControllerProvider.notifier).request(type);
    } catch (_) {
      // Safe guard for isolated widget tests.
    }
    if (!mounted) {
      return;
    }
    if (type == AppPermissionType.notifications ||
        type == AppPermissionType.exactAlarm) {
      await _refreshNotificationHealth();
      try {
        ref.invalidate(dashboardExactAlarmPermissionProvider);
      } catch (_) {}
      try {
        ref.invalidate(subscriptionsExactAlarmPermissionProvider);
      } catch (_) {}
    } else if (type == AppPermissionType.microphone) {
      await _refreshVoiceAvailability();
    }
  }

  Future<void> _requestNotificationPermissions() async {
    final l10n = context.l10n;
    final scheduler = tryReadOptionalProvider(ref, notificationSchedulerProvider);
    if (scheduler == null) {
      if (mounted) {
        showCoinPouchSnackBar(
          context,
          message: l10n.errorNotificationSchedule,
        );
      }
      return;
    }
    try {
      await scheduler.requestPermissions();
      await _refreshNotificationHealth();
      try {
        await ref.read(appPermissionsControllerProvider.notifier).refresh();
      } catch (_) {}
      try {
        ref.invalidate(dashboardExactAlarmPermissionProvider);
      } catch (_) {}
      try {
        ref.invalidate(subscriptionsExactAlarmPermissionProvider);
      } catch (_) {}
    } catch (_) {
      if (mounted) {
        showCoinPouchSnackBar(
          context,
          message: l10n.errorNotificationSchedule,
        );
      }
    }
  }

  Future<void> _openSystemNotificationSettings() async {
    final opener = ref.read(openNotificationSettingsProvider);
    await opener();
    await _refreshNotificationHealth();
    try {
      await ref.read(appPermissionsControllerProvider.notifier).refresh();
    } catch (_) {}
  }

  Future<void> _resyncReminders() async {
    final l10n = context.l10n;
    final scheduler = tryReadOptionalProvider(ref, notificationSchedulerProvider);
    if (scheduler == null) {
      if (mounted) {
        showCoinPouchSnackBar(
          context,
          message: l10n.errorNotificationSchedule,
        );
      }
      return;
    }
    try {
      final nowLocalDt = DateTime.now();
      await scheduler.reconcileAllReminders(
        nowLocal: LocalWallTime(
          year: nowLocalDt.year,
          month: nowLocalDt.month,
          day: nowLocalDt.day,
          hour: nowLocalDt.hour,
          minute: nowLocalDt.minute,
        ),
        todayUtc: toUtcCalendarDate(nowLocalDt.toUtc()),
      );
      if (mounted) {
        showCoinPouchSnackBar(context, message: l10n.actionDone);
      }
    } catch (_) {
      if (mounted) {
        showCoinPouchSnackBar(
          context,
          message: l10n.errorNotificationSchedule,
        );
      }
    }
  }

  Future<void> _showCurrencyPicker(String currentCode) async {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context);
    final currencies = CurrencyRegistry.all.values.toList(growable: false);

    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.65,
          maxChildSize: 0.9,
          minChildSize: 0.4,
          builder: (_, scrollController) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: CoinPouchSpacing.lg,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.settingsDefaultCurrencyLabel,
                        style: Theme.of(sheetContext).textTheme.headlineSmall,
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.actionClose,
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              const Divider(),
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  itemCount: currencies.length,
                  itemBuilder: (itemContext, index) {
                    final info = currencies[index];
                    final isSelected = info.code == currentCode;
                    return ListTile(
                      key: ValueKey('currency_option_${info.code}'),
                      title: Text(formatCurrencyOption(info, locale)),
                      trailing: isSelected
                          ? Icon(
                              Icons.check_rounded,
                              color: Theme.of(itemContext).colorScheme.primary,
                            )
                          : null,
                      onTap: () => Navigator.of(sheetContext).pop(info.code),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (selected != null && mounted) {
      unawaited(CoinPouchHaptics.selection());
      ref.read(appPreferencesProvider.notifier).setBaseCurrency(selected);
    }
  }

  Future<void> _toggleAppLock(bool enable, AppLockState lockState) async {
    unawaited(CoinPouchHaptics.selection());
    if (enable && !lockState.hasPin && !lockState.isBiometricAvailable) {
      final pinSet = await _showSetPinDialog(hasExistingPin: lockState.hasPin);
      if (pinSet != true || !mounted) {
        return;
      }
    }
    await ref.read(appLockControllerProvider.notifier).setLockEnabled(enable);
  }

  Future<bool?> _showSetPinDialog({required bool hasExistingPin}) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => _SetPinDialog(hasExistingPin: hasExistingPin),
    );
  }

  Future<void> _showBackupExportDialog() {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => const _BackupExportDialog(),
    );
  }

  Future<void> _confirmAndExportPlaintextCsv() async {
    if (_exportingPlaintext) {
      return;
    }
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('plaintext_export_confirm_dialog'),
        title: Text(l10n.plaintextExportWarningTitle),
        content: Text(l10n.plaintextExportWarningBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            key: const ValueKey('plaintext_export_confirm_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.plaintextExportConfirmAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }

    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _exportingPlaintext = true);
    try {
      final baseDir = await ref.read(backupExportDirectoryProvider)();
      final result = await ref
          .read(plaintextCsvExportServiceProvider)
          .exportAllToDirectory(baseDir);
      await ref
          .read(appLockControllerProvider.notifier)
          .runWithLockSuppressed(
            () => ref.read(packSharePortProvider).shareFiles(
              result.filePaths,
              subject: l10n.settingsPlaintextExportLabel,
            ),
          );
      showCoinPouchSnackBarWithMessenger(
        messenger,
        message: l10n.plaintextExportSuccess(
          result.filePaths.length,
          formatFileSizeBytes(result.totalFileSizeBytes),
        ),
      );
    } catch (_) {
      showCoinPouchSnackBarWithMessenger(
        messenger,
        message: l10n.errorUnexpected,
      );
    } finally {
      if (mounted) {
        setState(() => _exportingPlaintext = false);
      }
    }
  }

  Future<void> _dismissBackupReminder() async {
    unawaited(CoinPouchHaptics.selection());
    final l10n = context.l10n;
    await ref.read(backupReminderControllerProvider.notifier).dismiss();
    if (mounted) {
      showCoinPouchSnackBar(
        context,
        message: l10n.backupReminderDismissedToast,
      );
    }
  }

  Future<void> _showBackupRestoreDialog() {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => const _BackupRestoreDialog(),
    );
  }

  Future<void> _showMonthlyBudgetSheet({
    required String yearMonth,
    required String currencyCode,
    required MonthlyBudget? existing,
  }) async {
    final saved = await showMonthlyBudgetSheet(
      context,
      yearMonth: yearMonth,
      currencyCode: existing?.budget.currencyCode ?? currencyCode,
      currentBudget: existing?.budget,
      initialExcludeReimbursable: existing?.excludeReimbursable ?? true,
      referenceTodayUtc: ref.read(ledgerClockProvider)().toUtc(),
    );
    if (saved != null && mounted) {
      unawaited(CoinPouchHaptics.confirm());
      final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
      showCoinPouchSnackBar(
        context,
        message: context.l10n.budgetSavedToast(
          saved.budget.format(locale: locale),
        ),
      );
    }
  }

  void _openShield() {
    CoinPouchHaptics.selection();
    if (widget.onNavigate != null) {
      widget.onNavigate!(AppRoutePaths.shield);
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      // ignore: discarded_futures
      router.push(AppRoutePaths.shield);
    }
  }

  void _openPiggyBank() {
    CoinPouchHaptics.selection();
    if (widget.onNavigate != null) {
      widget.onNavigate!(AppRoutePaths.piggyBank);
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      // ignore: discarded_futures
      router.push(AppRoutePaths.piggyBank);
    }
  }

  void _openSettlements() {
    CoinPouchHaptics.selection();
    if (widget.onNavigate != null) {
      widget.onNavigate!(AppRoutePaths.claims);
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go(AppRoutePaths.claims);
    }
  }

  void _openBillImport() {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      // ignore: discarded_futures
      router.push(AppRoutePaths.billImport);
      return;
    }
    // ignore: discarded_futures
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const BillImportScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context);
    final localeStr = locale.toString();
    final prefs = ref.watch(appPreferencesProvider);
    final visualPrefs = ref.watch(visualPreferencesProvider);
    final workMode = ref.watch(workModeProvider);
    final defaultAccount = ref.watch(lastUsedPaymentAccountProvider);
    final lockState = ref.watch(appLockControllerProvider);
    final backupReminder = ref.watch(backupReminderControllerProvider);
    AppPermissionSnapshot permissions = AppPermissionSnapshot.unknown;
    try {
      permissions = ref.watch(appPermissionsControllerProvider);
    } catch (_) {
      permissions = AppPermissionSnapshot.unknown;
    }
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;
    final categoryColors = theme.categoryColors;
    final currentCurrencyInfo = CurrencyRegistry.of(prefs.defaultBaseCurrency);

    CoinPouchShieldSummary? shieldSummary;
    try {
      shieldSummary = ref.watch(currentMonthShieldSummaryProvider).value;
    } catch (_) {
      shieldSummary = null;
    }
    MonthlyGoalsSummary? goalsSummary;
    try {
      goalsSummary = ref.watch(currentMonthGoalsSummaryProvider).value;
    } catch (_) {
      goalsSummary = null;
    }

    final nowUtc = ref.watch(ledgerClockProvider)().toUtc();
    final currentYearMonth = MonthlyBudget.formatYearMonth(nowUtc.year, nowUtc.month);
    final budgetsAsync = ref.watch(ledgerMonthBudgetsProvider(currentYearMonth));
    final importBatchesAsync = ref.watch(importBatchesStreamProvider);
    final importBatchCount = importBatchesAsync.value?.length ?? 0;
    MonthlyBudget? currentTotalBudget;
    final loadedBudgets = budgetsAsync.value;
    if (loadedBudgets != null) {
      for (final b in loadedBudgets) {
        if (b.isTotalBudget && b.budget.amountMinor > 0) {
          currentTotalBudget = b;
          break;
        }
      }
    }

    final languageSelection = prefs.locale?.languageCode ?? 'system';
    final isDark = theme.brightness == Brightness.dark;
    final glassTokens = theme.glassTokens;
    final highContrast = MediaQuery.highContrastOf(context);
    final fluidDuration = CoinPouchMotion.resolveDuration(
      context,
      _kFluidMotionDuration,
    );
    final segmentedButtonStyle = ButtonStyle(
      padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
        EdgeInsets.symmetric(horizontal: CoinPouchSpacing.xs),
      ),
      backgroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
        if (states.contains(WidgetState.selected)) {
          return colorScheme.primary.withValues(alpha: highContrast ? 0.24 : 0.16);
        }
        return highContrast
            ? colorScheme.surfaceContainerLow
            : glassTokens.cardGlassFill.withValues(alpha: isDark ? 0.36 : 0.48);
      }),
      side: WidgetStateProperty.resolveWith<BorderSide?>((states) {
        if (states.contains(WidgetState.selected)) {
          return BorderSide(
            color: colorScheme.primary.withValues(alpha: highContrast ? 1.0 : 0.45),
          );
        }
        return BorderSide(
          color: highContrast
              ? colorScheme.outlineVariant
              : glassTokens.cardGlassBorderTop.withValues(alpha: 0.65),
        );
      }),
    );

    final isIOS = PlatformCapabilities.current.isIOS;
    final effectiveExactAlarmGranted = permissions.isLoaded
        ? permissions.exactAlarmGranted
        : _hasExactAlarmPermission == true;
    final effectiveNotificationsGranted = permissions.isLoaded
        ? permissions.notificationsGranted
        : false;
    final effectiveMicrophoneGranted = permissions.isLoaded
        ? permissions.microphoneGranted
        : _voiceAvailability.hasPermission;
    final effectiveCameraGranted = permissions.isLoaded
        ? permissions.cameraGranted
        : false;
    final effectiveVoiceAvailability =
        permissions.isLoaded && _voiceAvailability.available
        ? SpeechAvailability(
            available: _voiceAvailability.available,
            hasPermission: permissions.microphoneGranted,
            hasRecognitionService: _voiceAvailability.hasRecognitionService,
            isOfflineEngine: _voiceAvailability.isOfflineEngine,
          )
        : _voiceAvailability;

    final (
      StatusBadgeTone voiceBadgeTone,
      IconData voiceBadgeIcon,
      String voiceBadgeLabel,
    ) = effectiveVoiceAvailability.isReady
        ? (
            StatusBadgeTone.success,
            Icons.check_circle_rounded,
            l10n.voiceGuideStatusReady,
          )
        : effectiveVoiceAvailability.available &&
              !effectiveVoiceAvailability.hasPermission
        ? (
            StatusBadgeTone.warning,
            Icons.mic_off_rounded,
            l10n.voiceGuideStatusNeedPermission,
          )
        : (
            StatusBadgeTone.info,
            Icons.keyboard_voice_rounded,
            l10n.voiceGuideStatusKeyboardFallback,
          );

    return Scaffold(
      appBar: BrandAppBar(
        shieldLitCount:
            goalsSummary?.completedCount ?? shieldSummary?.unlockedBadgeCount,
        shieldTotalCount:
            goalsSummary?.totalCount ?? shieldSummary?.badges.length,
        shieldPillKey: const ValueKey('settings_brand_shield_pill'),
        onShieldPressed: _openShield,
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: CoinPouchBreakpoints.tabletContentMaxWidth,
            ),
            child: ListView(
              key: const PageStorageKey<String>('settings_scroll_view'),
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(
                CoinPouchSpacing.md,
                CoinPouchSpacing.sm,
                CoinPouchSpacing.md,
                CoinPouchSpacing.xl,
              ),
              children: [
                // Group 1: Quick Entry & Voice
                _SectionTitle(title: l10n.settingsGroupQuickVoice),
                ElevatedSurfaceCard(
                  enableRefraction: true,
                  child: Material(
                    type: MaterialType.transparency,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: CoinPouchSpacing.md,
                            vertical: 10,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  CategorySquircle(
                                    token: categoryColors.transport.copyWith(
                                      icon: CoinPouchIcons.transfer,
                                    ),
                                    size: CategorySquircleSize.compact,
                                  ),
                                  const SizedBox(width: CoinPouchSpacing.sm),
                                  Expanded(
                                    child: Text(
                                      l10n.modeDefaultSettingTitle,
                                      style: theme.textTheme.titleSmall,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: CoinPouchSpacing.xs),
                              SegmentedButton<WorkMode>(
                                key: const ValueKey(
                                  'settings_work_mode_selector',
                                ),
                                showSelectedIcon: false,
                                style: segmentedButtonStyle,
                                segments: [
                                  ButtonSegment<WorkMode>(
                                    value: WorkMode.ledger,
                                    label: _SingleLineSegmentLabel(
                                      text: l10n.modeLedgerFirstTitle,
                                    ),
                                  ),
                                  ButtonSegment<WorkMode>(
                                    value: WorkMode.claims,
                                    label: _SingleLineSegmentLabel(
                                      text: l10n.modeClaimsFirstTitle,
                                    ),
                                  ),
                                ],
                                selected: <WorkMode>{workMode},
                                onSelectionChanged: (selection) {
                                  CoinPouchHaptics.selection();
                                  // ignore: discarded_futures
                                  ref
                                      .read(workModeProvider.notifier)
                                      .setMode(selection.first);
                                },
                              ),
                            ],
                          ),
                        ),
                        const Divider(indent: 64),
                        ListTile(
                          key: const ValueKey('settings_default_account_tile'),
                          leading: CategorySquircle(
                            token: _paymentAccountToken(
                              categoryColors,
                              defaultAccount,
                            ),
                            size: CategorySquircleSize.standard,
                            iconBuilder:
                                defaultAccount == PaymentAccount.wechat ||
                                    defaultAccount == PaymentAccount.alipay
                                ? (iconSize, iconColor) =>
                                      PaymentAccountBrandIcon(
                                        account: defaultAccount,
                                        size: iconSize,
                                        iconColor: iconColor,
                                        showBadge: false,
                                      )
                                : null,
                          ),
                          title: Text(l10n.settingsDefaultAccountTitle),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                paymentAccountLabel(l10n, defaultAccount),
                                key: const ValueKey(
                                  'settings_default_account_value',
                                ),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                l10n.settingsDefaultAccountSub,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                          trailing: const Icon(CoinPouchIcons.chevronRight),
                          onTap: () =>
                              _showPaymentAccountPicker(defaultAccount),
                        ),
                        const Divider(indent: 64),
                        ListTile(
                          key: const ValueKey('settings_voice_guide_tile'),
                          leading: CategorySquircle(
                            token: categoryColors.social.copyWith(
                              icon: CoinPouchIcons.settingsVoice,
                            ),
                            size: CategorySquircleSize.standard,
                          ),
                          title: Text(l10n.settingsVoiceGuideTileTitle),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.settingsVoiceGuideTileSub,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: CoinPouchSpacing.xxs),
                              AnimatedSwitcher(
                                duration: fluidDuration,
                                switchInCurve: CoinPouchMotion.fluidSpring,
                                switchOutCurve: CoinPouchMotion.exitCurve,
                                child: KeyedSubtree(
                                  key: ValueKey(
                                    'settings_voice_status_$voiceBadgeLabel',
                                  ),
                                  child: StatusBadge(
                                    key: const ValueKey(
                                      'settings_voice_status_badge',
                                    ),
                                    tone: voiceBadgeTone,
                                    icon: voiceBadgeIcon,
                                    label: voiceBadgeLabel,
                                    compact: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          trailing: const Icon(CoinPouchIcons.chevronRight),
                          onTap: _openVoiceGuide,
                        ),
                        const Divider(indent: 64),
                        ListTile(
                          key: const ValueKey('settings_monthly_budget_tile'),
                          leading: CategorySquircle(
                            token: categoryColors.salary.copyWith(
                              icon: CoinPouchIcons.piggyBank,
                            ),
                            size: CategorySquircleSize.standard,
                          ),
                          title: Text(l10n.budgetSettingTitle),
                          subtitle: AnimatedSwitcher(
                            duration: fluidDuration,
                            switchInCurve: CoinPouchMotion.fluidSpring,
                            switchOutCurve: CoinPouchMotion.exitCurve,
                            child: Align(
                              key: ValueKey<String>(
                                currentTotalBudget != null
                                    ? 'budget_${currentTotalBudget.budget.currencyCode}_${currentTotalBudget.budget.amountMinor}'
                                    : 'budget_unset',
                              ),
                              alignment: AlignmentDirectional.centerStart,
                              child: currentTotalBudget != null
                                  ? MoneyText(
                                      currentTotalBudget.budget,
                                      key: const ValueKey(
                                        'settings_monthly_budget_value',
                                      ),
                                      style: theme.textTheme.bodyMedium?.tabular
                                          .copyWith(
                                            color: colorScheme.primary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    )
                                  : Text(
                                      l10n.budgetNotSet,
                                      key: const ValueKey(
                                        'settings_monthly_budget_value',
                                      ),
                                      style: theme.textTheme.bodyMedium?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                            ),
                          ),
                          trailing: const Icon(CoinPouchIcons.chevronRight),
                          onTap: () => _showMonthlyBudgetSheet(
                            yearMonth: currentYearMonth,
                            currencyCode: prefs.defaultBaseCurrency,
                            existing: currentTotalBudget,
                          ),
                        ),
                        const Divider(indent: 64),
                        ListTile(
                          key: const ValueKey('settings_currency_tile'),
                          leading: CategorySquircle(
                            token: categoryColors.education.copyWith(
                              icon: CoinPouchIcons.settingsCurrency,
                            ),
                            size: CategorySquircleSize.standard,
                          ),
                          title: Text(l10n.settingsDefaultCurrencyLabel),
                          subtitle: Text(
                            formatCurrencyOption(currentCurrencyInfo, locale),
                            style: theme.textTheme.bodyMedium?.tabular,
                          ),
                          trailing: const Icon(CoinPouchIcons.chevronRight),
                          onTap: () =>
                              _showCurrencyPicker(prefs.defaultBaseCurrency),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: CoinPouchSpacing.md),

                // Group 2: Assets & Settlements
                _SectionTitle(title: l10n.settingsGroupAssets),
                ElevatedSurfaceCard(
                  enableRefraction: true,
                  child: Material(
                    type: MaterialType.transparency,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ListTile(
                          key: const ValueKey('settings_piggy_bank_tile'),
                          leading: CategorySquircle(
                            token: categoryColors.health.copyWith(
                              icon: CoinPouchIcons.piggyBank,
                            ),
                            size: CategorySquircleSize.standard,
                          ),
                          title: Text(l10n.piggyTitle),
                          subtitle: Text(l10n.piggyQuickEntrySub),
                          trailing: const Icon(CoinPouchIcons.chevronRight),
                          onTap: _openPiggyBank,
                        ),
                        const Divider(indent: 64),
                        ListTile(
                          key: const ValueKey('settings_settlements_tile'),
                          leading: CategorySquircle(
                            token: categoryColors.travel.copyWith(
                              icon: CoinPouchIcons.settingsSettlements,
                            ),
                            size: CategorySquircleSize.standard,
                          ),
                          title: Text(l10n.settingsSettlementsTileTitle),
                          subtitle: Text(l10n.settingsSettlementsTileSub),
                          trailing: const Icon(CoinPouchIcons.chevronRight),
                          onTap: _openSettlements,
                        ),
                        const Divider(indent: 64),
                        ListTile(
                          key: const ValueKey('settings_shield_tile'),
                          leading: CategorySquircle(
                            token: categoryColors.salary.copyWith(
                              icon: CoinPouchIcons.shield,
                            ),
                            size: CategorySquircleSize.standard,
                          ),
                          title: Text(l10n.settingsShieldEntryTitle),
                          subtitle: Text(l10n.settingsShieldEntrySub),
                          trailing: const Icon(CoinPouchIcons.chevronRight),
                          onTap: _openShield,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: CoinPouchSpacing.md),

                // Group 3: Appearance & Language
                _SectionTitle(title: l10n.settingsGroupAppearance),
                ElevatedSurfaceCard(
                  enableRefraction: true,
                  child: Material(
                    type: MaterialType.transparency,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: CoinPouchSpacing.md,
                          vertical: 10,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                CategorySquircle(
                                  token: categoryColors.utilities.copyWith(
                                    icon: CoinPouchIcons.settingsLanguage,
                                  ),
                                  size: CategorySquircleSize.compact,
                                ),
                                const SizedBox(width: CoinPouchSpacing.sm),
                                Expanded(
                                  child: Text(
                                    l10n.settingsLanguageLabel,
                                    style: theme.textTheme.titleSmall,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: CoinPouchSpacing.xs),
                            SegmentedButton<String>(
                              key: const ValueKey('settings_language_selector'),
                              showSelectedIcon: false,
                              style: segmentedButtonStyle,
                              segments: [
                                ButtonSegment<String>(
                                  value: 'system',
                                  label: _SingleLineSegmentLabel(
                                    text: l10n.settingsLanguageSystem,
                                  ),
                                ),
                                ButtonSegment<String>(
                                  value: 'en',
                                  label: _SingleLineSegmentLabel(
                                    text: l10n.settingsLanguageEn,
                                  ),
                                ),
                                ButtonSegment<String>(
                                  value: 'zh',
                                  label: _SingleLineSegmentLabel(
                                    text: l10n.settingsLanguageZh,
                                  ),
                                ),
                              ],
                              selected: <String>{languageSelection},
                              onSelectionChanged: (selection) {
                                CoinPouchHaptics.selection();
                                final value = selection.first;
                                final nextLocale = switch (value) {
                                  'en' => const Locale('en'),
                                  'zh' => const Locale('zh'),
                                  _ => null,
                                };
                                ref
                                    .read(appPreferencesProvider.notifier)
                                    .setLocale(nextLocale);
                              },
                            ),
                          ],
                        ),
                      ),
                      const Divider(indent: 16, endIndent: 16),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: CoinPouchSpacing.md,
                          vertical: 10,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                CategorySquircle(
                                  token: categoryColors.entertainment.copyWith(
                                    icon: CoinPouchIcons.settingsTheme,
                                  ),
                                  size: CategorySquircleSize.compact,
                                ),
                                const SizedBox(width: CoinPouchSpacing.sm),
                                Expanded(
                                  child: Text(
                                    l10n.settingsThemeLabel,
                                    style: theme.textTheme.titleSmall,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: CoinPouchSpacing.xs),
                            SegmentedButton<ThemeMode>(
                              key: const ValueKey('settings_theme_selector'),
                              showSelectedIcon: false,
                              style: segmentedButtonStyle,
                              segments: [
                                ButtonSegment<ThemeMode>(
                                  value: ThemeMode.system,
                                  label: _SingleLineSegmentLabel(
                                    text: l10n.settingsThemeSystem,
                                  ),
                                ),
                                ButtonSegment<ThemeMode>(
                                  value: ThemeMode.light,
                                  label: _SingleLineSegmentLabel(
                                    text: l10n.settingsThemeLight,
                                  ),
                                ),
                                ButtonSegment<ThemeMode>(
                                  value: ThemeMode.dark,
                                  label: _SingleLineSegmentLabel(
                                    text: l10n.settingsThemeDark,
                                  ),
                                ),
                              ],
                              selected: <ThemeMode>{prefs.themeMode},
                              onSelectionChanged: (selection) {
                                CoinPouchHaptics.selection();
                                ref
                                    .read(appPreferencesProvider.notifier)
                                    .setThemeMode(selection.first);
                              },
                            ),
                          ],
                        ),
                      ),
                      const Divider(indent: 64),
                      SwitchListTile(
                        key: const ValueKey('settings_glass_effect_switch'),
                        secondary: CategorySquircle(
                          token: categoryColors.entertainment.copyWith(
                            icon: CoinPouchIcons.settingsGlassEffect,
                          ),
                          size: CategorySquircleSize.standard,
                        ),
                        title: Text(l10n.settingsGlassEffectTitle),
                        subtitle: Text(
                          visualPrefs.autoDegradedForFps
                              ? l10n.settingsGlassEffectAutoDegraded
                              : (visualPrefs.glassEffectEnabled
                                    ? l10n.settingsGlassEffectSubOn
                                    : l10n.settingsGlassEffectSubOff),
                        ),
                        value: visualPrefs.glassEffectEnabled,
                        onChanged: (value) {
                          CoinPouchHaptics.selection();
                          unawaited(
                            ref
                                .read(visualPreferencesProvider.notifier)
                                .setGlassEffectEnabled(value),
                          );
                        },
                      ),
                      const Divider(indent: 64),
                      SwitchListTile(
                        key: const ValueKey('settings_booking_feedback_switch'),
                        secondary: CategorySquircle(
                          token: categoryColors.salary.copyWith(
                            icon: CoinPouchIcons.settingsBookingFeedback,
                          ),
                          size: CategorySquircleSize.standard,
                        ),
                        title: Text(l10n.settingsBookingFeedbackTitle),
                        subtitle: Text(l10n.settingsBookingFeedbackSub),
                        value: visualPrefs.bookingSuccessFeedbackEnabled,
                        onChanged: (value) {
                          CoinPouchHaptics.selection();
                          unawaited(
                            ref
                                .read(visualPreferencesProvider.notifier)
                                .setBookingSuccessFeedbackEnabled(value),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                ),

                const SizedBox(height: CoinPouchSpacing.md),

                // Group 4: Security & Local Backup
                _SectionTitle(title: l10n.settingsGroupSecurity),
                if (backupReminder.shouldShow) ...[
                  _SettingsBackupReminderBanner(
                    reminder: backupReminder,
                    onBackupNow: _showBackupExportDialog,
                    onDismiss: _dismissBackupReminder,
                  ),
                  const SizedBox(height: CoinPouchSpacing.xs),
                ],
                ElevatedSurfaceCard(
                  enableRefraction: true,
                  child: Material(
                    type: MaterialType.transparency,
                    child: Column(
                      children: [
                      SwitchListTile(
                        key: const ValueKey('settings_app_lock_switch'),
                        secondary: CategorySquircle(
                          token: categoryColors.subscription.copyWith(
                            icon: CoinPouchIcons.settingsSecurity,
                          ),
                          size: CategorySquircleSize.standard,
                        ),
                        title: Text(l10n.settingsAppLockLabel),
                        subtitle: Text(l10n.settingsAppLockSub),
                        value: lockState.isEnabled,
                        onChanged: (value) => _toggleAppLock(value, lockState),
                      ),
                      const Divider(indent: 64),
                      ListTile(
                        key: const ValueKey('settings_pin_tile'),
                        leading: CategorySquircle(
                          token: categoryColors.travel.copyWith(
                            icon: CoinPouchIcons.settingsBiometric,
                          ),
                          size: CategorySquircleSize.standard,
                        ),
                        title: Text(l10n.settingsPinLabel),
                        subtitle: lockState.hasPin
                            ? Align(
                                alignment: Alignment.centerLeft,
                                child: Padding(
                                  padding: const EdgeInsets.only(
                                    top: CoinPouchSpacing.xxs,
                                  ),
                                  child: StatusBadge(
                                    tone: StatusBadgeTone.success,
                                    icon: Icons.verified_rounded,
                                    label: l10n.settingsPinStatusEnabled,
                                    compact: true,
                                  ),
                                ),
                              )
                            : Text(l10n.settingsPinStatusNotSet),
                        trailing: TextButton(
                          key: const ValueKey('settings_pin_action_button'),
                          onPressed: () =>
                              _showSetPinDialog(hasExistingPin: lockState.hasPin),
                          child: Text(
                            lockState.hasPin
                                ? l10n.settingsPinActionChange
                                : l10n.settingsPinActionSet,
                          ),
                        ),
                      ),
                      const Divider(indent: 64),
                      ListTile(
                        key: const ValueKey('settings_backup_export_tile'),
                        leading: CategorySquircle(
                          token: categoryColors.housing.copyWith(
                            icon: CoinPouchIcons.settingsBackup,
                          ),
                          size: CategorySquircleSize.standard,
                        ),
                        title: Text(l10n.settingsBackupExportLabel),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l10n.settingsBackupDescV5),
                            if (backupReminder.shouldShow) ...[
                              const SizedBox(height: CoinPouchSpacing.xxs),
                              StatusBadge(
                                key: const ValueKey('settings_backup_due_badge'),
                                tone: StatusBadgeTone.warning,
                                icon: CoinPouchIcons.subscriptionCalendar,
                                label: l10n.backupReminderBadgeDue,
                                compact: true,
                              ),
                            ],
                          ],
                        ),
                        trailing: const Icon(CoinPouchIcons.chevronRight),
                        onTap: _showBackupExportDialog,
                      ),
                      const Divider(indent: 64),
                      ListTile(
                        key: const ValueKey('settings_plaintext_export_tile'),
                        leading: CategorySquircle(
                          token: categoryColors.education.copyWith(
                            icon: CoinPouchIcons.settingsExport,
                          ),
                          size: CategorySquircleSize.standard,
                        ),
                        title: Text(l10n.settingsPlaintextExportLabel),
                        subtitle: Text(l10n.settingsPlaintextExportSub),
                        trailing: _exportingPlaintext
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(CoinPouchIcons.chevronRight),
                        onTap: _exportingPlaintext
                            ? null
                            : _confirmAndExportPlaintextCsv,
                      ),
                      const Divider(indent: 64),
                      ListTile(
                        key: const ValueKey('settings_backup_restore_tile'),
                        leading: CategorySquircle(
                          token: categoryColors.food.copyWith(
                            icon: CoinPouchIcons.settingsRestore,
                          ),
                          size: CategorySquircleSize.standard,
                        ),
                        title: Text(l10n.settingsBackupRestoreLabel),
                        subtitle: Text(l10n.settingsBackupRestoreSub),
                        trailing: const Icon(CoinPouchIcons.chevronRight),
                        onTap: _showBackupRestoreDialog,
                      ),
                      const Divider(indent: 64),
                      ListTile(
                        key: const ValueKey('settings_bill_import_tile'),
                        leading: CategorySquircle(
                          token: categoryColors.utilities.copyWith(
                            icon: CoinPouchIcons.settingsRestore,
                          ),
                          size: CategorySquircleSize.standard,
                        ),
                        title: Text(l10n.billImportSettingsTitle),
                        subtitle: Text(
                          l10n.billImportSettingsSub(importBatchCount),
                          style: theme.textTheme.bodyMedium?.tabular,
                        ),
                        trailing: const Icon(CoinPouchIcons.chevronRight),
                        onTap: _openBillImport,
                      ),
                    ],
                  ),
                ),
                ),

                const SizedBox(height: CoinPouchSpacing.md),

                // Group 5: Reminders & About
                _SectionTitle(title: l10n.settingsGroupSystem),
                ElevatedSurfaceCard(
                  enableRefraction: true,
                  child: Material(
                    type: MaterialType.transparency,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                      Padding(
                        padding: const EdgeInsets.all(CoinPouchSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                CategorySquircle(
                                  token: effectiveExactAlarmGranted
                                      ? categoryColors.health.copyWith(
                                          icon: CoinPouchIcons.settingsNotifications,
                                        )
                                      : categoryColors.food.copyWith(
                                          icon: CoinPouchIcons.settingsNotifications,
                                        ),
                                  size: CategorySquircleSize.standard,
                                ),
                                const SizedBox(width: CoinPouchSpacing.sm),
                                Expanded(
                                  child: Text(
                                    l10n.settingsNotificationStatusLabel,
                                    style: theme.textTheme.titleSmall,
                                  ),
                                ),
                                AnimatedSwitcher(
                                  duration: fluidDuration,
                                  switchInCurve: CoinPouchMotion.fluidSpring,
                                  switchOutCurve: CoinPouchMotion.exitCurve,
                                  child: _checkingNotifications
                                      ? const SizedBox(
                                          key: ValueKey(
                                            'settings_notif_checking',
                                          ),
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : StatusBadge(
                                          key: const ValueKey(
                                            'settings_exact_alarm_badge',
                                          ),
                                          tone: effectiveExactAlarmGranted
                                              ? StatusBadgeTone.success
                                              : StatusBadgeTone.warning,
                                          icon: effectiveExactAlarmGranted
                                              ? Icons.check_circle_rounded
                                              : Icons.warning_amber_rounded,
                                          label: effectiveExactAlarmGranted
                                              ? l10n.permissionStatusGranted
                                              : l10n.permissionStatusDenied,
                                          compact: true,
                                        ),
                                ),
                              ],
                            ),
                            const SizedBox(height: CoinPouchSpacing.xs),
                            Text(
                              l10n.permissionBannerBody,
                              style: theme.textTheme.bodySmall,
                            ),
                            if (isIOS) ...[
                              const SizedBox(height: CoinPouchSpacing.sm),
                              Container(
                                key: const ValueKey(
                                  'settings_ios_capability_notice',
                                ),
                                padding: const EdgeInsets.all(
                                  CoinPouchSpacing.sm,
                                ),
                                decoration: BoxDecoration(
                                  color: highContrast
                                      ? colorScheme.surfaceContainerLow
                                      : colorScheme.primaryContainer.withValues(
                                          alpha: isDark ? 0.28 : 0.45,
                                        ),
                                  borderRadius:
                                      CoinPouchRadius.cardBorderRadius,
                                  border: Border.all(
                                    color: highContrast
                                        ? colorScheme.outlineVariant
                                        : colorScheme.primary.withValues(
                                            alpha: isDark ? 0.35 : 0.25,
                                          ),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.info_outline_rounded,
                                      size: 20,
                                      color: colorScheme.primary,
                                    ),
                                    const SizedBox(width: CoinPouchSpacing.xs),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            l10n.iosPlatformNoticeTitle,
                                            style: theme.textTheme.labelLarge,
                                          ),
                                          const SizedBox(
                                            height: CoinPouchSpacing.xxs,
                                          ),
                                          Text(
                                            l10n.iosPlatformNoticeBody,
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: CoinPouchSpacing.sm),
                            _PermissionStatusRow(
                              key: const ValueKey(
                                'settings_perm_row_notifications',
                              ),
                              actionKey: const ValueKey(
                                'settings_perm_action_notifications',
                              ),
                              icon: CoinPouchIcons.settingsNotifications,
                              label: l10n.permissionItemNotifications,
                              granted: effectiveNotificationsGranted,
                              grantedLabel: l10n.permissionStatusGranted,
                              deniedLabel: l10n.permissionStatusDenied,
                              actionLabel: l10n.permissionActionAuthorize,
                              onAuthorize: () => _requestSinglePermission(
                                AppPermissionType.notifications,
                              ),
                            ),
                            if (!isIOS) ...[
                              const SizedBox(height: CoinPouchSpacing.xs),
                              _PermissionStatusRow(
                                key: const ValueKey(
                                  'settings_perm_row_exactAlarm',
                                ),
                                actionKey: const ValueKey(
                                  'settings_perm_action_exactAlarm',
                                ),
                                icon: CoinPouchIcons.subscriptionCalendar,
                                label: l10n.permissionItemExactAlarm,
                                granted: effectiveExactAlarmGranted,
                                grantedLabel: l10n.permissionStatusGranted,
                                deniedLabel: l10n.permissionStatusDenied,
                                actionLabel: l10n.permissionActionAuthorize,
                                onAuthorize: () => _requestSinglePermission(
                                  AppPermissionType.exactAlarm,
                                ),
                              ),
                            ],
                            const SizedBox(height: CoinPouchSpacing.xs),
                            _PermissionStatusRow(
                              key: const ValueKey(
                                'settings_perm_row_microphone',
                              ),
                              actionKey: const ValueKey(
                                'settings_perm_action_microphone',
                              ),
                              icon: CoinPouchIcons.settingsVoice,
                              label: l10n.permissionItemMicrophone,
                              granted: effectiveMicrophoneGranted,
                              grantedLabel: l10n.permissionStatusGranted,
                              deniedLabel: l10n.permissionStatusDenied,
                              actionLabel: l10n.permissionActionAuthorize,
                              onAuthorize: () => _requestSinglePermission(
                                AppPermissionType.microphone,
                              ),
                            ),
                            const SizedBox(height: CoinPouchSpacing.xs),
                            _PermissionStatusRow(
                              key: const ValueKey('settings_perm_row_camera'),
                              actionKey: const ValueKey(
                                'settings_perm_action_camera',
                              ),
                              icon: CoinPouchIcons.camera,
                              label: l10n.permissionItemCamera,
                              granted: effectiveCameraGranted,
                              grantedLabel: l10n.permissionStatusGranted,
                              deniedLabel: l10n.permissionStatusDenied,
                              actionLabel: l10n.permissionActionAuthorize,
                              onAuthorize: () => _requestSinglePermission(
                                AppPermissionType.camera,
                              ),
                            ),
                            const SizedBox(height: CoinPouchSpacing.sm),
                            Wrap(
                              spacing: CoinPouchSpacing.xs,
                              runSpacing: CoinPouchSpacing.xs,
                              children: [
                                FilledButton.tonalIcon(
                                  key: const ValueKey('settings_request_notif_button'),
                                  onPressed: _requestNotificationPermissions,
                                  icon: const Icon(Icons.notifications_none_rounded),
                                  label: Text(l10n.actionConfirm),
                                ),
                                OutlinedButton.icon(
                                  key: const ValueKey('settings_open_notif_settings_button'),
                                  onPressed: _openSystemNotificationSettings,
                                  icon: const Icon(Icons.settings_outlined),
                                  label: Text(l10n.permissionBannerAction),
                                ),
                                TextButton.icon(
                                  key: const ValueKey('settings_resync_reminders_button'),
                                  onPressed: _resyncReminders,
                                  icon: const Icon(Icons.sync_rounded),
                                  label: Text(l10n.subsResyncReminders),
                                ),
                              ],
                            ),
                            if (!isIOS) ...[
                              const SizedBox(height: CoinPouchSpacing.sm),
                              Container(
                                padding: const EdgeInsets.all(
                                  CoinPouchSpacing.sm,
                                ),
                                decoration: BoxDecoration(
                                  color: highContrast
                                      ? colorScheme.surfaceContainerLow
                                      : glassTokens.cardGlassFill.withValues(
                                          alpha: isDark ? 0.36 : 0.45,
                                        ),
                                  borderRadius:
                                      CoinPouchRadius.cardBorderRadius,
                                  border: Border.all(
                                    color: highContrast
                                        ? colorScheme.outlineVariant
                                        : glassTokens.cardGlassBorderTop
                                              .withValues(
                                                alpha: isDark ? 0.25 : 0.50,
                                              ),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.permissionOemTipsTitle,
                                      style: theme.textTheme.labelLarge,
                                    ),
                                    const SizedBox(
                                      height: CoinPouchSpacing.xxs,
                                    ),
                                    Text(
                                      l10n.permissionOemTipsBody,
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const Divider(indent: 64),
                      Padding(
                        padding: const EdgeInsets.all(CoinPouchSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CategorySquircle(
                                  token: categoryColors.otherExpense.copyWith(
                                    icon: CoinPouchIcons.shieldCheck,
                                  ),
                                  size: CategorySquircleSize.compact,
                                ),
                                const SizedBox(width: CoinPouchSpacing.xs),
                                StatusBadge.localOffline(l10n),
                              ],
                            ),
                            const SizedBox(height: CoinPouchSpacing.sm),
                            Text(
                              l10n.settingsPrivacyStatement,
                              style: theme.textTheme.bodyMedium,
                            ),
                            const SizedBox(height: CoinPouchSpacing.sm),
                            const Divider(),
                            const SizedBox(height: CoinPouchSpacing.xs),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  l10n.settingsVersionLabel,
                                  style: theme.textTheme.bodyMedium,
                                ),
                                Text(
                                  l10n.settingsVersionValue('1.0.0', '1'),
                                  key: const ValueKey('settings_version_value'),
                                  style: theme.textTheme.bodyMedium?.tabular,
                                ),
                              ],
                            ),
                            if (currentTotalBudget != null &&
                                currentTotalBudget.excludeReimbursable) ...[
                              const SizedBox(height: CoinPouchSpacing.xxs),
                              Text(
                                '${l10n.budgetSettingTitle}: ${currentTotalBudget.budget.format(locale: localeStr)} · ${l10n.budgetExcludeReimbursable}',
                                style: theme.textTheme.bodySmall?.tabular.copyWith(
                                  color: semantic.onNeutralContainer,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SingleLineSegmentLabel extends StatelessWidget {
  const _SingleLineSegmentLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        maxLines: 1,
        softWrap: false,
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        left: CoinPouchSpacing.xxs,
        bottom: CoinPouchSpacing.xs,
      ),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}

class _SettingsBackupReminderBanner extends StatelessWidget {
  const _SettingsBackupReminderBanner({
    required this.reminder,
    required this.onBackupNow,
    required this.onDismiss,
  });

  final BackupReminderState reminder;
  final VoidCallback onBackupNow;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final semantic = theme.semanticColors;
    final title = reminder.lastBackupAtUtc == null
        ? l10n.backupReminderBannerNeverTitle
        : l10n.backupReminderBannerOverdueTitle(
            reminder.daysSinceLastBackup ?? 0,
          );

    return ElevatedSurfaceCard(
      key: const ValueKey('settings_backup_reminder_banner'),
      enableRefraction: false,
      padding: const EdgeInsets.fromLTRB(
        CoinPouchSpacing.md,
        CoinPouchSpacing.sm,
        CoinPouchSpacing.xs,
        CoinPouchSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  Icons.shield_outlined,
                  size: CoinPouchIconSize.md,
                  color: semantic.warning,
                ),
              ),
              const SizedBox(width: CoinPouchSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: CoinPouchSpacing.xxs),
                    Text(
                      l10n.backupReminderBannerBody,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: const ValueKey('settings_backup_reminder_dismiss'),
                tooltip: l10n.actionClose,
                visualDensity: VisualDensity.compact,
                onPressed: onDismiss,
                icon: const Icon(Icons.close_rounded, size: 18),
              ),
            ],
          ),
          const SizedBox(height: CoinPouchSpacing.xs),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Padding(
              padding: const EdgeInsets.only(right: CoinPouchSpacing.xs),
              child: FilledButton.tonalIcon(
                key: const ValueKey('settings_backup_reminder_cta'),
                onPressed: onBackupNow,
                icon: const Icon(Icons.enhanced_encryption_outlined, size: 18),
                label: Text(l10n.backupReminderActionNow),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SetPinDialog extends ConsumerStatefulWidget {
  const _SetPinDialog({required this.hasExistingPin});

  final bool hasExistingPin;

  @override
  ConsumerState<_SetPinDialog> createState() => _SetPinDialogState();
}

class _SetPinDialogState extends ConsumerState<_SetPinDialog> {
  final TextEditingController _pinController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();
  String? _error;
  bool _saving = false;

  static final RegExp _sixDigits = RegExp(r'^\d{6}$');

  @override
  void dispose() {
    _pinController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    final pin = _pinController.text.trim();
    final confirm = _confirmController.text.trim();
    if (!_sixDigits.hasMatch(pin) || pin != confirm) {
      setState(() => _error = l10n.settingsPinMismatchError);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(appLockControllerProvider.notifier).setPin(pin);
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = l10n.errorUnexpected;
        });
      }
    }
  }

  Future<void> _clear() async {
    setState(() => _saving = true);
    await ref.read(appLockControllerProvider.notifier).clearPin();
    if (mounted) {
      Navigator.of(context).pop(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.settingsPinLabel),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.settingsAppLockSub,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: CoinPouchSpacing.md),
          TextField(
            key: const ValueKey('pin_input_field'),
            controller: _pinController,
            obscureText: true,
            maxLength: 6,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: Theme.of(context).textTheme.titleMedium?.tabular,
            decoration: InputDecoration(
              labelText: l10n.settingsPinInputLabel,
              counterText: '',
            ),
          ),
          const SizedBox(height: CoinPouchSpacing.sm),
          TextField(
            key: const ValueKey('pin_confirm_field'),
            controller: _confirmController,
            obscureText: true,
            maxLength: 6,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: Theme.of(context).textTheme.titleMedium?.tabular,
            decoration: InputDecoration(
              labelText: l10n.settingsPinConfirmLabel,
              counterText: '',
              errorText: _error,
            ),
          ),
        ],
      ),
      actions: [
        if (widget.hasExistingPin)
          TextButton(
            key: const ValueKey('pin_clear_button'),
            onPressed: _saving ? null : _clear,
            child: Text(
              l10n.actionDelete,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(
          key: const ValueKey('pin_save_button'),
          onPressed: _saving ? null : _save,
          child: Text(l10n.actionSave),
        ),
      ],
    );
  }
}

class _BackupExportDialog extends ConsumerStatefulWidget {
  const _BackupExportDialog();

  @override
  ConsumerState<_BackupExportDialog> createState() => _BackupExportDialogState();
}

class _BackupExportDialogState extends ConsumerState<_BackupExportDialog> {
  final TextEditingController _passphraseController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();
  bool _obscure = true;
  bool _exporting = false;
  String? _error;
  BackupExportResult? _result;

  @override
  void dispose() {
    _passphraseController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _runExport() async {
    final l10n = context.l10n;
    final passphrase = _passphraseController.text;
    final confirm = _confirmController.text;
    if (passphrase.trim().isEmpty || passphrase != confirm) {
      setState(() => _error = l10n.errorSummaryTitle);
      return;
    }

    final backupPort = tryReadOptionalProvider(ref, backupPortProvider);
    if (backupPort == null) {
      setState(() => _error = l10n.errorUnexpected);
      return;
    }

    setState(() {
      _exporting = true;
      _error = null;
    });

    try {
      final dirProvider = ref.read(backupExportDirectoryProvider);
      final baseDir = await dirProvider();
      final backupDir = Directory(p.join(baseDir.path, 'coinpouch_backups'));
      if (!backupDir.existsSync()) {
        backupDir.createSync(recursive: true);
      }
      final stamp = DateTime.now().toUtc().millisecondsSinceEpoch;
      final outPath = p.join(backupDir.path, 'coinpouch_backup_$stamp.lgbk');

      final res = await backupPort.exportEncryptedBackup(passphrase, outPath);
      await ref
          .read(backupReminderControllerProvider.notifier)
          .recordSuccessfulBackup(res.exportedAtUtc);
      if (mounted) {
        setState(() {
          _exporting = false;
          _result = res;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _exporting = false;
          _error = error is BackupException ? error.message : l10n.errorUnexpected;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.settingsBackupExportLabel),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.settingsBackupDescV5,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: CoinPouchSpacing.md),
          if (_result != null) ...[
            StatusBadge(
              tone: StatusBadgeTone.success,
              icon: Icons.check_circle_rounded,
              label:
                  '${p.basename(_result!.outputPath)} (${formatFileSizeBytes(_result!.fileSizeBytes)})',
              compact: true,
            ),
          ] else ...[
            TextField(
              key: const ValueKey('backup_export_passphrase_field'),
              controller: _passphraseController,
              obscureText: _obscure,
              decoration: InputDecoration(
                labelText: l10n.settingsSectionSecurity,
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
            ),
            const SizedBox(height: CoinPouchSpacing.sm),
            TextField(
              key: const ValueKey('backup_export_confirm_field'),
              controller: _confirmController,
              obscureText: _obscure,
              decoration: InputDecoration(
                labelText: l10n.actionConfirm,
                errorText: _error,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _exporting ? null : () => Navigator.of(context).pop(),
          child: Text(_result != null ? l10n.actionClose : l10n.actionCancel),
        ),
        if (_result != null)
          FilledButton.icon(
            key: const ValueKey('backup_export_share_button'),
            onPressed: () async {
              await ref.read(packSharePortProvider).shareFiles(
                <String>[_result!.outputPath],
                subject: l10n.settingsBackupExportLabel,
              );
            },
            icon: const Icon(Icons.share_rounded),
            label: Text(l10n.exportShareCta),
          )
        else
          FilledButton(
            key: const ValueKey('backup_export_confirm_button'),
            onPressed: _exporting ? null : _runExport,
            child: _exporting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(l10n.actionConfirm),
          ),
      ],
    );
  }
}

class _BackupRestoreDialog extends ConsumerStatefulWidget {
  const _BackupRestoreDialog();

  @override
  ConsumerState<_BackupRestoreDialog> createState() => _BackupRestoreDialogState();
}

class _BackupRestoreDialogState extends ConsumerState<_BackupRestoreDialog> {
  final TextEditingController _passphraseController = TextEditingController();
  String? _selectedPath;
  bool _obscure = true;
  bool _restoring = false;
  String? _error;

  @override
  void dispose() {
    _passphraseController.dispose();
    super.dispose();
  }

  Future<void> _pickBackupFile() async {
    final path = await ref.read(backupFilePickerProvider).pickBackupFile();
    if (path != null && path.isNotEmpty && mounted) {
      setState(() {
        _selectedPath = path;
        _error = null;
      });
    }
  }

  Future<void> _runRestore() async {
    final l10n = context.l10n;
    final passphrase = _passphraseController.text;
    if (_selectedPath == null || passphrase.trim().isEmpty) {
      setState(() => _error = l10n.errorSummaryTitle);
      return;
    }

    final backupPort = tryReadOptionalProvider(ref, backupPortProvider);
    if (backupPort == null) {
      setState(() => _error = l10n.errorUnexpected);
      return;
    }

    setState(() {
      _restoring = true;
      _error = null;
    });

    try {
      await backupPort.restoreEncryptedBackup(passphrase, _selectedPath!);
      if (mounted) {
        final messenger = ScaffoldMessenger.maybeOf(context);
        Navigator.of(context).pop();
        showCoinPouchSnackBarWithMessenger(messenger, message: l10n.actionDone);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _restoring = false;
          _error = error is BackupException ? error.message : l10n.errorUnexpected;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.settingsBackupRestoreLabel),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.settingsBackupRestoreSub,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: CoinPouchSpacing.md),
          OutlinedButton.icon(
            key: const ValueKey('backup_restore_pick_file_button'),
            onPressed: _restoring ? null : _pickBackupFile,
            icon: const Icon(Icons.folder_open_rounded),
            label: Text(
              _selectedPath == null
                  ? l10n.settingsBackupRestoreLabel
                  : p.basename(_selectedPath!),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: CoinPouchSpacing.sm),
          TextField(
            key: const ValueKey('backup_restore_passphrase_field'),
            controller: _passphraseController,
            obscureText: _obscure,
            decoration: InputDecoration(
              labelText: l10n.settingsSectionSecurity,
              errorText: _error,
              suffixIcon: IconButton(
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _restoring ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(
          key: const ValueKey('backup_restore_confirm_button'),
          onPressed: _restoring ? null : _runRestore,
          child: _restoring
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(l10n.actionConfirm),
        ),
      ],
    );
  }
}

class _PermissionStatusRow extends StatelessWidget {
  const _PermissionStatusRow({
    super.key,
    required this.actionKey,
    required this.icon,
    required this.label,
    required this.granted,
    required this.grantedLabel,
    required this.deniedLabel,
    required this.actionLabel,
    required this.onAuthorize,
  });

  final Key actionKey;
  final IconData icon;
  final String label;
  final bool granted;
  final String grantedLabel;
  final String deniedLabel;
  final String actionLabel;
  final VoidCallback onAuthorize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final glassTokens = theme.glassTokens;
    final isDark = theme.brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: CoinPouchSpacing.sm,
        vertical: CoinPouchSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: highContrast
            ? colorScheme.surfaceContainerLow
            : glassTokens.cardGlassFill.withValues(alpha: isDark ? 0.30 : 0.42),
        borderRadius: CoinPouchRadius.cardBorderRadius,
        border: Border.all(
          color: highContrast
              ? colorScheme.outlineVariant
              : glassTokens.cardGlassBorderTop.withValues(
                  alpha: isDark ? 0.22 : 0.45,
                ),
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: CoinPouchIconSize.sm,
            color: granted
                ? colorScheme.primary
                : colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: CoinPouchSpacing.xs),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: CoinPouchSpacing.xs),
          StatusBadge(
            tone: granted ? StatusBadgeTone.success : StatusBadgeTone.warning,
            icon: granted
                ? Icons.check_circle_rounded
                : Icons.warning_amber_rounded,
            label: granted ? grantedLabel : deniedLabel,
            compact: true,
          ),
          const SizedBox(width: CoinPouchSpacing.xs),
          TextButton(
            key: actionKey,
            onPressed: onAuthorize,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(
                horizontal: CoinPouchSpacing.xs,
              ),
              minimumSize: const Size(0, 32),
            ),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}
