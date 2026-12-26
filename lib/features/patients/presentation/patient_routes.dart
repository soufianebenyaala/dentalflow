import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/session_cubit.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/patients/presentation/cubit/patient_form_cubit.dart';
import 'package:dentalflow/features/patients/presentation/cubit/patient_list_cubit.dart';
import 'package:dentalflow/features/patients/presentation/cubit/patient_record_cubit.dart';
import 'package:dentalflow/features/patients/presentation/pages/patient_form_page.dart';
import 'package:dentalflow/features/patients/presentation/pages/patient_page.dart';
import 'package:dentalflow/features/patients/presentation/pages/patients_page.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/cubit/access_cubit.dart';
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
}) {
  CreatePatientForm createForm(String practiceId) =>
      (patientId) => PatientFormCubit(
        patients,
        practiceId: practiceId,
        newId: newId(),
        now: now,
        patientId: patientId,
      );

  Widget form(String? patientId) => _PatientScope(
    practices: practices,
    builder: (practiceId) => BlocProvider(
      key: ValueKey(patientId),
      create: (_) => createForm(practiceId)(patientId),
      child: const PatientFormPage(),
    ),
  );

  return GoRoute(
    path: Routes.patients,
    builder: (_, _) => _PatientScope(
      practices: practices,
      builder: (practiceId) => BlocProvider(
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
          return _PatientScope(
            practices: practices,
            builder: (practiceId) => BlocProvider(
              key: ValueKey(patientId),
              create: (_) => PatientRecordCubit(
                patients,
                practiceId: practiceId,
                patientId: patientId,
              ),
              child: PatientPage(createForm: createForm(practiceId), now: now),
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

/// Gives the practice on screen and what the person may do there. Everything
/// below starts again when the practice changes.
class _PatientScope extends StatelessWidget {
  const _PatientScope({required this.practices, required this.builder});

  final PracticeRepository practices;
  final Widget Function(String practiceId) builder;

  @override
  Widget build(BuildContext context) {
    final membership = context.select(
      (SessionCubit session) => switch (session.state) {
        SessionReady(:final current) => current,
        _ => null,
      },
    );
    // The router is already leaving for another page.
    if (membership == null) return const SizedBox.shrink();
    return BlocProvider(
      key: ValueKey(membership),
      create: (_) => AccessCubit(practices.watchPermissions(membership)),
      child: BlocBuilder<AccessCubit, Set<Permission>?>(
        builder: (context, access) => switch (access) {
          null => const SizedBox.shrink(),
          _ when access.contains(Permission.patients) => builder(
            membership.practiceId,
          ),
          _ => Scaffold(
            body: DfMessageState(
              icon: DfIcons.lock,
              title: context.l10n.noPatientAccessTitle,
              body: context.l10n.noPatientAccessBody,
            ),
          ),
        },
      ),
    );
  }
}
