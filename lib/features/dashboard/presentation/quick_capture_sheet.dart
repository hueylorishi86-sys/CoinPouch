import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/l10n_extensions.dart';
import '../../../app/router/app_router.dart';
import '../../../app/theme/coinpouch_theme.dart';
import '../../../core/widgets/widgets.dart';

/// Supported initial capture modes forwarded to `/receipt/capture`.
enum QuickCaptureMode {
  camera('camera'),
  gallery('gallery'),
  pdf('pdf'),
  manual('manual');

  const QuickCaptureMode(this.queryValue);

  final String queryValue;
}

/// Builds the canonical GoRouter location for `/receipt/capture` with optional
/// [mode] and [preselectedProjectId].
String buildReceiptCaptureRoute({
  QuickCaptureMode? mode,
  String? preselectedProjectId,
}) {
  final params = <String, String>{
    if (mode != null) 'mode': mode.queryValue,
    if (preselectedProjectId != null && preselectedProjectId.isNotEmpty)
      'projectId': preselectedProjectId,
  };
  if (params.isEmpty) {
    return AppRoutePaths.receiptCapture;
  }
  return Uri(
    path: AppRoutePaths.receiptCapture,
    queryParameters: params,
  ).toString();
}

/// Shell FAB convenience handler compatible with [AppRouteBuilders.onQuickAddPressed].
///
/// On branch `1` (Subscriptions), navigates straight to `/subscriptions/new`;
/// on Workspace & Dashboard tabs, opens [showQuickCaptureSheet] with optional
/// [onOpenQuickEntry] callback wired to the Quick-Entry calculator sheet.
void handleShellQuickAdd(
  BuildContext context,
  int branchIndex, {
  VoidCallback? onOpenQuickEntry,
  void Function(String location)? onNavigate,
}) {
  if (branchIndex == 1) {
    if (onNavigate != null) {
      onNavigate(AppRoutePaths.subscriptionNew);
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      // ignore: discarded_futures
      router.push(AppRoutePaths.subscriptionNew);
    }
    return;
  }
  // ignore: discarded_futures
  showQuickCaptureSheet(
    context,
    onOpenQuickEntry: onOpenQuickEntry,
    onNavigate: onNavigate,
  );
}

/// Opens the Material 3 V2 Quick Capture bottom sheet (`docs/UI_V2_UPGRADE_SPEC.md` §2.1)
/// offering Quick Ledger Entry (calculator keypad), Camera Scan, Photo Gallery,
/// PDF Import, Add Subscription, and manual no-receipt claim entry.
Future<void> showQuickCaptureSheet(
  BuildContext context, {
  String? preselectedProjectId,
  bool showQuickEntryAction = true,
  bool showSubscriptionAction = true,
  VoidCallback? onOpenQuickEntry,
  void Function(String location)? onNavigate,
}) {
  final enterDuration = CoinPouchMotion.resolveDuration(
    context,
    CoinPouchMotion.sheetEnter,
  );
  final exitDuration = CoinPouchMotion.resolveDuration(
    context,
    CoinPouchMotion.sheetExit,
  );
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    showDragHandle: false,
    sheetAnimationStyle: AnimationStyle(
      duration: enterDuration,
      reverseDuration: exitDuration,
      curve: CoinPouchMotion.emphasizedDecel,
    ),
    builder: (sheetContext) {
      return QuickCaptureSheet(
        preselectedProjectId: preselectedProjectId,
        showQuickEntryAction: showQuickEntryAction,
        showSubscriptionAction: showSubscriptionAction,
        onSelectQuickEntry: () {
          Navigator.of(sheetContext).pop();
          if (onOpenQuickEntry != null) {
            onOpenQuickEntry();
            return;
          }
          if (onNavigate != null) {
            onNavigate('/ledger');
            return;
          }
          final router = GoRouter.maybeOf(context);
          if (router != null) {
            router.go('/ledger');
          }
        },
        onSelectLocation: (location) {
          Navigator.of(sheetContext).pop();
          if (onNavigate != null) {
            onNavigate(location);
            return;
          }
          final router = GoRouter.maybeOf(context);
          if (router != null) {
            final isShellRoute =
                location == AppRoutePaths.claims ||
                location.startsWith('${AppRoutePaths.claims}?') ||
                location == AppRoutePaths.workspace ||
                location.startsWith('${AppRoutePaths.workspace}?') ||
                location == AppRoutePaths.ledger ||
                location.startsWith('${AppRoutePaths.ledger}?');
            if (isShellRoute) {
              router.go(location);
            } else {
              // ignore: discarded_futures
              router.push(location);
            }
          }
        },
      );
    },
  );
}

/// Content widget for [showQuickCaptureSheet], cleanly testable standalone or
/// inside a modal sheet.
class QuickCaptureSheet extends StatelessWidget {
  const QuickCaptureSheet({
    super.key,
    required this.onSelectLocation,
    this.onSelectQuickEntry,
    this.preselectedProjectId,
    this.showQuickEntryAction = true,
    this.showSubscriptionAction = true,
  });

  final ValueChanged<String> onSelectLocation;
  final VoidCallback? onSelectQuickEntry;
  final String? preselectedProjectId;
  final bool showQuickEntryAction;
  final bool showSubscriptionAction;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return GlassSurface(
      key: const ValueKey('quick_capture_glass_sheet'),
      variant: GlassSurfaceVariant.sheet,
      borderRadius: CoinPouchRadius.sheetTopBorderRadius,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            CoinPouchSpacing.md,
            CoinPouchSpacing.xs,
            CoinPouchSpacing.md,
            CoinPouchSpacing.md + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: CoinPouchBreakpoints.tabletSheetMaxWidth,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: CoinPouchSpacing.xs),
                      decoration: BoxDecoration(
                        color: colorScheme.onSurfaceVariant.withValues(alpha: 0.35),
                        borderRadius: CoinPouchRadius.pillBorderRadius,
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.quickCaptureTitle,
                          style: theme.textTheme.headlineSmall,
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.actionClose,
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: CoinPouchSpacing.xs),
                  if (showQuickEntryAction) ...[
                    _QuickCaptureActionTile(
                      key: const ValueKey('quick_capture_ledger_entry'),
                      categoryKey: 'salary',
                      iconOverride: Icons.bolt_rounded,
                      title: l10n.freeRecordTitle,
                      subtitle: l10n.freeRecordEntrySub,
                      highlighted: true,
                      onTap: () {
                        CoinPouchHaptics.lightTap();
                        if (onSelectQuickEntry != null) {
                          onSelectQuickEntry!();
                        } else {
                          onSelectLocation('/ledger');
                        }
                      },
                    ),
                    const SizedBox(height: CoinPouchSpacing.xs),
                  ],
                  _QuickCaptureActionTile(
                    key: const ValueKey('quick_capture_piggy_bank'),
                    categoryKey: 'health',
                    iconOverride: Icons.savings_rounded,
                    title: l10n.piggyQuickEntryTitle,
                    subtitle: l10n.piggyQuickEntrySub,
                    onTap: () {
                      CoinPouchHaptics.lightTap();
                      onSelectLocation(AppRoutePaths.piggyBank);
                    },
                  ),
                  const SizedBox(height: CoinPouchSpacing.xs),
                  _QuickCaptureActionTile(
                    key: const ValueKey('quick_capture_bill_import'),
                    categoryKey: 'utilities',
                    iconOverride: Icons.upload_file_rounded,
                    title: l10n.billImportQuickCaptureTitle,
                    subtitle: l10n.billImportQuickCaptureSub,
                    onTap: () {
                      CoinPouchHaptics.lightTap();
                      onSelectLocation(AppRoutePaths.billImport);
                    },
                  ),
                  const SizedBox(height: CoinPouchSpacing.xs),
                  _QuickCaptureActionTile(
                    key: const ValueKey('quick_capture_settlement'),
                    categoryKey: 'transfer',
                    iconOverride: Icons.swap_horiz_rounded,
                    title: l10n.quickCaptureSettlementTitle,
                    subtitle: l10n.quickCaptureSettlementSub,
                    onTap: () {
                      CoinPouchHaptics.lightTap();
                      onSelectLocation(AppRoutePaths.claimsPath(action: 'new'));
                    },
                  ),
                  const SizedBox(height: CoinPouchSpacing.xs),
                  _QuickCaptureActionTile(
                    key: const ValueKey('quick_capture_pdf'),
                    categoryKey: 'education',
                    iconOverride: Icons.picture_as_pdf_rounded,
                    title: l10n.quickCapturePdf,
                    subtitle: l10n.quickCapturePdfSub,
                    onTap: () {
                      CoinPouchHaptics.lightTap();
                      onSelectLocation(
                        buildReceiptCaptureRoute(
                          mode: QuickCaptureMode.pdf,
                          preselectedProjectId: preselectedProjectId,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: CoinPouchSpacing.xs),
                  _QuickCaptureActionTile(
                    key: const ValueKey('quick_capture_camera'),
                    categoryKey: 'reimbursement_in',
                    iconOverride: Icons.document_scanner_rounded,
                    title: l10n.quickCaptureCamera,
                    subtitle: l10n.quickCaptureCameraSub,
                    onTap: () {
                      CoinPouchHaptics.lightTap();
                      onSelectLocation(
                        buildReceiptCaptureRoute(
                          mode: QuickCaptureMode.camera,
                          preselectedProjectId: preselectedProjectId,
                        ),
                      );
                    },
                  ),
                  if (showSubscriptionAction) ...[
                    const SizedBox(height: CoinPouchSpacing.xs),
                    _QuickCaptureActionTile(
                      key: const ValueKey('quick_capture_subscription'),
                      categoryKey: 'subscription',
                      iconOverride: Icons.event_repeat_rounded,
                      title: l10n.quickCaptureSub,
                      subtitle: l10n.quickCaptureSubSub,
                      onTap: () {
                        CoinPouchHaptics.lightTap();
                        onSelectLocation(AppRoutePaths.subscriptionNew);
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickCaptureActionTile extends StatelessWidget {
  const _QuickCaptureActionTile({
    super.key,
    required this.categoryKey,
    required this.iconOverride,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.highlighted = false,
  });

  final String categoryKey;
  final IconData iconOverride;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return ElevatedSurfaceCard(
      onTap: onTap,
      borderRadius: CoinPouchRadius.card,
      backgroundColor: highlighted
          ? colorScheme.primaryContainer.withValues(alpha: 0.42)
          : null,
      borderColor: highlighted
          ? colorScheme.primary.withValues(alpha: 0.45)
          : null,
      padding: const EdgeInsets.symmetric(
        horizontal: CoinPouchSpacing.md,
        vertical: CoinPouchSpacing.sm,
      ),
      child: Row(
        children: [
          CategorySquircle.byKey(
            categoryKey: categoryKey,
            iconOverride: iconOverride,
            size: CategorySquircleSize.standard,
          ),
          const SizedBox(width: CoinPouchSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: highlighted ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: CoinPouchSpacing.xs),
          ExcludeSemantics(
            child: Icon(
              Icons.chevron_right_rounded,
              size: CoinPouchIconSize.md,
              color: highlighted ? colorScheme.primary : colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
