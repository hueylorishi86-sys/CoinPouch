import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/app_localizations.dart';
import '../../../app/l10n/l10n_extensions.dart';
import '../../../app/router/app_router.dart';
import '../../../app/theme/coinpouch_theme.dart';
import 'onboarding_providers.dart';

/// First-launch & replayable 4-step interactive onboarding tutorial for
/// CoinPouch (报账卫士), adhering to `docs/UI_SPECS.md` Material 3 Swiss
/// minimalist finance styling, WCAG AA/AAA Light & Dark contrast, rounded
/// vector iconography (zero emojis), and 2.0x text-scale resilience.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({
    super.key,
    this.isReplay = false,
    this.onFinished,
  });

  /// When `true` (launched from Settings -> View User Guide), finishing or
  /// skipping returns to Settings instead of altering first-launch state.
  final bool isReplay;

  /// Optional completion callback for isolated widget tests.
  final VoidCallback? onFinished;

  static const int slideCount = 4;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  late final PageController _pageController;
  int _currentPage = 0;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPage(int index) {
    final target = index.clamp(0, OnboardingScreen.slideCount - 1);
    if (target == _currentPage) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pageController.jumpToPage(target);
      return;
    }
    unawaited(
      _pageController.animateToPage(
        target,
        duration: CoinPouchMotion.enterStandard,
        curve: CoinPouchMotion.enterCurve,
      ),
    );
  }

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() => _finishing = true);

    try {
      if (!widget.isReplay) {
        await ref.read(onboardingCompletedProvider.notifier).complete();
      }
    } finally {
      if (mounted) {
        setState(() => _finishing = false);
      }
    }

    if (!mounted) return;
    if (widget.onFinished != null) {
      widget.onFinished!();
      return;
    }

    final router = GoRouter.maybeOf(context);
    if (widget.isReplay) {
      if (router != null && router.canPop()) {
        router.pop();
        return;
      }
      final navigator = Navigator.of(context);
      if (navigator.canPop()) {
        navigator.pop();
        return;
      }
      router?.go(AppRoutePaths.settings);
      return;
    }

    if (router != null &&
        router.routerDelegate.currentConfiguration.uri.path ==
            AppRoutePaths.onboarding) {
      router.go(AppRoutePaths.dashboard);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;
    final slides = _buildSlides(l10n, colorScheme, semantic);
    final isLastPage = _currentPage == slides.length - 1;
    final scaledBody = MediaQuery.textScalerOf(context).scale(16);
    final stackFooterButtons = scaledBody >= 24;

    return PopScope(
      canPop: widget.isReplay && _currentPage == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _currentPage > 0) {
          _goToPage(_currentPage - 1);
        }
      },
      child: Scaffold(
        key: const ValueKey('onboarding_screen'),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: CoinPouchBreakpoints.tabletSheetMaxWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top progress pill & Skip button
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      CoinPouchSpacing.md,
                      CoinPouchSpacing.sm,
                      CoinPouchSpacing.sm,
                      CoinPouchSpacing.xs,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: CoinPouchSpacing.sm,
                              vertical: CoinPouchSpacing.xs,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerLow,
                              borderRadius: const BorderRadius.all(
                                Radius.circular(CoinPouchRadius.pill),
                              ),
                              border: Border.all(
                                color: colorScheme.outlineVariant,
                              ),
                            ),
                            child: Text(
                              l10n.onboardingStepProgress(
                                _currentPage + 1,
                                slides.length,
                              ),
                              key: const ValueKey('onboarding_step_label'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelMedium?.tabular.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: CoinPouchSpacing.xs),
                        Visibility(
                          visible: !isLastPage || widget.isReplay,
                          maintainSize: true,
                          maintainAnimation: true,
                          maintainState: true,
                          child: TextButton(
                            key: const ValueKey('onboarding_skip_button'),
                            onPressed: _finishing ? null : _finish,
                            child: Text(l10n.onboardingSkip),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 4-Slide Interactive PageView
                  Expanded(
                    child: PageView.builder(
                      key: const ValueKey('onboarding_page_view'),
                      controller: _pageController,
                      itemCount: slides.length,
                      onPageChanged: (index) {
                        setState(() => _currentPage = index);
                      },
                      itemBuilder: (context, index) {
                        return _OnboardingSlidePage(
                          key: ValueKey('onboarding_slide_$index'),
                          slide: slides[index],
                        );
                      },
                    ),
                  ),

                  // Animated Page Indicator Dots
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: CoinPouchSpacing.sm,
                    ),
                    child: Semantics(
                      label: l10n.onboardingA11yPageIndicator(
                        _currentPage + 1,
                        slides.length,
                      ),
                      child: Row(
                        key: const ValueKey('onboarding_page_dots'),
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List<Widget>.generate(slides.length, (index) {
                          final isActive = index == _currentPage;
                          return AnimatedContainer(
                            duration: CoinPouchMotion.resolveDuration(
                              context,
                              CoinPouchMotion.stateChange,
                            ),
                            curve: CoinPouchMotion.enterCurve,
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: isActive ? 24 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: isActive
                                  ? colorScheme.primary
                                  : colorScheme.outlineVariant,
                              borderRadius: const BorderRadius.all(
                                Radius.circular(CoinPouchRadius.pill),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ),

                  // Bottom Navigation Controls
                  DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(color: colorScheme.outlineVariant),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        CoinPouchSpacing.md,
                        CoinPouchSpacing.sm,
                        CoinPouchSpacing.md,
                        CoinPouchSpacing.md,
                      ),
                      child: _buildFooterActions(
                        l10n: l10n,
                        isLastPage: isLastPage,
                        stackVertically: stackFooterButtons,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFooterActions({
    required AppLocalizations l10n,
    required bool isLastPage,
    required bool stackVertically,
  }) {
    final Widget primaryButton = isLastPage
        ? FilledButton.icon(
            key: const ValueKey('onboarding_complete_button'),
            onPressed: _finishing ? null : _finish,
            icon: const Icon(
              Icons.check_rounded,
              size: CoinPouchIconSize.sm,
            ),
            label: Text(
              widget.isReplay
                  ? l10n.onboardingDoneReplay
                  : l10n.onboardingGetStarted,
            ),
          )
        : FilledButton.icon(
            key: const ValueKey('onboarding_next_button'),
            onPressed: _finishing ? null : () => _goToPage(_currentPage + 1),
            icon: const Icon(
              Icons.arrow_forward_rounded,
              size: CoinPouchIconSize.sm,
            ),
            iconAlignment: IconAlignment.end,
            label: Text(l10n.onboardingNext),
          );

    if (_currentPage == 0) {
      return SizedBox(
        width: double.infinity,
        child: primaryButton,
      );
    }

    final backButton = OutlinedButton.icon(
      key: const ValueKey('onboarding_back_button'),
      onPressed: _finishing ? null : () => _goToPage(_currentPage - 1),
      icon: const Icon(
        Icons.arrow_back_rounded,
        size: CoinPouchIconSize.sm,
      ),
      label: Text(l10n.onboardingBack),
    );

    if (stackVertically) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          primaryButton,
          const SizedBox(height: CoinPouchSpacing.xs),
          backButton,
        ],
      );
    }

    return Row(
      children: [
        backButton,
        const SizedBox(width: CoinPouchSpacing.sm),
        Expanded(child: primaryButton),
      ],
    );
  }
}

List<_OnboardingSlideData> _buildSlides(
  AppLocalizations l10n,
  ColorScheme colorScheme,
  CoinPouchSemanticColors semantic,
) {
  return <_OnboardingSlideData>[
    _OnboardingSlideData(
      badgeLabel: l10n.onboardingSlide1Badge,
      badgeIcon: Icons.lock_outline_rounded,
      badgeBg: colorScheme.primaryContainer,
      badgeFg: colorScheme.onPrimaryContainer,
      heroIcon: Icons.shield_rounded,
      heroBg: colorScheme.primaryContainer,
      heroFg: colorScheme.onPrimaryContainer,
      title: l10n.onboardingSlide1Title,
      body: l10n.onboardingSlide1Body,
      previewChips: <_SlidePreviewChip>[
        _SlidePreviewChip(
          icon: Icons.lock_outline_rounded,
          label: l10n.badgeLocalOffline,
          background: semantic.successContainer,
          foreground: semantic.onSuccessContainer,
          border: semantic.successBorder,
        ),
        _SlidePreviewChip(
          icon: Icons.fingerprint_rounded,
          label: l10n.settingsAppLockLabel,
          background: colorScheme.primaryContainer,
          foreground: colorScheme.onPrimaryContainer,
          border: colorScheme.primary,
        ),
      ],
      bullets: <_SlideBullet>[
        _SlideBullet(
          icon: Icons.enhanced_encryption_rounded,
          text: l10n.onboardingSlide1Bullet1,
        ),
        _SlideBullet(
          icon: Icons.verified_user_rounded,
          text: l10n.onboardingSlide1Bullet2,
        ),
        _SlideBullet(
          icon: Icons.offline_pin_rounded,
          text: l10n.onboardingSlide1Bullet3,
        ),
      ],
    ),
    _OnboardingSlideData(
      badgeLabel: l10n.onboardingSlide2Badge,
      badgeIcon: Icons.document_scanner_rounded,
      badgeBg: semantic.warningContainer,
      badgeFg: semantic.onWarningContainer,
      heroIcon: Icons.document_scanner_rounded,
      heroBg: colorScheme.primaryContainer,
      heroFg: colorScheme.onPrimaryContainer,
      title: l10n.onboardingSlide2Title,
      body: l10n.onboardingSlide2Body,
      previewChips: <_SlidePreviewChip>[
        _SlidePreviewChip(
          icon: Icons.auto_fix_high_rounded,
          label: l10n.badgeOcrReview,
          background: semantic.ocrLowConfidenceFill,
          foreground: semantic.ocrLowConfidenceText,
          border: semantic.ocrLowConfidenceBorder,
          borderWidth: 1.5,
        ),
        _SlidePreviewChip(
          icon: Icons.verified_rounded,
          label: l10n.badgeOcrVerified,
          background: semantic.successContainer,
          foreground: semantic.onSuccessContainer,
          border: semantic.successBorder,
        ),
        _SlidePreviewChip(
          icon: Icons.picture_as_pdf_rounded,
          label: l10n.dashboardQuickImportPdf,
          background: colorScheme.secondaryContainer,
          foreground: colorScheme.onSecondaryContainer,
          border: colorScheme.secondary,
        ),
      ],
      bullets: <_SlideBullet>[
        _SlideBullet(
          icon: Icons.camera_alt_rounded,
          text: l10n.onboardingSlide2Bullet1,
        ),
        _SlideBullet(
          icon: Icons.translate_rounded,
          text: l10n.onboardingSlide2Bullet2,
        ),
        _SlideBullet(
          icon: Icons.auto_fix_high_rounded,
          text: l10n.onboardingSlide2Bullet3,
        ),
      ],
    ),
    _OnboardingSlideData(
      badgeLabel: l10n.onboardingSlide3Badge,
      badgeIcon: Icons.ios_share_rounded,
      badgeBg: colorScheme.tertiaryContainer,
      badgeFg: colorScheme.onTertiaryContainer,
      heroIcon: Icons.receipt_long_rounded,
      heroBg: colorScheme.tertiaryContainer,
      heroFg: colorScheme.onTertiaryContainer,
      title: l10n.onboardingSlide3Title,
      body: l10n.onboardingSlide3Body,
      previewChips: <_SlidePreviewChip>[
        _SlidePreviewChip(
          icon: Icons.edit_note_rounded,
          label: l10n.statusClaimDraft,
          background: semantic.neutralContainer,
          foreground: semantic.onNeutralContainer,
          border: semantic.neutralBorder,
        ),
        _SlidePreviewChip(
          icon: Icons.hourglass_top_rounded,
          label: l10n.statusClaimSubmitted,
          background: semantic.infoContainer,
          foreground: semantic.onInfoContainer,
          border: semantic.infoBorder,
        ),
        _SlidePreviewChip(
          icon: Icons.check_circle_rounded,
          label: l10n.statusClaimReimbursed,
          background: semantic.successContainer,
          foreground: semantic.onSuccessContainer,
          border: semantic.successBorder,
        ),
      ],
      bullets: <_SlideBullet>[
        _SlideBullet(
          icon: Icons.track_changes_rounded,
          text: l10n.onboardingSlide3Bullet1,
        ),
        _SlideBullet(
          icon: Icons.schedule_rounded,
          text: l10n.onboardingSlide3Bullet2,
        ),
        _SlideBullet(
          icon: Icons.ios_share_rounded,
          text: l10n.onboardingSlide3Bullet3,
        ),
      ],
    ),
    _OnboardingSlideData(
      badgeLabel: l10n.onboardingSlide4Badge,
      badgeIcon: Icons.event_repeat_rounded,
      badgeBg: colorScheme.secondaryContainer,
      badgeFg: colorScheme.onSecondaryContainer,
      heroIcon: Icons.event_repeat_rounded,
      heroBg: colorScheme.secondaryContainer,
      heroFg: colorScheme.onSecondaryContainer,
      title: l10n.onboardingSlide4Title,
      body: l10n.onboardingSlide4Body,
      previewChips: <_SlidePreviewChip>[
        _SlidePreviewChip(
          icon: Icons.timer_outlined,
          label: l10n.statusSubTrial,
          background: semantic.infoContainer,
          foreground: semantic.onInfoContainer,
          border: semantic.infoBorder,
        ),
        _SlidePreviewChip(
          icon: Icons.alarm_rounded,
          label: l10n.badgeDueInDays(3),
          background: semantic.warningContainer,
          foreground: semantic.onWarningContainer,
          border: semantic.warningBorder,
        ),
        _SlidePreviewChip(
          icon: Icons.notifications_active_rounded,
          label: l10n.badgeDueToday,
          background: semantic.dangerContainer,
          foreground: semantic.onDangerContainer,
          border: semantic.dangerBorder,
        ),
      ],
      bullets: <_SlideBullet>[
        _SlideBullet(
          icon: Icons.apps_rounded,
          text: l10n.onboardingSlide4Bullet1,
        ),
        _SlideBullet(
          icon: Icons.alarm_on_rounded,
          text: l10n.onboardingSlide4Bullet2,
        ),
        _SlideBullet(
          icon: Icons.notifications_active_rounded,
          text: l10n.onboardingSlide4Bullet3,
        ),
      ],
    ),
  ];
}

class _OnboardingSlidePage extends StatelessWidget {
  const _OnboardingSlidePage({
    super.key,
    required this.slide,
  });

  final _OnboardingSlideData slide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        CoinPouchSpacing.md,
        CoinPouchSpacing.xs,
        CoinPouchSpacing.md,
        CoinPouchSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Swiss-style vector illustration header card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(CoinPouchSpacing.lg),
              child: Column(
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: slide.heroBg,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(CoinPouchRadius.lg),
                      ),
                    ),
                    child: ExcludeSemantics(
                      child: Icon(
                        slide.heroIcon,
                        size: 38,
                        color: slide.heroFg,
                      ),
                    ),
                  ),
                  const SizedBox(height: CoinPouchSpacing.md),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: CoinPouchSpacing.xs,
                    runSpacing: CoinPouchSpacing.xs,
                    children: [
                      for (final chip in slide.previewChips)
                        _PreviewPill(chip: chip),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: CoinPouchSpacing.lg),

          // Category badge pill
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 5,
              ),
              decoration: BoxDecoration(
                color: slide.badgeBg,
                borderRadius: CoinPouchRadius.badgeBorderRadius,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      slide.badgeIcon,
                      size: CoinPouchIconSize.xs,
                      color: slide.badgeFg,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      slide.badgeLabel,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: slide.badgeFg,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: CoinPouchSpacing.sm),

          // Title & concise body
          Text(
            slide.title,
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: CoinPouchSpacing.xs),
          Text(
            slide.body,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: CoinPouchSpacing.md),

          // 3 Feature Highlights Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(CoinPouchSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < slide.bullets.length; i++) ...[
                    if (i > 0) ...[
                      const SizedBox(height: CoinPouchSpacing.sm),
                      const Divider(),
                      const SizedBox(height: CoinPouchSpacing.sm),
                    ],
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerLow,
                            borderRadius: const BorderRadius.all(
                              Radius.circular(CoinPouchRadius.sm),
                            ),
                          ),
                          child: ExcludeSemantics(
                            child: Icon(
                              slide.bullets[i].icon,
                              size: 18,
                              color: colorScheme.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: CoinPouchSpacing.sm),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              slide.bullets[i].text,
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewPill extends StatelessWidget {
  const _PreviewPill({required this.chip});

  final _SlidePreviewChip chip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: chip.background,
        borderRadius: CoinPouchRadius.badgeBorderRadius,
        border: Border.all(
          color: chip.border.withValues(alpha: chip.borderWidth > 1 ? 1.0 : 0.45),
          width: chip.borderWidth,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Icon(
              chip.icon,
              size: 14,
              color: chip.foreground,
            ),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              chip.label,
              style: theme.textTheme.labelMedium?.tabular.copyWith(
                color: chip.foreground,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

@immutable
final class _OnboardingSlideData {
  const _OnboardingSlideData({
    required this.badgeLabel,
    required this.badgeIcon,
    required this.badgeBg,
    required this.badgeFg,
    required this.heroIcon,
    required this.heroBg,
    required this.heroFg,
    required this.title,
    required this.body,
    required this.previewChips,
    required this.bullets,
  });

  final String badgeLabel;
  final IconData badgeIcon;
  final Color badgeBg;
  final Color badgeFg;
  final IconData heroIcon;
  final Color heroBg;
  final Color heroFg;
  final String title;
  final String body;
  final List<_SlidePreviewChip> previewChips;
  final List<_SlideBullet> bullets;
}

@immutable
final class _SlidePreviewChip {
  const _SlidePreviewChip({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
    required this.border,
    this.borderWidth = 1.0,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;
  final Color border;
  final double borderWidth;
}

@immutable
final class _SlideBullet {
  const _SlideBullet({
    required this.icon,
    required this.text,
  });

  final IconData icon;
  final String text;
}
