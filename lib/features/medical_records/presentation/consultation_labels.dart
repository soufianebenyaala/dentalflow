import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/appointments/domain/agenda_setup.dart';
import 'package:dentalflow/features/medical_records/domain/consultation.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:material_ui/material_ui.dart';

extension ConsultationLabels on AppLocalizations {
  String fieldName(ConsultationField field) => switch (field) {
    ConsultationField.symptoms => symptoms,
    ConsultationField.examination => examination,
    ConsultationField.diagnosis => diagnosis,
    ConsultationField.procedures => proceduresDone,
    ConsultationField.notes => clinicalNotes,
  };

  String nextVisitName(NextVisit visit) => switch (visit) {
    NextVisit.none => nextNone,
    NextVisit.twoWeeks => nextTwoWeeks,
    NextVisit.threeMonths => nextThreeMonths,
    NextVisit.sixMonths => nextSixMonths,
  };

  List<String> get examinationPhrases => [
    phraseVitality,
    phrasePercussion,
    phraseGums,
    phraseXray,
  ];

  /// "10:41"
  String timeOf(DateTime wall) =>
      isolateLtr(OpeningHours.formatMinute(wall.hour * 60 + wall.minute));

  String changeText(ConsultationChange change) => switch (change.kind) {
    ChangeKind.opened => changeOpened,
    ChangeKind.finalized => changeFinalized,
    ChangeKind.deleted => changeDeleted,
    ChangeKind.edited when change.fields.isEmpty => changeOther,
    ChangeKind.edited => changeEdited(
      change.fields.map(fieldName).join(listSeparator),
    ),
  };
}

class ConsultationBadge extends StatelessWidget {
  const ConsultationBadge(
    this.consultation, {
    super.key,
    this.corrected = false,
  });

  final Consultation consultation;

  /// Replaced by a newer one.
  final bool corrected;

  @override
  Widget build(BuildContext context) => switch (consultation) {
    _ when corrected => DfBadge(
      label: context.l10n.corrected,
      icon: DfIcons.edit,
      tone: DfTone.quiet,
      struck: true,
    ),
    Consultation(isFinalized: true) => DfBadge(
      label: context.l10n.finalized,
      icon: DfIcons.lock,
      tone: DfTone.positive,
    ),
    _ => DfBadge(
      label: context.l10n.draft,
      icon: DfIcons.edit,
      tone: DfTone.quiet,
    ),
  };
}
