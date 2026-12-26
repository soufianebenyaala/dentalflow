import 'package:dentalflow/app/app.dart';
import 'package:dentalflow/app/config/app_config.dart';
import 'package:dentalflow/app/di/injector.dart';
import 'package:dentalflow/app/router/app_router.dart';
import 'package:flutter/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await configureDependencies(AppConfig.fromEnvironment());
  runApp(DentalFlowApp(router: createRouter(), settingsCubit: getIt()));
}
