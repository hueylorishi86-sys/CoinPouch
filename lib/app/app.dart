import 'dart:async';
import 'dart:ui' show FrameTiming;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../core/domain/entities.dart' show toUtcCalendarDate;
import '../core/domain/ports.dart' show notificationSchedulerProvider;
import '../core/domain/reminder_plan.dart' show LocalWallTime;
import '../core/widgets/dynamic_glass_backdrop.dart';
import '../features/dashboard/presentation/dashboard_providers.dart'
    show dashboardExactAlarmPermissionProvider;
import '../features/onboarding/presentation/brand_splash_overlay.dart';
import '../features/settings/presentation/app_lock_gate.dart';
import '../features/subscriptions/presentation/subscription_ui_helpers.dart'
    show subscriptionsExactAlarmPermissionProvider;
import 'l10n/app_localizations.dart';
import 'platform/app_permissions_channel.dart';
import 'platform/share_intent_channel.dart';
import 'providers/app_preferences_provider.dart';
import 'providers/visual_preferences_provider.dart';
import 'router/app_router.dart';
import 'theme/coinpouch_theme.dart';

/// App-wide scroll behavior that omits Android's Material 3
/// [StretchingOverscrollIndicator] (whose offscreen `saveLayer` interrupts
/// [BackdropFilter] refraction and distorts Liquid Glass cards) and uses
/// smooth bouncing scroll physics.
class CoinPouchScrollBehavior extends MaterialScrollBehavior {
  const CoinPouchScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
}

/// Root widget for CoinPouch (报账卫士), wiring Material 3 Light/Dark themes,
/// bilingual EN/ZH localizations, GoRouter navigation, [AppLockGate],
/// incoming Android Share Intent handling, and non-blocking startup reminder
/// reconciliation.
class CoinPouchApp extends ConsumerStatefulWidget {
  const CoinPouchApp({
    super.key,
    this.enableAppLock = true,
    this.enableStartupReconciliation = true,
  });

  /// Wraps routes with [AppLockGate] when `true` (default in production).
  final bool enableAppLock;

  /// Triggers non-blocking local reminder reconciliation after the first frame.
  final bool enableStartupReconciliation;

  @override
  ConsumerState<CoinPouchApp> createState() => _CoinPouchAppState();
}

class _CoinPouchAppState extends ConsumerState<CoinPouchApp>
    with WidgetsBindingObserver {
  StreamSubscription<List<SharedAttachmentFile>>? _shareSubscription;
  final FpsDegradeEvaluator _fpsEvaluator = FpsDegradeEvaluator();
  bool _timingsCallbackRegistered = false;
  bool _fpsDegradeDispatched = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!DynamicGlassBackdrop.isTestBinding) {
      WidgetsBinding.instance.addTimingsCallback(_onFrameTimings);
      _timingsCallbackRegistered = true;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _listenToIncomingShares();
      if (widget.enableStartupReconciliation) {
        unawaited(_reconcileRemindersSafely());
      }
    });
  }

  @override
  void dispose() {
    if (_timingsCallbackRegistered) {
      WidgetsBinding.instance.removeTimingsCallback(_onFrameTimings);
      _timingsCallbackRegistered = false;
    }
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_shareSubscription?.cancel());
    super.dispose();
  }

  void _onFrameTimings(List<FrameTiming> timings) {
    if (!mounted) {
      return;
    }
    final prefs = ref.read(visualPreferencesProvider);
    if (!prefs.isLoaded ||
        !prefs.glassEffectEnabled ||
        prefs.manualGlassOverride) {
      if (_fpsEvaluator.sampleCount > 0 || _fpsDegradeDispatched) {
        _fpsEvaluator.reset();
        _fpsDegradeDispatched = false;
      }
      return;
    }
    if (_fpsDegradeDispatched) {
      return;
    }
    for (final timing in timings) {
      final workDuration = FpsDegradeEvaluator.effectiveFrameWorkDuration(
        timing.buildDuration,
        timing.rasterDuration,
      );
      if (_fpsEvaluator.recordFrame(workDuration)) {
        _fpsDegradeDispatched = true;
        _fpsEvaluator.reset();
        unawaited(
          ref
              .read(visualPreferencesProvider.notifier)
              .markAutoDegradedForLowFps(),
        );
        break;
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) {
      return;
    }
    try {
      unawaited(ref.read(appPermissionsControllerProvider.notifier).refresh());
    } catch (_) {
      // Safe fallback for isolated tests without full provider overrides.
    }
    try {
      ref.invalidate(dashboardExactAlarmPermissionProvider);
    } catch (_) {
      // Safe fallback for isolated tests without full provider overrides.
    }
    try {
      ref.invalidate(subscriptionsExactAlarmPermissionProvider);
    } catch (_) {
      // Safe fallback for isolated tests without full provider overrides.
    }
  }

  void _listenToIncomingShares() {
    final shareChannel = ref.read(shareIntentChannelProvider);
    unawaited(_consumeInitialSharedFiles(shareChannel));
    try {
      _shareSubscription = shareChannel.watchSharedFiles().listen(
        _openSharedAttachments,
        onError: (Object _, StackTrace _) {
          // Ignore missing platform event channel on non-Android/test hosts.
        },
      );
    } catch (_) {
      // Ignore platform stream errors on desktop/test hosts.
    }
  }

  Future<void> _consumeInitialSharedFiles(ShareIntentChannel shareChannel) async {
    try {
      final files = await shareChannel.getInitialSharedFiles();
      if (!mounted || files.isEmpty) return;
      _openSharedAttachments(files);
    } catch (_) {
      // Never block startup if share intent channel is unavailable.
    }
  }

  void _openSharedAttachments(List<SharedAttachmentFile> files) {
    if (!mounted || files.isEmpty) return;
    final router = ref.read(appRouterProvider);
    final payload = SharedAttachmentPayload(files: files);
    if (payload.isBillFile && payload.firstBillFile != null) {
      unawaited(
        router.push(
          AppRoutePaths.billImport,
          extra: SharedBillFilePayload(file: payload.firstBillFile!),
        ),
      );
      return;
    }
    unawaited(
      router.push(
        AppRoutePaths.receiptCapture,
        extra: payload,
      ),
    );
  }

  Future<void> _reconcileRemindersSafely() async {
    try {
      final scheduler = ref.read(notificationSchedulerProvider);
      final nowLocalDt = DateTime.now();
      final nowLocal = LocalWallTime(
        year: nowLocalDt.year,
        month: nowLocalDt.month,
        day: nowLocalDt.day,
        hour: nowLocalDt.hour,
        minute: nowLocalDt.minute,
      );
      final todayUtc = toUtcCalendarDate(nowLocalDt.toUtc());
      await scheduler.reconcileAllReminders(
        nowLocal: nowLocal,
        todayUtc: todayUtc,
      );
    } catch (_) {
      // Never block first frame or crash on desktop/test platforms.
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(appThemeModeProvider);
    final locale = ref.watch(appLocaleProvider);
    final visualPrefs = ref.watch(visualPreferencesProvider);

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (context) => AppLocalizations.of(context)!.appTitle,
      theme: CoinPouchTheme.light,
      darkTheme: CoinPouchTheme.dark,
      themeMode: themeMode,
      locale: locale,
      scrollBehavior: const CoinPouchScrollBehavior(),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      routerConfig: router,
      builder: (context, child) {
        final content = BrandSplashOverlay(
          child: child ?? const SizedBox.shrink(),
        );
        final gated = widget.enableAppLock
            ? AppLockGate(child: content)
            : content;
        return LiquidGlassWidgets.wrap(
          brightnessResolver: Theme.maybeBrightnessOf,
          respectSystemAccessibility: true,
          child: CoinPouchGlassScope(
            glassEffectEnabled: visualPrefs.glassEffectEnabled,
            bookingSuccessFeedbackEnabled:
                visualPrefs.bookingSuccessFeedbackEnabled,
            child: gated,
          ),
        );
      },
    );
  }
}
