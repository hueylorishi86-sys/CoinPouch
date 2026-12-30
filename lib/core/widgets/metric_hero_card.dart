import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_tokens.dart';
import '../../app/theme/app_typography.dart';
import '../money/money.dart';
import 'elevated_surface_card.dart';
import 'money_text.dart';

/// High-trust KPI Hero Card displaying a single financial metric with
/// [FontFeature.tabularFigures] and `>= 48dp` interactive hit area
/// (`docs/UI_SPECS.md` §7.1 & `docs/UI_V2_UPGRADE_SPEC.md` §1.2).
class MetricHeroCard extends StatelessWidget {
  const MetricHeroCard({
    super.key,
    required this.title,
    required this.amount,
    required this.subtitle,
    required this.icon,
    this.secondaryFootnote,
    this.useSecondaryAccent = false,
    this.onTap,
  });

  final String title;
  final Money amount;
  final String subtitle;
  final IconData icon;
  final String? secondaryFootnote;
  final bool useSecondaryAccent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final iconBg = useSecondaryAccent
        ? colorScheme.secondaryContainer
        : colorScheme.primaryContainer;
    final iconFg = useSecondaryAccent
        ? colorScheme.onSecondaryContainer
        : colorScheme.onPrimaryContainer;
    final amountColor = useSecondaryAccent ? colorScheme.onSurface : colorScheme.primary;

    return MergeSemantics(
      child: ElevatedSurfaceCard(
        onTap: onTap,
        padding: const EdgeInsets.all(LeakGuardSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: const BorderRadius.all(
                      Radius.circular(LeakGuardRadius.squircleCompact),
                    ),
                  ),
                  child: ExcludeSemantics(
                    child: Icon(
                      icon,
                      size: LeakGuardIconSize.sm,
                      color: iconFg,
                    ),
                  ),
                ),
                const SizedBox(width: LeakGuardSpacing.xs),
                Expanded(
                  child: Text(
                    title,
                    style: textTheme.labelLarge?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: LeakGuardSpacing.sm),
            MoneyText(
              amount,
              style: LeakGuardTypography.kpiMoney(context, color: amountColor),
              scaleDown: true,
            ),
            const SizedBox(height: LeakGuardSpacing.xxs),
            Text(
              subtitle,
              style: textTheme.bodySmall?.tabular,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (secondaryFootnote != null && secondaryFootnote!.isNotEmpty) ...[
              const SizedBox(height: LeakGuardSpacing.xxs),
              Text(
                secondaryFootnote!,
                style: textTheme.labelSmall?.tabular,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
