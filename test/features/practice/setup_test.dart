import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app.dart';
import '../../support/fakes.dart';

void main() {
  setUpAll(loadFonts);

  Finder field(int index) => find.byType(EditableText).at(index);

  Future<void> press(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label).last);
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  testWidgets('a lost answer does not create two practices', (tester) async {
    final app = TestApp(practices: FakePractices()..loseNextAnswer = true);
    await app.pump(tester);
    await press(tester, 'Continuer');
    expect(find.text('Ce champ est obligatoire'), findsOneWidget);
    await tester.enterText(field(0), 'Cabinet El Menzah');
    await press(tester, 'Continuer');
    await tester.enterText(field(1), '12345');
    await press(tester, 'Continuer');
    await tester.enterText(field(0), '12 rue des Jasmins');
    await tester.enterText(field(1), '71 000 000');
    await press(tester, 'Continuer');
    expect(find.textContaining('Le serveur ne répond pas'), findsOneWidget);
    await press(tester, 'Continuer');
    expect(app.practices.created, hasLength(1));
    expect(app.practices.server, hasLength(1));
    expect(app.practices.created.values.single.licenseNumber, '12345');

    // The practice exists: the team can be invited, in it.
    await tester.enterText(field(0), 'Sana@Example.tn');
    await press(tester, 'Inviter');
    expect(app.practices.sent.single, (
      app.practices.created.keys.single,
      'sana@example.tn',
      PracticeRole.secretary,
    ));
    await press(tester, 'Continuer');
    await press(tester, 'Ouvrir le tableau de bord');
    expect(find.text('Accueil'), findsOneWidget);
  });

  testWidgets('an invited person joins without creating', (tester) async {
    final app = TestApp(
      practices: FakePractices()
        ..pending = const [
          Invitation(
            id: 'i',
            practiceName: 'Cabinet El Menzah',
            role: PracticeRole.assistant,
          ),
        ],
    );
    await app.pump(tester);
    await press(tester, 'Rejoindre');
    await press(tester, 'Ouvrir le tableau de bord');
    expect(app.practices.created, isEmpty);
    expect(find.text('Accueil'), findsOneWidget);
  });

  testWidgets('a computer lets change practice', (tester) async {
    final app = TestApp(practices: FakePractices(local: const [tunis, sousse]));
    await app.pump(tester, size: laptop, location: Routes.home);
    await press(tester, 'Cabinet El Menzah');
    await press(tester, 'Cabinet Sousse');
    expect(find.text('Cabinet Sousse'), findsOneWidget);
    expect(find.text('Cabinet El Menzah'), findsNothing);
  });
}
