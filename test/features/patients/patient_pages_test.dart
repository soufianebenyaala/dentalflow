import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/domain/patient_summary.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app.dart';
import '../../support/fake_patients.dart';
import '../../support/fakes.dart';

void main() {
  setUpAll(loadFonts);

  Finder field(String label) => find.descendant(
    of: find
        .ancestor(of: find.text(label), matching: find.byType(Column))
        .first,
    matching: find.byType(EditableText),
  );
  Finder required(String label) => field('$label *');

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  for (final size in [phone, laptop]) {
    group('${size.width.toInt()} px', () {
      testWidgets('finds, filters and opens a patient', (tester) async {
        final app = TestApp(patients: FakePatients([amira, yassine]));
        await app.pump(tester, size: size, location: Routes.patients);
        expect(find.text('Amira Ben Salah'), findsOneWidget);
        expect(find.text('Allergie : Pénicilline'), findsOneWidget);

        await tester.enterText(find.byType(EditableText), 'trabélsi');
        await tester.pumpAndSettle();
        expect(find.text('Amira Ben Salah'), findsNothing);
        await tester.enterText(find.byType(EditableText), 'nobody');
        await tester.pumpAndSettle();
        expect(find.text('Aucun patient trouvé'), findsOneWidget);
        await tester.enterText(find.byType(EditableText), '');
        await tester.pumpAndSettle();
        await tap(tester, 'Enfants');
        expect(find.text('Amira Ben Salah'), findsNothing);
        await tap(tester, 'Tous');

        await tap(tester, 'Amira Ben Salah');
        expect(find.text('34 ans, dossier \u2066P-0118\u2069'), findsOneWidget);
        expect(find.textContaining('Préférer un macrolide'), findsOneWidget);
        expect(find.text('6 mai 1992'), findsOneWidget);
      });

      testWidgets('creates a patient in three steps', (tester) async {
        final app = TestApp(patients: FakePatients([amira]));
        await app.pump(tester, size: size, location: Routes.patients);
        if (size == phone) {
          await tester.tap(find.byTooltip('Ajouter un patient'));
          await tester.pumpAndSettle();
        } else {
          await tap(tester, 'Ajouter un patient');
        }
        await tap(tester, 'Continuer');
        expect(find.text('Ce champ est obligatoire'), findsNWidgets(3));

        await tester.enterText(required('Nom et prénom'), 'Rim Gharbi');
        await tester.enterText(required('Date de naissance'), '01/02/1990');
        await tester.enterText(required('Téléphone'), '20 000 118');
        await tester.pumpAndSettle();
        // The phone of Amira: a warning, not a refusal.
        expect(find.text('Une fiche ressemblante existe'), findsOneWidget);
        await tap(tester, 'Continuer');
        await tap(tester, 'Latex');
        await tap(tester, 'Continuer');
        expect(find.text('Prêt à enregistrer'), findsOneWidget);
        await tap(tester, 'Créer la fiche');

        expect(app.patients.saved.single.knownAllergies, {KnownAllergy.latex});
        expect(find.text('Rim Gharbi'), findsWidgets);
        expect(find.text('Allergie : Latex'), findsOneWidget);
        expect(find.textContaining('numéro après'), findsOneWidget);
      });

      testWidgets('changes a patient', (tester) async {
        final app = TestApp(patients: FakePatients([amira]));
        await app.pump(tester, size: size, location: Routes.patient('amira'));
        if (size == phone) {
          await tester.tap(find.byTooltip('Modifier la fiche'));
          await tester.pumpAndSettle();
        } else {
          await tap(tester, 'Modifier');
        }
        await tester.enterText(required('Téléphone'), '98 111 222');
        await tap(tester, 'Enregistrer');
        expect(app.patients.saved.single.phone, '98 111 222');
        expect(app.patients.saved.single.knownAllergies, {
          KnownAllergy.penicillin,
        });
        expect(find.text('\u206698 111 222\u2069'), findsOneWidget);
      });
    });
  }

  testWidgets('a failure to save keeps what was typed', (tester) async {
    final app = TestApp(patients: FakePatients([amira]));
    app.patients.answer = const Err(StorageFailure('full'));
    await app.pump(tester, location: Routes.editPatient('amira'));
    await tester.enterText(required('Nom et prénom'), 'Amira Salah');
    await tap(tester, 'Enregistrer');
    expect(find.text('Amira Salah'), findsOneWidget);
    expect(find.text('Enregistrer'), findsOneWidget);
  });

  testWidgets('amounts are hidden without the billing permission', (
    tester,
  ) async {
    final practices = FakePractices(local: const [sousse])
      ..permissions = {Permission.patients};
    await TestApp(
      practices: practices,
      patients: FakePatients([amira]),
    ).pump(tester, size: laptop, location: Routes.patients);
    expect(find.text('Amira Ben Salah'), findsOneWidget);
    expect(find.text('Reste à payer'), findsNothing);
  });

  testWidgets('patients are hidden without the permission', (tester) async {
    final practices = FakePractices(local: const [sousse])
      ..permissions = {Permission.agenda};
    await TestApp(
      practices: practices,
      patients: FakePatients([amira]),
    ).pump(tester, location: Routes.patients);
    expect(find.text('Accès non autorisé'), findsOneWidget);
    expect(find.text('Amira Ben Salah'), findsNothing);
  });

  testWidgets('not having asked about allergies is shown', (tester) async {
    await TestApp(
      patients: FakePatients(const [
        PatientSummary(
          patient: Patient(id: 'x', fullName: 'Zied'),
        ),
      ]),
    ).pump(tester, location: Routes.patient('x'));
    expect(find.text('Allergies non renseignées'), findsOneWidget);
  });

  testWidgets('an unknown patient says so', (tester) async {
    await pumpApp(tester, location: Routes.patient('gone'));
    expect(find.text('Fiche introuvable'), findsOneWidget);
  });

  testWidgets('the table is given by pages', (tester) async {
    await TestApp(
      patients: FakePatients([
        for (var i = 10; i < 22; i++)
          PatientSummary(
            patient: Patient(id: '$i', fullName: 'Patient $i'),
          ),
      ]),
    ).pump(tester, size: laptop, location: Routes.patients);
    expect(find.text('\u20661 - 10 / 12\u2069'), findsOneWidget);
    await tap(tester, 'Suivant');
    expect(find.text('Patient 21'), findsOneWidget);
    expect(find.text('Patient 10'), findsNothing);
  });

  testWidgets('every page fits in Arabic with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    for (final location in [
      Routes.patients,
      Routes.newPatient,
      Routes.patient('amira'),
    ]) {
      await TestApp(
        settings: const DeviceSettings(language: AppLanguage.arabic),
        patients: FakePatients([amira, yassine]),
      ).pump(tester, location: location);
      expect(tester.takeException(), isNull, reason: location);
    }
  });
}
