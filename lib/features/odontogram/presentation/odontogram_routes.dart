import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/features/odontogram/domain/odontogram_repository.dart';
import 'package:dentalflow/features/odontogram/domain/tooth.dart';
import 'package:dentalflow/features/odontogram/presentation/cubit/odontogram_cubit.dart';
import 'package:dentalflow/features/odontogram/presentation/pages/odontogram_page.dart';
import 'package:dentalflow/features/odontogram/presentation/widgets/odontogram_board.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/patients/presentation/cubit/patient_list_cubit.dart';
import 'package:dentalflow/features/patients/presentation/pages/patient_chooser_page.dart';
import 'package:dentalflow/features/patients/presentation/pages/patient_page.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/widgets/practice_scope.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

typedef CreateOdontogram = OdontogramCubit Function(
  String practiceId,
  String patientId,
);

/// The treatments of a tooth, given by the application.
typedef CareOf = Widget Function(
  String practiceId,
  String patientId,
  Tooth tooth,
  Set<ToothSurface> surfaces,
);

CreateOdontogram createOdontogram({
  required OdontogramRepository odontogram,
  required PatientRepository patients,
  required String Function() newId,
  required DateTime Function() now,
}) =>
    (practiceId, patientId) => OdontogramCubit(
      odontogram,
      patients,
      practiceId: practiceId,
      patientId: patientId,
      newId: newId,
      now: now,
    );

/// The choice of a patient, then their chart.
GoRoute odontogramRoutes({
  required CreateOdontogram create,
  required PatientRepository patients,
  required PracticeRepository practices,
  required DateTime Function() now,
  required CareOf care,
}) {
  Widget scope(
    Widget Function(BuildContext context, String practiceId) builder,
  ) => PracticeScope(
    practices: practices,
    permission: Permission.odontogram,
    builder: builder,
  );

  return GoRoute(
    path: Routes.odontogram,
    builder: (_, _) => scope(
      (context, practiceId) => BlocProvider(
        create: (_) =>
            PatientListCubit(patients, practiceId: practiceId, now: now),
        child: PatientChooserPage(
          title: context.l10n.navOdontogram,
          onChosen: (patient) => context.go(Routes.odontogramOf(patient.id)),
        ),
      ),
    ),
    routes: [
      GoRoute(
        path: ':patientId',
        builder: (_, state) {
          final patientId = state.pathParameters['patientId']!;
          return scope(
            (_, practiceId) => BlocProvider(
              key: ValueKey(patientId),
              create: (_) => create(practiceId, patientId),
              child: OdontogramPage(
                now: now,
                from: state.uri.queryParameters['from'],
                care: (tooth, surfaces) =>
                    care(practiceId, patientId, tooth, surfaces),
              ),
            ),
          );
        },
      ),
    ],
  );
}

/// The chart in the record of a patient.
PatientTab odontogramTab(CreateOdontogram create, CareOf care) => PatientTab(
  permission: Permission.odontogram,
  label: (l10n) => l10n.navOdontogram,
  builder: (_, practiceId, patientId) => BlocProvider(
    create: (_) => create(practiceId, patientId),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        const DentitionChoice(),
        OdontogramBoard(
          care: (tooth, surfaces) =>
              care(practiceId, patientId, tooth, surfaces),
        ),
      ],
    ),
  ),
);
