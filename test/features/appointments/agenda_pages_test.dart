import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app.dart';
import '../../support/fake_appointments.dart';
import '../../support/fake_patients.dart';

void main() {
  setUpAll(loadFonts);

  // 10:24 in Tunis on Monday 11 January 2027.
  final now = DateTime.utc(2027, 1, 11, 9, 24);

  TestApp app({DeviceSettings? settings}) => TestApp(
    settings: settings ?? const DeviceSettings(language: AppLanguage.french),
    patients: FakePatients([amira, yassine]),
    appointments: FakeAppointments([
      visit('a1', 'Amira Ben Salah', 10, 30, reason: 'Soin de carie'),
      visit('a2', 'Yassine Trabelsi', 9, 0, status: AppointmentStatus.done),
      visit('a3', 'Rim Ayari', 14, 0, day: 12, dentist: 'd2'),
    ]),
  )..now = now;

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder.last);
    await tester.tap(finder.last);
    await tester.pumpAndSettle();
  }

  testWidgets('the day on mobile, up to the end of a visit', (tester) async {
    final test = app();
    await test.pump(tester, location: Routes.agenda);
    expect(find.text('Janvier 2027'), findsOneWidget);
    expect(find.text('2 rendez-vous, 1 h 30 min de soins'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('\u206610:24\u2069'), findsOneWidget);
    expect(find.text('Rim Ayari'), findsNothing);

    await tap(tester, find.text('Amira Ben Salah'));
    expect(find.text('Allergie : Pénicilline'), findsOneWidget);
    await tap(tester, find.text('Changer le statut'));
    await tap(tester, find.text('En salle d’attente'));
    expect(test.appointments.byId('a1').status, AppointmentStatus.waiting);

    await tap(tester, find.text('Annuler'));
    await tap(tester, find.text('Cabinet indisponible'));
    await tap(tester, find.text('Annuler le rendez-vous'));
    expect(test.appointments.byId('a1').cancelReason, CancelReason.practice);
    expect(find.text('Déplacer'), findsNothing);
  });

  testWidgets('another day, then the week on mobile', (tester) async {
    await app().pump(tester, location: Routes.agenda);
    await tap(tester, find.text('12'));
    expect(find.text('Rim Ayari'), findsOneWidget);
    await tap(tester, find.byTooltip('Semaine'));
    expect(find.text('11 au 16 janvier'), findsOneWidget);
    expect(find.text('Amira'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('plans an appointment from the record of a patient', (
    tester,
  ) async {
    final test = app();
    await test.pump(tester, location: Routes.patient('amira'));
    await tap(tester, find.text('Planifier'));
    expect(find.text('Amira Ben Salah'), findsOneWidget);
    await tap(tester, find.text('Confirmer le rendez-vous'));
    expect(find.text('Choisissez une heure'), findsOneWidget);

    await tap(tester, find.text('Contrôle'));
    await tap(tester, find.text('30 min'));
    // The slot of 10:30 is taken, and the morning is partly over.
    expect(find.text('\u206610:30\u2069'), findsNothing);
    await tap(tester, find.text('\u206614:00\u2069'));
    await tap(tester, find.text('Confirmer le rendez-vous'));

    final saved = test.appointments.byId('new-0');
    expect(saved.start, DateTime.utc(2027, 1, 11, 14));
    expect(saved.durationMinutes, 30);
    expect(saved.reason, 'Contrôle');
    expect(find.text('Planifié'), findsOneWidget);
  });

  testWidgets('a clash is shown and allowed', (tester) async {
    final test = app();
    await test.pump(
      tester,
      location: Routes.newAppointment(
        patientId: 'yassine',
        start: DateTime.utc(2027, 1, 11, 10, 45),
      ),
    );
    expect(find.text('Ce créneau en chevauche un autre'), findsOneWidget);
    await tap(tester, find.text('Confirmer le rendez-vous'));
    expect(test.appointments.all, hasLength(4));
  });

  testWidgets('the appointments are in the record of the patient', (
    tester,
  ) async {
    await app().pump(tester, location: Routes.patient('amira'));
    await tap(tester, find.text('Rendez-vous'));
    expect(find.text('11 janvier 2027'), findsOneWidget);
  });

  testWidgets('the desktop week: details, filter and views', (tester) async {
    final test = app();
    await test.pump(tester, size: laptop, location: Routes.agenda);
    expect(find.text('11 au 16 janvier 2027'), findsOneWidget);
    await tap(tester, find.text('Amira Ben Salah'));
    expect(find.text('\u206610:30\u2069 à \u206611:15\u2069'), findsOneWidget);
    await tap(tester, find.text('Confirmé'));
    expect(test.appointments.byId('a1').status, AppointmentStatus.confirmed);

    await tap(tester, find.text('Dr Sami Rezgui'));
    expect(find.text('Rim Ayari'), findsOneWidget);
    expect(find.text('Amira Ben Salah'), findsNothing);
    await tap(tester, find.text('Mois'));
    expect(find.textContaining('Rim Ayari'), findsOneWidget);
    await tap(tester, find.text('Liste'));
    expect(find.text('Mardi 12 janvier'), findsOneWidget);
  });

  testWidgets('drag moves to the nearest step', (tester) async {
    final test = app();
    await test.pump(tester, size: laptop, location: Routes.agenda);
    final block = find.text('Amira Ben Salah');
    // One day later and one hour down.
    final width =
        tester.getCenter(find.text('12')).dx -
        tester.getCenter(find.text('11')).dx;
    await tester.drag(block, Offset(width, 58), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(
      test.appointments.byId('a1').start,
      DateTime.utc(2027, 1, 12, 11, 30),
    );
  });

  testWidgets('a move that cannot be saved says so', (tester) async {
    final test = app();
    test.appointments.answer = const Err(StorageFailure('full'));
    await test.pump(tester, size: laptop, location: Routes.agenda);
    await tester.drag(
      find.text('Amira Ben Salah'),
      const Offset(0, 58),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Les données locales n’ont pas pu être enregistrées.'),
      findsOneWidget,
    );
    expect(test.appointments.byId('a1').start.hour, 10);
  });

  testWidgets('every page fits in Arabic with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    for (final (size, location) in [
      (phone, Routes.agenda),
      (phone, Routes.appointment('a1')),
      (phone, Routes.newAppointment(patientId: 'amira')),
      (const Size(900, 700), Routes.agenda),
    ]) {
      await app(settings: const DeviceSettings(language: AppLanguage.arabic))
          .pump(tester, size: size, location: location);
      expect(tester.takeException(), isNull, reason: location);
    }
  });
}
