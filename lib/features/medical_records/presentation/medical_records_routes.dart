import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/features/appointments/domain/appointment_repository.dart';
import 'package:dentalflow/features/medical_records/domain/consultation_repository.dart';
import 'package:dentalflow/features/medical_records/presentation/cubit/clinic_cubit.dart';
import 'package:dentalflow/features/medical_records/presentation/cubit/consultation_changes_cubit.dart';
import 'package:dentalflow/features/medical_records/presentation/cubit/consultation_editor_cubit.dart';
import 'package:dentalflow/features/medical_records/presentation/cubit/patient_consultations_cubit.dart';
import 'package:dentalflow/features/medical_records/presentation/pages/clinic_page.dart';
import 'package:dentalflow/features/medical_records/presentation/pages/clinical_history_page.dart';
import 'package:dentalflow/features/medical_records/presentation/pages/consultation_page.dart';
import 'package:dentalflow/features/medical_records/presentation/widgets/consultation_list.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/patients/presentation/cubit/patient_list_cubit.dart';
import 'package:dentalflow/features/patients/presentation/pages/patient_chooser_page.dart';
import 'package:dentalflow/features/patients/presentation/pages/patient_page.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/widgets/practice_scope.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The clinic, the history of a patient and a consultation.
GoRoute medicalRecordsRoutes({
  required ConsultationRepository consultations,
  required AppointmentRepository appointments,
  required PatientRepository patients,
  required PracticeRepository practices,
  required String Function() newId,
  required DateTime Function() now,
  required String? Function() memberName,
  required Widget Function(
    String practiceId,
    String patientId,
    ValueChanged<String> onDone,
  )
  careToDo,
}) {
  Widget scope(
    Widget Function(BuildContext context, String practiceId) builder,
  ) => PracticeScope(
    practices: practices,
    permission: Permission.clinicalNotes,
    builder: builder,
  );

  Widget choosePatient({
    required String Function(AppLocalizations l10n) title,
    required String Function(String patientId) next,
  }) => scope(
    (context, practiceId) => BlocProvider(
      create: (_) =>
          PatientListCubit(patients, practiceId: practiceId, now: now),
      child: PatientChooserPage(
        title: title(context.l10n),
        parent: (
          label: context.l10n.navClinicalRecords,
          current: title(context.l10n),
          onOpen: () => context.go(Routes.clinical),
        ),
        onChosen: (patient) => context.go(next(patient.id)),
      ),
    ),
  );

  Widget editor(
    GoRouterState state, {
    String? id,
    ConsultationSeed seed = const (
      patientId: null,
      appointmentId: null,
      amendsId: null,
    ),
  }) => scope(
    (_, practiceId) => BlocProvider(
      key: ValueKey(state.uri),
      create: (_) => ConsultationEditorCubit(
        consultations,
        appointments,
        practiceId: practiceId,
        newId: newId(),
        now: now,
        id: id,
        seed: seed,
        memberName: memberName(),
      ),
      child: ConsultationPage(
        now: now,
        careToDo: (patientId, onDone) =>
            careToDo(practiceId, patientId, onDone),
        createList: (patientId) => PatientConsultationsCubit(
          consultations,
          patients,
          practiceId: practiceId,
          patientId: patientId,
        ),
        createChanges: (consultationId) => ConsultationChangesCubit(
          consultations,
          practiceId: practiceId,
          id: consultationId,
        ),
      ),
    ),
  );

  return GoRoute(
    path: Routes.clinical,
    builder: (_, _) => scope(
      (_, practiceId) => BlocProvider(
        create: (_) => ClinicCubit(
          consultations,
          appointments,
          practiceId: practiceId,
          now: now,
        ),
        child: const ClinicPage(),
      ),
    ),
    routes: [
      GoRoute(
        path: 'patients',
        builder: (_, _) => choosePatient(
          title: (l10n) => l10n.clinicalHistory,
          next: Routes.clinicalHistory,
        ),
        routes: [
          GoRoute(
            path: ':patientId',
            builder: (_, state) {
              final patientId = state.pathParameters['patientId']!;
              return scope(
                (_, practiceId) => BlocProvider(
                  key: ValueKey(patientId),
                  create: (_) => PatientConsultationsCubit(
                    consultations,
                    patients,
                    practiceId: practiceId,
                    patientId: patientId,
                  ),
                  child: ClinicalHistoryPage(patientId: patientId),
                ),
              );
            },
          ),
        ],
      ),
      GoRoute(
        path: 'consultations/new',
        builder: (_, state) {
          final query = state.uri.queryParameters;
          final seed = (
            patientId: query['patient'],
            appointmentId: query['appointment'],
            amendsId: query['amends'],
          );
          if (seed == (patientId: null, appointmentId: null, amendsId: null)) {
            return choosePatient(
              title: (l10n) => l10n.newConsultation,
              next: (id) => Routes.newConsultation(patientId: id),
            );
          }
          return editor(state, seed: seed);
        },
      ),
      GoRoute(
        path: 'consultations/:consultationId',
        builder: (_, state) =>
            editor(state, id: state.pathParameters['consultationId']),
      ),
    ],
  );
}

/// The consultations in the record of a patient.
PatientTab consultationsTab(
  ConsultationRepository consultations,
  PatientRepository patients,
) => PatientTab(
  permission: Permission.clinicalNotes,
  label: (l10n) => l10n.clinicalRecord,
  builder: (_, practiceId, patientId) => BlocProvider(
    create: (_) => PatientConsultationsCubit(
      consultations,
      patients,
      practiceId: practiceId,
      patientId: patientId,
    ),
    child: ConsultationList(patientId: patientId),
  ),
);
