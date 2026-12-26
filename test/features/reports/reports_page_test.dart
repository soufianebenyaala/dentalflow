import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app.dart';
import '../../support/design_day.dart';
import '../../support/fake_appointments.dart';
import '../../support/fake_inventory.dart';
import '../../support/fake_invoices.dart';
import '../../support/fake_patients.dart';
import '../../support/fake_treatments.dart';

const _desktop = Size(1440, 1000);

TestApp _build([AppLanguage language = AppLanguage.french]) => TestApp(
  appointments: FakeAppointments(designAppointments),
  patients: FakePatients([amira, yassine]),
  invoices: FakeInvoices(all: designInvoices),
  inventory: FakeInventory(designProducts),
  treatments: FakeTreatments(services: designCatalog, plans: [amiraPlan]),
  settings: DeviceSettings(language: language),
)..now = designNow;

void main() {
  setUpAll(loadFonts);

  testWidgets('phone: the period changes the figures', (tester) async {
    await _build().pump(tester, location: Routes.reports);
    expect(find.textContaining('270,000'), findsOneWidget);
    expect(find.text('Janvier 2027, au 11'), findsOneWidget);
    await tester.tap(find.text('3 mois'));
    await tester.pumpAndSettle();
    expect(find.text('Novembre 2026 à Janvier 2027'), findsOneWidget);
    await tester.tap(find.text('Afficher en tableau'));
    await tester.pumpAndSettle();
    expect(find.text('Décembre 2026'), findsOneWidget);
  });

  testWidgets('desktop: every figure, and the PDF', (tester) async {
    final app = _build();
    await app.pump(tester, location: Routes.reports, size: _desktop);
    expect(find.text('Recettes par jour'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.textContaining('4 produits sans prix'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, 900));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Exporter en PDF'));
      await Future<void>.delayed(const Duration(seconds: 1));
    });
    expect(app.output.shared, ['Rapport d’activité']);
  });

  testWidgets('needs its permission, and says when amounts are missing', (
    tester,
  ) async {
    final app = _build();
    app.practices.permissions = {Permission.agenda};
    await app.pump(tester, location: Routes.reports);
    expect(find.text('Rendez-vous'), findsNothing);

    final other = _build();
    other.practices.permissions = {
      Permission.agenda,
      Permission.financialReports,
    };
    await other.pump(tester, location: Routes.reports);
    expect(find.textContaining('facturation'), findsOneWidget);
    expect(find.text('Restes à payer'), findsNothing);
  });

  testWidgets('Arabic with large text fits', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    for (final size in [const Size(390, 2400), const Size(1440, 2400)]) {
      await _build(AppLanguage.arabic)
          .pump(tester, size: size, location: Routes.reports);
      expect(tester.takeException(), isNull, reason: '$size');
    }
  });
}
