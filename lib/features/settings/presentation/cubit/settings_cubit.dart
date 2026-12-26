import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Language, theme and layout of this device.
class SettingsCubit extends Cubit<DeviceSettings> {
  SettingsCubit(this._repository) : super(_repository.read());

  final DeviceSettingsRepository _repository;

  Future<void> setLanguage(AppLanguage language) =>
      _apply(state.copyWith(language: language));

  Future<void> setTheme(AppThemeChoice theme) =>
      _apply(state.copyWith(theme: theme));

  Future<void> toggleSidebar() =>
      _apply(state.copyWith(sidebarFolded: !state.sidebarFolded));

  Future<void> setLockMinutes(int minutes) =>
      _apply(state.copyWith(lockMinutes: minutes));

  Future<void> setKeepsFiles(bool keeps) =>
      _apply(state.copyWith(keepsFiles: keeps));

  Future<void> _apply(DeviceSettings next) {
    emit(next);
    return _repository.save(next);
  }
}
