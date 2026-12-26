import 'dart:async';

import 'package:dentalflow/app/app.dart';
import 'package:dentalflow/app/config/app_config.dart';
import 'package:dentalflow/app/di/injector.dart';
import 'package:dentalflow/app/router/app_router.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/session_cubit.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = AppConfig.fromEnvironment();
  if (!config.isComplete) return runApp(const ConfigurationMissingApp());
  await _start(config);
}

Future<void> _start(AppConfig config) async {
  try {
    await configureDependencies(config);
  } on PlatformException {
    // Without the key store neither the session nor the local data can open.
    await getIt.reset();
    return runApp(KeyStoreUnavailableApp(onRetry: () => _start(config)));
  }
  final session = getIt<SessionCubit>();
  unawaited(session.start());
  runApp(
    DentalFlowApp(
      router: createRouter(
        RouterDependencies(
          session: session,
          auth: getIt(),
          practices: getIt(),
          patients: getIt(),
          appointments: getIt(),
          consultations: getIt(),
          odontogram: getIt(),
          services: getIt(),
          plans: getIt(),
          prescriptions: getIt(),
          documents: getIt(),
          invoices: getIt(),
          inventory: getIt(),
          activity: getIt(),
          staff: getIt(),
          settings: getIt(),
          storage: getIt(),
          syncOverview: getIt(),
          fileSource: getIt(),
          medications: getIt(),
          output: getIt(),
          newId: getIt<NewId>(),
          now: getIt<Now>(),
        ),
      ),
      settingsCubit: getIt(),
      sessionCubit: session,
      syncCubit: getIt(),
    ),
  );
}
