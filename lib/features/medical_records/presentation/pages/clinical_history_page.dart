import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/features/medical_records/presentation/cubit/patient_consultations_cubit.dart';
import 'package:dentalflow/features/medical_records/presentation/widgets/consultation_list.dart';
import 'package:dentalflow/features/patients/presentation/widgets/patient_facts.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The consultations of a patient, the latest in full.
class ClinicalHistoryPage extends StatelessWidget {
  const ClinicalHistoryPage({super.key, required this.patientId});

  final String patientId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final patient = context.watch<PatientConsultationsCubit>().state.patient;
    void add() => context.go(Routes.newConsultation(patientId: patientId));
    return DfPage(
      title: l10n.clinicalHistory,
      subtitle: patient?.fullName,
      parent: (
        label: l10n.navClinicalRecords,
        current: patient?.fullName ?? l10n.clinicalHistory,
        onOpen: () => context.go(Routes.clinical),
      ),
      actions: [
        if (Breakpoint.isDesktop(context))
          DfButton(
            label: l10n.newConsultation,
            icon: DfIcons.plus,
            onPressed: add,
          )
        else
          DfIconButton(
            icon: DfIcons.plus,
            label: l10n.newConsultation,
            outlined: true,
            onPressed: add,
          ),
      ],
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.lg,
            children: [
              if (patient != null) PatientAlerts(patient),
              ConsultationList(patientId: patientId),
            ],
          ),
        ),
      ),
    );
  }
}
