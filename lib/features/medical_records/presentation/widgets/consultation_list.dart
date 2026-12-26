import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/medical_records/domain/consultation.dart';
import 'package:dentalflow/features/medical_records/presentation/cubit/patient_consultations_cubit.dart';
import 'package:dentalflow/features/medical_records/presentation/widgets/consultation_card.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The consultations of a patient.
class ConsultationList extends StatelessWidget {
  const ConsultationList({
    super.key,
    required this.patientId,
    this.selectedId,
    this.brief = false,
  });

  final String patientId;
  final String? selectedId;

  /// Only the titles, next to an open consultation.
  final bool brief;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<PatientConsultationsCubit>().state;
    return switch (state) {
      PatientConsultationsState(failed: true) => DfAlert(
        title: l10n.clinicalLoadFailed,
        icon: DfIcons.warning,
        tone: DfTone.alert,
      ),
      PatientConsultationsState(consultations: null) => DfListSkeleton(
        label: l10n.openingData,
      ),
      PatientConsultationsState(consultations: <Consultation>[]) =>
        brief
            ? Text(l10n.noConsultationBody, style: context.type.bodySmall)
            : DfMessageState(
                icon: DfIcons.stethoscope,
                title: l10n.noConsultationTitle,
                body: l10n.noConsultationBody,
                action: DfButton(
                  label: l10n.newConsultation,
                  onPressed: () =>
                      context.go(Routes.newConsultation(patientId: patientId)),
                ),
              ),
      PatientConsultationsState(:final consultations?) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          for (final (index, consultation) in consultations.indexed)
            ConsultationCard(
              consultation,
              selected: consultation.id == selectedId,
              corrected: state.isCorrected(consultation),
              showsText: !brief && index == 0,
              onTap: () => context.go(Routes.consultation(consultation.id)),
            ),
        ],
      ),
    };
  }
}
