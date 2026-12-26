import 'package:dentalflow/app/config/app_config.dart';
import 'package:dentalflow/features/settings/data/shared_preferences_settings_repository.dart';
import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:dentalflow/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Used only inside `lib/app`. Everything else receives its dependencies
/// through constructors.
final GetIt getIt = GetIt.instance;

Future<void> configureDependencies(AppConfig config) async {
  getIt.registerSingleton<AppConfig>(config);
  await _registerSettings();
}

Future<void> _registerSettings() async {
  final preferences = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      allowList: SharedPreferencesSettingsRepository.keys,
    ),
  );
  getIt
    ..registerSingleton<DeviceSettingsRepository>(
      SharedPreferencesSettingsRepository(preferences),
    )
    ..registerSingleton(SettingsCubit(getIt()));
}
