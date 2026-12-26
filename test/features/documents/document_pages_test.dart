import 'dart:typed_data';

import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/core/documents/file_source.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/documents/domain/patient_document.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app.dart';
import '../../support/fake_documents.dart';
import '../../support/fake_patients.dart';

void main() {
  late FakeDocuments documents;
  late TestApp app;

  setUp(() {
    documents = FakeDocuments(designDocuments);
    app = TestApp(documents: documents, patients: FakePatients([amira]));
  });

  final page = Routes.documentsOf('amira');

  testWidgets('filters, opens, inverts and exports', (tester) async {
    await app.pump(tester, location: page);
    expect(find.text('Panoramique'), findsOneWidget);
    await tester.tap(find.text('Radiographies'));
    await tester.pumpAndSettle();
    expect(find.text('Photo, face'), findsNothing);

    await tester.tap(find.text('Panoramique'));
    await tester.pumpAndSettle();
    expect(find.text('Lésions visibles sur 16, 24 et 37.'), findsOneWidget);
    await tester.tap(find.text('Inverser'));
    await tester.tap(find.text('Zoomer'));
    await tester.pumpAndSettle();
    expect(find.byType(ColorFiltered), findsWidgets);
    expect(find.text('Réduire'), findsOneWidget);
    await tester.tap(find.text('Exporter'));
    await tester.tap(find.text('Imprimer'));
    await tester.pumpAndSettle();
    expect(app.output.shared, ['Panoramique.png']);
    expect(app.output.printed, ['Panoramique']);
  });

  testWidgets('adds a photo', (tester) async {
    app.fileSource.file = SourceFile('IMG_1.png', png);
    await app.pump(tester, location: page);
    await tester.tap(find.byTooltip('Ajouter un document'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Prendre une photo'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Sourire');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    final added = documents.all.first;
    expect((added.title, added.kind), ('Sourire', DocumentKind.photo));
    expect(find.text('Document ajouté'), findsOneWidget);
    expect(find.text('Sourire'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('refuses what it cannot show, and says why', (tester) async {
    await app.pump(tester, location: page);
    await tester.tap(find.byTooltip('Ajouter un document'));
    await tester.pumpAndSettle();

    Future<void> import() async {
      await tester.tap(find.text('Importer un fichier'));
      await tester.pumpAndSettle();
    }

    app.fileSource.file = SourceFile('a.jpg', Uint8List.fromList([1, 2, 3]));
    await import();
    expect(find.textContaining('n’est pas pris en charge'), findsOneWidget);

    final large = Uint8List(FileFormat.maxBytes + 1)..setAll(0, png);
    app.fileSource.file = SourceFile('a.png', large);
    await import();
    expect(find.textContaining('dépasse 50 Mo'), findsOneWidget);

    app.fileSource.failure = Exception('camera refused');
    await import();
    expect(find.text('Ce fichier n’a pas pu être lu.'), findsOneWidget);

    // A failed save keeps the form.
    app.fileSource
      ..failure = null
      ..file = SourceFile('devis.pdf', pdf);
    documents.answer = const Err(StorageFailure());
    await import();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('n’ont pas pu être enregistrées'), findsOne);
    expect(documents.all, hasLength(designDocuments.length));
  });

  testWidgets('says when a file needs the network, then retries', (
    tester,
  ) async {
    documents.openFailure = const NetworkFailure();
    await app.pump(tester, location: Routes.document('amira', 'crown'));
    expect(find.textContaining('en ligne seulement'), findsOneWidget);
    documents.openFailure = null;
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('en ligne seulement'), findsNothing);
  });

  testWidgets('shows the pages of a PDF, or that it is damaged', (
    tester,
  ) async {
    app.output.pages = [png, png];
    await app.pump(tester, location: Routes.document('amira', 'quote'));
    expect(find.bySemanticsLabel('Page 1 sur 2'), findsOneWidget);
    expect(find.text('Inverser'), findsNothing);
  });

  testWidgets('a damaged PDF', (tester) async {
    await app.pump(tester, location: Routes.document('amira', 'quote'));
    expect(find.text('Ce document n’a pas pu être ouvert'), findsOneWidget);
  });

  testWidgets('desktop shows the document beside, and removes it', (
    tester,
  ) async {
    await app.pump(tester, size: const Size(1440, 900), location: page);
    expect(find.text('4 fichiers sur 6'), findsOneWidget);
    await tester.tap(find.text('Photo, face'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Supprimer le document'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer le document').last);
    await tester.pumpAndSettle();
    expect(documents.all.map((d) => d.id), isNot(contains('face')));
    expect(find.text('Photo, face'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a removed document says so', (tester) async {
    await app.pump(tester, location: Routes.document('amira', 'gone'));
    expect(find.text('Document introuvable'), findsOneWidget);
  });
}
