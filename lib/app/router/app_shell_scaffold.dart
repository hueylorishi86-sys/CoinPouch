import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/domain/enums.dart';
import '../../core/widgets/widgets.dart';
import '../../features/settings/presentation/work_mode_provider.dart';
import '../l10n/l10n_extensions.dart';
import '../theme/coinpouch_icons.dart';
import '../theme/coinpouch_theme.dart';

/// Top-level adaptive Material 3 V3.0 navigation shell hosting 4
/// bookkeeping-first tabs + a prominent center quick-calculator `+` button
/// over a living [DynamicGlassBackdrop] aurora canvas:
///
/// - **Compact/Medium (`width < 840dp`)**: 5-slot floating Liquid Glass dock
///   (`[ 记账 (0) | 订阅 (1) | (+) Center Calculator | 总览 (2) | 我的 (3) ]`).
/// - **Expanded (`width >= 840dp`)**: leading [NavigationRail] with the `+`
///   calculator button cleanly mounted as the leading action.
/// - Corner FAB is shown ONLY on Tab 1 (`订阅`), staying hidden on Tab 0
///   (both `记账` and `往来账`), Tab 2 (`总览`), and Tab 3 (`我的`) so the
///   center `+` dock button remains the clean primary entry and never obscures
///   Overview cards or buttons.
class AppShellScaffold extends ConsumerWidget {
  const AppShellScaffold({
    super.key,
    required this.navigationShell,
    this.onQuickAddPressed,
    this.onCenterAddPressed,
  });

  final StatefulNavigationShell navigationShell;
  final void Function(BuildContext context, int branchIndex)? onQuickAddPressed;
  final void Function(BuildContext context)? onCenterAddPressed;

  void _onDestinationSelected(int index) {
    if (index == navigationShell.currentIndex) {
      return;
    }
    CoinPouchHaptics.selection();
    navigationShell.goBranch(
      index,
      initialLocation: false,
    );
  }

  void _handleCenterAdd(BuildContext context) {
    CoinPouchHaptics.lightTap();
    if (onCenterAddPressed != null) {
      onCenterAddPressed!(context);
      return;
    }
    onQuickAddPressed?.call(context, navigationShell.currentIndex);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final width = MediaQuery.sizeOf(context).width;
    final useRail = width >= CoinPouchBreakpoints.expandedMin;
    final workMode = ref.watch(workModeProvider);
    final isLedgerMode = workMode == WorkMode.ledger;
    final showFab = navigationShell.currentIndex == 1;

    final destinations = <_ShellDestination>[
      _ShellDestination(
        label: isLedgerMode ? l10n.navLedger : l10n.navClaims,
        icon: isLedgerMode
            ? CoinPouchIcons.settingsDefaultAccount
            : CoinPouchIcons.navClaims,
        selectedIcon: isLedgerMode
            ? CoinPouchIcons.settingsDefaultAccount
            : CoinPouchIcons.navClaims,
      ),
      _ShellDestination(
        label: l10n.navSubscriptions,
        icon: CoinPouchIcons.navSubscriptions,
        selectedIcon: CoinPouchIcons.navSubscriptions,
      ),
      _ShellDestination(
        label: l10n.navOverview,
        icon: CoinPouchIcons.navOverview,
        selectedIcon: CoinPouchIcons.navOverview,
      ),
      _ShellDestination(
        label: l10n.navSettings,
        icon: CoinPouchIcons.navSettings,
        selectedIcon: CoinPouchIcons.navSettings,
      ),
    ];

    final fabIconData = navigationShell.currentIndex == 1
        ? CoinPouchIcons.subscriptionAlert
        : CoinPouchIcons.add;
    final fabKeySuffix = '${navigationShell.currentIndex}_$isLedgerMode';
    final fabAnimDuration = CoinPouchMotion.resolveDuration(
      context,
      CoinPouchMotion.stateChange,
    );

    final fab = showFab && onQuickAddPressed != null
        ? Semantics(
            button: true,
            label: l10n.a11yQuickAddFab,
            child: TactilePressScale(
              pressedScale: 0.94,
              child: FloatingActionButton(
                tooltip: l10n.quickCaptureTitle,
                onPressed: () {
                  CoinPouchHaptics.lightTap();
                  onQuickAddPressed!(context, navigationShell.currentIndex);
                },
                child: AnimatedSwitcher(
                  duration: fabAnimDuration,
                  switchInCurve: CoinPouchMotion.emphasizedDecel,
                  switchOutCurve: CoinPouchMotion.exitCurve,
                  transitionBuilder: (child, animation) {
                    if (MediaQuery.disableAnimationsOf(context)) {
                      return child;
                    }
                    return RotationTransition(
                      turns: Tween<double>(begin: 0.75, end: 1.0).animate(animation),
                      child: ScaleTransition(
                        scale: Tween<double>(begin: 0.75, end: 1.0).animate(animation),
                        child: FadeTransition(
                          opacity: animation,
                          child: child,
                        ),
                      ),
                    );
                  },
                  child: Icon(
                    fabIconData,
                    key: ValueKey<String>('shell_fab_icon_$fabKeySuffix'),
                  ),
                ),
              ),
            ),
          )
        : null;

    final centerCalculatorButton = _CenterCalculatorButton(
      tooltip: l10n.navCenterAddCalculator,
      onPressed: () => _handleCenterAdd(context),
    );

    if (useRail) {
      return DynamicGlassBackdrop(
        accentSeed: 0,
        child: Scaffold(
          floatingActionButton: fab,
          body: SafeArea(
            child: Row(
              children: [
                NavigationRail(
                  backgroundColor: Colors.transparent,
                  selectedIndex: navigationShell.currentIndex,
                  onDestinationSelected: _onDestinationSelected,
                  labelType: NavigationRailLabelType.all,
                  leading: Padding(
                    padding: const EdgeInsets.only(
                      top: CoinPouchSpacing.sm,
                      bottom: CoinPouchSpacing.md,
                    ),
                    child: centerCalculatorButton,
                  ),
                  destinations: [
                    for (final destination in destinations)
                      NavigationRailDestination(
                        icon: Icon(destination.icon),
                        selectedIcon: Icon(destination.selectedIcon),
                        label: Text(destination.label),
                      ),
                  ],
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: colorScheme.outlineVariant,
                ),
                Expanded(child: navigationShell),
              ],
            ),
          ),
        ),
      );
    }

    const dockRadius = BorderRadius.all(Radius.circular(28));
    final indicatorColor = isDark
        ? const Color(0x663B82F6)
        : const Color(0xB8FFFFFF);
    final indicatorBorderColor = isDark
        ? const Color(0x8893C5FD)
        : const Color(0xFAFFFFFF);
    final activeSlotIndex = switch (navigationShell.currentIndex) {
      0 => 0,
      1 => 1,
      2 => 3,
      3 => 4,
      _ => 0,
    };
    final indicatorDuration = CoinPouchMotion.resolveDuration(
      context,
      CoinPouchMotion.stateChange,
    );

    return DynamicGlassBackdrop(
      accentSeed: 0,
      child: Scaffold(
        body: navigationShell,
        floatingActionButton: fab,
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              CoinPouchSpacing.sm,
              CoinPouchSpacing.xxs,
              CoinPouchSpacing.sm,
              CoinPouchSpacing.xs,
            ),
            child: GlassSurface(
              key: const ValueKey('app_shell_glass_nav_dock'),
              variant: GlassSurfaceVariant.navBar,
              borderRadius: dockRadius,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 64),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 6,
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final slotWidth = constraints.maxWidth.isFinite
                          ? constraints.maxWidth / 5.0
                          : 64.0;
                      return Stack(
                        alignment: Alignment.centerLeft,
                        children: <Widget>[
                          AnimatedPositionedDirectional(
                            key: const ValueKey('shell_nav_sliding_pill'),
                            duration: indicatorDuration,
                            curve: CoinPouchMotion.fluidSpring,
                            start: activeSlotIndex * slotWidth + 3,
                            top: 2,
                            bottom: 2,
                            width: (slotWidth - 6).clamp(24.0, double.infinity),
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: indicatorColor,
                                  borderRadius: const BorderRadius.all(
                                    Radius.circular(22),
                                  ),
                                  border: Border.all(
                                    color: indicatorBorderColor,
                                    width: 1.0,
                                  ),
                                  boxShadow: isDark
                                      ? const <BoxShadow>[
                                          BoxShadow(
                                            color: Color(0x3338BDF8),
                                            blurRadius: 12,
                                            offset: Offset(0, 2),
                                          ),
                                        ]
                                      : const <BoxShadow>[
                                          BoxShadow(
                                            color: Color(0x181E3A8A),
                                            blurRadius: 10,
                                            offset: Offset(0, 2),
                                          ),
                                          BoxShadow(
                                            color: Color(0x55FFFFFF),
                                            blurRadius: 4,
                                          ),
                                        ],
                                ),
                              ),
                            ),
                          ),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: <Widget>[
                              Expanded(
                                child: _GlassNavSlot(
                                  key: const ValueKey('shell_nav_tab_0'),
                                  destination: destinations[0],
                                  selected: navigationShell.currentIndex == 0,
                                  onTap: () => _onDestinationSelected(0),
                                ),
                              ),
                              Expanded(
                                child: _GlassNavSlot(
                                  key: const ValueKey('shell_nav_tab_1'),
                                  destination: destinations[1],
                                  selected: navigationShell.currentIndex == 1,
                                  onTap: () => _onDestinationSelected(1),
                                ),
                              ),
                              Expanded(
                                child: Center(
                                  heightFactor: 1.0,
                                  child: centerCalculatorButton,
                                ),
                              ),
                              Expanded(
                                child: _GlassNavSlot(
                                  key: const ValueKey('shell_nav_tab_2'),
                                  destination: destinations[2],
                                  selected: navigationShell.currentIndex == 2,
                                  onTap: () => _onDestinationSelected(2),
                                ),
                              ),
                              Expanded(
                                child: _GlassNavSlot(
                                  key: const ValueKey('shell_nav_tab_3'),
                                  destination: destinations[3],
                                  selected: navigationShell.currentIndex == 3,
                                  onTap: () => _onDestinationSelected(3),
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CenterCalculatorButton extends StatelessWidget {
  const _CenterCalculatorButton({
    required this.tooltip,
    required this.onPressed,
  });

  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: TactilePressScale(
          pressedScale: 0.92,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? <Color>[
                        colorScheme.primary,
                        Color.alphaBlend(
                          Colors.black.withValues(alpha: 0.14),
                          colorScheme.primary,
                        ),
                      ]
                    : <Color>[
                        Color.alphaBlend(
                          Colors.white.withValues(alpha: 0.16),
                          colorScheme.primary,
                        ),
                        colorScheme.primary,
                      ],
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: colorScheme.primary.withValues(alpha: isDark ? 0.36 : 0.32),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Material(
              type: MaterialType.transparency,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const ValueKey('shell_center_calculator_button'),
                customBorder: const CircleBorder(),
                onTap: onPressed,
                child: SizedBox(
                  width: 50,
                  height: 50,
                  child: Center(
                    child: Icon(
                      CoinPouchIcons.add,
                      size: 28,
                      color: colorScheme.onPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassNavSlot extends StatelessWidget {
  const _GlassNavSlot({
    super.key,
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final _ShellDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final isDark = theme.brightness == Brightness.dark;
    final animDuration = CoinPouchMotion.resolveDuration(
      context,
      CoinPouchMotion.stateChange,
    );

    final iconColor = selected
        ? (isDark ? const Color(0xFFE0F2FE) : colorScheme.primary)
        : colorScheme.onSurfaceVariant;
    final labelColor = selected
        ? (isDark ? const Color(0xFFE0F2FE) : colorScheme.primary)
        : colorScheme.onSurfaceVariant;

    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                AnimatedScale(
                  scale: selected ? 1.06 : 1.0,
                  duration: animDuration,
                  curve: CoinPouchMotion.fluidSpring,
                  child: Icon(
                    selected ? destination.selectedIcon : destination.icon,
                    size: CoinPouchIconSize.md,
                    color: iconColor,
                  ),
                ),
                const SizedBox(height: 3),
                AnimatedDefaultTextStyle(
                  duration: animDuration,
                  curve: CoinPouchMotion.enterCurve,
                  style: (textTheme.labelMedium ?? const TextStyle(fontSize: 12))
                      .copyWith(
                        color: labelColor,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      ),
                  child: Text(
                    destination.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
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

class _ShellDestination {
  const _ShellDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}
