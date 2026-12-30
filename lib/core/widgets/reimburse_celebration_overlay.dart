import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_tokens.dart';
import 'leakguard_snackbar.dart';

/// Top-level convenience entry point for displaying the bounded pure-Flutter
/// reimbursement celebration micro-confetti + shield pulse burst
/// (`docs/UI_V3_SPEC.md` §3.3).
///
/// Delegates to [ReimburseCelebrationOverlay.show].
void showReimburseCelebration(
  BuildContext context, {
  required String title,
  String? subtitle,
  Offset? origin,
  Duration duration = LeakGuardMotion.celebrationBurst,
  bool showToast = true,
}) {
  ReimburseCelebrationOverlay.show(
    context,
    title: title,
    subtitle: subtitle,
    origin: origin,
    duration: duration,
    showToast: showToast,
  );
}

/// Bounded pure-Flutter micro-confetti & shield celebration burst
/// (`docs/UI_V3_SPEC.md` §3.3).
///
/// - Renders 20 deterministic geometric particles inside an [IgnorePointer] +
///   [RepaintBoundary] [OverlayEntry] that never blocks touch input.
/// - Strictly one-shot (`<= 420ms` default, never loops) and auto-removed on
///   completion or early dispose (zero leaked timers or overlay entries).
/// - Fires [LeakGuardHaptics.confirm] once on invocation (survives reduced
///   motion) and presents a clean [SnackBar] acknowledgment.
/// - Under `MediaQuery.disableAnimationsOf(context) == true`, skips the
///   particle overlay completely and shows only the accessible feedback.
abstract final class ReimburseCelebrationOverlay {
  static void show(
    BuildContext context, {
    required String title,
    String? subtitle,
    Offset? origin,
    Duration duration = LeakGuardMotion.celebrationBurst,
    bool showToast = true,
  }) {
    LeakGuardHaptics.confirm();

    final theme = Theme.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    if (showToast && title.isNotEmpty) {
      showLeakGuardSnackBar(
        context,
        duration: kLeakGuardSnackBarDefaultDuration,
        content: Row(
          children: <Widget>[
            ExcludeSemantics(
              child: Icon(
                Icons.verified_user_rounded,
                size: 20,
                color: theme.colorScheme.inversePrimary,
              ),
            ),
            const SizedBox(width: LeakGuardSpacing.sm),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.onInverseSurface,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (subtitle != null && subtitle.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onInverseSurface.withValues(
                          alpha: 0.85,
                        ),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (disableAnimations) {
      return;
    }

    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) {
      return;
    }

    late OverlayEntry entry;
    var removed = false;

    void removeSafely() {
      if (removed) {
        return;
      }
      removed = true;
      if (entry.mounted) {
        entry.remove();
      }
    }

    entry = OverlayEntry(
      builder: (overlayContext) => _CelebrationBurstOverlay(
        duration: duration,
        origin: origin,
        onComplete: removeSafely,
      ),
    );

    overlay.insert(entry);
  }
}

class _CelebrationBurstOverlay extends StatefulWidget {
  const _CelebrationBurstOverlay({
    required this.duration,
    required this.onComplete,
    this.origin,
  });

  final Duration duration;
  final Offset? origin;
  final VoidCallback onComplete;

  @override
  State<_CelebrationBurstOverlay> createState() => _CelebrationBurstOverlayState();
}

class _CelebrationBurstOverlayState extends State<_CelebrationBurstOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final _CelebrationPainter _painter;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    _painter = _CelebrationPainter(
      progress: _controller,
      origin: widget.origin,
    );
    _controller.addStatusListener(_handleStatus);
    _controller.forward();
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed || status == AnimationStatus.dismissed) {
      widget.onComplete();
    }
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_handleStatus);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _painter,
            size: Size.infinite,
          ),
        ),
      ),
    );
  }
}

enum _ParticleShape { circle, diamond, capsule }

@immutable
final class _ParticleSpec {
  const _ParticleSpec({
    required this.angle,
    required this.speed,
    required this.size,
    required this.spin,
    required this.color,
    required this.shape,
  });

  final double angle;
  final double speed;
  final double size;
  final double spin;
  final Color color;
  final _ParticleShape shape;
}

class _CelebrationPainter extends CustomPainter {
  _CelebrationPainter({
    required this.progress,
    this.origin,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final Offset? origin;

  // Reusable paints & path — zero allocations per paint() call.
  final Paint _particlePaint = Paint()..style = PaintingStyle.fill;
  final Paint _ringPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0;
  final Path _diamondPath = Path();

  /// 20 deterministic geometric micro-confetti particles radiating evenly from
  /// the point of action in LeakGuard's cobalt/emerald/teal/amber palette.
  static final List<_ParticleSpec> _particles = List<_ParticleSpec>.generate(
    20,
    (index) {
      const palette = <Color>[
        Color(0xFF10B981), // Emerald
        Color(0xFF2563EB), // Royal Cobalt
        Color(0xFF2DD4BF), // Teal Glow
        Color(0xFFF59E0B), // Warm Gold
        Color(0xFF60A5FA), // Sky Cobalt
      ];
      const shapes = <_ParticleShape>[
        _ParticleShape.circle,
        _ParticleShape.diamond,
        _ParticleShape.capsule,
      ];
      // Golden-angle staggered ring distribution for natural yet deterministic burst.
      final baseAngle = (index / 20.0) * (2.0 * math.pi);
      final jitter = ((index % 3) - 1) * 0.08;
      final speed = 64.0 + ((index * 19) % 58);
      final size = 4.2 + ((index % 4) * 1.15);
      final spin = (index.isEven ? 1.0 : -1.0) * (1.2 + (index % 3) * 0.7);
      return _ParticleSpec(
        angle: baseAngle + jitter,
        speed: speed,
        size: size,
        spin: spin,
        color: palette[index % palette.length],
        shape: shapes[index % shapes.length],
      );
    },
    growable: false,
  );

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }

    final t = progress.value.clamp(0.0, 1.0);
    if (t <= 0.0 || t >= 1.0) {
      return;
    }

    final center = origin ?? Offset(size.width * 0.5, size.height * 0.36);
    final easedOut = Curves.easeOutCubic.transform(t);
    final fadeAlpha = t < 0.62 ? 1.0 : ((1.0 - t) / 0.38).clamp(0.0, 1.0);

    // Subtle expanding emerald-cobalt shield halo ring at origin.
    final ringAlpha = (1.0 - easedOut).clamp(0.0, 1.0) * 0.45;
    if (ringAlpha > 0.01) {
      _ringPaint.color = const Color(0xFF10B981).withValues(alpha: ringAlpha);
      canvas.drawCircle(center, 14.0 + (48.0 * easedOut), _ringPaint);
    }

    // 20 geometric micro-confetti particles with gentle downward gravity.
    const gravity = 46.0;
    for (final p in _particles) {
      final distance = p.speed * easedOut;
      final dx = center.dx + math.cos(p.angle) * distance;
      final dy = center.dy + math.sin(p.angle) * distance + (gravity * t * t);
      final scale = (1.0 - (0.35 * t)).clamp(0.3, 1.0);
      final radius = p.size * scale;

      _particlePaint.color = p.color.withValues(alpha: fadeAlpha);

      switch (p.shape) {
        case _ParticleShape.circle:
          canvas.drawCircle(Offset(dx, dy), radius * 0.55, _particlePaint);
        case _ParticleShape.diamond:
          canvas.save();
          canvas.translate(dx, dy);
          canvas.rotate(p.spin * t);
          _diamondPath
            ..reset()
            ..moveTo(0, -radius * 0.85)
            ..lineTo(radius * 0.62, 0)
            ..lineTo(0, radius * 0.85)
            ..lineTo(-radius * 0.62, 0)
            ..close();
          canvas.drawPath(_diamondPath, _particlePaint);
          canvas.restore();
        case _ParticleShape.capsule:
          canvas.save();
          canvas.translate(dx, dy);
          canvas.rotate(p.angle + (p.spin * t));
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset.zero,
                width: radius * 1.45,
                height: radius * 0.62,
              ),
              Radius.circular(radius * 0.31),
            ),
            _particlePaint,
          );
          canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_CelebrationPainter oldDelegate) {
    return oldDelegate.origin != origin || oldDelegate.progress != progress;
  }
}
