import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'dynamic_glass_backdrop.dart';

/// Asset path registered in `pubspec.yaml` under `flutter.shaders`.
const String kLiquidGlassShaderAsset = 'shaders/liquid_glass.frag';

/// Singleton cache for the compiled Liquid Glass optical refraction shader.
///
/// Safe on Skia, headless widget tests, and unsupported backends: any load
/// error is silently swallowed so callers smoothly fall back to crisp vector
/// translucent glass.
class LiquidGlassShaderCache {
  LiquidGlassShaderCache._();

  static final LiquidGlassShaderCache instance = LiquidGlassShaderCache._();

  ui.FragmentProgram? _program;
  Future<void>? _pendingLoad;
  bool _loadFailed = false;
  final ValueNotifier<int> _loadRevision = ValueNotifier<int>(0);

  /// The compiled [ui.FragmentProgram], or `null` if unavailable/not yet loaded.
  ui.FragmentProgram? get program => _program;

  /// Whether the shader program is loaded and ready for [ui.ImageFilter.shader].
  bool get isLoaded => _program != null;

  /// Whether loading previously failed (so callers avoid retrying in hot loops).
  bool get hasFailed => _loadFailed;

  /// Emits an incremented revision whenever [program] finishes loading.
  ValueListenable<int> get loadRevision => _loadRevision;

  /// Preloads `shaders/liquid_glass.frag` once. Safe to call multiple times
  /// from `main()` or tests; errors silently degrade.
  Future<void> preload() {
    if (_program != null || _loadFailed) {
      return Future<void>.value();
    }
    return _pendingLoad ??= _loadInternal();
  }

  Future<void> _loadInternal() async {
    try {
      final loaded = await ui.FragmentProgram.fromAsset(kLiquidGlassShaderAsset);
      _program = loaded;
      _loadRevision.value += 1;
    } catch (_) {
      _loadFailed = true;
    } finally {
      _pendingLoad = null;
    }
  }

  @visibleForTesting
  void resetForTest() {
    _program = null;
    _pendingLoad = null;
    _loadFailed = false;
  }
}

/// Computes the local-space [RRect] passed to `PaintingContext.pushClipRRect`,
/// which applies `offset` internally. Anchoring at [Offset.zero] prevents a
/// `2 * offset` double shift that clips non-origin glass cards off-screen.
@visibleForTesting
RRect localClipRRectForBounds(Size size, BorderRadius borderRadius) {
  return borderRadius.toRRect(Offset.zero & size);
}

/// Pixel-aligned optical Liquid Glass backdrop filter widget.
///
/// - On **Impeller** devices (outside test bindings & High Contrast mode) with
///   a loaded [LiquidGlassShaderCache.program], paints a real single-pass
///   `BackdropFilterLayer(filter: ImageFilter.shader(...))` whose `uBounds`
///   uniform tracks the card's exact physical-pixel screen rectangle via
///   `getTransformTo(null) * devicePixelRatio`.
/// - Listens directly to the nearest ancestor [Scrollable.position] and calls
///   `markNeedsPaint()` so scrolling keeps refraction locked to pixels with
///   **zero Widget rebuilds**.
/// - On **Skia / Widget Tests / High Contrast**, smoothly degrades to either
///   a frosted [BackdropFilter] (when [fallbackBlurSigma] > 0 and not high
///   contrast) or a lightweight vector pass-through (`child` unchanged).
class LiquidGlassBackdrop extends StatefulWidget {
  const LiquidGlassBackdrop({
    super.key,
    required this.child,
    this.borderRadius = BorderRadius.zero,
    this.bezelWidth = 18.0,
    this.refractionStrength = 12.5,
    this.chromaticDispersion = 1.6,
    this.tintAlpha = 0.14,
    this.lightPhase = 0.0,
    this.frostRadius = 6.5,
    this.frostGrain = 0.85,
    this.fallbackBlurSigma = 0.0,
    this.enableRefraction = true,
  });

  final Widget child;
  final BorderRadius borderRadius;

  /// Curved bezel thickness in logical pixels (scaled by `devicePixelRatio`).
  final double bezelWidth;

  /// Optical displacement strength in logical pixels along the bezel normal.
  final double refractionStrength;

  /// Subtle RGB chromatic dispersion width in logical pixels at the rim.
  final double chromaticDispersion;

  /// Translucent glass tint blend factor (`0.0..0.60`).
  final double tintAlpha;

  /// Normalized specular light phase (`0.0..1.0`).
  final double lightPhase;

  /// Concentric frosted backdrop blur radius in logical pixels (`devicePixelRatio`-scaled).
  final double frostRadius;

  /// Normalized satin frost & acid-etched micro-grain intensity (`0.0..1.0`).
  final double frostGrain;

  /// Blur sigma used only on the Skia/test fallback path when non-zero.
  final double fallbackBlurSigma;

  /// Master switch allowing dense scrolling lists to opt out of GPU refraction.
  final bool enableRefraction;

  /// Pure gating check shared by the renderer and unit tests.
  static bool shouldUseShader({
    required bool enableRefraction,
    required bool highContrast,
    required ui.FragmentProgram? program,
    bool? shaderFilterSupported,
    bool? isTestBinding,
  }) {
    final supported = shaderFilterSupported ?? ui.ImageFilter.isShaderFilterSupported;
    final inTest = isTestBinding ?? DynamicGlassBackdrop.isTestBinding;
    return enableRefraction &&
        !highContrast &&
        supported &&
        !inTest &&
        program != null;
  }

  @override
  State<LiquidGlassBackdrop> createState() => _LiquidGlassBackdropState();
}

class _LiquidGlassBackdropState extends State<LiquidGlassBackdrop> {
  ScrollPosition? _scrollPosition;

  @override
  void initState() {
    super.initState();
    LiquidGlassShaderCache.instance.loadRevision.addListener(_onShaderReady);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextPosition = Scrollable.maybeOf(context)?.position;
    if (_scrollPosition != nextPosition) {
      _scrollPosition?.removeListener(_onScrollChanged);
      _scrollPosition = nextPosition;
      _scrollPosition?.addListener(_onScrollChanged);
    }
  }

  void _onShaderReady() {
    if (mounted) {
      setState(() {});
    }
  }

  void _onScrollChanged() {
    final renderObject = context.findRenderObject();
    if (renderObject != null && renderObject.attached) {
      renderObject.markNeedsPaint();
    }
  }

  @override
  void dispose() {
    _scrollPosition?.removeListener(_onScrollChanged);
    _scrollPosition = null;
    LiquidGlassShaderCache.instance.loadRevision.removeListener(_onShaderReady);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final program = LiquidGlassShaderCache.instance.program;

    final useShader = LiquidGlassBackdrop.shouldUseShader(
      enableRefraction: widget.enableRefraction,
      highContrast: highContrast,
      program: program,
    );

    if (useShader) {
      return _LiquidGlassShaderRenderWidget(
        program: program!,
        borderRadius: widget.borderRadius,
        devicePixelRatio: dpr,
        bezelWidth: widget.bezelWidth,
        refractionStrength: widget.refractionStrength,
        chromaticDispersion: widget.chromaticDispersion,
        tintAlpha: widget.tintAlpha,
        lightPhase: widget.lightPhase,
        isDark: isDark,
        frostRadius: widget.frostRadius,
        frostGrain: widget.frostGrain,
        child: widget.child,
      );
    }

    final clampedSigma = widget.fallbackBlurSigma.clamp(0.0, 24.0);
    if (!highContrast && clampedSigma > 0) {
      return BackdropFilter(
        filter: ui.ImageFilter.blur(
          sigmaX: clampedSigma,
          sigmaY: clampedSigma,
        ),
        child: widget.child,
      );
    }

    return widget.child;
  }
}

class _LiquidGlassShaderRenderWidget extends SingleChildRenderObjectWidget {
  const _LiquidGlassShaderRenderWidget({
    required this.program,
    required this.borderRadius,
    required this.devicePixelRatio,
    required this.bezelWidth,
    required this.refractionStrength,
    required this.chromaticDispersion,
    required this.tintAlpha,
    required this.lightPhase,
    required this.isDark,
    required this.frostRadius,
    required this.frostGrain,
    required super.child,
  });

  final ui.FragmentProgram program;
  final BorderRadius borderRadius;
  final double devicePixelRatio;
  final double bezelWidth;
  final double refractionStrength;
  final double chromaticDispersion;
  final double tintAlpha;
  final double lightPhase;
  final bool isDark;
  final double frostRadius;
  final double frostGrain;

  @override
  _RenderLiquidGlassBackdrop createRenderObject(BuildContext context) {
    return _RenderLiquidGlassBackdrop(
      program: program,
      borderRadius: borderRadius,
      devicePixelRatio: devicePixelRatio,
      bezelWidth: bezelWidth,
      refractionStrength: refractionStrength,
      chromaticDispersion: chromaticDispersion,
      tintAlpha: tintAlpha,
      lightPhase: lightPhase,
      isDark: isDark,
      frostRadius: frostRadius,
      frostGrain: frostGrain,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLiquidGlassBackdrop renderObject,
  ) {
    renderObject
      ..program = program
      ..borderRadius = borderRadius
      ..devicePixelRatio = devicePixelRatio
      ..bezelWidth = bezelWidth
      ..refractionStrength = refractionStrength
      ..chromaticDispersion = chromaticDispersion
      ..tintAlpha = tintAlpha
      ..lightPhase = lightPhase
      ..isDark = isDark
      ..frostRadius = frostRadius
      ..frostGrain = frostGrain;
  }
}

class _RenderLiquidGlassBackdrop extends RenderProxyBox {
  _RenderLiquidGlassBackdrop({
    required this._program,
    required this._borderRadius,
    required this._devicePixelRatio,
    required this._bezelWidth,
    required this._refractionStrength,
    required this._chromaticDispersion,
    required this._tintAlpha,
    required this._lightPhase,
    required this._isDark,
    required this._frostRadius,
    required this._frostGrain,
  }) {
    _shader = _program.fragmentShader();
  }

  ui.FragmentProgram _program;
  ui.FragmentShader? _shader;
  final LayerHandle<ClipRRectLayer> _clipLayerHandle =
      LayerHandle<ClipRRectLayer>();
  final LayerHandle<BackdropFilterLayer> _filterLayerHandle =
      LayerHandle<BackdropFilterLayer>();

  BorderRadius _borderRadius;
  double _devicePixelRatio;
  double _bezelWidth;
  double _refractionStrength;
  double _chromaticDispersion;
  double _tintAlpha;
  double _lightPhase;
  bool _isDark;
  double _frostRadius;
  double _frostGrain;

  set program(ui.FragmentProgram value) {
    if (identical(_program, value)) {
      return;
    }
    _program = value;
    _shader?.dispose();
    _shader = _program.fragmentShader();
    markNeedsPaint();
  }

  set borderRadius(BorderRadius value) {
    if (_borderRadius == value) {
      return;
    }
    _borderRadius = value;
    markNeedsPaint();
  }

  set devicePixelRatio(double value) {
    if (_devicePixelRatio == value) {
      return;
    }
    _devicePixelRatio = value;
    markNeedsPaint();
  }

  set bezelWidth(double value) {
    if (_bezelWidth == value) {
      return;
    }
    _bezelWidth = value;
    markNeedsPaint();
  }

  set refractionStrength(double value) {
    if (_refractionStrength == value) {
      return;
    }
    _refractionStrength = value;
    markNeedsPaint();
  }

  set chromaticDispersion(double value) {
    if (_chromaticDispersion == value) {
      return;
    }
    _chromaticDispersion = value;
    markNeedsPaint();
  }

  set tintAlpha(double value) {
    if (_tintAlpha == value) {
      return;
    }
    _tintAlpha = value;
    markNeedsPaint();
  }

  set lightPhase(double value) {
    if (_lightPhase == value) {
      return;
    }
    _lightPhase = value;
    markNeedsPaint();
  }

  set isDark(bool value) {
    if (_isDark == value) {
      return;
    }
    _isDark = value;
    markNeedsPaint();
  }

  set frostRadius(double value) {
    if (_frostRadius == value) {
      return;
    }
    _frostRadius = value;
    markNeedsPaint();
  }

  set frostGrain(double value) {
    if (_frostGrain == value) {
      return;
    }
    _frostGrain = value;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    final shader = _shader;
    if (size.isEmpty || shader == null || !ui.ImageFilter.isShaderFilterSupported) {
      super.paint(context, offset);
      return;
    }

    final dpr = _devicePixelRatio <= 0 ? 1.0 : _devicePixelRatio;
    final transform = getTransformTo(null);
    final globalTopLeft = MatrixUtils.transformPoint(transform, Offset.zero);
    final globalBottomRight = MatrixUtils.transformPoint(
      transform,
      Offset(size.width, size.height),
    );

    final leftPx = math.min(globalTopLeft.dx, globalBottomRight.dx) * dpr;
    final topPx = math.min(globalTopLeft.dy, globalBottomRight.dy) * dpr;
    final widthPx = (globalBottomRight.dx - globalTopLeft.dx).abs() * dpr;
    final heightPx = (globalBottomRight.dy - globalTopLeft.dy).abs() * dpr;

    final maxRadiusLogical = math.min(size.width, size.height) * 0.5;
    final avgRadiusLogical = (
      _borderRadius.topLeft.x +
      _borderRadius.topRight.x +
      _borderRadius.bottomLeft.x +
      _borderRadius.bottomRight.x
    ) * 0.25;
    final cornerRadiusPx = avgRadiusLogical.clamp(0.0, maxRadiusLogical) * dpr;

    // Uniform 0..1 are reserved for uSize (auto-populated by Impeller).
    // Uniform 2..5: uBounds (left, top, width, height) in physical pixels.
    shader
      ..setFloat(2, leftPx)
      ..setFloat(3, topPx)
      ..setFloat(4, math.max(1.0, widthPx))
      ..setFloat(5, math.max(1.0, heightPx))
      ..setFloat(6, cornerRadiusPx)
      ..setFloat(7, math.max(1.0, _bezelWidth * dpr))
      ..setFloat(8, _refractionStrength * dpr)
      ..setFloat(9, _chromaticDispersion * dpr)
      ..setFloat(10, _tintAlpha.clamp(0.0, 0.60))
      ..setFloat(11, _lightPhase)
      ..setFloat(12, _isDark ? 1.0 : 0.0)
      ..setFloat(13, math.max(0.0, _frostRadius * dpr))
      ..setFloat(14, _frostGrain.clamp(0.0, 1.0));

    final filter = ui.ImageFilter.shader(
      shader,
      filterQuality: ui.FilterQuality.medium,
    );

    if (_borderRadius == BorderRadius.zero) {
      _clipLayerHandle.layer = null;
      final filterLayer =
          _filterLayerHandle.layer ?? BackdropFilterLayer();
      filterLayer.filter = filter;
      _filterLayerHandle.layer = filterLayer;
      context.pushLayer(filterLayer, super.paint, offset);
      return;
    }

    final rrect = localClipRRectForBounds(size, _borderRadius);

    _clipLayerHandle.layer = context.pushClipRRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      rrect,
      (innerContext, innerOffset) {
        final filterLayer =
            _filterLayerHandle.layer ?? BackdropFilterLayer();
        filterLayer.filter = filter;
        _filterLayerHandle.layer = filterLayer;
        innerContext.pushLayer(filterLayer, super.paint, innerOffset);
      },
      oldLayer: _clipLayerHandle.layer,
    );
  }

  @override
  void dispose() {
    _clipLayerHandle.layer = null;
    _filterLayerHandle.layer = null;
    _shader?.dispose();
    _shader = null;
    super.dispose();
  }
}
