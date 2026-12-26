import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/features/authentication/domain/auth_repository.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/local_code_cubit.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/session_cubit.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/widgets/practice_scope.dart';
import 'package:dentalflow/features/settings/domain/local_storage.dart';
import 'package:dentalflow/features/settings/domain/practice_settings.dart';
import 'package:dentalflow/features/settings/presentation/cubit/account_security_cubit.dart';
import 'package:dentalflow/features/settings/presentation/cubit/practice_settings_cubit.dart';
import 'package:dentalflow/features/settings/presentation/cubit/storage_cubit.dart';
import 'package:dentalflow/features/settings/presentation/settings_page.dart';
import 'package:dentalflow/features/settings/presentation/settings_section.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Every section shares one page. Everyone may open it: the page itself hides
/// the settings of the practice from those who do not manage it, and the
/// server refuses their changes.
List<GoRoute> settingsRoutes({
  required SessionCubit session,
  required AuthRepository auth,
  required PracticeRepository practices,
  required PracticeSettingsRepository settings,
  required LocalStorageRepository storage,
}) {
  Page<void> page(BuildContext context, GoRouterState state) => MaterialPage(
    key: const ValueKey('settings'),
    child: PracticeScope(
      practices: practices,
      builder: (_, practiceId) => MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (_) =>
                PracticeSettingsCubit(settings, practiceId: practiceId),
          ),
          BlocProvider(create: (_) => LocalCodeCubit(session)..load()),
          BlocProvider(create: (_) => AccountSecurityCubit(auth)),
          BlocProvider(create: (_) => StorageCubit(storage)..measure()),
        ],
        child: SettingsPage(
          section: SettingsSection.find(state.pathParameters['section']),
        ),
      ),
    ),
  );

  return [
    GoRoute(path: Routes.settings, pageBuilder: page),
    GoRoute(path: '${Routes.settings}/:section', pageBuilder: page),
  ];
}
