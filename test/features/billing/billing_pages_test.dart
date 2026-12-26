import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/billing/domain/invoice.dart';
import 'package:dentalflow/features/billing/domain/invoice_repository.dart';
import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app.dart';
import '../../support/fake_invoices.dart';
import '../../support/fake_patients.dart';
import '../../support/fake_treatments.dart';

const _desktop = Size(1440, 900);

void main() {
  setUpAll(loadFonts);
  late FakeInvoices invoices;
  late TestApp app;

  TestApp build({DeviceSettings? settings}) => TestApp(
    invoices: invoices,
    patients: FakePatients([amira]),
    treatments: FakeTreatments(services: designCatalog),
    settings: settings ?? const DeviceSettings(language: AppLanguage.french),
  )..now = designDay;

  setUp(() {
    invoices = FakeInvoices(
      all: designInvoices,
      billable: const [
        (
          planId: 'plan',
          line: InvoiceLine(
            id: 't1',
            label: 'Obturation composite',
            tooth: 16,
            unitPrice: Money(120000),
            treatmentItemId: 't1',
          ),
        ),
        (
          planId: 'other',
          line: InvoiceLine(
            id: 't2',
            label: 'Extraction simple',
            unitPrice: Money(90000),
            treatmentItemId: 't2',
          ),
        ),
      ],
    );
    app = build();
  });

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder money(String amount) => find.text('$amount\u00A0DT');

  testWidgets('lists, filters and adds up what is due', (tester) async {
    await app.pump(tester, location: Routes.invoices);
    expect(money('925,000'), findsOneWidget);
    expect(find.text('4 factures ouvertes'), findsOneWidget);
    await tap(tester, find.text('Payées'));
    expect(find.text('Amira Ben Salah'), findsNothing);
    expect(find.text('Salma Bouazizi'), findsOneWidget);
  });

  testWidgets('takes a partial payment, then shows its receipt', (
    tester,
  ) async {
    await app.pump(tester, location: Routes.invoice('f14'));
    await tap(tester, find.text('Enregistrer un paiement'));
    final amount = find.byType(TextField).first;
    expect(tester.widget<TextField>(amount).controller!.text, '135,000');

    await tester.enterText(amount, '135,001');
    await tap(tester, find.text('Enregistrer le paiement'));
    expect(find.text('Le montant dépasse le reste à payer'), findsOneWidget);

    await tester.enterText(amount, '35');
    await tap(tester, find.text('Chèque'));
    await tester.enterText(find.byType(TextField).last, 'CH-77');
    await tap(tester, find.text('Enregistrer le paiement'));
    final payment = invoices.all.first.payments.first;
    expect((payment.amount, payment.reference), (const Money(35000), 'CH-77'));

    await tap(tester, find.text('Voir le reçu'));
    expect(money('35,000'), findsOneWidget);
    expect(find.text('Numéro à venir'), findsOneWidget);
    expect(find.textContaining('100,000'), findsOneWidget);
  });

  testWidgets('the back button of the phone returns to the list', (
    tester,
  ) async {
    await app.pump(tester, location: Routes.invoices);
    await tap(tester, find.text('Rim Ayari'));
    expect(find.text('Soins facturés'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('À encaisser'), findsOneWidget);
  });

  testWidgets('a refused save keeps the form', (tester) async {
    await app.pump(tester, location: Routes.invoice('f14'));
    await tap(tester, find.text('Enregistrer un paiement'));
    invoices.answer = const Err(ValidationFailure(BillingRule.exceedsDue));
    await tap(tester, find.text('Enregistrer le paiement'));
    expect(find.text('Le montant dépasse le reste à payer'), findsOneWidget);
  });

  testWidgets('reverses a payment, then cancels the invoice', (tester) async {
    await app.pump(tester, location: Routes.invoice('f14'));
    await tap(tester, find.text('Annuler la facture'));
    expect(find.text('Annulez d’abord ses paiements.'), findsOneWidget);
    await tap(tester, find.text('Garder la facture'));

    await tap(tester, find.byTooltip('Annuler ce paiement'));
    await tap(tester, find.text('Annuler ce paiement').last);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(invoices.all.first.paid, Money.zero);

    await tap(tester, find.text('Annuler la facture'));
    await tap(tester, find.text('Annuler la facture').last);
    expect(find.text('Ce champ est obligatoire'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Erreur de patient');
    await tap(tester, find.text('Annuler la facture').last);
    expect(invoices.all.first.state, InvoiceState.cancelled);
    expect(find.text('Erreur de patient'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('invoices the finished treatments of a plan', (tester) async {
    await app.pump(
      tester,
      location: Routes.newInvoice(patientId: 'amira', planId: 'plan'),
    );
    expect(find.text('Obturation composite, Dent 16'), findsOneWidget);
    await tap(tester, find.text('Détartrage'));
    await tap(tester, find.byTooltip('Augmenter la quantité'));
    await tap(tester, find.text('Créer la facture'));
    await tap(tester, find.text('Créer la facture').last);
    final created = invoices.all.first;
    expect(created.isIssued, isTrue);
    expect(created.planId, 'plan');
    expect(created.lines.map((l) => (l.treatmentItemId, l.quantity)), [
      ('t1', 1),
      (null, 2),
    ]);
    expect(find.text('Numéro à venir'), findsWidgets);
    expect(find.byTooltip('Imprimer'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('keeps a draft, opens it again and deletes it', (tester) async {
    await app.pump(tester, location: Routes.newInvoice(patientId: 'amira'));
    await tap(tester, find.text('Garder en brouillon'));
    expect(invoices.all.first.isDraft, isTrue);
    await tap(tester, find.text('Brouillons'));
    await tap(tester, find.text('Amira Ben Salah'));
    expect(find.text('Obturation composite, Dent 16'), findsOneWidget);
    await tap(tester, find.byTooltip('Supprimer le brouillon'));
    expect(invoices.all.any((i) => i.isDraft), isFalse);
  });

  testWidgets('payments of the day, the week and the month', (tester) async {
    await app.pump(tester, location: Routes.payments);
    expect(find.text('1 paiement'), findsOneWidget);
    await tap(tester, find.text('Mois'));
    expect(money('270,000'), findsOneWidget);
    expect(find.text('Depuis le 6 janvier'), findsOneWidget);
  });

  testWidgets('desktop: prints, exports and shows both lists', (tester) async {
    await app.pump(tester, size: _desktop, location: Routes.invoices);
    await tester.runAsync(() async {
      await tester.tap(find.text('Imprimer'));
      await Future<void>.delayed(const Duration(seconds: 1));
    });
    expect(app.output.printed, ['FAC-2027-014']);
    await tap(tester, find.text('Exporter'));
    expect(app.output.shared, ['Factures.csv']);

    await tap(tester, find.text('Paiements').first);
    await tap(tester, find.text('Virement').first);
    expect(find.text('REC-2027-027', findRichText: true), findsNothing);
    expect(find.textContaining('REC-2027-027'), findsOneWidget);
    expect(find.text('Facture soldée'), findsOneWidget);
  });

  testWidgets('Arabic with large text fits', (tester) async {
    app = build(settings: const DeviceSettings(language: AppLanguage.arabic));
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    for (final location in [
      Routes.invoices,
      Routes.invoice('f14'),
      Routes.newInvoice(patientId: 'amira'),
      Routes.payments,
      Routes.payment('pay'),
    ]) {
      app = build(settings: const DeviceSettings(language: AppLanguage.arabic));
      await app.pump(tester, location: location);
      expect(tester.takeException(), isNull, reason: location);
    }
  });
}
