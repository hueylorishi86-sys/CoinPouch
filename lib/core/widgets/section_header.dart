import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_tokens.dart';

/// Consistent section heading row with optional badge and trailing action.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.badge,
    this.trailing,
    this.semanticsLabel,
    this.padding = EdgeInsets.zero,
  });

  final String title;
  final Widget? badge;
  final Widget? trailing;

  /// Optional full contextual announcement for screen readers (avoiding bare
  /// number live announcements per `docs/UI_SPECS.md` §5.4).
  final String? semanticsLabel;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    Widget header = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Wrap(
            spacing: CoinPouchSpacing.xs,
            runSpacing: CoinPouchSpacing.xxs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                title,
                style: textTheme.titleMedium,
              ),
              ?badge,
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: CoinPouchSpacing.xs),
          trailing!,
        ],
      ],
    );

    if (semanticsLabel != null) {
      header = Semantics(
        header: true,
        label: semanticsLabel,
        child: ExcludeSemantics(child: header),
      );
    } else {
      header = Semantics(
        header: true,
        child: header,
      );
    }

    return Padding(
      padding: padding,
      child: header,
    );
  }
}
