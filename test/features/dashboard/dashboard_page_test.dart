import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app.dart';
import '../../support/design_day.dart';
import '../../support/fake_activity.dart';
import '../../support/fake_appointments.dart';
import '../../support/fake_inventory.dart';
import '../../support/fake_invoices.dart';
import '../../support/fake_patients.dart';

const _desktop = Size(1440, 1000);

TestApp _build({
  List<Appointment>? appointments,
  AppLanguage language = AppLanguage.french,
}) => TestApp(
  appointments: FakeAppointments(appointments ?? designAppointments),
  patients: FakePatients([amira, yassine]),
  invoices: FakeInvoices(all: designInvoices),
  inventory: FakeInventory(designProducts),
  activity: FakeActivity(designActivity),
  settings: DeviceSettings(language: language),
)..now = designNow;

void main() {
  setUpAll(loadFonts);

  testWidgets('phone: the next patient, the numbers and the news', (
    tester,
  ) async {
    await _build().pump(tester);
    expect(find.text('Bonjour, Dr Ferchichi'), findsOneWidget);
    expect(find.textContaining('10:30'), findsOneWidget);
    expect(find.text('Amira Ben Salah'), findsOneWidget);
    expect(find.textContaining('Allergie'), findsOneWidget);
    expect(find.text('2 terminés'), findsOneWidget);
    expect(find.text('3 produits à commander'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Paiement reçu'), 200);
    expect(find.text('Radiographie ajoutée'), findsOneWidget);
    expect(find.textContaining('09:50'), findsOneWidget);
  });

  testWidgets('begins the consultation of the next patient', (tester) async {
    final app = _build();
    await app.pump(tester);
    await tester.tap(find.text('Commencer la consultation'));
    await tester.pumpAndSettle();
    expect(find.text('Bonjour, Dr Ferchichi'), findsNothing);
  });

  testWidgets('desktop: the day, the week and the money', (tester) async {
    await _build().pump(tester, size: _desktop);
    expect(find.text('Walid Mejri'), findsWidgets);
    expect(find.text('Semaine du 11 au 16 janvier'), findsOneWidget);
    expect(find.text('Recettes'), findsOneWidget);
    expect(find.text('Paiements en attente'), findsOneWidget);
    expect(find.text('Depuis le 6 janvier'), findsOneWidget);
    await tester.tap(find.text('Rapports').last);
    await tester.pumpAndSettle();
    expect(find.text('Recettes'), findsNothing);
  });

  testWidgets('a role only sees its part', (tester) async {
    final app = _build();
    app.practices.permissions = {Permission.agenda, Permission.patients};
    await app.pump(tester, size: _desktop);
    expect(find.text('Ouvrir le rendez-vous'), findsOneWidget);
    for (final hidden in [
      'Commencer la consultation',
      'Recettes',
      'Factures ouvertes',
      'Paiements en attente',
      'Paiement reçu',
      '3 produits à commander',
    ]) {
      expect(find.text(hidden), findsNothing, reason: hidden);
    }
  });

  testWidgets('the end of the day has no next patient', (tester) async {
    final app = _build()..now = DateTime.utc(2027, 1, 11, 18);
    app.appointments.all = [
      for (final a in designAppointments)
        if (a.status != AppointmentStatus.waiting) a,
    ];
    await app.pump(tester);
    expect(find.text('Plus de rendez-vous aujourd’hui'), findsOneWidget);
    expect(find.text('À venir'), findsNothing);
  });

  testWidgets('an empty practice is welcomed without numbers missing', (
    tester,
  ) async {
    await TestApp().pump(tester, size: _desktop);
    expect(tester.takeException(), isNull);
    expect(find.text('Aucun paiement en attente.'), findsOneWidget);
  });

  testWidgets('Arabic with large text fits', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    for (final size in [phone, _desktop]) {
      await _build(language: AppLanguage.arabic)
          .pump(tester, size: size, location: Routes.home);
      expect(tester.takeException(), isNull, reason: '$size');
    }
  });
}
