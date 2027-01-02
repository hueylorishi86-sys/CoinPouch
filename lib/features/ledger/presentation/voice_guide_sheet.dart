import 'dart:async' show StreamSubscription, unawaited;

import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/l10n_extensions.dart';
import '../../../app/platform/platform_capabilities.dart';
import '../../../app/platform/speech_input_channel.dart';
import '../../../app/theme/coinpouch_theme.dart';
import '../../../core/domain/enums.dart';
import '../../../core/widgets/widgets.dart';
import '../domain/quick_note_parser.dart';
import 'ledger_ui_helpers.dart';

/// Outcome returned when [showVoiceListeningDialog] closes.
enum VoiceDialogOutcome { completed, cancelled, permissionDenied, unavailable }

/// Structured result produced by [showVoiceListeningDialog].
final class VoiceDialogResult {
  const VoiceDialogResult({
    required this.outcome,
    this.text,
    this.errorDetail,
  });

  final VoiceDialogOutcome outcome;
  final String? text;
  final String? errorDetail;
}

/// Displays a frosted Liquid Glass streaming voice-listening modal dialog.
///
/// Subscribes to [SpeechInputChannel.watchEvents] before invoking
/// [SpeechInputChannel.startSession], displays live partial/final transcript
/// with real-time [QuickNoteParser] auto-classification preview, and provides
/// explicit **Re-record** (`重录`) and **Done** (`完成`) actions plus a
/// top-right close (`×`) button.
///
/// The pulsing microphone halo automatically disables under Flutter widget
/// tests ([DynamicGlassBackdrop.isTestBinding]) and reduced-motion settings
/// (`MediaQuery.disableAnimationsOf(context)`) so `pumpAndSettle()` never hangs.
Future<VoiceDialogResult> showVoiceListeningDialog(
  BuildContext context, {
  required SpeechInputChannel channel,
  required String displayCurrency,
  QuickNoteParser parser = const QuickNoteParser(),
  String locale = 'zh-CN',
}) async {
  final result = await showDialog<VoiceDialogResult>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    barrierColor: Colors.black.withValues(alpha: 0.42),
    builder: (dialogContext) => _VoiceListeningDialog(
      channel: channel,
      displayCurrency: displayCurrency,
      parser: parser,
      locale: locale,
    ),
  );
  return result ??
      const VoiceDialogResult(outcome: VoiceDialogOutcome.cancelled);
}

/// Displays a frosted Liquid Glass modal bottom sheet explaining how to enable
/// microphone permissions, OEM speech recognition services, or keyboard voice
/// dictation fallback.
Future<void> showVoiceGuideSheet(
  BuildContext context, {
  required SpeechAvailability availability,
  required VoidCallback onOpenSettings,
  VoidCallback? onUseKeyboardVoice,
  Future<SpeechAvailability> Function()? onRefreshAvailability,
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
    constraints: const BoxConstraints(
      maxWidth: CoinPouchBreakpoints.tabletSheetMaxWidth,
    ),
    builder: (sheetContext) => _VoiceGuideSheetBody(
      availability: availability,
      onOpenSettings: onOpenSettings,
      onUseKeyboardVoice: onUseKeyboardVoice,
      onRefreshAvailability: onRefreshAvailability,
    ),
  );
}

class _VoiceListeningDialog extends StatefulWidget {
  const _VoiceListeningDialog({
    required this.channel,
    required this.displayCurrency,
    required this.parser,
    required this.locale,
  });

  final SpeechInputChannel channel;
  final String displayCurrency;
  final QuickNoteParser parser;
  final String locale;

  @override
  State<_VoiceListeningDialog> createState() => _VoiceListeningDialogState();
}

class _VoiceListeningDialogState extends State<_VoiceListeningDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  StreamSubscription<SpeechSessionEvent>? _eventSubscription;
  bool _initializing = false;
  String _transcript = '';
  double _liveLevel = 0.0;
  bool _finishing = false;
  bool _closed = false;
  int _sessionEpoch = 0;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _eventSubscription = widget.channel.watchEvents().listen(
      _handleSessionEvent,
      onError: (Object error, StackTrace _) {
        _closeWith(
          VoiceDialogResult(
            outcome: VoiceDialogOutcome.unavailable,
            errorDetail: error.toString(),
          ),
        );
      },
    );
    Future<void>.microtask(_startSession);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shouldAnimate =
        !DynamicGlassBackdrop.isTestBinding &&
        !MediaQuery.disableAnimationsOf(context);
    if (shouldAnimate) {
      if (!_pulseController.isAnimating) {
        _pulseController.repeat(reverse: true);
      }
    } else if (_pulseController.isAnimating) {
      _pulseController.stop();
    }
  }

  @override
  void dispose() {
    unawaited(_eventSubscription?.cancel());
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _startSession() async {
    if (!mounted || _closed) {
      return;
    }
    try {
      final status = await widget.channel.startSession(locale: widget.locale);
      if (!mounted || _closed) {
        return;
      }
      switch (status) {
        case SpeechInputStatus.ok:
          return;
        case SpeechInputStatus.cancelled:
          _closeWith(
            const VoiceDialogResult(outcome: VoiceDialogOutcome.cancelled),
          );
        case SpeechInputStatus.permissionDenied:
          _closeWith(
            const VoiceDialogResult(
              outcome: VoiceDialogOutcome.permissionDenied,
            ),
          );
        case SpeechInputStatus.unavailable:
        case SpeechInputStatus.oemRestricted:
          _closeWith(
            const VoiceDialogResult(outcome: VoiceDialogOutcome.unavailable),
          );
      }
    } catch (error) {
      if (!mounted || _closed) {
        return;
      }
      _closeWith(
        VoiceDialogResult(
          outcome: VoiceDialogOutcome.unavailable,
          errorDetail: error.toString(),
        ),
      );
    }
  }

  void _handleSessionEvent(SpeechSessionEvent event) {
    if (!mounted || _closed) {
      return;
    }
    switch (event.type) {
      case SpeechSessionEventType.initializing:
        setState(() {
          _initializing = true;
        });
      case SpeechSessionEventType.listening:
        setState(() {
          _initializing = false;
          _liveLevel = event.level.clamp(0.0, 1.0);
        });
      case SpeechSessionEventType.partial:
      case SpeechSessionEventType.finalResult:
        final cleaned = event.text.trim();
        setState(() {
          _liveLevel = event.level.clamp(0.0, 1.0);
          if (cleaned.isNotEmpty) {
            _transcript = cleaned;
            _initializing = false;
          }
        });
      case SpeechSessionEventType.error:
        final outcome =
            event.errorCode ==
                MethodChannelSpeechInputChannel.permissionDeniedErrorCode
            ? VoiceDialogOutcome.permissionDenied
            : VoiceDialogOutcome.unavailable;
        _closeWith(
          VoiceDialogResult(
            outcome: outcome,
            errorDetail: event.errorDetail,
          ),
        );
    }
  }

  void _closeWith(VoiceDialogResult result) {
    if (_closed) {
      return;
    }
    _closed = true;
    unawaited(_eventSubscription?.cancel());
    _eventSubscription = null;
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) {
      Navigator.of(context).pop(result);
    }
  }

  void _handleUserCancel() {
    if (_closed) {
      return;
    }
    unawaited(CoinPouchHaptics.lightTap());
    unawaited(widget.channel.cancelListen());
    _closeWith(
      const VoiceDialogResult(outcome: VoiceDialogOutcome.cancelled),
    );
  }

  void _handleRerecord() {
    if (_closed) {
      return;
    }
    _sessionEpoch++;
    unawaited(CoinPouchHaptics.lightTap());
    setState(() {
      _transcript = '';
      _liveLevel = 0.0;
      _finishing = false;
    });
    unawaited(widget.channel.restartSession());
  }

  Future<void> _handleDone() async {
    if (_closed || _finishing) {
      return;
    }
    final epoch = _sessionEpoch;
    unawaited(CoinPouchHaptics.lightTap());
    setState(() {
      _finishing = true;
    });
    String? finishedText;
    try {
      finishedText = await widget.channel.finishSession();
    } catch (_) {
      finishedText = null;
    }
    if (!mounted || _closed || epoch != _sessionEpoch) {
      return;
    }
    final trimmedFinished = finishedText?.trim() ?? '';
    final finalText = trimmedFinished.isNotEmpty
        ? trimmedFinished
        : _transcript.trim();
    _closeWith(
      VoiceDialogResult(
        outcome: VoiceDialogOutcome.completed,
        text: finalText.isEmpty ? null : finalText,
      ),
    );
  }

  String _buildAutoPreviewSummary(
    BuildContext context,
    QuickNoteParseResult parsed,
  ) {
    final l10n = context.l10n;
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
    final catLabel = ledgerCategoryLabel(l10n, parsed.category);
    final subLabel = parsed.subCategory.trim().isNotEmpty
        ? ledgerSubCategoryDisplay(context, parsed.subCategory)
        : '';
    final noteLabel = subLabel.isEmpty && parsed.notes.trim().isNotEmpty
        ? l10n.freeRecordNoteFallback(parsed.notes.trim())
        : '';
    final formattedAmount = parsed.type == LedgerTransactionType.income
        ? '+${parsed.amount.format(locale: locale)}'
        : parsed.amount.format(locale: locale);

    final parts = <String>[
      catLabel,
      if (subLabel.isNotEmpty) subLabel,
      if (noteLabel.isNotEmpty) noteLabel,
      formattedAmount,
    ];
    return l10n.freeRecordAutoClassifyPreview(parts.join(' · '));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final shouldAnimate =
        !DynamicGlassBackdrop.isTestBinding &&
        !MediaQuery.disableAnimationsOf(context);

    final parsedPreview = _transcript.isEmpty
        ? null
        : widget.parser.parse(
            _transcript,
            defaultCurrency: widget.displayCurrency,
          );

    Widget buildMicCore(double pulseValue) {
      final energy = shouldAnimate
          ? ((pulseValue * 0.45) + (_liveLevel * 0.75)).clamp(0.0, 1.0)
          : pulseValue;
      final outerScale = 1.0 + (energy * 0.22);
      final middleScale = 1.0 + (energy * 0.12);
      final outerAlpha = (0.18 - (energy * 0.06)).clamp(0.06, 0.22);
      final middleAlpha = (0.28 - (energy * 0.06)).clamp(0.12, 0.30);

      return SizedBox(
        width: 96,
        height: 96,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            Transform.scale(
              scale: outerScale,
              child: Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colorScheme.primary.withValues(alpha: outerAlpha),
                ),
              ),
            ),
            Transform.scale(
              scale: middleScale,
              child: Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colorScheme.primary.withValues(alpha: middleAlpha),
                ),
              ),
            ),
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    colorScheme.primary,
                    Color.lerp(colorScheme.primary, colorScheme.tertiary, 0.45)!,
                  ],
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: colorScheme.primary.withValues(alpha: 0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: const Center(
                child: ExcludeSemantics(
                  child: Icon(
                    Icons.mic_rounded,
                    size: 28,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleUserCancel();
        }
      },
      child: Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(
          horizontal: CoinPouchSpacing.lg,
          vertical: CoinPouchSpacing.lg,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: GlassSurface(
            key: const Key('voice_listening_dialog'),
            variant: GlassSurfaceVariant.sheet,
            borderRadius: CoinPouchRadius.heroBorderRadius,
            padding: const EdgeInsets.fromLTRB(
              CoinPouchSpacing.lg,
              CoinPouchSpacing.md,
              CoinPouchSpacing.lg,
              CoinPouchSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SizedBox(
                  height: 96,
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      shouldAnimate
                          ? AnimatedBuilder(
                              animation: _pulseController,
                              builder: (_, _) =>
                                  buildMicCore(_pulseController.value),
                            )
                          : buildMicCore(0.35),
                      PositionedDirectional(
                        top: 0,
                        end: 0,
                        child: IconButton(
                          key: const Key('voice_listening_cancel_button'),
                          tooltip: l10n.voiceListeningCancel,
                          onPressed: _handleUserCancel,
                          visualDensity: VisualDensity.compact,
                          style: IconButton.styleFrom(
                            backgroundColor: colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.55),
                            foregroundColor: colorScheme.onSurfaceVariant,
                          ),
                          icon: const Icon(Icons.close_rounded, size: 18),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: CoinPouchSpacing.sm),
                Text(
                  _initializing
                      ? l10n.voiceListeningLoadingModel
                      : l10n.voiceListeningSheetTitle,
                  style: textTheme.titleLarge?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: CoinPouchSpacing.sm),
                if (_transcript.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: CoinPouchSpacing.xs,
                    ),
                    child: Text(
                      l10n.voiceListeningSheetHint,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  )
                else
                  Container(
                    key: const Key('voice_listening_transcript_text'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: CoinPouchSpacing.md,
                      vertical: CoinPouchSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest.withValues(
                        alpha: 0.62,
                      ),
                      borderRadius: CoinPouchRadius.cardBorderRadius,
                      border: Border.all(
                        color: colorScheme.outlineVariant.withValues(
                          alpha: 0.45,
                        ),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text(
                          l10n.voiceListeningLiveCaption,
                          style: textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: CoinPouchSpacing.xxs),
                        Text(
                          _transcript,
                          style: textTheme.titleMedium?.copyWith(
                            color: colorScheme.onSurface,
                            fontWeight: FontWeight.w700,
                            height: 1.35,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        if (parsedPreview != null) ...<Widget>[
                          const SizedBox(height: CoinPouchSpacing.xs),
                          Center(
                            child: Container(
                              key: const Key('voice_listening_auto_preview'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: CoinPouchSpacing.sm,
                                vertical: CoinPouchSpacing.xxs,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.primaryContainer.withValues(
                                  alpha: 0.85,
                                ),
                                borderRadius: CoinPouchRadius.pillBorderRadius,
                              ),
                              child: Text(
                                _buildAutoPreviewSummary(
                                  context,
                                  parsedPreview,
                                ),
                                style: textTheme.labelSmall?.tabular.copyWith(
                                  color: colorScheme.onPrimaryContainer,
                                  fontWeight: FontWeight.w600,
                                ),
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                const SizedBox(height: CoinPouchSpacing.lg),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('voice_listening_rerecord_button'),
                        onPressed: _handleRerecord,
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: Text(
                          l10n.voiceListeningRerecord,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(
                            0,
                            CoinPouchSpacing.minTouchTarget,
                          ),
                          shape: const RoundedRectangleBorder(
                            borderRadius: CoinPouchRadius.cardBorderRadius,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: CoinPouchSpacing.sm),
                    Expanded(
                      child: FilledButton.icon(
                        key: const Key('voice_listening_done_button'),
                        onPressed: _finishing ? null : _handleDone,
                        icon: _finishing
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.check_rounded, size: 18),
                        label: Text(
                          l10n.voiceListeningDone,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(
                            0,
                            CoinPouchSpacing.minTouchTarget,
                          ),
                          shape: const RoundedRectangleBorder(
                            borderRadius: CoinPouchRadius.cardBorderRadius,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VoiceGuideSheetBody extends StatefulWidget {
  const _VoiceGuideSheetBody({
    required this.availability,
    required this.onOpenSettings,
    this.onUseKeyboardVoice,
    this.onRefreshAvailability,
  });

  final SpeechAvailability availability;
  final VoidCallback onOpenSettings;
  final VoidCallback? onUseKeyboardVoice;
  final Future<SpeechAvailability> Function()? onRefreshAvailability;

  @override
  State<_VoiceGuideSheetBody> createState() => _VoiceGuideSheetBodyState();
}

class _VoiceGuideSheetBodyState extends State<_VoiceGuideSheetBody>
    with WidgetsBindingObserver {
  late SpeechAvailability _availability;

  @override
  void initState() {
    super.initState();
    _availability = widget.availability;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(covariant _VoiceGuideSheetBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.availability != oldWidget.availability) {
      _availability = widget.availability;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        widget.onRefreshAvailability != null) {
      unawaited(_refreshAvailability());
    }
  }

  Future<void> _refreshAvailability() async {
    final refresher = widget.onRefreshAvailability;
    if (refresher == null) {
      return;
    }
    try {
      final refreshed = await refresher();
      if (mounted) {
        setState(() => _availability = refreshed);
      }
    } catch (_) {
      // Ignore transient refresh failures on resume.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final capabilities = PlatformCapabilities.current;
    final isIosVoiceFallback =
        capabilities.isIOS && !capabilities.supportsOfflineSherpaVoice;

    final StatusBadge statusBadge;
    if (isIosVoiceFallback) {
      statusBadge = StatusBadge(
        label: l10n.voiceGuideStatusKeyboardFallback,
        icon: Icons.keyboard_voice_rounded,
        tone: StatusBadgeTone.info,
      );
    } else if (_availability.isReady) {
      statusBadge = StatusBadge(
        label: l10n.voiceGuideStatusReady,
        icon: Icons.check_circle_rounded,
        tone: StatusBadgeTone.success,
      );
    } else if (_availability.available && !_availability.hasPermission) {
      statusBadge = StatusBadge(
        label: l10n.voiceGuideStatusNeedPermission,
        icon: Icons.mic_off_rounded,
        tone: StatusBadgeTone.warning,
      );
    } else {
      statusBadge = StatusBadge(
        label: l10n.voiceGuideStatusKeyboardFallback,
        icon: Icons.keyboard_voice_rounded,
        tone: StatusBadgeTone.info,
      );
    }

    return GlassSurface(
      key: const Key('voice_guide_sheet'),
      variant: GlassSurfaceVariant.sheet,
      borderRadius: CoinPouchRadius.sheetTopBorderRadius,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            CoinPouchSpacing.lg,
            CoinPouchSpacing.xs,
            CoinPouchSpacing.lg,
            CoinPouchSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: CoinPouchSpacing.sm),
                  decoration: BoxDecoration(
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.35),
                    borderRadius: CoinPouchRadius.pillBorderRadius,
                  ),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const CategorySquircle.byKey(
                    categoryKey: 'telecom',
                    iconOverride: Icons.mic_rounded,
                    size: CategorySquircleSize.standard,
                  ),
                  const SizedBox(width: CoinPouchSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          l10n.voiceGuideTitle,
                          style: textTheme.titleLarge?.copyWith(
                            color: colorScheme.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _availability.isOfflineEngine
                              ? l10n.voiceGuideSubtitleOffline
                              : l10n.voiceGuideSubtitle,
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.actionClose,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: CoinPouchSpacing.sm),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: statusBadge,
              ),
              const SizedBox(height: CoinPouchSpacing.md),
              if (isIosVoiceFallback) ...<Widget>[
                ElevatedSurfaceCard(
                  key: const ValueKey('voice_guide_ios_fallback_notice'),
                  borderRadius: CoinPouchRadius.md,
                  padding: const EdgeInsets.all(CoinPouchSpacing.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(
                        Icons.info_outline_rounded,
                        color: colorScheme.primary,
                        size: 22,
                      ),
                      const SizedBox(width: CoinPouchSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              l10n.iosVoiceFallbackTitle,
                              style: textTheme.titleSmall?.copyWith(
                                color: colorScheme.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: CoinPouchSpacing.xxs),
                            Text(
                              l10n.iosVoiceFallbackBody,
                              style: textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: CoinPouchSpacing.lg),
                if (widget.onUseKeyboardVoice != null) ...<Widget>[
                  FilledButton.icon(
                    key: const Key('voice_guide_keyboard_fallback'),
                    onPressed: () {
                      unawaited(CoinPouchHaptics.lightTap());
                      Navigator.of(context).pop();
                      widget.onUseKeyboardVoice!();
                    },
                    icon: const Icon(Icons.keyboard_voice_rounded, size: 18),
                    label: Text(l10n.voiceGuideUseKeyboardAction),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(
                        double.infinity,
                        CoinPouchSpacing.minTouchTarget,
                      ),
                      shape: const RoundedRectangleBorder(
                        borderRadius: CoinPouchRadius.cardBorderRadius,
                      ),
                    ),
                  ),
                  const SizedBox(height: CoinPouchSpacing.xs),
                ],
                OutlinedButton.icon(
                  key: const Key('voice_guide_open_settings'),
                  onPressed: () {
                    unawaited(CoinPouchHaptics.lightTap());
                    widget.onOpenSettings();
                  },
                  icon: const Icon(Icons.settings_rounded, size: 18),
                  label: Text(l10n.voiceGuideOpenSettingsAction),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(
                      double.infinity,
                      CoinPouchSpacing.minTouchTarget,
                    ),
                    shape: const RoundedRectangleBorder(
                      borderRadius: CoinPouchRadius.cardBorderRadius,
                    ),
                  ),
                ),
              ] else ...<Widget>[
                _VoiceGuideStepCard(
                  stepNumber: 1,
                  title: l10n.voiceGuideStep1Title,
                  body: l10n.voiceGuideStep1Body,
                ),
                const SizedBox(height: CoinPouchSpacing.sm),
                _VoiceGuideStepCard(
                  stepNumber: 2,
                  title: l10n.voiceGuideStep2Title,
                  body: l10n.voiceGuideStep2Body,
                ),
                const SizedBox(height: CoinPouchSpacing.sm),
                _VoiceGuideStepCard(
                  stepNumber: 3,
                  title: l10n.voiceGuideStep3Title,
                  body: l10n.voiceGuideStep3Body,
                ),
                const SizedBox(height: CoinPouchSpacing.lg),
                FilledButton.icon(
                  key: const Key('voice_guide_open_settings'),
                  onPressed: () {
                    unawaited(CoinPouchHaptics.lightTap());
                    widget.onOpenSettings();
                  },
                  icon: const Icon(Icons.settings_rounded, size: 18),
                  label: Text(l10n.voiceGuideOpenSettingsAction),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(
                      double.infinity,
                      CoinPouchSpacing.minTouchTarget,
                    ),
                    shape: const RoundedRectangleBorder(
                      borderRadius: CoinPouchRadius.cardBorderRadius,
                    ),
                  ),
                ),
                if (widget.onUseKeyboardVoice != null) ...<Widget>[
                  const SizedBox(height: CoinPouchSpacing.xs),
                  OutlinedButton.icon(
                    key: const Key('voice_guide_keyboard_fallback'),
                    onPressed: () {
                      unawaited(CoinPouchHaptics.lightTap());
                      Navigator.of(context).pop();
                      widget.onUseKeyboardVoice!();
                    },
                    icon: const Icon(Icons.keyboard_voice_rounded, size: 18),
                    label: Text(l10n.voiceGuideUseKeyboardAction),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(
                        double.infinity,
                        CoinPouchSpacing.minTouchTarget,
                      ),
                      shape: const RoundedRectangleBorder(
                        borderRadius: CoinPouchRadius.cardBorderRadius,
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _VoiceGuideStepCard extends StatelessWidget {
  const _VoiceGuideStepCard({
    required this.stepNumber,
    required this.title,
    required this.body,
  });

  final int stepNumber;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return ElevatedSurfaceCard(
      borderRadius: CoinPouchRadius.md,
      padding: const EdgeInsets.all(CoinPouchSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$stepNumber',
              style: textTheme.labelMedium?.tabular.copyWith(
                color: colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: CoinPouchSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: textTheme.titleSmall?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
