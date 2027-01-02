import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers/visual_preferences_provider.dart';
import '../../app/theme/app_tokens.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/coinpouch_glass_tokens.dart';
import '../../app/theme/coinpouch_icons.dart';
import '../../app/theme/coinpouch_semantic_colors.dart';
import '../money/money.dart';
import 'dynamic_glass_backdrop.dart';
import 'glass_surface.dart';
import 'money_text.dart';

export '../../app/theme/app_tokens.dart' show CoinPouchHapticSlot, CoinPouchHaptics;

/// Smoothly rolls monetary figures strictly in integer minor units via
/// [IntTween] (`TweenAnimationBuilder<int>`) with mandatory
/// [FontFeature.tabularFigures] (`AGENTS.md` #1, `docs/UI_V3_SPEC.md` §3.3).
///
/// - **Zero `double` currency storage/math**: interpolates integer `amountMinor`
///   and renders through [MoneyText].
/// - **Instant currency snap**: jumps cleanly when [Money.currencyCode] changes.
/// - **Reduced motion**: collapses immediately when `disableAnimations` is true.
class AnimatedMoneyText extends StatefulWidget {
  const AnimatedMoneyText(
    this.money, {
    super.key,
    this.style,
    this.textAlign,
    this.includeSymbol = true,
    this.showCode = false,
    this.forcePlusSign = false,
    this.maxLines = 1,
    this.overflow = TextOverflow.ellipsis,
    this.scaleDown = false,
    this.prefix = '',
    this.suffix = '',
    this.duration = CoinPouchMotion.counterRoll,
    this.curve = CoinPouchMotion.emphasizedDecel,
    this.animateOnMount = false,
  });

  final Money money;
  final TextStyle? style;
  final TextAlign? textAlign;
  final bool includeSymbol;
  final bool showCode;
  final bool forcePlusSign;
  final int? maxLines;
  final TextOverflow overflow;
  final bool scaleDown;
  final String prefix;
  final String suffix;
  final Duration duration;
  final Curve curve;
  final bool animateOnMount;

  @override
  State<AnimatedMoneyText> createState() => _AnimatedMoneyTextState();
}

class _AnimatedMoneyTextState extends State<AnimatedMoneyText> {
  late int _fromMinor;
  late int _lastRenderedMinor;
  late bool _snapImmediately;

  @override
  void initState() {
    super.initState();
    _fromMinor = widget.animateOnMount ? 0 : widget.money.amountMinor;
    _lastRenderedMinor = _fromMinor;
    _snapImmediately = !widget.animateOnMount;
  }

  @override
  void didUpdateWidget(covariant AnimatedMoneyText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.money.currencyCode != widget.money.currencyCode) {
      _fromMinor = widget.money.amountMinor;
      _lastRenderedMinor = widget.money.amountMinor;
      _snapImmediately = true;
    } else if (oldWidget.money.amountMinor != widget.money.amountMinor) {
      _fromMinor = _lastRenderedMinor;
      _snapImmediately = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final targetMinor = widget.money.amountMinor;
    final shouldSnap = _snapImmediately || _fromMinor == targetMinor;
    final effectiveDuration = shouldSnap
        ? Duration.zero
        : CoinPouchMotion.resolveDuration(context, widget.duration);

    if (effectiveDuration == Duration.zero) {
      _fromMinor = targetMinor;
      _lastRenderedMinor = targetMinor;
      return MoneyText(
        widget.money,
        style: widget.style,
        textAlign: widget.textAlign,
        includeSymbol: widget.includeSymbol,
        showCode: widget.showCode,
        forcePlusSign: widget.forcePlusSign,
        maxLines: widget.maxLines,
        overflow: widget.overflow,
        scaleDown: widget.scaleDown,
        prefix: widget.prefix,
        suffix: widget.suffix,
      );
    }

    return TweenAnimationBuilder<int>(
      key: ValueKey<String>(widget.money.currencyCode),
      tween: IntTween(begin: _fromMinor, end: targetMinor),
      duration: effectiveDuration,
      curve: widget.curve,
      builder: (context, currentMinor, _) {
        _lastRenderedMinor = currentMinor;
        final clampedMinor = currentMinor.clamp(
          -Money.maxSafeMinor,
          Money.maxSafeMinor,
        );
        final displayMoney = clampedMinor == targetMinor
            ? widget.money
            : Money(
                amountMinor: clampedMinor,
                currencyCode: widget.money.currencyCode,
              );
        return MoneyText(
          displayMoney,
          style: widget.style,
          textAlign: widget.textAlign,
          includeSymbol: widget.includeSymbol,
          showCode: widget.showCode,
          forcePlusSign: widget.forcePlusSign,
          maxLines: widget.maxLines,
          overflow: widget.overflow,
          scaleDown: widget.scaleDown,
          prefix: widget.prefix,
          suffix: widget.suffix,
        );
      },
    );
  }
}

/// Interruptible tactile press-scale wrapper (`0.97` default) driven by a
/// physical [SpringSimulation] (`mass: 1.0, stiffness: 420.0, damping: 24.0`)
/// and a subtle fingertip liquid specular bloom using a passive [Listener] so
/// child [InkWell] / [GestureDetector] tap semantics are never intercepted.
///
/// Under `MediaQuery.disableAnimationsOf(context) == true`, snaps immediately
/// to `1.0` and suppresses visual bloom while preserving optional haptic
/// acknowledgment.
class TactilePressScale extends StatefulWidget {
  const TactilePressScale({
    super.key,
    required this.child,
    this.pressedScale = 0.97,
    this.duration = const Duration(milliseconds: 140),
    this.enabled = true,
    this.enableHaptic = false,
    this.enableTouchGlow = true,
    this.hapticSlot = CoinPouchHapticSlot.selection,
  });

  /// Physical iOS spring parameters used for press compression & release
  /// overshoot (`zeta ~ 0.59`, crisp ~280–350ms settle feel).
  static const SpringDescription pressSpring = SpringDescription(
    mass: 1.0,
    stiffness: 420.0,
    damping: 24.0,
  );

  final Widget child;
  final double pressedScale;
  final Duration duration;
  final bool enabled;
  final bool enableHaptic;
  final bool enableTouchGlow;
  final CoinPouchHapticSlot hapticSlot;

  @override
  State<TactilePressScale> createState() => _TactilePressScaleState();
}

class _TactilePressScaleState extends State<TactilePressScale>
    with TickerProviderStateMixin {
  bool _pressed = false;
  Offset? _pointerLocalPosition;
  late final AnimationController _scaleController;
  late final AnimationController _glowController;

  @override
  void initState() {
    super.initState();
    _scaleController = AnimationController.unbounded(
      vsync: this,
      value: 1.0,
    );
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 280),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _snapToRest();
    }
  }

  @override
  void didUpdateWidget(covariant TactilePressScale oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && _pressed) {
      _pressed = false;
      _snapToRest();
    }
  }

  void _snapToRest() {
    if (_scaleController.isAnimating || _scaleController.value != 1.0) {
      _scaleController.stop();
      _scaleController.value = 1.0;
    }
    if (_glowController.isAnimating || _glowController.value != 0.0) {
      _glowController.stop();
      _glowController.value = 0.0;
    }
  }

  @override
  void dispose() {
    _scaleController.stop();
    _scaleController.dispose();
    _glowController.dispose();
    super.dispose();
  }

  void _setPressed(bool next, {Offset? localPosition}) {
    if (!mounted || !widget.enabled) {
      return;
    }
    if (next && localPosition != null) {
      _pointerLocalPosition = localPosition;
    }
    if (_pressed == next) {
      return;
    }
    if (next && widget.enableHaptic && widget.hapticSlot != CoinPouchHapticSlot.none) {
      CoinPouchHaptics.trigger(widget.hapticSlot);
    }
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      _snapToRest();
    } else {
      final targetScale = next ? widget.pressedScale : 1.0;
      final simulation = SpringSimulation(
        TactilePressScale.pressSpring,
        _scaleController.value,
        targetScale,
        _scaleController.velocity,
      );
      _scaleController.animateWith(simulation);
      if (widget.enableTouchGlow) {
        if (next) {
          _glowController.forward();
        } else {
          _glowController.reverse();
        }
      } else if (_glowController.value != 0.0) {
        _glowController.value = 0.0;
      }
    }
    setState(() {
      _pressed = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) {
      return widget.child;
    }

    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final innerChild = (widget.enableTouchGlow && !disableAnimations)
        ? CustomPaint(
            foregroundPainter: _LiquidTouchBloomPainter(
              progress: _glowController,
              position: _pointerLocalPosition,
              glowColor: isDark
                  ? const Color(0x28BAE6FD)
                  : const Color(0x3DFFFFFF),
            ),
            child: widget.child,
          )
        : widget.child;

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) => _setPressed(true, localPosition: event.localPosition),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedBuilder(
        animation: _scaleController,
        child: innerChild,
        builder: (context, child) {
          final currentScale = disableAnimations
              ? 1.0
              : _scaleController.value.clamp(0.85, 1.15);
          return Transform.scale(
            scale: currentScale,
            child: child,
          );
        },
      ),
    );
  }
}

class _LiquidTouchBloomPainter extends CustomPainter {
  _LiquidTouchBloomPainter({
    required this.progress,
    required this.position,
    required this.glowColor,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final Offset? position;
  final Color glowColor;

  @override
  void paint(Canvas canvas, Size size) {
    final value = progress.value;
    final anchor = position;
    if (value <= 0.001 || anchor == null || size.isEmpty) {
      return;
    }
    final curved = Curves.easeOutCubic.transform(value.clamp(0.0, 1.0));
    final radius = (math.max(size.width, size.height) * 0.42 + 28.0) * (0.45 + 0.55 * curved);
    final rect = Rect.fromCircle(center: anchor, radius: radius);
    final paint = Paint()
      ..shader = RadialGradient(
        stops: const <double>[0.0, 0.52, 1.0],
        colors: <Color>[
          glowColor.withValues(alpha: glowColor.a * curved),
          glowColor.withValues(alpha: glowColor.a * curved * 0.32),
          glowColor.withValues(alpha: 0.0),
        ],
      ).createShader(rect);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawCircle(anchor, radius, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LiquidTouchBloomPainter oldDelegate) {
    return oldDelegate.position != position || oldDelegate.glowColor != glowColor;
  }
}

/// Timer-free bounded staggered entrance (`<= 380ms` total, capped at
/// [maxStaggerIndex] steps) built on a single [TweenAnimationBuilder] +
/// [Interval] curve (`docs/UI_V3_SPEC.md` §3.3).
///
/// Guarantees ZERO `Future.delayed` / `Timer` allocations and cleanly passes
/// [child] through untouched (and drops `Opacity` / `Transform` once settled)
/// so all `pumpAndSettle()` widget tests complete swiftly and cleanly.
class StaggeredEntrance extends StatefulWidget {
  const StaggeredEntrance({
    super.key,
    required this.child,
    required this.index,
    this.maxStaggerIndex = 5,
    this.slideOffsetY = 12.0,
    this.duration = CoinPouchMotion.enterStandard,
    this.stepDelay = CoinPouchMotion.listStaggerStep,
  });

  static const int _maxTotalBudgetMs = 380;

  /// Physical iOS spring parameters used for press compression & release
  /// overshoot (`zeta ~ 0.59`, crisp ~280–350ms settle feel).
  static const SpringDescription pressSpring = SpringDescription(
    mass: 1.0,
    stiffness: 420.0,
    damping: 24.0,
  );

  final Widget child;
  final int index;
  final int maxStaggerIndex;
  final double slideOffsetY;
  final Duration duration;
  final Duration stepDelay;

  @override
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance> {
  bool _hasSettled = false;

  @override
  Widget build(BuildContext context) {
    if (_hasSettled || MediaQuery.disableAnimationsOf(context)) {
      _hasSettled = true;
      return widget.child;
    }

    final clampedIndex =
        widget.index.clamp(0, math.max(0, widget.maxStaggerIndex)).toInt();
    final delayMs = clampedIndex * widget.stepDelay.inMilliseconds;
    final totalMs = math.min<int>(
      StaggeredEntrance._maxTotalBudgetMs,
      math.max<int>(1, delayMs + widget.duration.inMilliseconds),
    );
    final startFraction = (delayMs / totalMs).clamp(0.0, 0.55);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: totalMs),
      curve: Interval(
        startFraction,
        1.0,
        curve: CoinPouchMotion.emphasizedDecel,
      ),
      onEnd: () {
        if (mounted && !_hasSettled) {
          setState(() {
            _hasSettled = true;
          });
        }
      },
      child: widget.child,
      builder: (context, progress, staticChild) {
        if (progress >= 1.0) {
          return staticChild!;
        }
        final clamped = progress.clamp(0.0, 1.0);
        return Opacity(
          opacity: clamped,
          child: Transform.translate(
            offset: Offset(0, widget.slideOffsetY * (1.0 - clamped)),
            child: staticChild,
          ),
        );
      },
    );
  }
}

/// Option item model for [AnimatedPillToggle].
@immutable
final class AnimatedPillOption<T> {
  const AnimatedPillOption({
    required this.value,
    required this.label,
    this.icon,
    this.key,
  });

  final T value;
  final String label;
  final IconData? icon;
  final Key? key;
}

/// Surface presentation styles for [AnimatedPillToggle].
enum AnimatedPillStyle {
  /// Standard recessed pill track for cards, headers, and forms.
  surface,

  /// Luminous translucent glass track designed for [GradientHeroCard].
  glassOnHero,
}

/// Unified sliding-thumb segmented pill toggle with smooth directional
/// animation and `selectionClick` haptic (`docs/UI_V3_SPEC.md` §3.3).
class AnimatedPillToggle<T> extends StatelessWidget {
  const AnimatedPillToggle({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.style = AnimatedPillStyle.surface,
    this.height = 40,
    this.enableHaptic = true,
    this.compact = false,
    this.enableBlur = true,
  });

  final List<AnimatedPillOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;
  final AnimatedPillStyle style;
  final double height;
  final bool enableHaptic;
  final bool compact;
  final bool enableBlur;

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final glassTokens = theme.glassTokens;
    final textTheme = theme.textTheme;
    final isDark = theme.brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);

    final rawIndex = options.indexWhere((option) => option.value == selected);
    final selectedIndex = rawIndex >= 0 ? rawIndex : 0;

    final isGlass = style == AnimatedPillStyle.glassOnHero;
    final animDuration = CoinPouchMotion.resolveDuration(
      context,
      CoinPouchMotion.stateChange,
    );

    final Color thumbColor;
    final Color thumbBorderColor;
    final List<BoxShadow> thumbShadows;
    final Color selectedFg;
    final Color unselectedFg;

    if (isGlass) {
      thumbColor = highContrast ? Colors.white : const Color(0xF5FFFFFF);
      thumbBorderColor = highContrast ? Colors.transparent : const Color(0xAAFFFFFF);
      thumbShadows = const <BoxShadow>[
        BoxShadow(
          color: Color(0x28020617),
          blurRadius: 10,
          offset: Offset(0, 2),
        ),
        BoxShadow(
          color: Color(0x40FFFFFF),
          blurRadius: 6,
          spreadRadius: -1,
        ),
      ];
      selectedFg = isDark ? const Color(0xFF0F172A) : const Color(0xFF1E3A8A);
      unselectedFg = const Color(0xEBFFFFFF);
    } else {
      thumbColor = highContrast
          ? (isDark
                ? colorScheme.primaryContainer
                : colorScheme.surfaceContainerLowest)
          : (isDark
                ? const Color(0xA6244172)
                : const Color(0xE8FFFFFF));
      thumbBorderColor = highContrast
          ? colorScheme.primary
          : (isDark
                ? const Color(0x887DD3FC)
                : const Color(0xFAFFFFFF));
      thumbShadows = isDark
          ? const <BoxShadow>[
              BoxShadow(
                color: Color(0x3D000000),
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
              BoxShadow(
                color: Color(0x2638BDF8),
                blurRadius: 8,
              ),
            ]
          : const <BoxShadow>[
              BoxShadow(
                color: Color(0x160F172A),
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
              BoxShadow(
                color: Color(0x2E38BDF8),
                blurRadius: 6,
                spreadRadius: -1,
              ),
            ];
      selectedFg = isDark ? const Color(0xFFE0F2FE) : colorScheme.primary;
      unselectedFg = colorScheme.onSurfaceVariant;
    }

    final baseLabelStyle =
        (compact ? textTheme.labelMedium : textTheme.labelLarge)?.tabular ??
        TextStyle(fontSize: compact ? 12 : 14);

    final trackPadding = compact ? 3.0 : 4.0;
    final innerHeight = math.max(30.0, height - (trackPadding * 2));

    final innerTrack = SizedBox(
      height: innerHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : options.length * (compact ? 72.0 : 96.0);
          final segmentWidth = maxWidth / options.length;

          return Stack(
            children: <Widget>[
              AnimatedPositionedDirectional(
                duration: animDuration,
                curve: CoinPouchMotion.fluidSpring,
                start: selectedIndex * segmentWidth,
                top: 0,
                bottom: 0,
                width: segmentWidth,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: thumbColor,
                      borderRadius: CoinPouchRadius.pillBorderRadius,
                      border: thumbBorderColor.a > 0
                          ? Border.all(color: thumbBorderColor)
                          : null,
                      boxShadow: thumbShadows,
                    ),
                  ),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (var i = 0; i < options.length; i++)
                    Expanded(
                      child: _PillSegmentButton<T>(
                        option: options[i],
                        selected: i == selectedIndex,
                        selectedColor: selectedFg,
                        unselectedColor: unselectedFg,
                        baseTextStyle: baseLabelStyle,
                        compact: compact,
                        animDuration: animDuration,
                        onTap: () {
                          if (options[i].value != selected) {
                            if (enableHaptic) {
                              CoinPouchHaptics.selection();
                            }
                            onChanged(options[i].value);
                          }
                        },
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );

    if (isGlass) {
      return GlassSurface(
        variant: GlassSurfaceVariant.heroPill,
        borderRadius: CoinPouchRadius.pillBorderRadius,
        padding: EdgeInsets.all(trackPadding),
        enableBlur: enableBlur,
        child: innerTrack,
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: highContrast
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  glassTokens.cardGlassFill,
                  glassTokens.cardGlassFillBottom,
                ],
              ),
        color: highContrast
            ? (isDark
                  ? colorScheme.surfaceContainerLowest
                  : colorScheme.surfaceContainerLow)
            : null,
        borderRadius: CoinPouchRadius.pillBorderRadius,
        border: Border.all(
          color: highContrast
              ? colorScheme.outline
              : (isDark
                    ? glassTokens.specularRimAll
                    : glassTokens.specularRimTop.withValues(alpha: 0.90)),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(trackPadding),
        child: innerTrack,
      ),
    );
  }
}

class _PillSegmentButton<T> extends StatelessWidget {
  const _PillSegmentButton({
    required this.option,
    required this.selected,
    required this.selectedColor,
    required this.unselectedColor,
    required this.baseTextStyle,
    required this.compact,
    required this.animDuration,
    required this.onTap,
  });

  final AnimatedPillOption<T> option;
  final bool selected;
  final Color selectedColor;
  final Color unselectedColor;
  final TextStyle baseTextStyle;
  final bool compact;
  final Duration animDuration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? selectedColor : unselectedColor;

    return Semantics(
      button: true,
      selected: selected,
      label: option.label,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: option.key,
          onTap: onTap,
          borderRadius: CoinPouchRadius.pillBorderRadius,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 10),
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  if (option.icon != null) ...<Widget>[
                    ExcludeSemantics(
                      child: Icon(
                        option.icon,
                        size: compact ? 14 : 16,
                        color: fg,
                      ),
                    ),
                    SizedBox(width: compact ? 4 : 6),
                  ],
                  Flexible(
                    child: AnimatedDefaultTextStyle(
                      duration: animDuration,
                      curve: CoinPouchMotion.enterCurve,
                      style: baseTextStyle.copyWith(
                        color: fg,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      ),
                      child: Text(
                        option.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows a lightweight, non-blocking floating overlay pill with a crisp
/// spring-animated checkmark confirming a saved booking entry.
///
/// - No-ops when [CoinPouchGlassScope.bookingFeedbackEnabledOf] is `false`.
/// - Respects `MediaQuery.disableAnimationsOf(context)` (snaps in/out cleanly).
/// - Safe when `Overlay.maybeOf(context)` is `null`.
/// - Skips overlay timer under [DynamicGlassBackdrop.isTestBinding] unless
///   [allowInTests] is explicitly `true`.
void showBookingSuccessFeedback(
  BuildContext context, {
  String? label,
  bool allowInTests = false,
}) {
  if (!CoinPouchGlassScope.bookingFeedbackEnabledOf(context)) {
    return;
  }
  if (DynamicGlassBackdrop.isTestBinding && !allowInTests) {
    return;
  }
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) {
    return;
  }

  late final OverlayEntry entry;
  var removed = false;
  void removeEntry() {
    if (removed) {
      return;
    }
    removed = true;
    entry.remove();
  }

  entry = OverlayEntry(
    builder: (overlayContext) => _BookingSuccessFeedbackOverlay(
      label: label,
      onDismissed: removeEntry,
    ),
  );
  overlay.insert(entry);
}

class _BookingSuccessFeedbackOverlay extends StatefulWidget {
  const _BookingSuccessFeedbackOverlay({
    this.label,
    required this.onDismissed,
  });

  final String? label;
  final VoidCallback onDismissed;

  @override
  State<_BookingSuccessFeedbackOverlay> createState() =>
      _BookingSuccessFeedbackOverlayState();
}

class _BookingSuccessFeedbackOverlayState
    extends State<_BookingSuccessFeedbackOverlay>
    with SingleTickerProviderStateMixin {
  static const Duration _enterDuration = Duration(milliseconds: 320);
  static const Duration _exitDuration = Duration(milliseconds: 200);
  static const Duration _holdDuration = Duration(milliseconds: 1100);

  late final AnimationController _controller;
  Timer? _dismissTimer;
  bool _started = false;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: _enterDuration,
      reverseDuration: _exitDuration,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) {
      return;
    }
    _started = true;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      _controller.value = 1.0;
    } else {
      _controller.forward();
    }
    _dismissTimer = Timer(_holdDuration, _beginDismiss);
  }

  void _beginDismiss() {
    if (!mounted || _dismissing) {
      return;
    }
    _dismissing = true;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      widget.onDismissed();
      return;
    }
    _controller.reverse().whenComplete(() {
      if (mounted) {
        widget.onDismissed();
      }
    });
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = theme.semanticColors;
    final isDark = theme.brightness == Brightness.dark;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final pillLabel = widget.label?.trim();
    final hasLabel = pillLabel != null && pillLabel.isNotEmpty;

    final pill = Material(
      type: MaterialType.transparency,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xEB0F1E38)
              : const Color(0xF5FFFFFF),
          borderRadius: CoinPouchRadius.pillBorderRadius,
          border: Border.all(
            color: semantic.successBorder.withValues(alpha: 0.65),
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.36 : 0.12),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: hasLabel ? 14 : 12,
            vertical: 10,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: semantic.success,
                  shape: BoxShape.circle,
                ),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    CoinPouchIcons.check,
                    size: 14,
                    color: Colors.white,
                  ),
                ),
              ),
              if (hasLabel) ...<Widget>[
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    pillLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    return Positioned.fill(
      child: IgnorePointer(
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.only(top: 16, left: 24, right: 24),
              child: disableAnimations
                  ? pill
                  : AnimatedBuilder(
                      animation: _controller,
                      child: pill,
                      builder: (context, child) {
                        final t = _controller.value.clamp(0.0, 1.0);
                        final curved = Curves.easeOutBack.transform(t);
                        final scale = 0.84 + (0.16 * curved);
                        final offsetY = -12.0 * (1.0 - t);
                        return Opacity(
                          opacity: t,
                          child: Transform.translate(
                            offset: Offset(0, offsetY),
                            child: Transform.scale(
                              scale: scale,
                              child: child,
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
