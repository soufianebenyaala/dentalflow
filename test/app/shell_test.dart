import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/shell/section.dart';
import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

void main() {
  setUpAll(loadFonts);

  test('sections and paths are unique', () {
    final paths = AppSection.values.map((s) => s.path).toSet();
    expect(paths, hasLength(AppSection.values.length));
  });

  testWidgets('a phone shows five entries at the bottom', (tester) async {
    await pumpApp(tester);
    for (final label in ['Accueil', 'Patients', 'Agenda', 'Clinique', 'Plus']) {
      // The dashboard also names the patients.
      expect(find.text(label), findsWidgets);
    }
    expect(find.text('Odontogramme'), findsNothing);
    // The bar keeps to the bottom and leaves the height to the page.
    expect(tester.getTopLeft(find.text('Accueil')).dy, greaterThan(760));
  });

  testWidgets('"Plus" leads to the other sections', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Plus'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Factures'));
    await tester.pumpAndSettle();
    expect(find.text('À encaisser'), findsOneWidget);
  });

  testWidgets('a computer shows the sidebar, which can be folded', (
    tester,
  ) async {
    await pumpApp(tester, size: laptop);
    expect(find.text('Dossiers cliniques'), findsOneWidget);
    expect(find.text('Accueil'), findsNothing);
    await tester.tap(find.byTooltip('Réduire ou ouvrir le menu'));
    await tester.pumpAndSettle();
    expect(find.text('Dossiers cliniques'), findsNothing);
    expect(find.byTooltip('Dossiers cliniques'), findsOneWidget);
  });

  testWidgets('the language changes at once, and Arabic goes right to left', (
    tester,
  ) async {
    await pumpApp(tester, location: Routes.settingsOf('appearance'));
    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();
    expect(find.text('اللغة والمظهر'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text('اللغة والمظهر'))),
      TextDirection.rtl,
    );
  });

  testWidgets('an unknown address offers a way back', (tester) async {
    await pumpApp(tester, location: '/nowhere');
    expect(find.text('Page introuvable'), findsOneWidget);
    await tester.tap(find.text('Revenir à l’accueil'));
    await tester.pumpAndSettle();
    expect(find.text('Accueil'), findsOneWidget);
  });

  for (final size in const [
    Size(320, 568),
    phone,
    Size(840, 600),
    Size(1200, 700),
    laptop,
  ]) {
    for (final language in AppLanguage.values) {
      testWidgets('nothing overflows at ${size.width} in ${language.code}', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        for (final location in [Routes.home, Routes.more, Routes.settings]) {
          await pumpApp(
            tester,
            size: size,
            location: location,
            settings: DeviceSettings(language: language),
          );
          expect(tester.takeException(), isNull);
        }
      });
    }
  }
}
