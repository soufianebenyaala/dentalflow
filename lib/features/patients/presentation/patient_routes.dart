import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/patients/presentation/cubit/patient_form_cubit.dart';
import 'package:dentalflow/features/patients/presentation/cubit/patient_list_cubit.dart';
import 'package:dentalflow/features/patients/presentation/cubit/patient_record_cubit.dart';
import 'package:dentalflow/features/patients/presentation/pages/patient_form_page.dart';
import 'package:dentalflow/features/patients/presentation/pages/patient_page.dart';
import 'package:dentalflow/features/patients/presentation/pages/patients_page.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/widgets/practice_scope.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The list, a record and the form. The form covers the navigation bar of
/// mobile, so it belongs to [rootNavigator].
GoRoute patientRoutes({
  required PatientRepository patients,
  required PracticeRepository practices,
  required String Function() newId,
  required DateTime Function() now,
  required GlobalKey<NavigatorState> rootNavigator,
  List<PatientTab> tabs = const [],
}) {
  CreatePatientForm createForm(String practiceId) =>
      (patientId) => PatientFormCubit(
        patients,
        practiceId: practiceId,
        newId: newId(),
        now: now,
        patientId: patientId,
      );

  Widget form(String? patientId) => PracticeScope(
    practices: practices,
    permission: Permission.patients,
    builder: (_, practiceId) => BlocProvider(
      key: ValueKey(patientId),
      create: (_) => createForm(practiceId)(patientId),
      child: const PatientFormPage(),
    ),
  );

  return GoRoute(
    path: Routes.patients,
    builder: (_, _) => PracticeScope(
      practices: practices,
      permission: Permission.patients,
      builder: (_, practiceId) => BlocProvider(
        create: (_) =>
            PatientListCubit(patients, practiceId: practiceId, now: now),
        child: PatientsPage(createForm: createForm(practiceId), now: now),
      ),
    ),
    routes: [
      GoRoute(
        path: 'new',
        parentNavigatorKey: rootNavigator,
        builder: (_, _) => form(null),
      ),
      GoRoute(
        path: ':patientId',
        builder: (_, state) {
          final patientId = state.pathParameters['patientId']!;
          return PracticeScope(
            practices: practices,
            permission: Permission.patients,
            builder: (_, practiceId) => BlocProvider(
              key: ValueKey(patientId),
              create: (_) => PatientRecordCubit(
                patients,
                practiceId: practiceId,
                patientId: patientId,
              ),
              child: PatientPage(
                createForm: createForm(practiceId),
                now: now,
                tabs: tabs,
                practiceId: practiceId,
              ),
            ),
          );
        },
        routes: [
          GoRoute(
            path: 'edit',
            parentNavigatorKey: rootNavigator,
            builder: (_, state) => form(state.pathParameters['patientId']),
          ),
        ],
      ),
    ],
  );
}
