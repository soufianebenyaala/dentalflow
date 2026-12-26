import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/core/documents/document_output.dart';
import 'package:dentalflow/features/billing/domain/invoice_repository.dart';
import 'package:dentalflow/features/billing/presentation/cubit/billing_cubit.dart';
import 'package:dentalflow/features/billing/presentation/cubit/invoice_editor_cubit.dart';
import 'package:dentalflow/features/billing/presentation/pages/invoice_editor_page.dart';
import 'package:dentalflow/features/billing/presentation/pages/invoices_page.dart';
import 'package:dentalflow/features/billing/presentation/pages/payments_page.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/patients/presentation/pages/patient_page.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/widgets/practice_scope.dart';
import 'package:dentalflow/features/treatments/domain/treatment_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

typedef CreateBilling = BillingCubit Function(String practiceId);

/// One page for a list and one of its entries: opening another entry keeps the
/// place in the list. The routes are therefore side by side, and `BackTo` gives
/// the back button of the system its way.
Page<void> _page(
  String name,
  PracticeRepository practices,
  CreateBilling create,
  Widget child,
) => MaterialPage(
  key: ValueKey(name),
  child: PracticeScope(
    practices: practices,
    permission: Permission.billing,
    builder: (_, practiceId) =>
        BlocProvider(create: (_) => create(practiceId), child: child),
  ),
);

List<GoRoute> invoiceRoutes({
  required CreateBilling create,
  required InvoiceRepository invoices,
  required ServiceRepository services,
  required PatientRepository patients,
  required PracticeRepository practices,
  required DocumentOutput output,
  required String Function() newId,
  required DateTime Function() now,
}) {
  Page<void> list(GoRouterState state) => _page(
    'invoices',
    practices,
    create,
    InvoicesPage(output: output, invoiceId: state.pathParameters['invoiceId']),
  );

  Widget editor(GoRouterState state) => PracticeScope(
    practices: practices,
    permission: Permission.billing,
    builder: (_, practiceId) => BlocProvider(
      key: ValueKey(state.uri),
      create: (_) => InvoiceEditorCubit(
        invoices,
        patients: patients,
        services: services,
        practiceId: practiceId,
        newId: newId,
        now: now,
        id: state.pathParameters['invoiceId'],
        patientId: state.uri.queryParameters['patient'],
        planId: state.uri.queryParameters['plan'],
      ),
      child: const InvoiceEditorPage(),
    ),
  );

  return [
    GoRoute(
      path: Routes.invoices,
      pageBuilder: (_, state) => list(state),
      routes: [
        GoRoute(path: 'new', builder: (_, state) => editor(state)),
        GoRoute(path: ':invoiceId/edit', builder: (_, state) => editor(state)),
      ],
    ),
    GoRoute(
      path: '${Routes.invoices}/:invoiceId',
      pageBuilder: (_, state) => list(state),
    ),
  ];
}

List<GoRoute> paymentRoutes({
  required CreateBilling create,
  required PracticeRepository practices,
  required DocumentOutput output,
}) {
  Page<void> list(GoRouterState state) => _page(
    'payments',
    practices,
    create,
    PaymentsPage(output: output, paymentId: state.pathParameters['paymentId']),
  );

  return [
    GoRoute(path: Routes.payments, pageBuilder: (_, state) => list(state)),
    GoRoute(
      path: '${Routes.payments}/:paymentId',
      pageBuilder: (_, state) => list(state),
    ),
  ];
}

/// The invoices in the record of a patient.
PatientTab invoicesTab(CreateBilling create) => PatientTab(
  permission: Permission.billing,
  label: (l10n) => l10n.navInvoices,
  builder: (_, practiceId, patientId) => BlocProvider(
    create: (_) => create(practiceId),
    child: PatientInvoices(patientId),
  ),
);
