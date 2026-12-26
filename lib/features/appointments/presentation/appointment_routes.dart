import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/features/appointments/domain/appointment_repository.dart';
import 'package:dentalflow/features/appointments/presentation/cubit/agenda_cubit.dart';
import 'package:dentalflow/features/appointments/presentation/cubit/appointment_detail_cubit.dart';
import 'package:dentalflow/features/appointments/presentation/cubit/appointment_form_cubit.dart';
import 'package:dentalflow/features/appointments/presentation/cubit/patient_appointments_cubit.dart';
import 'package:dentalflow/features/appointments/presentation/pages/agenda_page.dart';
import 'package:dentalflow/features/appointments/presentation/pages/appointment_pages.dart';
import 'package:dentalflow/features/appointments/presentation/widgets/appointment_form.dart';
import 'package:dentalflow/features/appointments/presentation/widgets/patient_appointments.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/patients/presentation/pages/patient_page.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/widgets/practice_scope.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The calendar, an appointment and the form.
GoRoute appointmentRoutes({
  required AppointmentRepository appointments,
  required PatientRepository patients,
  required PracticeRepository practices,
  required String Function() newId,
  required DateTime Function() now,
  required String? Function() memberName,
  required GlobalKey<NavigatorState> rootNavigator,
}) {
  CreateAppointmentForm createForm(String practiceId) =>
      ({appointmentId, seed}) => AppointmentFormCubit(
        appointments,
        patients,
        practiceId: practiceId,
        newId: newId(),
        now: now,
        appointmentId: appointmentId,
        seed: seed ?? (patientId: null, dentistId: null, start: null),
        memberName: memberName(),
      );

  AppointmentDetailCubit detail(String practiceId, String id) =>
      AppointmentDetailCubit(
        appointments,
        patients,
        practiceId: practiceId,
        id: id,
      );

  Widget scope(
    Widget Function(BuildContext context, String practiceId) builder,
  ) => PracticeScope(
    practices: practices,
    permission: Permission.agenda,
    builder: builder,
  );

  return GoRoute(
    path: Routes.agenda,
    builder: (_, _) => scope(
      (context, practiceId) => BlocProvider(
        create: (_) => AgendaCubit(
          appointments,
          practiceId: practiceId,
          now: now,
          view: Breakpoint.isDesktop(context)
              ? AgendaView.week
              : AgendaView.day,
        ),
        child: AgendaPage(
          createForm: createForm(practiceId),
          createDetail: (id) => detail(practiceId, id),
        ),
      ),
    ),
    routes: [
      GoRoute(
        path: 'new',
        parentNavigatorKey: rootNavigator,
        builder: (_, state) {
          final query = state.uri.queryParameters;
          return scope(
            (_, practiceId) => BlocProvider(
              create: (_) => createForm(practiceId)(
                seed: (
                  patientId: query['patient'],
                  dentistId: null,
                  start: DateTime.tryParse(query['start'] ?? ''),
                ),
              ),
              child: const AppointmentFormPage(),
            ),
          );
        },
      ),
      GoRoute(
        path: ':appointmentId',
        builder: (_, state) {
          final id = state.pathParameters['appointmentId']!;
          return scope(
            (_, practiceId) => BlocProvider(
              key: ValueKey(id),
              create: (_) => detail(practiceId, id),
              child: AppointmentPage(
                createForm: createForm(practiceId),
                now: now,
              ),
            ),
          );
        },
        routes: [
          GoRoute(
            path: 'edit',
            parentNavigatorKey: rootNavigator,
            builder: (_, state) {
              final id = state.pathParameters['appointmentId']!;
              return scope(
                (_, practiceId) => BlocProvider(
                  key: ValueKey(id),
                  create: (_) => createForm(practiceId)(appointmentId: id),
                  child: const AppointmentFormPage(),
                ),
              );
            },
          ),
        ],
      ),
    ],
  );
}

/// The appointments in the record of a patient.
PatientTab appointmentsTab(AppointmentRepository appointments) => PatientTab(
  permission: Permission.agenda,
  label: (l10n) => l10n.tabAppointments,
  builder: (_, practiceId, patientId) => BlocProvider(
    create: (_) => PatientAppointmentsCubit(
      appointments,
      practiceId: practiceId,
      patientId: patientId,
    ),
    child: PatientAppointments(patientId: patientId),
  ),
);
