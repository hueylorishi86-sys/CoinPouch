import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n_extensions.dart';
import '../platform/share_intent_channel.dart';
import '../theme/coinpouch_theme.dart';
import 'app_router.dart';

/// Clean Material 3 placeholder screens residing strictly inside `lib/app/router/`
/// so the navigation shell compiles and passes smoke tests until Wave 3 replaces
/// each route builder with full feature screens under `lib/features/**`.
class ShellPlaceholderScreen extends StatelessWidget {
  const ShellPlaceholderScreen({
    super.key,
    required this.title,
    required this.icon,
    this.subtitle,
    this.showOfflinePill = false,
  });

  final String title;
  final IconData icon;
  final String? subtitle;
  final bool showOfflinePill;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;
    final semantic = Theme.of(context).semanticColors;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (showOfflinePill) ...[
              const SizedBox(width: CoinPouchSpacing.xs),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: semantic.successContainer,
                  borderRadius: CoinPouchRadius.badgeBorderRadius,
                  border: Border.all(
                    color: semantic.successBorder.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExcludeSemantics(
                      child: Icon(
                        Icons.lock_outline_rounded,
                        size: 14,
                        color: semantic.onSuccessContainer,
                      ),
                    ),
                    const SizedBox(width: CoinPouchSpacing.xxs),
                    Text(
                      l10n.badgeLocalOffline,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: semantic.onSuccessContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: CoinPouchBreakpoints.tabletContentMaxWidth,
            ),
            child: Padding(
              padding: const EdgeInsets.all(CoinPouchSpacing.xl),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(CoinPouchSpacing.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer,
                          borderRadius: const BorderRadius.all(
                            Radius.circular(CoinPouchRadius.lg),
                          ),
                        ),
                        child: Icon(
                          icon,
                          size: CoinPouchIconSize.lg,
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(height: CoinPouchSpacing.md),
                      Text(
                        l10n.commonModulePlaceholderTitle,
                        style: Theme.of(context).textTheme.headlineSmall,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: CoinPouchSpacing.xs),
                      Text(
                        subtitle ?? l10n.commonModulePlaceholderSubtitle,
                        style: Theme.of(context).textTheme.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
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

/// Placeholder for Dashboard tab (`/dashboard`).
class DashboardPlaceholderScreen extends StatelessWidget {
  const DashboardPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ShellPlaceholderScreen(
      title: l10n.appTitle,
      icon: Icons.space_dashboard_rounded,
      subtitle: l10n.dashboardEmptyBody,
      showOfflinePill: true,
    );
  }
}

/// Placeholder for Claims List tab (`/claims`).
class ClaimsPlaceholderScreen extends StatelessWidget {
  const ClaimsPlaceholderScreen({super.key, this.filter});

  final String? filter;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ShellPlaceholderScreen(
      title: l10n.claimsTitle,
      icon: Icons.receipt_long_rounded,
      subtitle: l10n.claimEmptyBody,
    );
  }
}

/// Placeholder for Claim Detail deep-link route (`/claims/:projectId`).
class ClaimDetailPlaceholderScreen extends StatelessWidget {
  const ClaimDetailPlaceholderScreen({
    super.key,
    required this.projectId,
    this.openExport = false,
  });

  final String projectId;
  final bool openExport;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ShellPlaceholderScreen(
      title: l10n.claimDetailTitle,
      icon: Icons.folder_open_rounded,
      subtitle: projectId,
    );
  }
}

/// Placeholder for Receipt Quick Capture & Edit routes (`/receipt/capture`, `/receipt/:expenseId/edit`).
class ReceiptCapturePlaceholderScreen extends StatelessWidget {
  const ReceiptCapturePlaceholderScreen({
    super.key,
    this.expenseId,
    this.preselectedProjectId,
    this.sharedPayload,
  });

  final String? expenseId;
  final String? preselectedProjectId;
  final SharedAttachmentPayload? sharedPayload;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isEditing = expenseId != null;
    return ShellPlaceholderScreen(
      title: isEditing ? l10n.receiptEditTitle : l10n.receiptConfirmTitle,
      icon: Icons.document_scanner_rounded,
      subtitle: isEditing ? expenseId : l10n.receiptAttachBanner,
    );
  }
}

/// Placeholder for Subscriptions Radar tab (`/subscriptions`).
class SubscriptionsPlaceholderScreen extends StatelessWidget {
  const SubscriptionsPlaceholderScreen({super.key, this.filter});

  final String? filter;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ShellPlaceholderScreen(
      title: l10n.subsTitle,
      icon: Icons.event_repeat_rounded,
      subtitle: l10n.subsEmptyBody,
    );
  }
}

/// Placeholder for Subscription Detail route (`/subscriptions/:subscriptionId`).
class SubscriptionDetailPlaceholderScreen extends StatelessWidget {
  const SubscriptionDetailPlaceholderScreen({
    super.key,
    required this.subscriptionId,
  });

  final String subscriptionId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ShellPlaceholderScreen(
      title: l10n.subsDetailTitle,
      icon: Icons.notifications_active_rounded,
      subtitle: subscriptionId,
    );
  }
}

/// Placeholder for Subscription Create/Edit routes (`/subscriptions/new`, `/subscriptions/:subscriptionId/edit`).
class SubscriptionEditorPlaceholderScreen extends StatelessWidget {
  const SubscriptionEditorPlaceholderScreen({
    super.key,
    this.subscriptionId,
    this.templateId,
  });

  final String? subscriptionId;
  final String? templateId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isEditing = subscriptionId != null;
    return ShellPlaceholderScreen(
      title: isEditing ? l10n.subsEditTitle : l10n.subsNewTitle,
      icon: Icons.add_alarm_rounded,
      subtitle: templateId ?? subscriptionId,
    );
  }
}

/// Placeholder for Settings tab (`/settings`).
class SettingsPlaceholderScreen extends StatelessWidget {
  const SettingsPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ShellPlaceholderScreen(
      title: l10n.settingsTitle,
      icon: Icons.tune_rounded,
      subtitle: l10n.settingsPrivacyStatement,
    );
  }
}

/// Default Quick Add bottom sheet invoked by the shell FAB until Wave 3 plugs
/// in the full camera/gallery/PDF picker modal.
Future<void> showPlaceholderQuickAddSheet(
  BuildContext context, {
  required int branchIndex,
}) async {
  if (branchIndex == 2) {
    await context.push(AppRoutePaths.subscriptionNew);
    return;
  }

  final l10n = context.l10n;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            CoinPouchSpacing.md,
            0,
            CoinPouchSpacing.md,
            CoinPouchSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.quickCaptureTitle,
                      style: Theme.of(sheetContext).textTheme.headlineSmall,
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.actionClose,
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: CoinPouchSpacing.xs),
              ListTile(
                leading: const Icon(Icons.document_scanner_rounded),
                title: Text(l10n.quickCaptureCamera),
                subtitle: Text(l10n.quickCaptureCameraSub),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  context.push(AppRoutePaths.receiptCapture);
                },
              ),
              ListTile(
                leading: const Icon(Icons.event_repeat_rounded),
                title: Text(l10n.quickCaptureSub),
                subtitle: Text(l10n.quickCaptureSubSub),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  context.push(AppRoutePaths.subscriptionNew);
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}
