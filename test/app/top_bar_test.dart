import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';
import '../support/design_day.dart';
import '../support/fake_appointments.dart';
import '../support/fake_inventory.dart';
import '../support/fake_invoices.dart';
import '../support/fake_patients.dart';

TestApp build({AppLanguage language = AppLanguage.french}) => TestApp(
  appointments: FakeAppointments(designAppointments),
  patients: FakePatients([amira, yassine]),
  invoices: FakeInvoices(all: designInvoices),
  inventory: FakeInventory(designProducts),
  settings: DeviceSettings(language: language),
)..now = designNow;

/// A page without its own list of patients or invoices.
final _page = Routes.settingsOf('appearance');

Finder get _panel => find.byType(Dialog);
Finder _inPanel(String text) =>
    find.descendant(of: _panel, matching: find.textContaining(text));

void main() {
  setUpAll(loadFonts);

  Future<void> press(WidgetTester tester, Finder finder) async {
    await tester.tap(finder.first);
    await tester.pumpAndSettle();
  }

  Future<void> keys(WidgetTester tester, LogicalKeyboardKey letter) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(letter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  testWidgets('finds a patient without accents, and opens the record', (
    tester,
  ) async {
    await build().pump(tester, size: laptop, location: _page);
    await keys(tester, LogicalKeyboardKey.keyK);
    expect(_inPanel('Yassine'), findsOneWidget);
    await tester.enterText(
      find.descendant(of: _panel, matching: find.byType(EditableText)),
      'AMIRA',
    );
    await tester.pumpAndSettle();
    expect(_inPanel('Yassine'), findsNothing);
    // The patient, and the invoices with this name.
    expect(_inPanel('FAC-'), findsWidgets);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(_panel, findsNothing);
    expect(find.text('Amira Ben Salah'), findsWidgets);
  });

  testWidgets('finds an invoice by its number', (tester) async {
    await build().pump(tester, size: laptop, location: _page);
    await press(tester, find.text('Rechercher un patient, une facture…'));
    final number = designInvoices.firstWhere((i) => i.number != null).number!;
    await tester.enterText(
      find.descendant(of: _panel, matching: find.byType(EditableText)),
      number,
    );
    await tester.pumpAndSettle();
    expect(_inPanel(number), findsWidgets);
    await tester.enterText(
      find.descendant(of: _panel, matching: find.byType(EditableText)),
      'zzz',
    );
    await tester.pumpAndSettle();
    expect(find.text('Aucun résultat'), findsOneWidget);
  });

  testWidgets('creates from anywhere', (tester) async {
    await build().pump(tester, size: laptop, location: _page);
    await press(tester, find.text('Nouveau'));
    expect(_inPanel('Nouvelle ordonnance'), findsOneWidget);
    await press(tester, _inPanel('Nouveau rendez-vous'));
    expect(_panel, findsNothing);
    expect(find.text('Langue'), findsNothing);
  });

  testWidgets('Ctrl N opens a new patient, but not under a panel', (
    tester,
  ) async {
    await build().pump(tester, size: laptop, location: _page);
    await keys(tester, LogicalKeyboardKey.keyK);
    await keys(tester, LogicalKeyboardKey.keyN);
    expect(_panel, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(_panel, findsNothing);
    await keys(tester, LogicalKeyboardKey.keyN);
    expect(find.text('Langue'), findsNothing);
  });

  testWidgets('tells who arrived, what ran out and what is unpaid', (
    tester,
  ) async {
    await build().pump(tester, size: laptop, location: _page);
    await press(tester, find.byTooltip('Notifications'));
    expect(_inPanel('est en salle d’attente'), findsOneWidget);
    expect(_inPanel('10:30'), findsOneWidget);
    expect(_inPanel('en rupture'), findsOneWidget);
    // The one of today is not late.
    expect(_inPanel('Facture impayée depuis'), findsNWidgets(3));
    await press(tester, _inPanel('en rupture'));
    expect(_panel, findsNothing);
    expect(find.text('Langue'), findsNothing);
  });

  testWidgets('a role only finds its part', (tester) async {
    final app = build();
    app.practices.permissions = {Permission.agenda};
    await app.pump(tester, size: laptop, location: _page);
    expect(find.textContaining('Rechercher un patient'), findsNothing);
    await keys(tester, LogicalKeyboardKey.keyK);
    expect(_panel, findsNothing);
    await press(tester, find.text('Nouveau'));
    expect(_inPanel('Nouveau rendez-vous'), findsOneWidget);
    expect(_inPanel('facture'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await press(tester, find.byTooltip('Notifications'));
    expect(_inPanel('est en salle d’attente'), findsOneWidget);
    expect(_inPanel('en rupture'), findsNothing);
    expect(_inPanel('impayée'), findsNothing);
  });

  testWidgets('nothing to report', (tester) async {
    await TestApp().pump(tester, size: laptop, location: _page);
    await press(tester, find.byTooltip('Notifications'));
    expect(find.text('Rien à signaler'), findsOneWidget);
  });
}
