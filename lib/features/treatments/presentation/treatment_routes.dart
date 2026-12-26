import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/features/odontogram/domain/tooth.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/patients/presentation/cubit/patient_list_cubit.dart';
import 'package:dentalflow/features/patients/presentation/pages/patient_chooser_page.dart';
import 'package:dentalflow/features/patients/presentation/pages/patient_page.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/widgets/practice_scope.dart';
import 'package:dentalflow/features/treatments/domain/treatment_repository.dart';
import 'package:dentalflow/features/treatments/presentation/cubit/treatments_cubit.dart';
import 'package:dentalflow/features/treatments/presentation/pages/plan_pages.dart';
import 'package:dentalflow/features/treatments/presentation/pages/treatments_page.dart';
import 'package:dentalflow/features/treatments/presentation/widgets/care_links.dart';
import 'package:dentalflow/features/treatments/presentation/widgets/plan_list.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

typedef CreateTreatments = TreatmentsCubit Function(
  String practiceId, {
  String? patientId,
});

CreateTreatments createTreatments({
  required ServiceRepository services,
  required TreatmentPlanRepository plans,
  required String Function() newId,
}) =>
    (practiceId, {patientId}) => TreatmentsCubit(
      services,
      plans,
      practiceId: practiceId,
      newId: newId,
      patientId: patientId,
    );

GoRoute treatmentRoutes({
  required CreateTreatments create,
  required PatientRepository patients,
  required PracticeRepository practices,
  required DateTime Function() now,
}) {
  Widget scope(
    Widget Function(BuildContext context, String practiceId) builder,
  ) => PracticeScope(
    practices: practices,
    permission: Permission.odontogram,
    builder: builder,
  );

  GoRoute page(
    String path,
    Widget Function(Map<String, String> parameters) child, {
    List<RouteBase> routes = const [],
  }) => GoRoute(
    path: path,
    builder: (_, state) => scope(
      (_, practiceId) => BlocProvider(
        key: ValueKey(state.pathParameters['patientId']),
        create: (_) =>
            create(practiceId, patientId: state.pathParameters['patientId']),
        child: child(state.pathParameters),
      ),
    ),
    routes: routes,
  );

  return page(
    Routes.treatments,
    (_) => const TreatmentsPage(),
    routes: [
      page(
        'catalog',
        (_) => const TreatmentsPage(view: TreatmentsView.catalog),
      ),
      page('done', (_) => const TreatmentsPage(view: TreatmentsView.done)),
      page(
        'plans',
        (_) => const TreatmentsPage(view: TreatmentsView.plans),
        routes: [
          page(
            ':planId',
            (parameters) => PlanPage(planId: parameters['planId']!),
            routes: [
              page(
                ':itemId',
                (parameters) => ItemPage(
                  planId: parameters['planId']!,
                  itemId: parameters['itemId']!,
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: 'patients',
        builder: (_, _) => scope(
          (context, practiceId) => BlocProvider(
            create: (_) =>
                PatientListCubit(patients, practiceId: practiceId, now: now),
            child: PatientChooserPage(
              title: context.l10n.newPlan,
              parent: (
                label: context.l10n.treatmentPlans,
                current: context.l10n.newPlan,
                onOpen: () => context.go(Routes.plans),
              ),
              onChosen: (patient) => context.go(Routes.plansOf(patient.id)),
            ),
          ),
        ),
        routes: [
          page(
            ':patientId',
            (parameters) =>
                PatientPlansPage(patientId: parameters['patientId']!),
          ),
        ],
      ),
    ],
  );
}

/// The plans in the record of a patient.
PatientTab treatmentsTab(CreateTreatments create) => PatientTab(
  permission: Permission.odontogram,
  label: (l10n) => l10n.navTreatments,
  builder: (_, practiceId, patientId) => BlocProvider(
    create: (_) => create(practiceId, patientId: patientId),
    child: Builder(
      builder: (context) => PlanList(
        patientId: patientId,
        onOpen: (id) => context.go(Routes.plan(id)),
      ),
    ),
  ),
);

/// For the chart: the treatments of the chosen tooth.
Widget Function(
  String practiceId,
  String patientId,
  Tooth tooth,
  Set<ToothSurface> surfaces,
)
toothCare(CreateTreatments create) =>
    (practiceId, patientId, tooth, surfaces) => BlocProvider(
      create: (_) => create(practiceId, patientId: patientId),
      child: ToothCare(patientId: patientId, tooth: tooth, surfaces: surfaces),
    );

/// For a consultation: what remains to do for its patient.
Widget Function(
  String practiceId,
  String patientId,
  ValueChanged<String> onDone,
)
careToDo(CreateTreatments create) =>
    (practiceId, patientId, onDone) => BlocProvider(
      create: (_) => create(practiceId, patientId: patientId),
      child: CareToDo(onDone: onDone),
    );
