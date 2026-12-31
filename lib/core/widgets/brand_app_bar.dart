import 'package:material_ui/material_ui.dart';

import '../../app/l10n/l10n_extensions.dart';
import '../../app/theme/app_tokens.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/coinpouch_semantic_colors.dart';
import 'motion_primitives.dart';
import 'status_badge.dart';

/// Unified Liquid Glass brand AppBar shared across all 4 root tabs.
///
/// Renders `小钱兜` (localized `appName`) + `本地加密` ([StatusBadge.localOffline])
/// on the left, optional compact shield trophy pill (`[🛡️ X/6]`) and optional
/// [extraActions] on the right, and an optional [bottom] widget (e.g.
/// `[ 日常记账 | 报销借还 ]` pill switcher on the Workspace Hub).
///
/// Kept 100% pure inside `core/widgets/` (zero imports from `features/`).
class BrandAppBar extends StatelessWidget implements PreferredSizeWidget {
  const BrandAppBar({
    super.key,
    this.shieldLitCount,
    this.shieldTotalCount,
    this.onShieldPressed,
    this.shieldPillKey,
    this.extraActions = const <Widget>[],
    this.bottom,
    this.leading,
    this.automaticallyImplyLeading = true,
    this.centerTitle = false,
  });

  /// Number of unlocked shield badges (e.g. `3` in `3/6`).
  final int? shieldLitCount;

  /// Total number of shield badges (e.g. `6` in `3/6`).
  final int? shieldTotalCount;

  /// When non-null, renders the compact `[🛡️ X/6]` shield pill on the right.
  final VoidCallback? onShieldPressed;

  /// Optional widget key forwarded to the shield pill's [InkWell].
  final Key? shieldPillKey;

  /// Optional additional action widgets placed before the shield pill.
  final List<Widget> extraActions;

  /// Optional bottom widget (e.g. workspace segmented switcher).
  final PreferredSizeWidget? bottom;

  /// Optional leading widget override.
  final Widget? leading;

  /// Passed through to [AppBar.automaticallyImplyLeading].
  final bool automaticallyImplyLeading;

  /// Passed through to [AppBar.centerTitle].
  final bool centerTitle;

  @override
  Size get preferredSize => Size.fromHeight(
    kToolbarHeight + (bottom?.preferredSize.height ?? 0.0),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final resolvedActions = <Widget>[
      ...extraActions,
      if (onShieldPressed != null)
        Padding(
          padding: const EdgeInsetsDirectional.only(end: CoinPouchSpacing.xs),
          child: _BrandShieldHeaderPill(
            inkWellKey: shieldPillKey,
            litCount: shieldLitCount,
            totalCount: shieldTotalCount,
            onTap: onShieldPressed!,
          ),
        ),
    ];

    return AppBar(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      leading: leading,
      automaticallyImplyLeading: automaticallyImplyLeading,
      centerTitle: centerTitle,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            flex: 2,
            child: Text(
              l10n.appName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: CoinPouchSpacing.xs),
          Flexible(
            flex: 3,
            child: StatusBadge.localOffline(l10n),
          ),
        ],
      ),
      actions: resolvedActions.isEmpty ? null : resolvedActions,
      bottom: bottom,
    );
  }
}

class _BrandShieldHeaderPill extends StatelessWidget {
  const _BrandShieldHeaderPill({
    this.inkWellKey,
    required this.litCount,
    required this.totalCount,
    required this.onTap,
  });

  final Key? inkWellKey;
  final int? litCount;
  final int? totalCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final semantic = theme.semanticColors;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14.0;
    final showCompactCount =
        litCount != null &&
        totalCount != null &&
        totalCount! > 0 &&
        textScale < 1.5;

    return Tooltip(
      message: l10n.shieldTitle,
      child: Semantics(
        button: true,
        label: l10n.shieldTitle,
        child: TactilePressScale(
          pressedScale: 0.94,
          child: Material(
            color: semantic.successContainer.withValues(alpha: 0.78),
            shape: RoundedRectangleBorder(
              borderRadius: CoinPouchRadius.pillBorderRadius,
              side: BorderSide(
                color: semantic.successBorder.withValues(alpha: 0.55),
              ),
            ),
            child: InkWell(
              key: inkWellKey,
              onTap: onTap,
              borderRadius: CoinPouchRadius.pillBorderRadius,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: 40,
                  minHeight: 36,
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: showCompactCount ? 10 : 8,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ExcludeSemantics(
                        child: Icon(
                          Icons.shield_rounded,
                          size: 18,
                          color: semantic.onSuccessContainer,
                        ),
                      ),
                      if (showCompactCount) ...[
                        const SizedBox(width: 4),
                        Text(
                          l10n.shieldBadgeProgress(litCount!, totalCount!),
                          style: theme.textTheme.labelMedium?.tabular.copyWith(
                            color: semantic.onSuccessContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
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
