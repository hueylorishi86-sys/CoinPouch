import 'package:material_ui/material_ui.dart';

import 'app_localizations.dart';

/// Concise typed accessor for localized strings inside widgets: `context.l10n`.
extension AppLocalizationsX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this)!;
}
