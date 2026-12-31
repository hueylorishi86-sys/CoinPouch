import 'package:material_ui/material_ui.dart';

/// Default auto-dismiss duration for plain informational CoinPouch SnackBars.
const Duration kCoinPouchSnackBarDefaultDuration = Duration(seconds: 3);

/// Default auto-dismiss duration for CoinPouch SnackBars that include an
/// interactive [SnackBarAction] (for example, Undo or View Ledger).
const Duration kCoinPouchSnackBarActionDuration = Duration(seconds: 4);

/// Shows a floating, auto-dismissing CoinPouch [SnackBar] using the nearest
/// [ScaffoldMessenger] from [context] (or a pre-captured [messenger]).
///
/// Explicitly sets `persist: false` because `material_ui` 1.14 / Flutter 3.50+
/// defaults [SnackBar.persist] to `action != null`, which would otherwise pin
/// action-bearing toasts (such as `"报销状态已更新"` + `"撤销"`) on screen
/// permanently. Also clears any active or queued SnackBars first so rapid
/// feedback never stacks.
///
/// Provide exactly one of [message] or [content].
ScaffoldFeatureController<SnackBar, SnackBarClosedReason>?
showCoinPouchSnackBar(
  BuildContext context, {
  String? message,
  Widget? content,
  SnackBarAction? action,
  Duration? duration,
  ScaffoldMessengerState? messenger,
}) {
  final resolvedMessenger = messenger ?? ScaffoldMessenger.maybeOf(context);
  return showCoinPouchSnackBarWithMessenger(
    resolvedMessenger,
    message: message,
    content: content,
    action: action,
    duration: duration,
  );
}

/// Shows a floating, auto-dismissing CoinPouch [SnackBar] directly on a
/// pre-captured [ScaffoldMessengerState].
///
/// Useful after `await` gaps or `Navigator.pop()` where reading `BuildContext`
/// is no longer safe.
ScaffoldFeatureController<SnackBar, SnackBarClosedReason>?
showCoinPouchSnackBarWithMessenger(
  ScaffoldMessengerState? messenger, {
  String? message,
  Widget? content,
  SnackBarAction? action,
  Duration? duration,
}) {
  assert(
    (message != null) ^ (content != null),
    'Provide exactly one of message or content to showCoinPouchSnackBar.',
  );

  if (messenger == null || !messenger.mounted) {
    return null;
  }

  final effectiveDuration = duration ??
      (action != null
          ? kCoinPouchSnackBarActionDuration
          : kCoinPouchSnackBarDefaultDuration);

  messenger.clearSnackBars();
  return messenger.showSnackBar(
    SnackBar(
      content: content ?? Text(message!),
      action: action,
      duration: effectiveDuration,
      persist: false,
      behavior: SnackBarBehavior.floating,
      dismissDirection: DismissDirection.horizontal,
    ),
  );
}
