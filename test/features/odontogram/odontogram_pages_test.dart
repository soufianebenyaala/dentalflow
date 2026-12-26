import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/odontogram/domain/dental_chart.dart';
import 'package:dentalflow/features/odontogram/domain/tooth.dart';
import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app.dart';
import '../../support/fake_consultations.dart';
import '../../support/fake_odontogram.dart';
import '../../support/fake_patients.dart';

void main() {
  setUpAll(loadFonts);

  TestApp app({AppLanguage language = AppLanguage.french}) => TestApp(
    settings: DeviceSettings(language: language),
    patients: FakePatients([amira, yassine]),
    consultations: FakeConsultations([amiraDraft]),
    odontogram: FakeOdontogram(designChart),
  )..now = DateTime.utc(2027, 1, 11, 9, 41);

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder.last);
    await tester.pumpAndSettle();
    await tester.tap(finder.last);
    await tester.pumpAndSettle();
  }

  testWidgets('a finding on a phone, from the choice of the patient', (
    tester,
  ) async {
    final test = app();
    await test.pump(tester, location: Routes.odontogram);
    await tap(tester, find.text('Amira Ben Salah'));
    expect(find.text('21'), findsNothing);
    await tap(tester, find.text('Côté gauche'));
    await tap(tester, find.text('21'));
    expect(find.text('Incisive centrale supérieure gauche'), findsOneWidget);
    expect(find.text('Aucun constat. Dent saine.'), findsOneWidget);

    await tap(tester, find.text('Ajouter le constat'));
    expect(find.text('Choisissez au moins une face.'), findsOneWidget);
    await tap(tester, find.text('Incisale'));
    await tap(tester, find.text('Ajouter le constat'));
    final added = test.odontogram.chart.activeOf(const Tooth(21)).single;
    expect(added.condition, ToothCondition.caries);
    expect(added.surfaces, {ToothSurface.occlusal});
    expect(added.notedAt, DateTime.utc(2027, 1, 11));
  });

  testWidgets('a finding ends by a treatment or a mistake', (tester) async {
    final test = app();
    await test.pump(tester, location: Routes.odontogramOf('amira'));
    await tap(tester, find.text('16'));
    await tap(tester, find.byTooltip('Retirer ce constat'));
    await tap(tester, find.text('Soigné'));
    final finding = test.odontogram.chart.findings.firstWhere(
      (f) => f.tooth == const Tooth(16),
    );
    expect(finding.resolvedAt, DateTime.utc(2027, 1, 11));
  });

  testWidgets('a note is saved while typing and when leaving', (tester) async {
    final test = app();
    await test.pump(tester, location: Routes.odontogramOf('amira'));
    await tap(tester, find.text('16'));
    await tester.enterText(find.byType(TextField), 'Sensible au froid');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(test.odontogram.chart.notes[const Tooth(16)], 'Sensible au froid');
  });

  testWidgets('a failure is said', (tester) async {
    final test = app();
    await test.pump(tester, location: Routes.odontogramOf('amira'));
    await tap(tester, find.text('16'));
    test.odontogram.answer = const Err(StorageFailure());
    await tap(tester, find.text('Couronne'));
    await tap(tester, find.text('Ajouter le constat'));
    expect(
      find.text('Les données locales n’ont pas pu être enregistrées.'),
      findsOneWidget,
    );
  });

  testWidgets('from a consultation and back to it', (tester) async {
    final test = app();
    await test.pump(tester, location: Routes.consultation('c1'));
    await tester.enterText(find.byType(TextField).first, 'Avant le schéma');
    await tap(tester, find.text('Odontogramme'));
    expect(find.text('Permanentes'), findsOneWidget);
    await tap(tester, find.byTooltip('Retour'));
    expect(find.text('Avant le schéma'), findsOneWidget);
  });

  testWidgets('all teeth on desktop, details aside', (tester) async {
    final semantics = tester.ensureSemantics();
    final test = app();
    await test.pump(
      tester,
      size: laptop,
      location: Routes.odontogramOf('amira'),
    );
    expect(find.text('18'), findsOneWidget);
    expect(find.text('28'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        'Dent 16, Première molaire supérieure droite, '
        'Carie Occlusale, Mésiale',
      ),
      findsOneWidget,
    );
    await tap(tester, find.text('Temporaires'));
    expect(find.text('55'), findsOneWidget);
    await tap(tester, find.text('Permanentes'));
    await tap(tester, find.text('16'));
    expect(find.text('Palatine'), findsOneWidget);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('the mouth keeps its orientation in Arabic', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await app(language: AppLanguage.arabic)
        .pump(tester, location: Routes.odontogramOf('amira'));
    expect(
      tester.getCenter(find.text('18')).dx,
      lessThan(tester.getCenter(find.text('11')).dx),
    );
    await tap(tester, find.text('16'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('young children start with primary teeth', (tester) async {
    final test = app()..now = DateTime.utc(2023, 1, 11);
    await test.pump(tester, location: Routes.odontogramOf('yassine'));
    expect(find.text('55'), findsOneWidget);
  });
}
