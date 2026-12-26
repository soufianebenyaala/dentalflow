import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/app_theme.dart';
import 'package:dentalflow/core/sync/sync_cubit.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/session_cubit.dart';
import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:dentalflow/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// French first: it is used when the device language is not supported.
const _locales = [Locale('fr'), Locale('ar'), Locale('en')];

const _delegates = <LocalizationsDelegate<Object?>>[
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];

class DentalFlowApp extends StatefulWidget {
  const DentalFlowApp({
    super.key,
    required this.router,
    required this.settingsCubit,
    required this.sessionCubit,
    required this.syncCubit,
  });

  final GoRouter router;
  final SettingsCubit settingsCubit;
  final SessionCubit sessionCubit;
  final SyncCubit syncCubit;

  @override
  State<DentalFlowApp> createState() => _DentalFlowAppState();
}

class _DentalFlowAppState extends State<DentalFlowApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: widget.sessionCubit.applicationHidden,
      onShow: widget.sessionCubit.applicationShown,
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider.value(value: widget.settingsCubit),
      BlocProvider.value(value: widget.sessionCubit),
      BlocProvider.value(value: widget.syncCubit),
    ],
    child: BlocBuilder<SettingsCubit, DeviceSettings>(
      buildWhen: (a, b) => a.language != b.language || a.theme != b.theme,
      builder: (context, settings) => MaterialApp.router(
        onGenerateTitle: (_) => 'DentalFlow',
        debugShowCheckedModeBanner: false,
        routerConfig: widget.router,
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
        supportedLocales: _locales,
        localizationsDelegates: _delegates,
      ),
    ),
  );
}

/// Shown to developers who start the application without its configuration.
class ConfigurationMissingApp extends StatelessWidget {
  const ConfigurationMissingApp({super.key});

  @override
  Widget build(BuildContext context) => _StartupMessage(
    icon: DfIcons.settings,
    title: (l10n) => l10n.configMissingTitle,
    body: (l10n) => l10n.configMissingBody,
  );
}

/// The system key store refused to answer, for example a locked keyring.
class KeyStoreUnavailableApp extends StatelessWidget {
  const KeyStoreUnavailableApp({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => _StartupMessage(
    icon: DfIcons.lock,
    title: (l10n) => l10n.unavailableTitle,
    body: (l10n) => l10n.errorKeyStore,
    onRetry: onRetry,
  );
}

class _StartupMessage extends StatelessWidget {
  const _StartupMessage({
    required this.icon,
    required this.title,
    required this.body,
    this.onRetry,
  });

  final DfIcons icon;
  final String Function(AppLocalizations l10n) title;
  final String Function(AppLocalizations l10n) body;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: AppTheme.light,
    supportedLocales: _locales,
    localizationsDelegates: _delegates,
    home: Builder(
      builder: (context) => Scaffold(
        body: DfMessageState(
          icon: icon,
          title: title(context.l10n),
          body: body(context.l10n),
          action: onRetry == null
              ? null
              : DfButton(label: context.l10n.retry, onPressed: onRetry),
        ),
      ),
    ),
  );
}
