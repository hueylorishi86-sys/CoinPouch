import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_tokens.dart';
import 'elevated_surface_card.dart';

/// Structured empty-state card with tonal vector icon, localized copy, and up to
/// two `>= 48dp` action buttons (`docs/UI_SPECS.md` §5.1, §7.1, §7.4).
class EmptyStateCard extends StatelessWidget {
  const EmptyStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.primaryActionLabel,
    this.primaryActionIcon,
    this.onPrimaryAction,
    this.secondaryActionLabel,
    this.secondaryActionIcon,
    this.onSecondaryAction,
  });

  final IconData icon;
  final String title;
  final String description;
  final String? primaryActionLabel;
  final IconData? primaryActionIcon;
  final VoidCallback? onPrimaryAction;
  final String? secondaryActionLabel;
  final IconData? secondaryActionIcon;
  final VoidCallback? onSecondaryAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return ElevatedSurfaceCard(
      padding: const EdgeInsets.all(LeakGuardSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: const BorderRadius.all(
                  Radius.circular(LeakGuardRadius.lg),
                ),
              ),
              child: ExcludeSemantics(
                child: Icon(
                  icon,
                  size: LeakGuardIconSize.lg,
                  color: colorScheme.onPrimaryContainer,
                ),
              ),
            ),
          ),
          const SizedBox(height: LeakGuardSpacing.md),
          Text(
            title,
            style: textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: LeakGuardSpacing.xs),
          Text(
            description,
            style: textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          if (primaryActionLabel != null && onPrimaryAction != null) ...[
            const SizedBox(height: LeakGuardSpacing.lg),
            FilledButton.icon(
              onPressed: onPrimaryAction,
              icon: Icon(primaryActionIcon ?? Icons.add_rounded, size: LeakGuardIconSize.sm),
              label: Text(primaryActionLabel!),
            ),
          ],
          if (secondaryActionLabel != null && onSecondaryAction != null) ...[
            const SizedBox(height: LeakGuardSpacing.xs),
            OutlinedButton.icon(
              onPressed: onSecondaryAction,
              icon: Icon(
                secondaryActionIcon ?? Icons.arrow_forward_rounded,
                size: LeakGuardIconSize.sm,
              ),
              label: Text(secondaryActionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}
