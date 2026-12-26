import 'dart:convert';

import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/utils/csv.dart';
import 'package:dentalflow/features/inventory/domain/product.dart';
import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app.dart';
import '../../support/fake_inventory.dart';

const _desktop = Size(1440, 900);

void main() {
  setUpAll(loadFonts);
  late FakeInventory inventory;
  late TestApp app;

  TestApp build({AppLanguage language = AppLanguage.french}) => TestApp(
    inventory: inventory,
    settings: DeviceSettings(language: language),
  )..now = DateTime.utc(2027, 1, 11, 9);

  setUp(() {
    inventory = FakeInventory(designProducts);
    app = build();
  });

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.descendant(
    of: find
        .ancestor(
          of: find.textContaining(label, findRichText: true),
          matching: find.byType(Column),
        )
        .first,
    matching: find.byType(EditableText),
  );

  Product read(String id) =>
      inventory.all.firstWhere((product) => product.id == id);

  testWidgets('shows what to order and filters', (tester) async {
    await app.pump(tester, location: Routes.inventory);
    expect(find.text('3 produits à commander'), findsOneWidget);
    expect(
      find.textContaining('Gants nitrile M, boîte de 100'),
      findsNWidgets(2),
    );
    await tap(tester, find.text('À commander'));
    expect(find.text('Fraises diamantées, lot de 5'), findsNothing);
    await tap(tester, find.text('En stock').first);
    expect(find.text('Fraises diamantées, lot de 5'), findsOneWidget);
    expect(find.text('Composite A2, seringue 4 g'), findsNothing);
  });

  testWidgets('counts one less and explains it', (tester) async {
    await app.pump(tester, location: Routes.product('composite'));
    expect(find.textContaining('fauteuil 1'), findsOneWidget);
    expect(find.text('Mars 2028'), findsOneWidget);
    await tap(tester, find.byTooltip('Diminuer'));
    await tap(tester, find.byTooltip('Diminuer'));
    await tester.enterText(find.byType(EditableText).last, 'fauteuil 2');
    await tap(tester, find.text('Enregistrer le stock'));
    expect(read('composite').onHand, 1);
    final movement = read('composite').movements.first;
    expect(movement.reason, MovementReason.used);
    expect(movement.note, 'fauteuil 2');
    expect(find.text('Stock enregistré'), findsOneWidget);
  });

  testWidgets('a delivery is typed', (tester) async {
    await app.pump(tester, location: Routes.product('gloves'));
    await tester.enterText(find.byType(EditableText).first, '50');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Enregistrer le stock'));
    expect(read('gloves').onHand, 50);
    expect(read('gloves').movements.first.reason, MovementReason.received);
  });

  testWidgets('a failure keeps the count', (tester) async {
    await app.pump(tester, location: Routes.product('composite'));
    inventory.answer = const Err(StorageFailure('disk'));
    await tap(tester, find.byTooltip('Augmenter'));
    await tap(tester, find.text('Enregistrer le stock'));
    expect(read('composite').onHand, 3);
    expect(find.text('4'), findsOneWidget);
  });

  testWidgets('adds a product with what is on the shelf', (tester) async {
    await app.pump(tester, location: Routes.newProduct);
    await tap(tester, find.text('Ajouter au stock'));
    expect(find.text('Ce champ est obligatoire'), findsOneWidget);
    await tester.enterText(field('Nom du produit'), 'Ciment');
    await tester.enterText(field('Quantité'), '12');
    await tester.enterText(field('Péremption'), '13/2028');
    await tap(tester, find.text('Ajouter au stock'));
    expect(find.textContaining('Écrivez le mois'), findsOneWidget);
    await tester.enterText(field('Péremption'), '2/2028');
    await tester.enterText(field('Prix d’achat'), '12,5');
    await tap(tester, find.text('Ajouter au stock'));
    final added = inventory.all.last;
    expect((added.name, added.onHand, added.threshold), ('Ciment', 12, 5));
    expect(added.expiresOn, DateTime.utc(2028, 2, 29));
    expect(added.price?.millimes, 12500);
    expect(find.text('Produit ajouté'), findsOneWidget);
  });

  testWidgets('changes and deletes a product', (tester) async {
    await app.pump(tester, location: Routes.product('composite'));
    await tap(tester, find.byTooltip('Modifier le produit'));
    await tester.enterText(field('Seuil d’alerte'), '2');
    await tap(tester, find.text('Enregistrer'));
    expect(read('composite').threshold, 2);
    expect(read('composite').onHand, 3);
    // The message covers the bottom of the page for a while.
    await tester.pump(const Duration(seconds: 5));
    await tap(tester, find.byTooltip('Modifier le produit'));
    await tap(tester, find.text('Supprimer le produit'));
    await tap(tester, find.text('Supprimer le produit').last);
    expect(inventory.all.any((p) => p.id == 'composite'), isFalse);
  });

  testWidgets('desktop: table, product beside it and the order', (
    tester,
  ) async {
    await app.pump(tester, location: Routes.inventory, size: _desktop);
    await tap(tester, find.text('Composite A2, seringue 4 g').first);
    expect(find.text('3 / 10', findRichText: true), findsNothing);
    expect(find.textContaining('3 / 10'), findsOneWidget);
    expect(find.text('Mars 2028'), findsOneWidget);
    await tap(tester, find.text('Préparer la commande'));
    expect(find.text('17'), findsOneWidget);
    await tap(tester, find.text('Exporter la liste'));
    expect(app.output.shared, ['Commande.csv']);
  });

  test('a table keeps numbers and neutralizes formulas', () {
    final text = utf8.decode(
      Csv.encode([
        ['-3', '-1,500', '=1+1', 'a;b'],
      ]),
    );
    expect(text, contains('-3;-1,500;\'=1+1;"a;b"'));
  });

  testWidgets('Arabic with large text fits', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    for (final location in [
      Routes.inventory,
      Routes.product('composite'),
      Routes.newProduct,
      Routes.editProduct('composite'),
    ]) {
      app = build(language: AppLanguage.arabic);
      await app.pump(tester, location: location);
      expect(tester.takeException(), isNull, reason: location);
    }
  });
}
