import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/medical_records/domain/consultation.dart';
import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app.dart';
import '../../support/fake_appointments.dart';
import '../../support/fake_consultations.dart';
import '../../support/fake_patients.dart';

void main() {
  setUpAll(loadFonts);

  TestApp app({
    List<Consultation>? consultations,
    AppLanguage language = AppLanguage.french,
  }) => TestApp(
    settings: DeviceSettings(language: language),
    patients: FakePatients([amira, yassine]),
    appointments: FakeAppointments([
      visit('a1', 'Amira Ben Salah', 10, 30, status: AppointmentStatus.waiting),
    ]),
    consultations: FakeConsultations(consultations ?? [amiraDraft, amiraCrown]),
  )..now = DateTime.utc(2027, 1, 11, 9, 41);

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder.last);
    await tester.pumpAndSettle();
    await tester.tap(finder.last);
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.descendant(
    of: find.bySemanticsLabel(label),
    matching: find.byType(TextField),
  );

  testWidgets('from the appointment to a finalized consultation', (
    tester,
  ) async {
    final test = app(consultations: []);
    await test.pump(tester, location: Routes.appointment('a1'));
    await tap(tester, find.text('Commencer la consultation'));
    expect(test.appointments.byId('a1').status, AppointmentStatus.inProgress);
    // Opening alone creates nothing.
    expect(test.consultations.all, isEmpty);
    expect(find.text('Allergie : Pénicilline'), findsOneWidget);

    await tap(tester, find.text('Finaliser'));
    expect(find.text('Ce champ est obligatoire'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(2), 'Carie, dent 16');
    await tester.pump(const Duration(milliseconds: 500));
    expect(test.consultations.writes, 0);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(test.consultations.writes, 1);
    final saved = test.consultations.all.single;
    expect(saved.appointmentId, 'a1');
    expect(saved.dentistId, 'd1');

    await tap(tester, find.text('Phrases rapides'));
    await tap(tester, find.text('Test de vitalité positif.'));
    await tap(tester, find.text('Finaliser'));
    await tap(tester, find.text('Finaliser'));
    final done = test.consultations.all.single;
    expect(done.isFinalized, isTrue);
    expect(
      done.text(ConsultationField.examination),
      'Test de vitalité positif.',
    );
    expect(test.appointments.byId('a1').status, AppointmentStatus.done);
    expect(find.text('Historique clinique'), findsOneWidget);
  });

  testWidgets('leaving the page keeps the last words', (tester) async {
    final test = app();
    await test.pump(tester, location: Routes.consultation('c1'));
    await tester.enterText(find.byType(TextField).first, 'Dernier mot');
    await tap(tester, find.byTooltip('Retour'));
    expect(
      test.consultations.byId('c1').text(ConsultationField.symptoms),
      'Dernier mot',
    );
  });

  testWidgets('what arrives from another device joins what is typed', (
    tester,
  ) async {
    final test = app();
    await test.pump(tester, location: Routes.consultation('c1'));
    await tester.enterText(find.byType(TextField).first, 'Ici');
    test.consultations.receive(
      amiraDraft.withText(ConsultationField.notes, 'Ailleurs'),
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    final joined = test.consultations.byId('c1');
    expect(joined.text(ConsultationField.symptoms), 'Ici');
    expect(joined.text(ConsultationField.notes), 'Ailleurs');
    expect(find.text('Ailleurs'), findsOneWidget);
  });

  testWidgets('a failure to save is said and nothing is lost', (tester) async {
    final test = app();
    await test.pump(tester, location: Routes.consultation('c1'));
    test.consultations.answer = const Err(StorageFailure());
    await tester.enterText(find.byType(TextField).first, 'À garder');
    await tap(tester, find.text('Brouillon'));
    expect(
      find.text('Les données locales n’ont pas pu être enregistrées.'),
      findsOneWidget,
    );
    expect(find.text('À garder'), findsOneWidget);
  });

  testWidgets('a finalized consultation is read, then corrected', (
    tester,
  ) async {
    final test = app();
    await test.pump(tester, location: Routes.consultation('c2'));
    expect(find.byType(TextField), findsNothing);
    await tap(tester, find.text('Corriger'));
    expect(find.byType(TextField), findsWidgets);
    await tap(tester, find.text('Finaliser'));
    await tap(tester, find.text('Finaliser'));
    final correction = test.consultations.all.firstWhere(
      (c) => c.amendsId == 'c2',
    );
    expect(correction.isFinalized, isTrue);
    expect(find.text('Corrigée'), findsOneWidget);
  });

  testWidgets('the clinic shows who is in the chair and the drafts', (
    tester,
  ) async {
    final test = app();
    await test.appointments.changeStatus('a1', AppointmentStatus.inProgress);
    await test.pump(tester, location: Routes.clinical);
    expect(find.text('Au fauteuil'), findsOneWidget);
    await tap(tester, find.text('Nouvelle consultation'));
    await tap(tester, find.text('Yassine Trabelsi'));
    expect(find.text('Diagnostic *', findRichText: true), findsOneWidget);
  });

  testWidgets('a draft is deleted after a question', (tester) async {
    final test = app();
    await test.pump(tester, location: Routes.consultation('c1'));
    await tap(tester, find.byTooltip('Supprimer le brouillon'));
    await tap(tester, find.text('Supprimer le brouillon'));
    expect(test.consultations.all.single.id, 'c2');
  });

  testWidgets('three columns on desktop, with the changes', (tester) async {
    final test = app();
    test.consultations.log = Ok([
      ConsultationChange(
        kind: ChangeKind.edited,
        at: DateTime.utc(2027, 1, 11, 10, 41),
        author: 'Dr Mouna Ferchichi',
        fields: const {ConsultationField.diagnosis},
      ),
    ]);
    await test.pump(tester, size: laptop, location: Routes.consultation('c1'));
    expect(find.text('Modification : Diagnostic'), findsOneWidget);
    await tap(tester, find.text('Couronne céramique, dent 26'));
    expect(find.text('Corriger'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('in Arabic with large text, and at 900 px', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await app(language: AppLanguage.arabic)
        .pump(tester, location: Routes.consultation('c1'));
    expect(tester.takeException(), isNull);
    expect(field('الأعراض'), findsAny);
    await app(language: AppLanguage.arabic)
        .pump(tester, size: const Size(900, 900), location: Routes.clinical);
    expect(tester.takeException(), isNull);
  });
}
