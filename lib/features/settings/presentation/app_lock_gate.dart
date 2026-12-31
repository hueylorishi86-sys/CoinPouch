import 'package:coinpouch/app/l10n/l10n_extensions.dart';
import 'package:coinpouch/app/theme/coinpouch_theme.dart';
import 'package:coinpouch/core/security/app_lock_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'settings_providers.dart';

/// Root privacy gate wrapping the app shell (`CoinPouchApp`) when biometric /
/// 6-digit PIN App Lock is enabled.
///
/// Keeps [child] permanently mounted inside a [Stack] so locking and unlocking
/// never destroy active navigation routes or screen state. Suppresses automatic
/// locking during external platform Activities (camera, picker, share, OS
/// settings), during in-flight biometric authentication prompts, and across
/// brief background pauses shorter than [reLockGrace].
class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({
    super.key,
    required this.child,
    this.lockOnResume = true,
    this.reLockGrace = defaultReLockGrace,
    this.clock,
  });

  static const Duration defaultReLockGrace = Duration(seconds: 10);

  final Widget child;
  final bool lockOnResume;
  final Duration reLockGrace;
  final DateTime Function()? clock;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate>
    with WidgetsBindingObserver {
  String _enteredPin = '';
  bool _authenticating = false;
  bool _pinError = false;
  Duration? _lockoutRemaining;
  bool _autoBiometricAttempted = false;
  DateTime? _pausedAt;
  int _pausedSuppressionEpoch = 0;

  DateTime _now() {
    final clock = widget.clock;
    if (clock != null) return clock();
    return ref.read(appLockClockProvider)();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!widget.lockOnResume) return;

    final controller = ref.read(appLockControllerProvider.notifier);
    final lockState = ref.read(appLockControllerProvider);
    final now = _now();

    switch (state) {
      case AppLifecycleState.paused:
        if (!lockState.isEnabled || !lockState.isUnlocked) {
          _pausedAt = null;
          return;
        }
        if (controller.isSuppressionActive) {
          _pausedAt = null;
          return;
        }
        _pausedAt ??= now;
        _pausedSuppressionEpoch = controller.suppressionEpoch;
      case AppLifecycleState.resumed:
        final pausedAt = _pausedAt;
        final pausedEpoch = _pausedSuppressionEpoch;
        _pausedAt = null;
        if (pausedAt == null) return;
        if (!lockState.isEnabled || !lockState.isUnlocked) return;
        if (controller.isAutoLockSuppressed(now: now) ||
            controller.suppressionEpoch != pausedEpoch) {
          return;
        }
        if (now.difference(pausedAt) >= widget.reLockGrace) {
          controller.lockNow();
          if (mounted) {
            setState(() {
              _enteredPin = '';
              _pinError = false;
              _lockoutRemaining = null;
              _autoBiometricAttempted = false;
            });
          }
        }
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        // Transient `inactive` focus losses (system sheets, notification shade,
        // BiometricPrompt) and `hidden` transitions never lock by themselves.
        return;
    }
  }

  Future<void> _triggerBiometricUnlock() async {
    if (_authenticating || !mounted) return;
    if (!ref.read(appLockControllerProvider).shouldShowLockScreen) return;
    final reason = context.l10n.settingsAppLockSub;
    setState(() {
      _authenticating = true;
      _pinError = false;
    });

    final result = await ref
        .read(appLockControllerProvider.notifier)
        .unlockWithBiometrics(reason);

    if (!mounted) return;
    setState(() {
      _authenticating = false;
      if (result.isAuthenticated) {
        _pinError = false;
        _lockoutRemaining = null;
      } else if (result.status == AppLockAuthStatus.failed) {
        _pinError = true;
      }
    });
  }

  Future<void> _appendDigit(String digit) async {
    if (_authenticating || _enteredPin.length >= 6) return;
    final nextPin = '$_enteredPin$digit';
    setState(() {
      _enteredPin = nextPin;
      _pinError = false;
      _lockoutRemaining = null;
    });

    if (nextPin.length == 6) {
      await _verifyPin(nextPin);
    }
  }

  void _deleteDigit() {
    if (_authenticating || _enteredPin.isEmpty) return;
    setState(() {
      _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
      _pinError = false;
    });
  }

  Future<void> _verifyPin(String pin) async {
    final reason = context.l10n.settingsAppLockSub;
    setState(() => _authenticating = true);
    final result = await ref
        .read(appLockControllerProvider.notifier)
        .unlockWithPin(pin, reason);

    if (!mounted) return;
    setState(() {
      _authenticating = false;
      if (result.status == AppLockAuthStatus.lockedOut) {
        _enteredPin = '';
        _pinError = true;
        _lockoutRemaining = result.lockoutRemaining ?? const Duration(seconds: 30);
      } else if (!result.isAuthenticated) {
        _enteredPin = '';
        _pinError = true;
        _lockoutRemaining = null;
      } else {
        _enteredPin = '';
        _pinError = false;
        _lockoutRemaining = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final lockState = ref.watch(appLockControllerProvider);
    final locked = lockState.shouldShowLockScreen;

    if (!locked) {
      _autoBiometricAttempted = false;
    } else if (lockState.isBiometricAvailable &&
        !_autoBiometricAttempted &&
        !_authenticating) {
      _autoBiometricAttempted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _triggerBiometricUnlock();
        }
      });
    }

    return Stack(
      fit: StackFit.passthrough,
      children: [
        Offstage(
          offstage: locked,
          child: ExcludeFocus(
            excluding: locked,
            child: ExcludeSemantics(
              excluding: locked,
              child: IgnorePointer(
                ignoring: locked,
                child: widget.child,
              ),
            ),
          ),
        ),
        if (locked) _buildLockOverlay(context, lockState),
      ],
    );
  }

  Widget _buildLockOverlay(BuildContext context, AppLockState lockState) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      key: const ValueKey('app_lock_gate_overlay'),
      backgroundColor: colorScheme.surface,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(CoinPouchSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(CoinPouchRadius.lg),
                      ),
                    ),
                    child: Icon(
                      Icons.lock_outline_rounded,
                      size: CoinPouchIconSize.lg,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: CoinPouchSpacing.md),
                  Text(
                    l10n.appTitle,
                    style: textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: CoinPouchSpacing.xs),
                  Text(
                    l10n.settingsAppLockSub,
                    style: textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: CoinPouchSpacing.xl),

                  if (lockState.hasPin) ...[
                    // 6-digit PIN dots indicator
                    Semantics(
                      label: l10n.settingsAppLockLabel,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List<Widget>.generate(6, (index) {
                          final filled = index < _enteredPin.length;
                          final borderColor = _pinError
                              ? colorScheme.error
                              : (filled ? colorScheme.primary : colorScheme.outline);
                          return AnimatedContainer(
                            duration: CoinPouchMotion.resolveDuration(
                              context,
                              CoinPouchMotion.stateChange,
                            ),
                            margin: const EdgeInsets.symmetric(horizontal: 8),
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: filled ? colorScheme.primary : Colors.transparent,
                              border: Border.all(color: borderColor, width: 2),
                            ),
                          );
                        }),
                      ),
                    ),
                    const SizedBox(height: CoinPouchSpacing.sm),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 22),
                      child: _lockoutRemaining != null
                          ? Text(
                              _formatLockoutMessage(context, _lockoutRemaining!),
                              key: const ValueKey('app_lock_lockout_message'),
                              style: textTheme.bodySmall?.copyWith(
                                color: colorScheme.error,
                              ),
                              textAlign: TextAlign.center,
                            )
                          : _pinError
                          ? Text(
                              l10n.errorUnexpected,
                              key: const ValueKey('app_lock_pin_error'),
                              style: textTheme.bodySmall?.copyWith(
                                color: colorScheme.error,
                              ),
                              textAlign: TextAlign.center,
                            )
                          : null,
                    ),
                    const SizedBox(height: CoinPouchSpacing.md),

                    // Tactile 3x4 PIN numeric keypad (all buttons >= 56x56dp)
                    _buildKeypadRow(context, const ['1', '2', '3']),
                    const SizedBox(height: CoinPouchSpacing.sm),
                    _buildKeypadRow(context, const ['4', '5', '6']),
                    const SizedBox(height: CoinPouchSpacing.sm),
                    _buildKeypadRow(context, const ['7', '8', '9']),
                    const SizedBox(height: CoinPouchSpacing.sm),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 72,
                          height: 56,
                          child: lockState.isBiometricAvailable
                              ? IconButton.filledTonal(
                                  key: const ValueKey('app_lock_biometric_key'),
                                  tooltip: l10n.settingsAppLockLabel,
                                  onPressed: _authenticating
                                      ? null
                                      : _triggerBiometricUnlock,
                                  icon: const Icon(Icons.fingerprint_rounded),
                                )
                              : const SizedBox.shrink(),
                        ),
                        const SizedBox(width: CoinPouchSpacing.md),
                        _buildDigitButton(context, '0'),
                        const SizedBox(width: CoinPouchSpacing.md),
                        SizedBox(
                          width: 72,
                          height: 56,
                          child: IconButton.outlined(
                            key: const ValueKey('app_lock_backspace_key'),
                            tooltip: l10n.actionBack,
                            onPressed: _authenticating ? null : _deleteDigit,
                            icon: const Icon(Icons.backspace_outlined),
                          ),
                        ),
                      ],
                    ),
                  ] else if (lockState.isBiometricAvailable) ...[
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton.icon(
                        key: const ValueKey('app_lock_biometric_button'),
                        onPressed: _authenticating ? null : _triggerBiometricUnlock,
                        icon: const Icon(Icons.fingerprint_rounded),
                        label: Text(l10n.settingsAppLockLabel),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _formatLockoutMessage(BuildContext context, Duration remaining) {
    final l10n = context.l10n;
    final totalSeconds = (remaining.inMilliseconds / 1000).ceil().clamp(1, 36000);
    if (totalSeconds >= 60) {
      final minutes = (totalSeconds / 60).ceil();
      return l10n.appLockLockedOutMinutes(minutes);
    }
    return l10n.appLockLockedOutSeconds(totalSeconds);
  }

  Widget _buildKeypadRow(BuildContext context, List<String> digits) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildDigitButton(context, digits[0]),
        const SizedBox(width: CoinPouchSpacing.md),
        _buildDigitButton(context, digits[1]),
        const SizedBox(width: CoinPouchSpacing.md),
        _buildDigitButton(context, digits[2]),
      ],
    );
  }

  Widget _buildDigitButton(BuildContext context, String digit) {
    return SizedBox(
      width: 72,
      height: 56,
      child: OutlinedButton(
        key: ValueKey('app_lock_digit_$digit'),
        onPressed: _authenticating ? null : () => _appendDigit(digit),
        style: OutlinedButton.styleFrom(
          padding: EdgeInsets.zero,
          shape: const RoundedRectangleBorder(
            borderRadius: CoinPouchRadius.cardBorderRadius,
          ),
        ),
        child: Text(
          digit,
          style: Theme.of(context).textTheme.headlineSmall?.tabular,
        ),
      ),
    );
  }
}
