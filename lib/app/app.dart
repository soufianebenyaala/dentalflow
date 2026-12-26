import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/app_theme.dart';
import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:dentalflow/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class DentalFlowApp extends StatelessWidget {
  const DentalFlowApp({
    super.key,
    required this.router,
    required this.settingsCubit,
  });

  final GoRouter router;
  final SettingsCubit settingsCubit;

  @override
  Widget build(BuildContext context) => BlocProvider.value(
    value: settingsCubit,
    child: BlocBuilder<SettingsCubit, DeviceSettings>(
      buildWhen: (a, b) => a.language != b.language || a.theme != b.theme,
      builder: (context, settings) => MaterialApp.router(
        onGenerateTitle: (_) => 'DentalFlow',
        debugShowCheckedModeBanner: false,
        routerConfig: router,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: switch (settings.theme) {
          AppThemeChoice.system => ThemeMode.system,
          AppThemeChoice.light => ThemeMode.light,
          AppThemeChoice.dark => ThemeMode.dark,
        },
        locale: switch (settings.language) {
          final language? => Locale(language.code),
          null => null,
        },
        // French first: it is used when the device language is not supported.
        supportedLocales: const [Locale('fr'), Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
      ),
    ),
  );
}
