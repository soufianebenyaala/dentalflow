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
    this.lockMinutes = 5,
    this.keepsFiles = true,
  });

  /// Null follows the language of the device, or French.
  final AppLanguage? language;
  final AppThemeChoice theme;
  final bool sidebarFolded;

  /// Minutes away from the application before the local code is asked again.
  final int lockMinutes;

  /// Whether the documents of the patients of the day are kept here.
  final bool keepsFiles;

  DeviceSettings copyWith({
    AppLanguage? language,
    AppThemeChoice? theme,
    bool? sidebarFolded,
    int? lockMinutes,
    bool? keepsFiles,
  }) => DeviceSettings(
    language: language ?? this.language,
    theme: theme ?? this.theme,
    sidebarFolded: sidebarFolded ?? this.sidebarFolded,
    lockMinutes: lockMinutes ?? this.lockMinutes,
    keepsFiles: keepsFiles ?? this.keepsFiles,
  );

  @override
  List<Object?> get props => [
    language,
    theme,
    sidebarFolded,
    lockMinutes,
    keepsFiles,
  ];
}

abstract interface class DeviceSettingsRepository {
  DeviceSettings read();

  Future<void> save(DeviceSettings settings);
}
