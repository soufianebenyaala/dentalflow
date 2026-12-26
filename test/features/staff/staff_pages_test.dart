import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_switch.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app.dart';

const _tall = Size(390, 1100);
const _desktop = Size(1440, 1000);

void main() {
  setUpAll(loadFonts);

  testWidgets('phone: the team, an invitation and what was done', (
    tester,
  ) async {
    final app = TestApp();
    await app.pump(tester, location: Routes.staff, size: _tall);
    expect(find.text('Dentiste, titulaire'), findsOneWidget);
    expect(find.text('Rendez-vous déplacé'), findsOneWidget);

    await tester.tap(find.text('karim.jelassi@example.tn'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Annuler l’invitation'));
    await tester.pumpAndSettle();
    expect(app.staff.revoked, ['i1']);
    expect(find.text('Invitation annulée'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DfIconButton).last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'Nour@Example.tn');
    await tester.tap(find.text('Inviter'));
    await tester.pumpAndSettle();
    expect(app.practices.sent.single.$2, 'nour@example.tn');
  });

  testWidgets('a member changes role, or is suspended', (tester) async {
    final app = TestApp();
    await app.pump(tester, location: Routes.staff, size: _tall);
    await tester.tap(find.text('Ines Gharbi'));
    await tester.pumpAndSettle();
    app.staff.answer = const Err(NetworkFailure());
    await tester.tap(find.text('Suspendre l’accès'));
    await tester.pumpAndSettle();
    expect(app.staff.changed, isEmpty);
    expect(find.text('Suspendre l’accès'), findsOneWidget);

    app.staff.answer = const Ok(null);
    await tester.tap(find.text('Suspendre l’accès'));
    await tester.pumpAndSettle();
    expect(app.staff.changed, [('m3', PracticeRole.secretary, false)]);
    expect(find.text('Accès suspendu'), findsOneWidget);

    // Nobody changes the owner.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dr Leïla Mansouri'));
    await tester.pumpAndSettle();
    expect(find.textContaining('garde toujours'), findsOneWidget);
    expect(find.text('Suspendre l’accès'), findsNothing);
  });

  testWidgets('phone: permissions of a role', (tester) async {
    final app = TestApp();
    await app.pump(tester, location: Routes.permissions, size: _tall);
    await tester.tap(find.text('Notes cliniques'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(
      app.staff.access[PracticeRole.secretary],
      contains(Permission.clinicalNotes),
    );
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Dentiste'));
    await tester.pumpAndSettle();
    expect(find.text('Accès complet'), findsOneWidget);
    expect(find.text('Enregistrer'), findsNothing);
    final switches = tester.widgetList<DfSwitch>(find.byType(DfSwitch));
    expect(switches.every((s) => s.value && s.onChanged == null), isTrue);
  });

  testWidgets('desktop: everything on one page', (tester) async {
    final app = TestApp();
    await app.pump(tester, location: Routes.staff, size: _desktop);
    await tester.tap(find.bySemanticsLabel('Ordonnances, Assistant'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer les permissions'));
    await tester.pumpAndSettle();
    expect(
      app.staff.access[PracticeRole.assistant],
      contains(Permission.prescriptions),
    );
    expect(find.text('Permissions enregistrées'), findsOneWidget);
  });

  testWidgets('offline, the members stay', (tester) async {
    final app = TestApp();
    app.staff.online = const Err(NetworkFailure());
    await app.pump(tester, location: Routes.staff, size: _tall);
    expect(find.text('Ines Gharbi'), findsOneWidget);
    expect(find.textContaining('indisponibles'), findsOneWidget);
    app.staff.online = null;
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('indisponibles'), findsNothing);
    expect(find.text('Rendez-vous déplacé'), findsOneWidget);
  });

  testWidgets('needs its permission', (tester) async {
    final app = TestApp();
    app.practices.permissions = {Permission.agenda};
    await app.pump(tester, location: Routes.staff);
    expect(find.text('Ines Gharbi'), findsNothing);
  });

  testWidgets('Arabic with large text fits', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    const settings = DeviceSettings(language: AppLanguage.arabic);
    for (final (size, page) in [
      (const Size(390, 2000), Routes.staff),
      (const Size(390, 2000), Routes.permissions),
      (const Size(1440, 2000), Routes.staff),
    ]) {
      await TestApp(settings: settings)
          .pump(tester, size: size, location: page);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
