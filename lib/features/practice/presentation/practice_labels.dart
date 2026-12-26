import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';

extension PracticeLabels on AppLocalizations {
  String roleName(PracticeRole role) => switch (role) {
    PracticeRole.dentist => roleDentist,
    PracticeRole.secretary => roleSecretary,
    PracticeRole.assistant => roleAssistant,
  };

  String roleHelp(PracticeRole role) => switch (role) {
    PracticeRole.dentist => roleDentistHelp,
    PracticeRole.secretary => roleSecretaryHelp,
    PracticeRole.assistant => roleAssistantHelp,
  };

  String permissionName(Permission permission) => switch (permission) {
    Permission.agenda => permAgenda,
    Permission.patients => permPatients,
    Permission.odontogram => permOdontogram,
    Permission.clinicalNotes => permClinicalNotes,
    Permission.prescriptions => permPrescriptions,
    Permission.billing => permBilling,
    Permission.inventory => permInventory,
    Permission.financialReports => permFinancialReports,
    Permission.teamSettings => permTeamSettings,
  };

  String practiceTypeName(PracticeType type) => switch (type) {
    PracticeType.individual => typeIndividual,
    PracticeType.group => typeGroup,
    PracticeType.clinic => typeClinic,
  };

  String specialtyName(String code) => switch (code) {
    'orthodontics' => specialtyOrthodontics,
    'periodontics' => specialtyPeriodontics,
    'pediatric' => specialtyPediatric,
    _ => specialtyGeneral,
  };
}
