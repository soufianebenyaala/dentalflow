import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/prescriptions/domain/prescription.dart';
import 'package:dentalflow/features/prescriptions/presentation/widgets/prescription_paper.dart';
import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app.dart';
import '../../support/fake_consultations.dart';
import '../../support/fake_patients.dart';
import '../../support/fake_prescriptions.dart';

void main() {
  setUpAll(loadFonts);

  TestApp app({
    List<Prescription>? all,
    AppLanguage language = AppLanguage.french,
  }) => TestApp(
    settings: DeviceSettings(language: language),
    patients: FakePatients([amira, yassine]),
    consultations: FakeConsultations([amiraDraft]),
    prescriptions: FakePrescriptions(
      all: all ?? [designPrescription],
      medications: designMedications,
    ),
  )..now = DateTime.utc(2027, 1, 11, 9, 41);

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder.last);
    await tester.pumpAndSettle();
    await tester.tap(finder.last);
    // The PDF is made outside of the fake time.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

  Finder paper(String text) => find.descendant(
    of: find.byType(PrescriptionPaper),
    matching: find.textContaining(text, findRichText: true),
  );

  testWidgets('a medication against an allergy asks twice', (tester) async {
    final test = app(all: []);
    await test.pump(tester, location: Routes.newPrescription());
    await tap(tester, find.text('Amira Ben Salah'));
    expect(find.text('Allergie : Pénicilline'), findsOneWidget);

    await tap(tester, find.byTooltip('Choisir un médicament'));
    await tap(tester, find.text('Amoxicilline 1 g'));
    expect(find.text('Amoxicilline 1 g : contre-indiqué'), findsOneWidget);
    await tap(tester, find.text('Choisir un autre'));
    await tap(tester, find.text('Paracétamol 1 g'));
    await tester.pump(const Duration(seconds: 2));
    final saved = test.prescriptions.all.single;
    expect(saved.items.single.name, 'Paracétamol 1 g');
    expect(saved.items.single.medicationId, 'm2');
    expect(saved.patientId, 'amira');

    // Written by hand, it is seen too, and finalizing says it again.
    await tester.enterText(find.byType(EditableText).first, 'Augmentin 1 g');
    await tester.pumpAndSettle();
    expect(find.textContaining('Contre-indiqué'), findsOneWidget);
    await tap(tester, find.text('Aperçu'));
    await tap(tester, find.text('Finaliser'));
    expect(find.text('Augmentin 1 g : contre-indiqué'), findsOneWidget);
    await tap(tester, find.text('Continuer à écrire'));
    expect(test.prescriptions.all.single.isFinalized, isFalse);
  });

  testWidgets('preview, language, finalize, print and duplicate', (
    tester,
  ) async {
    final test = app();
    await test.pump(tester, location: Routes.prescription('rx1'));
    await tap(tester, find.text('Aperçu'));
    expect(paper('1 comprimé'), findsWidgets);
    await tap(tester, find.text('العربية'));
    expect(paper('وصفة طبية'), findsOneWidget);
    await tap(tester, find.text('Français'));
    await tap(tester, find.text('Finaliser'));
    await tap(tester, find.text('Finaliser'));
    expect(test.prescriptions.byId('rx1')!.isFinalized, isTrue);
    expect(find.textContaining('Dupliquez-la'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Dupliquer'));
    expect(find.text('Nouvelle ordonnance'), findsOneWidget);
    expect(find.text('Paracétamol 1 g'), findsOneWidget);
  });

  testWidgets('an empty one cannot be finalized and leaves no trace', (
    tester,
  ) async {
    final test = app(all: []);
    await test.pump(
      tester,
      location: Routes.newPrescription(patientId: 'amira'),
    );
    await tap(tester, find.text('Aperçu'));
    await tap(tester, find.text('Finaliser'));
    expect(find.text('Écrivez au moins un médicament.'), findsOneWidget);
    expect(test.prescriptions.all, isEmpty);
  });

  testWidgets('from a consultation, once', (tester) async {
    final test = app(all: []);
    await test.pump(tester, location: Routes.consultation('c1'));
    await tap(tester, find.text('Ordonnance'));
    await tester.enterText(find.byType(EditableText).first, 'Paracétamol');
    await tester.pump(const Duration(seconds: 2));
    expect(test.prescriptions.all.single.consultationId, 'c1');
  });

  testWidgets('desktop: list, form and paper together', (tester) async {
    final test = app();
    await test.pump(tester, size: laptop, location: Routes.prescription('rx1'));
    expect(find.text('Médicament 3'), findsOneWidget);
    expect(paper('Chlorhexidine'), findsOneWidget);
    expect(find.text('Brouillon'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('without access, nothing is shown', (tester) async {
    final test = app();
    test.practices.permissions = {Permission.agenda, Permission.patients};
    await test.pump(tester, location: Routes.prescription('rx1'));
    expect(find.byType(PrescriptionPaper), findsNothing);
    expect(find.text('Médicament 1'), findsNothing);
  });

  testWidgets('Arabic with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final test = app(language: AppLanguage.arabic);
    await test.pump(tester, location: Routes.prescription('rx1'));
    expect(tester.takeException(), isNull);
    await tap(tester, find.text('معاينة'));
    expect(tester.takeException(), isNull);
  });
}
