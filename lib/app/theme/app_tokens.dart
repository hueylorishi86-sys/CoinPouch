import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Spacing tokens from `docs/UI_SPECS.md` §4.1.
abstract final class CoinPouchSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;

  /// Required bottom clearance for scrollable bodies above NavigationBar + FAB.
  static const double bottomNavClearance = 88;

  /// Android minimum touch target floor (`48x48dp`).
  static const double minTouchTarget = 48;
}

/// Responsive layout breakpoints from `docs/UI_SPECS.md` §4.1.
abstract final class CoinPouchBreakpoints {
  static const double compactMax = 600;
  static const double expandedMin = 840;
  static const double tabletContentMaxWidth = 720;
  static const double tabletSheetMaxWidth = 640;
}

/// Corner radius tokens from `docs/UI_SPECS.md` §4.2 & `docs/UI_V2_UPGRADE_SPEC.md` §1.2.
abstract final class CoinPouchRadius {
  static const double xs = 6;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double pill = 999;

  /// V2 semantic corner radii.
  static const double hero = 20;
  static const double card = 16;
  static const double squircle = 12;
  static const double squircleCompact = 10;
  static const double squirclePicker = 14;
  static const double numpadKey = 12;

  static const BorderRadius cardBorderRadius = BorderRadius.all(Radius.circular(md));
  static const BorderRadius elevatedCardBorderRadius = BorderRadius.all(Radius.circular(card));
  static const BorderRadius heroBorderRadius = BorderRadius.all(Radius.circular(hero));
  static const BorderRadius squircleBorderRadius = BorderRadius.all(Radius.circular(squircle));
  static const BorderRadius sheetTopBorderRadius = BorderRadius.vertical(top: Radius.circular(xl));
  static const BorderRadius badgeBorderRadius = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius pillBorderRadius = BorderRadius.all(Radius.circular(pill));
}

/// Layered surface elevation & diffuse shadow tokens (`docs/UI_V2_UPGRADE_SPEC.md` §1.2 & V3).
abstract final class CoinPouchElevation {
  static const List<BoxShadow> lightCardShadows = <BoxShadow>[
    BoxShadow(
      color: Color(0x0A0F172A),
      blurRadius: 20,
      offset: Offset(0, 6),
    ),
    BoxShadow(
      color: Color(0x050F172A),
      blurRadius: 4,
      offset: Offset(0, 1),
    ),
  ];

  static const List<BoxShadow> darkCardShadows = <BoxShadow>[
    BoxShadow(
      color: Color(0x47000000),
      blurRadius: 18,
      offset: Offset(0, 6),
    ),
  ];

  static const List<BoxShadow> lightHeroShadows = <BoxShadow>[
    BoxShadow(
      color: Color(0x331E3A8A),
      blurRadius: 24,
      offset: Offset(0, 10),
    ),
  ];

  static const List<BoxShadow> darkHeroShadows = <BoxShadow>[
    BoxShadow(
      color: Color(0x66000000),
      blurRadius: 24,
      offset: Offset(0, 10),
    ),
  ];

  static const List<BoxShadow> lightNavBarShadow = <BoxShadow>[
    BoxShadow(
      color: Color(0x0A0F172A),
      blurRadius: 16,
      offset: Offset(0, -2),
    ),
  ];

  static const List<BoxShadow> darkNavBarShadow = <BoxShadow>[
    BoxShadow(
      color: Color(0x4D000000),
      blurRadius: 16,
      offset: Offset(0, -2),
    ),
  ];
}

/// Vector icon size tokens from `docs/UI_SPECS.md` §4.4.
abstract final class CoinPouchIconSize {
  static const double xs = 16;
  static const double sm = 20;
  static const double md = 24;
  static const double lg = 32;
}

/// Motion timing and curve tokens (`docs/UI_V3_SPEC.md` §3.1).
///
/// All steady-state animations MUST remain strictly bounded one-shot
/// (`<= 450ms`, zero infinite `repeat()` loops on main screens) and route
/// durations through [resolveDuration].
abstract final class CoinPouchMotion {
  static const Duration tapFeedback = Duration(milliseconds: 100);
  static const Duration stateChange = Duration(milliseconds: 240);
  static const Duration enterStandard = Duration(milliseconds: 260);
  static const Duration exitStandard = Duration(milliseconds: 180);
  static const Duration listStaggerStep = Duration(milliseconds: 35);
  static const Duration chartSweep = Duration(milliseconds: 420);

  /// V3 bounded one-shot additions (`<= 450ms`).
  static const Duration counterRoll = Duration(milliseconds: 420);
  static const Duration sheetEnter = Duration(milliseconds: 340);
  static const Duration sheetExit = Duration(milliseconds: 240);
  static const Duration celebrationBurst = Duration(milliseconds: 420);
  static const Duration maxOneShot = Duration(milliseconds: 450);

  static const Curve tapCurve = Curves.easeOut;
  static const Curve enterCurve = Curves.easeOutCubic;
  static const Curve exitCurve = Curves.easeInCubic;
  static const Curve emphasizedDecel = Cubic(0.05, 0.7, 0.1, 1.0);
  static const Curve fluidSpring = Cubic(0.22, 1.0, 0.36, 1.0);
  static const Curve softSpring = Cubic(0.16, 1.0, 0.3, 1.0);
  static const Curve springPop = Curves.easeOutBack;
  static const Curve springBounce = Curves.easeOutBack;

  /// Returns [Duration.zero] when the OS/user requests reduced motion.
  static Duration resolveDuration(BuildContext context, Duration normal) {
    return MediaQuery.disableAnimationsOf(context) ? Duration.zero : normal;
  }
}

/// Named haptic intent slots mapped to calibrated [HapticFeedback] intensities.
///
/// [CoinPouchHapticSlot.none] represents a deliberate declared silence.
enum CoinPouchHapticSlot {
  none,
  selection,
  light,
  confirm,
  error,
  heavy,
}

/// Centralized, toggleable, platform-safe haptic feedback controller
/// (`docs/UI_V3_SPEC.md` §3.2).
///
/// - Gated by a single global toggle ([enabled]).
/// - Swallows platform exceptions safely on unsupported hosts/tests.
/// - Rejection/error uses [HapticFeedback.lightImpact] (never `heavyImpact`).
abstract final class CoinPouchHaptics {
  /// Single central gate controlling all app haptics (celebrations included).
  static bool enabled = true;

  static Future<void> trigger(CoinPouchHapticSlot slot) {
    return switch (slot) {
      CoinPouchHapticSlot.none => Future<void>.value(),
      CoinPouchHapticSlot.selection => selection(),
      CoinPouchHapticSlot.light => lightTap(),
      CoinPouchHapticSlot.confirm => confirm(),
      CoinPouchHapticSlot.error => error(),
      CoinPouchHapticSlot.heavy => heavy(),
    };
  }

  /// Subtle tick for tab switches, segmented toggles, chart scrubs, & chips.
  static Future<void> selection() => _safeRun(HapticFeedback.selectionClick);

  /// Light tactile confirmation for keypad presses & card commits.
  static Future<void> lightTap() => _safeRun(HapticFeedback.lightImpact);

  /// Alias for [lightTap].
  static Future<void> light() => lightTap();

  /// Medium tactile confirmation for saves, claim completions & milestones.
  static Future<void> confirm() => _safeRun(HapticFeedback.mediumImpact);

  /// Alias for [confirm].
  static Future<void> medium() => confirm();

  /// Reserved strictly for genuine major milestones (never validation errors).
  static Future<void> heavy() => _safeRun(HapticFeedback.heavyImpact);

  /// Calibrated non-punitive acknowledgment for invalid input or blocked action.
  static Future<void> error() => _safeRun(HapticFeedback.lightImpact);

  static Future<void> _safeRun(Future<void> Function() action) async {
    if (!enabled) {
      return;
    }
    try {
      await action();
    } catch (_) {
      // Safely ignore on platforms or headless tests without haptic hardware.
    }
  }
}
