import 'package:equatable/equatable.dart';

enum AppThemeChoice { system, light, dark }

enum AppLanguage {
  french('fr'),
  arabic('ar'),
  english('en');

  const AppLanguage(this.code);

  final String code;
}

/// Preferences of this device. They exist before anyone signs in, so they are
/// not part of the account.
class DeviceSettings extends Equatable {
  const DeviceSettings({
    this.language,
    this.theme = AppThemeChoice.system,
    this.sidebarFolded = false,
  });

  /// Null follows the language of the device, or French.
  final AppLanguage? language;
  final AppThemeChoice theme;
  final bool sidebarFolded;

  DeviceSettings copyWith({
    AppLanguage? language,
    AppThemeChoice? theme,
    bool? sidebarFolded,
  }) => DeviceSettings(
    language: language ?? this.language,
    theme: theme ?? this.theme,
    sidebarFolded: sidebarFolded ?? this.sidebarFolded,
  );

  @override
  List<Object?> get props => [language, theme, sidebarFolded];
}

abstract interface class DeviceSettingsRepository {
  DeviceSettings read();

  Future<void> save(DeviceSettings settings);
}
