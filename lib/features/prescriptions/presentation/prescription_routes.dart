import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/core/documents/document_output.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/patients/presentation/cubit/patient_list_cubit.dart';
import 'package:dentalflow/features/patients/presentation/pages/patient_chooser_page.dart';
import 'package:dentalflow/features/patients/presentation/pages/patient_page.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/widgets/practice_scope.dart';
import 'package:dentalflow/features/prescriptions/domain/prescription_repository.dart';
import 'package:dentalflow/features/prescriptions/presentation/cubit/prescription_editor_cubit.dart';
import 'package:dentalflow/features/prescriptions/presentation/cubit/prescription_list_cubit.dart';
import 'package:dentalflow/features/prescriptions/presentation/pages/prescription_page.dart';
import 'package:dentalflow/features/prescriptions/presentation/pages/prescriptions_page.dart';
import 'package:dentalflow/features/prescriptions/presentation/widgets/prescription_list.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

GoRoute prescriptionRoutes({
  required PrescriptionRepository prescriptions,
  required MedicationRepository medications,
  required PatientRepository patients,
  required PracticeRepository practices,
  required DocumentOutput output,
  required String Function() newId,
  required DateTime Function() now,
}) {
  Widget scope(
    Widget Function(BuildContext context, String practiceId) builder,
  ) => PracticeScope(
    practices: practices,
    permission: Permission.prescriptions,
    builder: (_, practiceId) => BlocProvider(
      create: (_) =>
          PrescriptionListCubit(prescriptions, practiceId: practiceId),
      child: Builder(builder: (context) => builder(context, practiceId)),
    ),
  );

  Widget editor(GoRouterState state, {String? id, PrescriptionSeed? seed}) =>
      scope(
        (_, practiceId) => BlocProvider(
          key: ValueKey(state.uri),
          create: (_) => PrescriptionEditorCubit(
            prescriptions,
            medications,
            patients,
            practiceId: practiceId,
            newId: newId,
            now: now,
            id: id,
            seed: seed,
          ),
          child: PrescriptionPage(output: output),
        ),
      );

  return GoRoute(
    path: Routes.prescriptions,
    builder: (_, _) => scope((_, _) => const PrescriptionsPage()),
    routes: [
      GoRoute(
        path: 'new',
        builder: (_, state) {
          final query = state.uri.queryParameters;
          if (query.isNotEmpty) {
            return editor(
              state,
              seed: (
                patientId: query['patient'],
                consultationId: query['consultation'],
                copyOf: query['copy'],
              ),
            );
          }
          return scope(
            (context, practiceId) => BlocProvider(
              create: (_) =>
                  PatientListCubit(patients, practiceId: practiceId, now: now),
              child: PatientChooserPage(
                title: context.l10n.newPrescription,
                parent: (
                  label: context.l10n.navPrescriptions,
                  current: context.l10n.newPrescription,
                  onOpen: () => context.go(Routes.prescriptions),
                ),
                onChosen: (patient) =>
                    context.go(Routes.newPrescription(patientId: patient.id)),
              ),
            ),
          );
        },
      ),
      GoRoute(
        path: ':prescriptionId',
        builder: (_, state) =>
            editor(state, id: state.pathParameters['prescriptionId']),
      ),
    ],
  );
}

/// The prescriptions in the record of a patient.
PatientTab prescriptionsTab(PrescriptionRepository prescriptions) => PatientTab(
  permission: Permission.prescriptions,
  label: (l10n) => l10n.navPrescriptions,
  builder: (_, practiceId, patientId) => BlocProvider(
    create: (_) => PrescriptionListCubit(
      prescriptions,
      practiceId: practiceId,
      patientId: patientId,
    ),
    child: PrescriptionList(patientId: patientId),
  ),
);
