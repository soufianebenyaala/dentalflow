import 'dart:async';

import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/router/session_redirect.dart';
import 'package:dentalflow/app/shell/app_shell.dart';
import 'package:dentalflow/app/shell/section.dart';
import 'package:dentalflow/app/shell/section_pages.dart';
import 'package:dentalflow/app/shell/top_bar/top_bar.dart';
import 'package:dentalflow/app/shell/top_bar/top_bar_cubits.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/documents/document_output.dart';
import 'package:dentalflow/core/documents/file_source.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/appointments/domain/appointment_repository.dart';
import 'package:dentalflow/features/appointments/presentation/appointment_routes.dart';
import 'package:dentalflow/features/authentication/domain/auth_repository.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/auth_form_cubit.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/session_cubit.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/unlock_cubit.dart';
import 'package:dentalflow/features/authentication/presentation/pages/auth_pages.dart';
import 'package:dentalflow/features/authentication/presentation/pages/entry_pages.dart';
import 'package:dentalflow/features/authentication/presentation/pages/unlock_page.dart';
import 'package:dentalflow/features/billing/domain/invoice_repository.dart';
import 'package:dentalflow/features/billing/presentation/billing_routes.dart';
import 'package:dentalflow/features/billing/presentation/cubit/billing_cubit.dart';
import 'package:dentalflow/features/dashboard/domain/activity.dart';
import 'package:dentalflow/features/dashboard/presentation/dashboard_routes.dart';
import 'package:dentalflow/features/documents/domain/document_repository.dart';
import 'package:dentalflow/features/documents/presentation/cubit/documents_cubit.dart';
import 'package:dentalflow/features/documents/presentation/document_routes.dart';
import 'package:dentalflow/features/inventory/domain/inventory_repository.dart';
import 'package:dentalflow/features/inventory/presentation/inventory_routes.dart';
import 'package:dentalflow/features/medical_records/domain/consultation_repository.dart';
import 'package:dentalflow/features/medical_records/presentation/medical_records_routes.dart';
import 'package:dentalflow/features/odontogram/domain/odontogram_repository.dart';
import 'package:dentalflow/features/odontogram/presentation/odontogram_routes.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/patients/presentation/patient_routes.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/cubit/setup_cubit.dart';
import 'package:dentalflow/features/practice/presentation/pages/setup_page.dart';
import 'package:dentalflow/features/prescriptions/domain/prescription_repository.dart';
import 'package:dentalflow/features/prescriptions/presentation/prescription_routes.dart';
import 'package:dentalflow/features/reports/presentation/reports_route.dart';
import 'package:dentalflow/features/settings/domain/local_storage.dart';
import 'package:dentalflow/features/settings/domain/practice_settings.dart';
import 'package:dentalflow/features/settings/presentation/settings_routes.dart';
import 'package:dentalflow/features/staff/domain/staff_repository.dart';
import 'package:dentalflow/features/staff/presentation/staff_route.dart';
import 'package:dentalflow/features/synchronization/domain/sync_overview.dart';
import 'package:dentalflow/features/synchronization/presentation/sync_routes.dart';
import 'package:dentalflow/features/treatments/domain/treatment_repository.dart';
import 'package:dentalflow/features/treatments/presentation/treatment_routes.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// What the pages need to build their cubits.
class RouterDependencies {
  const RouterDependencies({
    required this.session,
    required this.auth,
    required this.practices,
    required this.patients,
    required this.appointments,
    required this.consultations,
    required this.odontogram,
    required this.services,
    required this.plans,
    required this.prescriptions,
    required this.documents,
    required this.invoices,
    required this.inventory,
    required this.activity,
    required this.staff,
    required this.settings,
    required this.storage,
    required this.syncOverview,
    required this.fileSource,
    required this.medications,
    required this.output,
    required this.newId,
    required this.now,
  });

  final SessionCubit session;
  final AuthRepository auth;
  final PracticeRepository practices;
  final PatientRepository patients;
  final AppointmentRepository appointments;
  final ConsultationRepository consultations;
  final OdontogramRepository odontogram;
  final ServiceRepository services;
  final TreatmentPlanRepository plans;
  final PrescriptionRepository prescriptions;
  final DocumentRepository documents;
  final InvoiceRepository invoices;
  final InventoryRepository inventory;
  final ActivityRepository activity;
  final StaffRepository staff;
  final PracticeSettingsRepository settings;
  final LocalStorageRepository storage;
  final SyncOverviewRepository syncOverview;
  final FileSource fileSource;
  final MedicationRepository medications;
  final DocumentOutput output;
  final String Function() newId;
  final DateTime Function() now;
}

/// Pages are changed with `go`, never `push`: a pushed page stays on top when the
/// session changes, so it would stay visible over the lock.
GoRouter createRouter(
  RouterDependencies dependencies, {
  String initialLocation = Routes.home,
}) {
  final session = dependencies.session;
  final rootNavigator = GlobalKey<NavigatorState>();

  String? memberName() => switch (session.state) {
    SessionReady(:final current) => current.displayName,
    _ => null,
  };

  final odontogram = createOdontogram(
    odontogram: dependencies.odontogram,
    patients: dependencies.patients,
    newId: dependencies.newId,
    now: dependencies.now,
  );

  final treatments = createTreatments(
    services: dependencies.services,
    plans: dependencies.plans,
    newId: dependencies.newId,
  );

  DocumentsCubit documents(String practiceId, String patientId) =>
      DocumentsCubit(
        dependencies.documents,
        dependencies.patients,
        practiceId: practiceId,
        patientId: patientId,
        newId: dependencies.newId,
        now: dependencies.now,
      );

  BillingCubit billing(String practiceId) => BillingCubit(
    dependencies.invoices,
    practiceId: practiceId,
    newId: dependencies.newId,
    now: dependencies.now,
  );

  GoRoute form(String path, Widget page) => GoRoute(
    path: path,
    builder: (_, _) => BlocProvider(
      create: (_) => AuthFormCubit(dependencies.auth),
      child: page,
    ),
  );

  return GoRouter(
    navigatorKey: rootNavigator,
    initialLocation: initialLocation,
    refreshListenable: _StreamListenable(session.stream),
    redirect: (context, state) => sessionRedirect(
      session.state,
      state.uri,
      desktop: Breakpoint.isDesktop(context),
    ),
    routes: [
      GoRoute(path: '/', redirect: (_, _) => Routes.home),
      GoRoute(path: Routes.splash, builder: (_, _) => const SplashPage()),
      GoRoute(path: Routes.welcome, builder: (_, _) => const WelcomePage()),
      form(Routes.login, const LoginPage()),
      form(Routes.register, const RegisterPage()),
      form(Routes.forgotPassword, const ForgotPasswordPage()),
      form(Routes.resetPassword, const ResetPasswordPage()),
      GoRoute(
        path: Routes.renewSession,
        builder: (_, state) => BlocProvider(
          create: (_) => AuthFormCubit(dependencies.auth),
          child: BlocListener<AuthFormCubit, AuthFormState>(
            listenWhen: (_, form) => form.step == AuthFormStep.done,
            listener: (context, _) => context.go(originOf(state.uri)),
            child: Builder(
              builder: (context) => LoginPage(
                knownEmail: session.account?.email,
                sessionExpired: true,
                onBack: () => context.go(originOf(state.uri)),
              ),
            ),
          ),
        ),
      ),
      GoRoute(
        path: Routes.unlock,
        builder: (_, _) => MultiBlocProvider(
          providers: [
            BlocProvider(create: (_) => UnlockCubit(session)),
            BlocProvider(create: (_) => AuthFormCubit(dependencies.auth)),
          ],
          child: const UnlockPage(),
        ),
      ),
      GoRoute(
        path: Routes.setup,
        builder: (_, _) => BlocProvider(
          create: (_) => SetupCubit(
            dependencies.practices,
            refresh: session.refreshPractices,
            newId: dependencies.newId(),
            displayName: session.account?.fullName ?? '',
          )..load(),
          child: const SetupPage(),
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, state, shell) => AppShell(
          shell: shell,
          hidesBar: Routes.hidesBar(state.uri),
          topBar: TopBar(
            practices: dependencies.practices,
            sources: TopBarSources(
              patients: dependencies.patients,
              invoices: dependencies.invoices,
              appointments: dependencies.appointments,
              inventory: dependencies.inventory,
              now: dependencies.now,
            ),
          ),
        ),
        branches: [
          for (final section in AppSection.values)
            StatefulShellBranch(
              routes: [
                if (section == AppSection.home)
                  dashboardRoute(
                    appointments: dependencies.appointments,
                    patients: dependencies.patients,
                    invoices: dependencies.invoices,
                    inventory: dependencies.inventory,
                    activity: dependencies.activity,
                    practices: dependencies.practices,
                    memberName: memberName,
                    now: dependencies.now,
                  )
                else if (section == AppSection.patients)
                  patientRoutes(
                    patients: dependencies.patients,
                    practices: dependencies.practices,
                    newId: dependencies.newId,
                    now: dependencies.now,
                    rootNavigator: rootNavigator,
                    tabs: [
                      appointmentsTab(dependencies.appointments),
                      consultationsTab(
                        dependencies.consultations,
                        dependencies.patients,
                      ),
                      odontogramTab(odontogram, toothCare(treatments)),
                      treatmentsTab(treatments),
                      prescriptionsTab(dependencies.prescriptions),
                      invoicesTab(billing),
                      documentsTab(
                        documents,
                        dependencies.documents,
                        dependencies.fileSource,
                      ),
                    ],
                  )
                else if (section == AppSection.agenda)
                  appointmentRoutes(
                    appointments: dependencies.appointments,
                    patients: dependencies.patients,
                    practices: dependencies.practices,
                    newId: dependencies.newId,
                    now: dependencies.now,
                    memberName: memberName,
                    rootNavigator: rootNavigator,
                  )
                else if (section == AppSection.odontogram)
                  odontogramRoutes(
                    create: odontogram,
                    patients: dependencies.patients,
                    practices: dependencies.practices,
                    now: dependencies.now,
                    care: toothCare(treatments),
                  )
                else if (section == AppSection.treatments)
                  treatmentRoutes(
                    create: treatments,
                    patients: dependencies.patients,
                    practices: dependencies.practices,
                    now: dependencies.now,
                  )
                else if (section == AppSection.prescriptions)
                  prescriptionRoutes(
                    prescriptions: dependencies.prescriptions,
                    medications: dependencies.medications,
                    patients: dependencies.patients,
                    practices: dependencies.practices,
                    output: dependencies.output,
                    newId: dependencies.newId,
                    now: dependencies.now,
                  )
                else if (section == AppSection.documents)
                  documentRoutes(
                    create: documents,
                    documents: dependencies.documents,
                    patients: dependencies.patients,
                    practices: dependencies.practices,
                    output: dependencies.output,
                    source: dependencies.fileSource,
                    now: dependencies.now,
                  )
                else if (section == AppSection.invoices)
                  ...invoiceRoutes(
                    create: billing,
                    invoices: dependencies.invoices,
                    services: dependencies.services,
                    patients: dependencies.patients,
                    practices: dependencies.practices,
                    output: dependencies.output,
                    newId: dependencies.newId,
                    now: dependencies.now,
                  )
                else if (section == AppSection.payments)
                  ...paymentRoutes(
                    create: billing,
                    practices: dependencies.practices,
                    output: dependencies.output,
                  )
                else if (section == AppSection.inventory)
                  ...inventoryRoutes(
                    inventory: dependencies.inventory,
                    practices: dependencies.practices,
                    output: dependencies.output,
                    newId: dependencies.newId,
                    now: dependencies.now,
                  )
                else if (section == AppSection.reports)
                  reportsRoute(
                    appointments: dependencies.appointments,
                    invoices: dependencies.invoices,
                    plans: dependencies.plans,
                    patients: dependencies.patients,
                    inventory: dependencies.inventory,
                    practices: dependencies.practices,
                    output: dependencies.output,
                    now: dependencies.now,
                  )
                else if (section == AppSection.settings) ...[
                  // Before the sections, whose path would match too.
                  syncRoute(
                    overview: dependencies.syncOverview,
                    now: dependencies.now,
                  ),
                  ...settingsRoutes(
                    session: session,
                    auth: dependencies.auth,
                    practices: dependencies.practices,
                    settings: dependencies.settings,
                    storage: dependencies.storage,
                  ),
                ] else if (section == AppSection.staff)
                  staffRoute(
                    staff: dependencies.staff,
                    practices: dependencies.practices,
                  )
                else if (section == AppSection.clinical)
                  medicalRecordsRoutes(
                    consultations: dependencies.consultations,
                    appointments: dependencies.appointments,
                    patients: dependencies.patients,
                    practices: dependencies.practices,
                    newId: dependencies.newId,
                    now: dependencies.now,
                    memberName: memberName,
                    careToDo: careToDo(treatments),
                  )
                else
                  GoRoute(
                    path: section.path,
                    builder: (_, _) => _page(section),
                  ),
              ],
            ),
        ],
      ),
    ],
    errorBuilder: (context, _) => Scaffold(
      body: DfMessageState(
        icon: DfIcons.search,
        title: context.l10n.notFoundTitle,
        body: context.l10n.notFoundBody,
        action: DfButton(
          label: context.l10n.backHome,
          kind: DfButtonKind.secondary,
          onPressed: () => context.go(Routes.home),
        ),
      ),
    ),
  );
}

Widget _page(AppSection section) => switch (section) {
  AppSection.more => const MorePage(),
  _ => PendingSectionPage(section),
};

/// Lets the router follow a cubit.
class _StreamListenable extends ChangeNotifier {
  _StreamListenable(Stream<Object?> stream) {
    _subscription = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<Object?> _subscription;

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
