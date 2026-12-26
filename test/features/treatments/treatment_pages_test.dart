import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/core/widgets/df_select.dart';
import 'package:dentalflow/features/medical_records/domain/consultation.dart';
import 'package:dentalflow/features/odontogram/domain/tooth.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:dentalflow/features/treatments/domain/care_service.dart';
import 'package:dentalflow/features/treatments/domain/treatment_plan.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app.dart';
import '../../support/fake_consultations.dart';
import '../../support/fake_odontogram.dart';
import '../../support/fake_patients.dart';
import '../../support/fake_treatments.dart';

void main() {
  setUpAll(loadFonts);

  TestApp app({
    FakeTreatments? treatments,
    AppLanguage language = AppLanguage.french,
  }) => TestApp(
    settings: DeviceSettings(language: language),
    patients: FakePatients([amira, yassine]),
    consultations: FakeConsultations([amiraDraft]),
    odontogram: FakeOdontogram(designChart),
    treatments:
        treatments ??
        FakeTreatments(services: designCatalog, plans: [amiraPlan]),
  )..now = DateTime.utc(2027, 1, 11, 9, 41);

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder.last);
    await tester.pumpAndSettle();
    await tester.tap(finder.last);
    await tester.pumpAndSettle();
  }

  testWidgets('catalogue: search, category, new treatment', (tester) async {
    final test = app();
    await test.pump(tester, location: Routes.treatments);
    expect(find.text('Catalogue des soins'), findsOneWidget);
    await tester.enterText(find.byType(EditableText).first, 'detar');
    await tester.pumpAndSettle();
    expect(find.text('Détartrage'), findsOneWidget);
    expect(find.text('Couronne céramique'), findsNothing);
    await tester.enterText(find.byType(EditableText).first, '');
    await tap(tester, find.text('Prothèse'));
    expect(find.text('Prothèse, 2 séances'), findsOneWidget);
    expect(find.text('Détartrage'), findsNothing);

    await tap(tester, find.byTooltip('Nouveau soin'));
    await tap(tester, find.text('Ajouter au catalogue'));
    expect(find.text('Ce champ est obligatoire'), findsOneWidget);
    final fields = find.byType(EditableText);
    await tester.enterText(
      fields.at(fields.evaluate().length - 2),
      'Gouttière',
    );
    await tester.enterText(fields.last, '12,3456');
    await tap(tester, find.text('Ajouter au catalogue'));
    expect(find.textContaining('Saisissez un montant'), findsOneWidget);
    await tester.enterText(find.byType(EditableText).last, '250,5');
    await tap(tester, find.text('Ajouter au catalogue'));
    expect(test.treatments.services.last.name, 'Gouttière');
    expect(test.treatments.services.last.price, const Money(250500));
  });

  testWidgets('an empty catalogue starts with common treatments', (
    tester,
  ) async {
    final test = app(treatments: FakeTreatments());
    await test.pump(tester, location: Routes.treatments);
    await tap(tester, find.text('Ajouter les soins courants'));
    expect(test.treatments.services, hasLength(8));
    expect(find.text('Prix à définir'), findsWidgets);
  });

  testWidgets('plan: progress, agreement, filter and a new treatment', (
    tester,
  ) async {
    final test = app();
    await test.pump(tester, location: Routes.plan('plan1'));
    expect(find.textContaining('2 / 5'), findsOneWidget);
    expect(find.text('445,000\u00A0DT'), findsOneWidget);
    expect(find.text('En attente d’accord'), findsOneWidget);
    await tap(tester, find.text('Faire accepter le devis'));
    await tap(tester, find.text('Oui, enregistrer l’accord'));
    expect(test.treatments.planOf('plan1').stage, PlanStage.accepted);
    expect(find.text('Accord enregistré le 11 janvier 2027.'), findsOneWidget);
    // The confirmation leaves the place to the buttons under it.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tap(tester, find.text('Ajouter un soin'));
    await tap(tester, find.text('Ajouter un soin'));
    expect(find.text('Choisissez un soin'), findsWidgets);
    await tap(tester, find.byType(DfSelect<CareService>));
    await tap(tester, find.text('Couronne céramique'));
    await tap(tester, find.text('Ajouter un soin'));
    final added = test.treatments.planOf('plan1').items.last;
    expect(added.label, 'Couronne céramique');
    expect(added.price, const Money(560000));
    expect(added.tooth, isNull);
  });

  testWidgets('a treatment is finished, and an error is said', (tester) async {
    final test = app();
    await test.pump(tester, location: Routes.planItem('plan1', 'i3'));
    expect(find.text('Obturation composite, dent 16'), findsOneWidget);
    test.treatments.answer = const Err(StorageFailure('full'));
    await tap(tester, find.text('Terminé'));
    expect(test.treatments.planOf('plan1').doneCount, 2);
    expect(find.textContaining('enregistr'), findsWidgets);
    test.treatments.answer = const Ok(null);
    await tap(tester, find.text('Terminé'));
    expect(test.treatments.planOf('plan1').doneCount, 3);
    expect(find.text('Soin terminé'), findsOneWidget);
  });

  testWidgets('from a tooth to the plan in progress', (tester) async {
    final test = app();
    await test.pump(tester, location: Routes.odontogramOf('amira'));
    await tap(tester, find.text('16'));
    expect(find.text('Obturation composite'), findsOneWidget);
    await tap(tester, find.text('Ajouter un soin'));
    await tap(tester, find.byType(DfSelect<CareService>));
    await tap(tester, find.text('Couronne céramique'));
    await tap(tester, find.text('Ajouter un soin'));
    expect(test.treatments.planOf('plan1').items.last.tooth, const Tooth(16));
    expect(find.text('Couronne céramique'), findsOneWidget);
  });

  testWidgets('a consultation takes a treatment of the plan', (tester) async {
    final test = app();
    await test.pump(tester, location: Routes.consultation('c1'));
    await tap(tester, find.text('Depuis le plan de traitement'));
    await tap(tester, find.text('Obturation composite, dent 16'));
    expect(test.treatments.planOf('plan1').doneCount, 3);
    expect(find.text('Obturation composite, dent 16.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(
      test.consultations.byId('c1').text(ConsultationField.procedures),
      'Obturation composite, dent 16.',
    );
  });

  testWidgets('a new plan from the record of a patient', (tester) async {
    final test = app(treatments: FakeTreatments(services: designCatalog));
    await test.pump(tester, location: Routes.plansOf('amira'));
    await tap(tester, find.text('Nouveau plan'));
    await tester.enterText(find.byType(EditableText).last, 'Prothèse');
    await tap(tester, find.text('Créer le plan'));
    expect(test.treatments.plans.single.title, 'Prothèse');
    expect(find.text('Ajoutez un premier soin à ce plan.'), findsOneWidget);
  });

  testWidgets('desktop: the plan next to the list', (tester) async {
    final test = app();
    await test.pump(tester, size: laptop, location: Routes.treatments);
    expect(find.text('Soins conservateurs'), findsNWidgets(2));
    await tap(tester, find.text('Soins terminés'));
    expect(find.text('Détartrage'), findsOneWidget);
    expect(find.text('5 janvier 2027'), findsOneWidget);
    await tap(tester, find.text('Catalogue'));
    expect(find.text('Consultation et contrôle'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('without access to care, nothing is shown', (tester) async {
    final test = app();
    test.practices.permissions = {Permission.agenda, Permission.patients};
    await test.pump(tester, location: Routes.plan('plan1'));
    expect(find.text('Soins conservateurs'), findsNothing);
  });

  testWidgets('Arabic with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final test = app(language: AppLanguage.arabic);
    for (final location in [
      Routes.treatments,
      Routes.plan('plan1'),
      Routes.planItem('plan1', 'i3'),
    ]) {
      await test.pump(tester, location: location);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
