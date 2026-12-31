import 'dart:async' show Timer;

import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/app_localizations.dart';
import '../../../app/theme/coinpouch_theme.dart';

/// Full-screen brand splash poster displayed briefly on app launch before
/// fading smoothly out into [child].
///
/// - Displays [assetPath] (`BoxFit.cover`) for [displayDuration] (default
///   `1300ms`), then fades out over [fadeDuration] (`320ms`) and removes itself
///   completely from the widget tree.
/// - Tapping anywhere dismisses immediately.
/// - **Test-safety guardrail**: automatically bypasses all timers and overlay
///   layers under `TestWidgetsFlutterBinding` unless [forceShowInTests] is
///   explicitly `true`, ensuring `pumpAndSettle()` in widget tests never stalls.
class BrandSplashOverlay extends StatefulWidget {
  const BrandSplashOverlay({
    super.key,
    required this.child,
    this.displayDuration = const Duration(milliseconds: 1300),
    this.fadeDuration = const Duration(milliseconds: 320),
    this.forceShowInTests = false,
    this.assetPath = 'assets/images/splash_poster.jpg',
  });

  final Widget child;
  final Duration displayDuration;
  final Duration fadeDuration;
  final bool forceShowInTests;
  final String assetPath;

  @override
  State<BrandSplashOverlay> createState() => _BrandSplashOverlayState();
}

class _BrandSplashOverlayState extends State<BrandSplashOverlay>
    with SingleTickerProviderStateMixin {
  Timer? _displayTimer;
  AnimationController? _fadeController;
  Animation<double>? _opacity;
  bool _fadingOut = false;
  bool _dismissed = false;

  bool get _bypassForTests =>
      !widget.forceShowInTests &&
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  @override
  void initState() {
    super.initState();
    if (_bypassForTests) {
      _dismissed = true;
      return;
    }

    final controller = AnimationController(
      vsync: this,
      duration: widget.fadeDuration,
      value: 0.0,
    );
    controller.addStatusListener(_handleAnimationStatus);
    _fadeController = controller;
    _opacity = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: controller,
        curve: CoinPouchMotion.exitCurve,
      ),
    );
    _displayTimer = Timer(widget.displayDuration, _startFadeOut);
  }

  void _handleAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted && !_dismissed) {
      setState(() {
        _dismissed = true;
      });
    }
  }

  void _startFadeOut() {
    _displayTimer?.cancel();
    _displayTimer = null;
    if (!mounted || _dismissed || _fadingOut) {
      return;
    }

    final resolvedDuration = CoinPouchMotion.resolveDuration(
      context,
      widget.fadeDuration,
    );
    if (resolvedDuration == Duration.zero) {
      setState(() {
        _fadingOut = true;
        _dismissed = true;
      });
      return;
    }

    setState(() {
      _fadingOut = true;
    });
    _fadeController
      ?..duration = resolvedDuration
      ..forward();
  }

  @override
  void dispose() {
    _displayTimer?.cancel();
    _fadeController?.removeStatusListener(_handleAnimationStatus);
    _fadeController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissed || _bypassForTests) {
      return widget.child;
    }

    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            ignoring: _fadingOut,
            child: FadeTransition(
              opacity: _opacity ?? const AlwaysStoppedAnimation<double>(1.0),
              child: Semantics(
                key: const ValueKey('brand_splash_overlay'),
                label: l10n?.splashTagline ?? '',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _startFadeOut,
                  child: ColoredBox(
                    color: colorScheme.surface,
                    child: Image.asset(
                      widget.assetPath,
                      key: const ValueKey('brand_splash_poster_image'),
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: double.infinity,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) => DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: <Color>[
                              colorScheme.primary,
                              colorScheme.primaryContainer,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
