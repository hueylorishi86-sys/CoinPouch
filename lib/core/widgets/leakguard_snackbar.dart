import 'package:material_ui/material_ui.dart';

/// Default auto-dismiss duration for plain informational LeakGuard SnackBars.
const Duration kLeakGuardSnackBarDefaultDuration = Duration(seconds: 3);

/// Default auto-dismiss duration for LeakGuard SnackBars that include an
/// interactive [SnackBarAction] (for example, Undo or View Ledger).
const Duration kLeakGuardSnackBarActionDuration = Duration(seconds: 4);

/// Shows a floating, auto-dismissing LeakGuard [SnackBar] using the nearest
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
showLeakGuardSnackBar(
  BuildContext context, {
  String? message,
  Widget? content,
  SnackBarAction? action,
  Duration? duration,
  ScaffoldMessengerState? messenger,
}) {
  final resolvedMessenger = messenger ?? ScaffoldMessenger.maybeOf(context);
  return showLeakGuardSnackBarWithMessenger(
    resolvedMessenger,
    message: message,
    content: content,
    action: action,
    duration: duration,
  );
}

/// Shows a floating, auto-dismissing LeakGuard [SnackBar] directly on a
/// pre-captured [ScaffoldMessengerState].
///
/// Useful after `await` gaps or `Navigator.pop()` where reading `BuildContext`
/// is no longer safe.
ScaffoldFeatureController<SnackBar, SnackBarClosedReason>?
showLeakGuardSnackBarWithMessenger(
  ScaffoldMessengerState? messenger, {
  String? message,
  Widget? content,
  SnackBarAction? action,
  Duration? duration,
}) {
  assert(
    (message != null) ^ (content != null),
    'Provide exactly one of message or content to showLeakGuardSnackBar.',
  );

  if (messenger == null || !messenger.mounted) {
    return null;
  }

  final effectiveDuration = duration ??
      (action != null
          ? kLeakGuardSnackBarActionDuration
          : kLeakGuardSnackBarDefaultDuration);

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
