import 'dart:async';
import 'dart:io';

import 'package:dentalflow/app/app.dart';
import 'package:dentalflow/app/router/app_router.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/core/sync/sync_cubit.dart';
import 'package:dentalflow/core/sync/sync_status.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/session_cubit.dart';
import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:dentalflow/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_activity.dart';
import 'fake_appointments.dart';
import 'fake_consultations.dart';
import 'fake_documents.dart';
import 'fake_inventory.dart';
import 'fake_invoices.dart';
import 'fake_odontogram.dart';
import 'fake_patients.dart';
import 'fake_prescriptions.dart';
import 'fake_settings.dart';
import 'fake_staff.dart';
import 'fake_sync.dart';
import 'fake_treatments.dart';
import 'fakes.dart';

class MemorySettingsRepository implements DeviceSettingsRepository {
  MemorySettingsRepository([this.settings = const DeviceSettings()]);

  DeviceSettings settings;

  @override
  DeviceSettings read() => settings;

  @override
  Future<void> save(DeviceSettings settings) async => this.settings = settings;
}

const phone = Size(390, 844);
const laptop = Size(1440, 900);

/// Real fonts, so that text takes its real width.
Future<void> loadFonts() async {
  for (final (family, prefix) in [
    ('Plus Jakarta Sans', 'PlusJakartaSans'),
    ('IBM Plex Sans Arabic', 'IBMPlexSansArabic'),
  ]) {
    final loader = FontLoader(family);
    for (final file in Directory('assets/fonts').listSync().whereType<File>()) {
      if (file.path.contains(prefix) && file.path.endsWith('.ttf')) {
        loader.addFont(
          file.readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
        );
      }
    }
    await loader.load();
  }
}

/// The application over fakes. By default a dentist is already signed in.
class TestApp {
  TestApp({
    FakeAuth? auth,
    FakePractices? practices,
    FakePatients? patients,
    FakeAppointments? appointments,
    FakeConsultations? consultations,
    FakeOdontogram? odontogram,
    FakeTreatments? treatments,
    FakePrescriptions? prescriptions,
    FakeDocuments? documents,
    FakeInvoices? invoices,
    FakeInventory? inventory,
    FakeActivity? activity,
    FakeStaff? staff,
    this.settings = const DeviceSettings(language: AppLanguage.french),
  }) : patients = patients ?? FakePatients(),
       appointments = appointments ?? FakeAppointments(),
       consultations = consultations ?? FakeConsultations(),
       prescriptions = prescriptions ?? FakePrescriptions(),
       invoices = invoices ?? FakeInvoices(),
       inventory = inventory ?? FakeInventory(),
       activity = activity ?? FakeActivity(),
       staff = staff ?? FakeStaff(members: designTeam),
       documents = documents ?? FakeDocuments(),
       treatments = treatments ?? FakeTreatments(),
       odontogram = odontogram ?? FakeOdontogram(),
       auth = auth ?? FakeAuth(remembered: doctor),
       practices = practices ?? FakePractices(local: const [tunis]);

  final FakeAuth auth;
  final FakePractices practices;
  final DeviceSettings settings;
  final FakePatients patients;
  final FakeAppointments appointments;
  final FakeConsultations consultations;
  final FakeOdontogram odontogram;
  final FakeTreatments treatments;
  final FakePrescriptions prescriptions;
  final FakeDocuments documents;
  final FakeInvoices invoices;
  final FakeInventory inventory;
  final FakeActivity activity;
  final FakeStaff staff;
  final fileSource = FakeSource();
  final output = FakeOutput();
  final codes = FakeCodes();
  final biometrics = FakeBiometrics();
  final practiceSettings = FakePracticeSettings();
  final storage = FakeStorage();
  final syncOverview = FakeSyncOverview();
  final workspace = FakeWorkspace();
  final statuses = StreamController<SyncStatus>.broadcast();
  DateTime now = DateTime(2026, 12, 26, 9);

  late final session = SessionCubit(
    auth: auth,
    workspace: workspace,
    practices: practices,
    codes: codes,
    biometrics: biometrics,
    lockAfter: () => const Duration(minutes: 5),
    now: () => now,
  );

  Future<void> pump(
    WidgetTester tester, {
    Size size = phone,
    String location = Routes.home,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    final settingsCubit = SettingsCubit(MemorySettingsRepository(settings));
    final syncCubit = SyncCubit(statuses.stream, workspace.synchronize);
    var ids = 0;
    final router = createRouter(
      RouterDependencies(
        session: session,
        auth: auth,
        practices: practices,
        patients: patients,
        appointments: appointments,
        consultations: consultations,
        odontogram: odontogram,
        services: treatments,
        plans: treatments,
        prescriptions: prescriptions,
        medications: prescriptions,
        documents: documents,
        invoices: invoices,
        inventory: inventory,
        activity: activity,
        staff: staff,
        settings: practiceSettings,
        storage: storage,
        syncOverview: syncOverview,
        fileSource: fileSource,
        output: output,
        now: () => now,
        newId: () => 'new-${ids++}',
      ),
      initialLocation: location,
    );
    // Not awaited: their streams live in the fake time of the test, which has
    // stopped by then.
    addTearDown(() {
      unawaited(settingsCubit.close());
      unawaited(syncCubit.close());
      unawaited(session.close());
      unawaited(statuses.close());
    });
    addTearDown(router.dispose);
    await session.start();
    await tester.pumpWidget(
      DentalFlowApp(
        router: router,
        settingsCubit: settingsCubit,
        sessionCubit: session,
        syncCubit: syncCubit,
      ),
    );
    await tester.pumpAndSettle();
  }
}

Future<void> pumpApp(
  WidgetTester tester, {
  Size size = phone,
  DeviceSettings settings = const DeviceSettings(language: AppLanguage.french),
  String location = Routes.home,
}) => TestApp(settings: settings).pump(tester, size: size, location: location);
