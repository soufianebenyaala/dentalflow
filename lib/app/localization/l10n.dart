import 'package:dentalflow/app/localization/generated/app_localizations.dart';
import 'package:flutter/widgets.dart';

export 'package:dentalflow/app/localization/generated/app_localizations.dart';

extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
