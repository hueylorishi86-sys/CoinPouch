import 'package:material_ui/material_ui.dart';

import '../../app/l10n/app_localizations.dart';
import '../../app/theme/app_tokens.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/coinpouch_semantic_colors.dart';
import '../domain/enums.dart';

/// Semantic color tiers mapped to [CoinPouchSemanticColors] (`docs/UI_SPECS.md` §6.1).
enum StatusBadgeTone {
  neutral,
  info,
  warning,
  danger,
  success,
}

/// Accessible status pill that ALWAYS pairs semantic color + Material Rounded
/// vector icon + localized text label (`docs/UI_SPECS.md` §6 — never color-only).
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.icon,
    required this.tone,
    this.leading,
    this.compact = false,
    this.borderRadius,
  });

  /// Claim project lifecycle badge (`draft` / `pending` / `submitted` / `reimbursed`).
  factory StatusBadge.projectStatus(
    ProjectStatus status,
    AppLocalizations l10n, {
    Key? key,
    bool compact = false,
  }) {
    return switch (status) {
      ProjectStatus.draft => StatusBadge(
        key: key,
        label: l10n.statusClaimDraft,
        icon: Icons.edit_note_rounded,
        tone: StatusBadgeTone.neutral,
        compact: compact,
      ),
      ProjectStatus.pending => StatusBadge(
        key: key,
        label: l10n.statusClaimPending,
        icon: Icons.schedule_send_rounded,
        tone: StatusBadgeTone.warning,
        compact: compact,
      ),
      ProjectStatus.submitted => StatusBadge(
        key: key,
        label: l10n.statusClaimSubmitted,
        icon: Icons.hourglass_top_rounded,
        tone: StatusBadgeTone.info,
        compact: compact,
      ),
      ProjectStatus.reimbursed => StatusBadge(
        key: key,
        label: l10n.statusClaimReimbursed,
        icon: Icons.check_circle_rounded,
        tone: StatusBadgeTone.success,
        compact: compact,
      ),
    };
  }

  /// Subscription lifecycle badge (`active` / `pendingCancel` / `cancelled`).
  factory StatusBadge.subscriptionStatus(
    SubscriptionStatus status,
    AppLocalizations l10n, {
    Key? key,
    bool compact = false,
  }) {
    return switch (status) {
      SubscriptionStatus.active => StatusBadge(
        key: key,
        label: l10n.statusSubActive,
        icon: Icons.autorenew_rounded,
        tone: StatusBadgeTone.success,
        compact: compact,
      ),
      SubscriptionStatus.pendingCancel => StatusBadge(
        key: key,
        label: l10n.statusSubPendingCancel,
        icon: Icons.pause_circle_outline_rounded,
        tone: StatusBadgeTone.warning,
        compact: compact,
      ),
      SubscriptionStatus.cancelled => StatusBadge(
        key: key,
        label: l10n.statusSubCancelled,
        icon: Icons.cancel_outlined,
        tone: StatusBadgeTone.neutral,
        compact: compact,
      ),
    };
  }

  /// Free-trial status badge (danger when ending within `<= 1` day, info otherwise).
  factory StatusBadge.trial(
    AppLocalizations l10n, {
    Key? key,
    bool urgent = false,
    bool compact = false,
  }) {
    return StatusBadge(
      key: key,
      label: l10n.statusSubTrial,
      icon: urgent ? Icons.notifications_active_rounded : Icons.timer_outlined,
      tone: urgent ? StatusBadgeTone.danger : StatusBadgeTone.info,
      compact: compact,
    );
  }

  /// Subscription countdown badge (`Overdue` / `Due Today` / `In {days}d`).
  factory StatusBadge.subscriptionCountdown(
    int daysUntil,
    AppLocalizations l10n, {
    Key? key,
    bool compact = false,
  }) {
    if (daysUntil < 0) {
      return StatusBadge(
        key: key,
        label: l10n.badgeOverdue,
        icon: Icons.warning_amber_rounded,
        tone: StatusBadgeTone.danger,
        compact: compact,
      );
    }
    if (daysUntil == 0) {
      return StatusBadge(
        key: key,
        label: l10n.badgeDueToday,
        icon: Icons.notifications_active_rounded,
        tone: StatusBadgeTone.danger,
        compact: compact,
      );
    }
    if (daysUntil <= 1) {
      return StatusBadge(
        key: key,
        label: l10n.badgeDueInDays(daysUntil),
        icon: Icons.notifications_active_rounded,
        tone: StatusBadgeTone.danger,
        compact: compact,
      );
    }
    if (daysUntil <= 7) {
      return StatusBadge(
        key: key,
        label: l10n.badgeDueInDays(daysUntil),
        icon: Icons.alarm_rounded,
        tone: StatusBadgeTone.warning,
        compact: compact,
      );
    }
    return StatusBadge(
      key: key,
      label: l10n.badgeDueInDays(daysUntil),
      icon: Icons.schedule_rounded,
      tone: StatusBadgeTone.neutral,
      compact: compact,
    );
  }

  /// Claim deadline / overdue badge.
  factory StatusBadge.claimDeadline(
    int daysUntilDeadline,
    AppLocalizations l10n, {
    Key? key,
    bool compact = false,
  }) {
    if (daysUntilDeadline < 0) {
      return StatusBadge(
        key: key,
        label: l10n.badgeOverdue,
        icon: Icons.warning_amber_rounded,
        tone: StatusBadgeTone.danger,
        compact: compact,
      );
    }
    return StatusBadge(
      key: key,
      label: l10n.badgeDeadlineDays(daysUntilDeadline),
      icon: Icons.schedule_rounded,
      tone: daysUntilDeadline <= 1 ? StatusBadgeTone.danger : StatusBadgeTone.warning,
      compact: compact,
    );
  }

  /// Submitted claim unpaid follow-up warning badge.
  factory StatusBadge.payoutDelayed(
    int daysSinceSubmitted,
    AppLocalizations l10n, {
    Key? key,
    bool compact = false,
  }) {
    return StatusBadge(
      key: key,
      label: l10n.badgePayoutDelayed(daysSinceSubmitted),
      icon: Icons.account_balance_wallet_outlined,
      tone: StatusBadgeTone.danger,
      compact: compact,
    );
  }

  /// Local-only offline encrypted indicator badge.
  factory StatusBadge.localOffline(
    AppLocalizations l10n, {
    Key? key,
  }) {
    return StatusBadge(
      key: key,
      label: l10n.badgeLocalOffline,
      icon: Icons.lock_outline_rounded,
      tone: StatusBadgeTone.success,
      compact: true,
    );
  }

  final String label;
  final IconData icon;
  final StatusBadgeTone tone;
  final Widget? leading;
  final bool compact;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = theme.semanticColors;
    final highContrast = MediaQuery.highContrastOf(context);

    final (Color bg, Color fg, Color border) = switch (tone) {
      StatusBadgeTone.neutral => (
        semantic.neutralContainer,
        semantic.onNeutralContainer,
        semantic.neutralBorder,
      ),
      StatusBadgeTone.info => (
        semantic.infoContainer,
        semantic.onInfoContainer,
        semantic.infoBorder,
      ),
      StatusBadgeTone.warning => (
        semantic.warningContainer,
        semantic.onWarningContainer,
        semantic.warningBorder,
      ),
      StatusBadgeTone.danger => (
        semantic.dangerContainer,
        semantic.onDangerContainer,
        semantic.dangerBorder,
      ),
      StatusBadgeTone.success => (
        semantic.successContainer,
        semantic.onSuccessContainer,
        semantic.successBorder,
      ),
    };

    final textStyle = (compact ? theme.textTheme.labelSmall : theme.textTheme.labelMedium)
        ?.tabular
        .copyWith(color: fg);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: borderRadius ?? CoinPouchRadius.pillBorderRadius,
        border: Border.all(
          color: highContrast ? border : border.withValues(alpha: 0.24),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: leading != null
                ? IconTheme(
                    data: IconThemeData(
                      color: fg,
                      size: compact ? 13 : 14,
                    ),
                    child: leading!,
                  )
                : Icon(
                    icon,
                    size: compact ? 13 : 14,
                    color: fg,
                  ),
          ),
          const SizedBox(width: CoinPouchSpacing.xxs),
          Flexible(
            child: Text(
              label,
              style: textStyle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
