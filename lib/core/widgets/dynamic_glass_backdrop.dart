import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/theme/leakguard_glass_tokens.dart';

/// Whole-screen living Liquid Glass aurora mesh canvas painted inside an
/// isolated [RepaintBoundary] behind the active route.
///
/// - **Light mode**: Airy pearl-sky canvas (`#EEF4FF` -> `#F5F8FF`) with soft
///   translucent drifting orbs in electric sky-blue, seafoam-mint, and
///   lavender-mist so translucent glass cards above catch live color refraction.
/// - **Dark mode**: Deep obsidian-navy (`#050A14` -> `#091326`) with luminous
///   drifting orbs in deep cobalt, emerald-cyan, and twilight-violet.
/// - **Scroll-linked refraction**: Listens to [ScrollNotification] through a
///   [ValueNotifier] repaint handle so scrolling shifts the aurora parallax and
///   specular light wave in real time with ZERO child widget rebuilds.
/// - **Test & accessibility guardrail**: Ambient 14-second breathing motion is
///   strictly disabled when `MediaQuery.disableAnimationsOf(context)` is true,
///   when the app is backgrounded, or under any Flutter test binding
///   (`AutomatedTestWidgetsFlutterBinding` / `LiveTestWidgetsFlutterBinding`),
///   ensuring every `pumpAndSettle()` test finishes immediately with zero
///   pending frames or timers.
class DynamicGlassBackdrop extends StatefulWidget {
  const DynamicGlassBackdrop({
    super.key,
    required this.child,
    this.scrollProgress = 0.0,
    this.accentSeed,
  });

  final Widget child;

  /// Optional external scroll progress offset (`0.0+`) blended with live
  /// descendant [ScrollNotification] parallax.
  final double scrollProgress;

  /// Optional deterministic seed shifting the initial orb phase composition so
  /// different tabs/screens have subtly distinct yet cohesive aurora framing.
  final int? accentSeed;

  /// Returns `true` when running inside a Flutter widget/integration test
  /// binding so continuous ambient loops never block `pumpAndSettle()`.
  static bool get isTestBinding =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  @override
  State<DynamicGlassBackdrop> createState() => _DynamicGlassBackdropState();
}

class _DynamicGlassBackdropState extends State<DynamicGlassBackdrop>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ambientController;
  late final ValueNotifier<double> _scrollParallax;
  bool _appResumed = true;
  bool _disableAnimations = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    );
    _scrollParallax = ValueNotifier<double>(widget.scrollProgress);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _syncAmbientTicker();
  }

  @override
  void didUpdateWidget(covariant DynamicGlassBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollProgress != widget.scrollProgress) {
      final delta = widget.scrollProgress - oldWidget.scrollProgress;
      _scrollParallax.value += delta;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appResumed = state == AppLifecycleState.resumed;
    _syncAmbientTicker();
  }

  void _syncAmbientTicker() {
    final shouldAnimate =
        _appResumed &&
        !_disableAnimations &&
        !DynamicGlassBackdrop.isTestBinding;
    if (shouldAnimate) {
      if (!_ambientController.isAnimating) {
        _ambientController.repeat();
      }
    } else if (_ambientController.isAnimating) {
      _ambientController.stop();
    }
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) {
      return false;
    }
    final normalized = notification.metrics.pixels / 520.0;
    final nextValue = widget.scrollProgress + normalized;
    if ((nextValue - _scrollParallax.value).abs() > 0.001) {
      _scrollParallax.value = nextValue;
    }
    // Always return false so RefreshIndicator, AppBar, and parent listeners
    // continue receiving scroll notifications undisturbed.
    return false;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ambientController.dispose();
    _scrollParallax.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final glass = theme.glassTokens;
    final isDark = theme.brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);
    final phaseOffset = ((widget.accentSeed ?? 0) * 1.17);

    // Override scaffold & app bar background colors to transparent for routes
    // hosted inside DynamicGlassBackdrop so the living aurora shines cleanly
    // behind translucent cards while preserving standalone Scaffold defaults.
    final transparentTheme = theme.copyWith(
      scaffoldBackgroundColor: Colors.transparent,
      appBarTheme: theme.appBarTheme.copyWith(
        backgroundColor: Colors.transparent,
      ),
    );

    return NotificationListener<ScrollNotification>(
      onNotification: _handleScrollNotification,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: highContrast
                    ? ColoredBox(color: theme.colorScheme.surface)
                    : CustomPaint(
                        isComplex: true,
                        painter: _AuroraBackdropPainter(
                          ambient: _ambientController,
                          scrollParallax: _scrollParallax,
                          baseTop: glass.auroraBaseTop,
                          baseBottom: glass.auroraBaseBottom,
                          orbColors: glass.auroraColors,
                          isDark: isDark,
                          phaseOffset: phaseOffset,
                        ),
                      ),
              ),
            ),
          ),
          Theme(
            data: transparentTheme,
            child: widget.child,
          ),
        ],
      ),
    );
  }
}

class _AuroraBackdropPainter extends CustomPainter {
  _AuroraBackdropPainter({
    required this.ambient,
    required this.scrollParallax,
    required this.baseTop,
    required this.baseBottom,
    required this.orbColors,
    required this.isDark,
    required this.phaseOffset,
  }) : super(repaint: Listenable.merge(<Listenable>[ambient, scrollParallax]));

  final Animation<double> ambient;
  final ValueNotifier<double> scrollParallax;
  final Color baseTop;
  final Color baseBottom;
  final List<Color> orbColors;
  final bool isDark;
  final double phaseOffset;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }

    final rect = Offset.zero & size;

    // 1. Airy pearl-sky (Light) or deep obsidian-navy (Dark) base gradient.
    final basePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[baseTop, baseBottom],
      ).createShader(rect);
    canvas.drawRect(rect, basePaint);

    if (orbColors.isEmpty) {
      return;
    }

    final t = (ambient.value * 2 * math.pi) + phaseOffset;
    final scroll = scrollParallax.value;
    final scrollWave = math.sin(scroll * 0.95);
    final scrollCos = math.cos(scroll * 0.72);
    final shortest = math.min(size.width, size.height);
    final w = size.width;
    final h = size.height;

    Color colorAt(int index) => orbColors[index % orbColors.length];

    // 2. Fluid optical light ribbons behind cards so curved glass bezels
    //    catch crisp color refraction while text keeps >= 4.5:1 legibility.
    _drawLightRibbon(
      canvas,
      size,
      start: Offset(-w * 0.18, h * (0.20 + 0.05 * math.sin(t * 0.7) - 0.05 * scrollWave)),
      control: Offset(w * (0.48 + 0.08 * scrollCos), h * (0.06 + 0.06 * math.cos(t * 0.6))),
      end: Offset(w * 1.18, h * (0.36 + 0.05 * math.sin(t + 1.1) + 0.04 * scrollWave)),
      strokeWidth: shortest * 0.34,
      color: colorAt(0).withValues(alpha: colorAt(0).a * (isDark ? 0.52 : 0.42)),
    );

    _drawLightRibbon(
      canvas,
      size,
      start: Offset(-w * 0.15, h * (0.72 + 0.05 * math.cos(t * 0.65) - 0.06 * scrollCos)),
      control: Offset(w * (0.52 - 0.09 * scrollWave), h * (0.54 + 0.06 * math.sin(t * 0.75 + 1.6))),
      end: Offset(w * 1.18, h * (0.82 + 0.05 * math.cos(t + 2.4) + 0.05 * scrollCos)),
      strokeWidth: shortest * 0.38,
      color: colorAt(1).withValues(alpha: colorAt(1).a * (isDark ? 0.46 : 0.38)),
    );

    // 3. Four soft overlapping liquid-glass aurora orbs covering top, mid, and
    //    bottom regions so every glass card catches rich luminous refraction.
    _drawOrb(
      canvas,
      center: Offset(
        w * (0.14 + 0.09 * math.sin(t) + 0.06 * scrollWave),
        h * (0.12 + 0.05 * math.cos(t * 0.9) - 0.08 * scrollWave),
      ),
      radius: shortest * 0.80,
      color: colorAt(0),
    );

    _drawOrb(
      canvas,
      center: Offset(
        w * (0.88 + 0.08 * math.cos(t + 1.4) - 0.07 * scrollCos),
        h * (0.27 + 0.06 * math.sin(t * 0.8 + 0.7) + 0.06 * scrollWave),
      ),
      radius: shortest * 0.74,
      color: colorAt(1),
    );

    _drawOrb(
      canvas,
      center: Offset(
        w * (0.22 + 0.10 * math.cos(t * 0.7 + 2.6) + 0.05 * scrollCos),
        h * (0.63 + 0.06 * math.sin(t + 2.1) - 0.07 * scrollCos),
      ),
      radius: shortest * 0.78,
      color: colorAt(2),
    );

    _drawOrb(
      canvas,
      center: Offset(
        w * (0.80 + 0.07 * math.sin(t * 0.85 + 3.9) - 0.05 * scrollWave),
        h * (0.86 + 0.05 * math.cos(t + 3.1) + 0.05 * scrollCos),
      ),
      radius: shortest * 0.72,
      color: colorAt(3),
    );

    // 4. Subtle crisp diagonal refraction caustic sweep shifting with scroll.
    final sheenShift = 0.16 * math.sin(t * 0.5 + scroll * 0.8);
    final sheenColor = isDark
        ? const Color(0x1C7DD3FC)
        : const Color(0x52FFFFFF);
    final sheenPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment(-0.95 + sheenShift, -1.0),
        end: Alignment(0.95 + sheenShift, 1.0),
        stops: const <double>[0.0, 0.38, 0.50, 0.62, 1.0],
        colors: <Color>[
          Colors.transparent,
          sheenColor.withValues(alpha: sheenColor.a * 0.35),
          sheenColor,
          sheenColor.withValues(alpha: sheenColor.a * 0.25),
          Colors.transparent,
        ],
      ).createShader(rect);
    canvas.drawRect(rect, sheenPaint);
  }

  void _drawLightRibbon(
    Canvas canvas,
    Size size, {
    required Offset start,
    required Offset control,
    required Offset end,
    required double strokeWidth,
    required Color color,
  }) {
    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo(control.dx, control.dy, end.dx, end.dy);
    final ribbonRect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(16.0, strokeWidth)
      ..strokeCap = StrokeCap.round
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: <Color>[
          color.withValues(alpha: 0.0),
          color,
          color.withValues(alpha: color.a * 0.65),
          color.withValues(alpha: 0.0),
        ],
        stops: const <double>[0.0, 0.32, 0.68, 1.0],
      ).createShader(ribbonRect);
    canvas.drawPath(path, paint);
  }

  void _drawOrb(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required Color color,
  }) {
    final safeRadius = math.max(24.0, radius);
    final orbRect = Rect.fromCircle(center: center, radius: safeRadius);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          color,
          color.withValues(alpha: color.a * 0.42),
          color.withValues(alpha: 0.0),
        ],
        stops: const <double>[0.0, 0.52, 1.0],
      ).createShader(orbRect);
    canvas.drawCircle(center, safeRadius, paint);
  }

  @override
  bool shouldRepaint(_AuroraBackdropPainter oldDelegate) {
    return oldDelegate.baseTop != baseTop ||
        oldDelegate.baseBottom != baseBottom ||
        oldDelegate.orbColors != orbColors ||
        oldDelegate.isDark != isDark ||
        oldDelegate.phaseOffset != phaseOffset;
  }
}
