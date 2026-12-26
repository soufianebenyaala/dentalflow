import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';

/// The pages of the settings, in their order.
enum SettingsSection {
  practice(DfIcons.home, ofPractice: true),
  profile(DfIcons.person),
  hours(DfIcons.clock, ofPractice: true),
  appointments(DfIcons.calendar, ofPractice: true),
  billing(DfIcons.document, ofPractice: true),
  appearance(DfIcons.globe),
  storage(DfIcons.database),
  security(DfIcons.lock);

  const SettingsSection(this.icon, {this.ofPractice = false});

  final DfIcons icon;

  /// Needs the permission to manage the practice.
  final bool ofPractice;

  static SettingsSection? find(String? name) =>
      values.where((section) => section.name == name).firstOrNull;
}

extension SettingsSectionLabels on AppLocalizations {
  String settingsSection(SettingsSection section, {required bool isDentist}) =>
      switch (section) {
        SettingsSection.practice => settingsPractice,
        SettingsSection.profile =>
          isDentist ? settingsDentist : settingsProfile,
        SettingsSection.hours => settingsHours,
        SettingsSection.appointments => settingsAppointments,
        SettingsSection.billing => settingsBilling,
        SettingsSection.appearance => settingsAppearance,
        SettingsSection.storage => settingsStorage,
        SettingsSection.security => security,
      };

  String settingsSectionHelp(
    SettingsSection section, {
    required bool isDentist,
  }) => switch (section) {
    SettingsSection.practice => settingsPracticeHelp,
    SettingsSection.profile =>
      isDentist ? settingsDentistHelp : settingsProfileHelp,
    SettingsSection.hours => settingsHoursHelp,
    SettingsSection.appointments => settingsAppointmentsHelp,
    SettingsSection.billing => settingsBillingHelp,
    SettingsSection.appearance => settingsAppearanceHelp,
    SettingsSection.storage => settingsStorageHelp,
    SettingsSection.security => settingsSecurityHelp,
  };
}
