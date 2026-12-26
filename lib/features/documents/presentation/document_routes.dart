import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/core/documents/document_output.dart';
import 'package:dentalflow/core/documents/file_source.dart';
import 'package:dentalflow/features/documents/domain/document_repository.dart';
import 'package:dentalflow/features/documents/presentation/cubit/documents_cubit.dart';
import 'package:dentalflow/features/documents/presentation/pages/documents_page.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/patients/presentation/cubit/patient_list_cubit.dart';
import 'package:dentalflow/features/patients/presentation/pages/patient_chooser_page.dart';
import 'package:dentalflow/features/patients/presentation/pages/patient_page.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/widgets/practice_scope.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

typedef CreateDocuments = DocumentsCubit Function(
  String practiceId,
  String patientId,
);

GoRoute documentRoutes({
  required CreateDocuments create,
  required DocumentRepository documents,
  required PatientRepository patients,
  required PracticeRepository practices,
  required DocumentOutput output,
  required FileSource source,
  required DateTime Function() now,
}) {
  Widget scope(
    Widget Function(BuildContext context, String practiceId) builder,
  ) => PracticeScope(
    practices: practices,
    permission: Permission.patients,
    builder: builder,
  );

  // One page for the list and one document: opening another one keeps the
  // place in the list.
  Page<void> page(GoRouterState state) {
    final patientId = state.pathParameters['patientId']!;
    return MaterialPage(
      key: ValueKey('documents-$patientId'),
      child: scope(
        (_, practiceId) => BlocProvider(
          key: ValueKey(patientId),
          create: (_) => create(practiceId, patientId),
          child: DocumentsPage(
            patientId: patientId,
            documentId: state.pathParameters['documentId'],
            documents: documents,
            output: output,
            source: source,
          ),
        ),
      ),
    );
  }

  return GoRoute(
    path: Routes.documents,
    builder: (_, _) => scope(
      (context, practiceId) => BlocProvider(
        create: (_) =>
            PatientListCubit(patients, practiceId: practiceId, now: now),
        child: PatientChooserPage(
          title: context.l10n.navDocuments,
          onChosen: (patient) => context.go(Routes.documentsOf(patient.id)),
        ),
      ),
    ),
    routes: [
      GoRoute(path: ':patientId', pageBuilder: (_, state) => page(state)),
      GoRoute(
        path: ':patientId/:documentId',
        pageBuilder: (_, state) => page(state),
      ),
    ],
  );
}

/// The documents in the record of a patient.
PatientTab documentsTab(
  CreateDocuments create,
  DocumentRepository documents,
  FileSource source,
) => PatientTab(
  permission: Permission.patients,
  label: (l10n) => l10n.navDocuments,
  builder: (_, practiceId, patientId) => BlocProvider(
    create: (_) => create(practiceId, patientId),
    child: PatientDocuments(
      patientId: patientId,
      documents: documents,
      source: source,
    ),
  ),
);
