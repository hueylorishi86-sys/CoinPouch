import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_typography.dart';
import '../money/money.dart';

/// Displays an exact integer [Money] value with mandatory
/// [FontFeature.tabularFigures] (`AGENTS.md` #1, `docs/UI_SPECS.md` §3.3).
///
/// Never performs floating-point arithmetic; delegates formatting directly to
/// [Money.format].
class MoneyText extends StatelessWidget {
  const MoneyText(
    this.money, {
    super.key,
    this.style,
    this.textAlign,
    this.includeSymbol = true,
    this.showCode = false,
    this.forcePlusSign = false,
    this.maxLines = 1,
    this.overflow = TextOverflow.ellipsis,
    this.scaleDown = false,
    this.prefix = '',
    this.suffix = '',
  });

  final Money money;
  final TextStyle? style;
  final TextAlign? textAlign;
  final bool includeSymbol;
  final bool showCode;
  final bool forcePlusSign;
  final int? maxLines;
  final TextOverflow overflow;

  /// When `true`, wraps the text in a [FittedBox] (`BoxFit.scaleDown`) so hero
  /// KPI amounts never clip or overflow on compact widths or large text scales.
  final bool scaleDown;

  final String prefix;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.maybeLocaleOf(context)?.toString() ?? 'zh_CN';
    final formatted = money.format(
      locale: locale,
      includeSymbol: includeSymbol,
      showCode: showCode,
      forcePlusSign: forcePlusSign,
    );
    final displayText = '$prefix$formatted$suffix';

    final baseStyle = style ?? Theme.of(context).textTheme.titleMedium ?? const TextStyle();
    final tabularStyle = baseStyle.tabular;

    final textWidget = Text(
      displayText,
      style: tabularStyle,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: scaleDown ? TextOverflow.visible : overflow,
      softWrap: maxLines != 1 && !scaleDown,
    );

    if (!scaleDown) {
      return textWidget;
    }

    final alignment = switch (textAlign) {
      TextAlign.end || TextAlign.right => AlignmentDirectional.centerEnd,
      TextAlign.center => Alignment.center,
      _ => AlignmentDirectional.centerStart,
    };

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: textWidget,
    );
  }
}
