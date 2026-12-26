import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPreferencesSettingsRepository implements DeviceSettingsRepository {
  SharedPreferencesSettingsRepository(this._preferences);

  final SharedPreferencesWithCache _preferences;

  static const _language = 'settings.language';
  static const _theme = 'settings.theme';
  static const _sidebar = 'settings.sidebar_folded';
  static const _lock = 'settings.lock_minutes';
  static const _files = 'settings.keeps_files';
  static const keys = {_language, _theme, _sidebar, _lock, _files};

  @override
  DeviceSettings read() {
    final code = _preferences.getString(_language);
    final theme = _preferences.getString(_theme);
    return DeviceSettings(
      language: AppLanguage.values.where((l) => l.code == code).firstOrNull,
      theme: AppThemeChoice.values.asNameMap()[theme] ?? AppThemeChoice.system,
      sidebarFolded: _preferences.getBool(_sidebar) ?? false,
      lockMinutes:
          _preferences.getInt(_lock) ?? const DeviceSettings().lockMinutes,
      keepsFiles: _preferences.getBool(_files) ?? true,
    );
  }

  @override
  Future<void> save(DeviceSettings settings) async {
    if (settings.language case final language?) {
      await _preferences.setString(_language, language.code);
    }
    await _preferences.setString(_theme, settings.theme.name);
    await _preferences.setBool(_sidebar, settings.sidebarFolded);
    await _preferences.setInt(_lock, settings.lockMinutes);
    await _preferences.setBool(_files, settings.keepsFiles);
  }
}
