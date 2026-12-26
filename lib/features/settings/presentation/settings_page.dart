import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_choice.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/features/authentication/presentation/widgets/account_section.dart';
import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:dentalflow/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Settings of this device and of the account. Practice settings and
/// biometrics arrive with T0019.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final settings = context.watch<SettingsCubit>().state;
    final cubit = context.read<SettingsCubit>();
    return DfPage(
      title: l10n.navSettings,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.lg,
        children: [
          DfCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.appearance, style: context.type.titleMedium),
                const SizedBox(height: Space.lg),
                Text(l10n.language, style: context.type.labelMedium),
                const SizedBox(height: Space.sm),
                DfSegments<AppLanguage>(
                  value: AppLanguage.values.firstWhere(
                    (l) =>
                        l.code == Localizations.localeOf(context).languageCode,
                  ),
                  onChanged: cubit.setLanguage,
                  // Each language is written in itself, whatever the current one.
                  options: const {
                    AppLanguage.french: 'Français',
                    AppLanguage.arabic: 'العربية',
                    AppLanguage.english: 'English',
                  },
                ),
                const SizedBox(height: Space.xl),
                Text(l10n.theme, style: context.type.labelMedium),
                const SizedBox(height: Space.sm),
                DfSegments<AppThemeChoice>(
                  value: settings.theme,
                  onChanged: cubit.setTheme,
                  options: {
                    AppThemeChoice.system: l10n.themeSystem,
                    AppThemeChoice.light: l10n.themeLight,
                    AppThemeChoice.dark: l10n.themeDark,
                  },
                ),
              ],
            ),
          ),
          const LocalCodeCard(),
          const AccountCard(),
        ],
      ),
    );
  }
}
