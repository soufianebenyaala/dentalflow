import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/sync/sync_status.dart';
import 'package:dentalflow/features/authentication/domain/local_code.dart';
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

  testWidgets('signing in from the welcome page', (tester) async {
    final app = TestApp(auth: FakeAuth());
    app.auth.signInAnswer = const Err(
      AuthFailure(AuthFailureReason.invalidCredentials),
    );
    await app.pump(tester);
    await press(tester, 'J’ai déjà un compte');
    await press(tester, 'Se connecter');
    expect(find.text('Saisissez un e-mail valide'), findsOneWidget);
    expect(app.auth.signIns, isEmpty);

    await tester.enterText(field(0), 'mouna@example.tn');
    await tester.enterText(field(1), 'secret-123');
    await press(tester, 'Se connecter');
    expect(find.text('E-mail ou mot de passe incorrect.'), findsOneWidget);

    app.auth.signInAnswer = const Ok(doctor);
    await press(tester, 'Se connecter');
    expect(find.text('Accueil'), findsOneWidget);
  });

  testWidgets('registering ends with the confirmation e-mail', (tester) async {
    final app = TestApp(auth: FakeAuth());
    await app.pump(tester);
    await press(tester, 'Créer mon cabinet');
    await tester.enterText(field(0), 'Mouna Ferchichi');
    await tester.enterText(field(1), 'mouna@example.tn');
    await tester.enterText(field(3), 'short');
    await press(tester, 'Créer mon compte');
    expect(app.auth.registrations, isEmpty);
    await tester.enterText(field(3), 'long-enough');
    await press(tester, 'Créer mon compte');
    expect(find.text('Confirmez votre e-mail'), findsOneWidget);
    expect(app.auth.registrations.single.languageCode, 'fr');
  });

  testWidgets('a lost code leads to the password', (tester) async {
    final app = TestApp();
    app.codes
      ..code = '204815'
      ..refusal = const CodeRevoked();
    await app.pump(tester);
    expect(find.text('Accueil'), findsNothing);
    await tester.enterText(field(0), '999999');
    await press(tester, 'Ouvrir');
    // Only the password is left.
    expect(find.byType(EditableText), findsNothing);
    await press(tester, 'Utiliser mon mot de passe');
    await tester.enterText(field(1), 'secret-123');
    await press(tester, 'Se connecter');
    expect(app.auth.signIns.single.$1, doctor.email);
    expect(find.text('Accueil'), findsOneWidget);
  });

  testWidgets('an expired session is renewed from the badge', (tester) async {
    final app = TestApp();
    await app.pump(tester, location: Routes.patients);
    app.statuses.add(const SyncStatus(sessionExpired: true));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Synchroniser maintenant'));
    await tester.pumpAndSettle();
    await tester.enterText(field(1), 'secret-123');
    await press(tester, 'Se connecter');
    // Back on the same page.
    expect(find.text('Aucun patient pour le moment'), findsOneWidget);
    expect(app.workspace.events.last, 'synchronize');
  });

  testWidgets('signing out warns about waiting changes', (tester) async {
    final app = TestApp()..workspace.waiting = 3;
    await app.pump(
      tester,
      location: Routes.settings,
      size: const Size(390, 1300),
    );
    await press(tester, 'Se déconnecter');
    expect(find.textContaining('3'), findsWidgets);
    await press(tester, 'Annuler');
    expect(app.auth.remembered, doctor);
    await press(tester, 'Se déconnecter');
    await press(tester, 'Se déconnecter');
    expect(find.text('J’ai déjà un compte'), findsOneWidget);
    expect(app.workspace.events, isNot(contains('erase account-1')));
  });

  testWidgets('a finger opens the locked application, the code still works', (
    tester,
  ) async {
    final app = TestApp();
    app.codes
      ..code = '204815'
      ..biometrics = true;
    app.biometrics
      ..available = true
      ..recognized = false;
    await app.pump(tester);
    expect(app.biometrics.asked, 1);
    expect(find.text('Saisissez votre code'), findsOneWidget);
    app.biometrics.recognized = true;
    await press(tester, 'Empreinte ou visage');
    expect(find.text('Saisissez votre code'), findsNothing);
  });
}
