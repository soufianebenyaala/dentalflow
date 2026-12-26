import 'package:dentalflow/gallery.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app.dart';

void main() {
  setUpAll(loadFonts);

  Future<void> pump(
    WidgetTester tester, {
    Size size = laptop,
    ThemeMode mode = ThemeMode.light,
    Locale locale = const Locale('fr'),
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(Gallery(mode: mode, locale: locale));
    await tester.pumpAndSettle();
  }

  for (final (name, size, mode, locale) in [
    ('desktop_light', const Size(1440, 1640), ThemeMode.light, 'fr'),
    ('desktop_dark', const Size(1440, 1640), ThemeMode.dark, 'fr'),
    ('phone_arabic', const Size(390, 2700), ThemeMode.light, 'ar'),
  ]) {
    testWidgets('components look like the reference, $name', (tester) async {
      await pump(tester, size: size, mode: mode, locale: Locale(locale));
      await expectLater(
        find.byType(Gallery),
        matchesGoldenFile('goldens/components_$name.png'),
      );
    });
  }

  for (final width in [320.0, 390.0, 840.0, 1200.0]) {
    testWidgets('components fit $width with large text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pump(tester, size: Size(width, 6000));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('controls answer to touch', (tester) async {
    await pump(tester, size: const Size(1440, 1640));
    await tester.tap(find.text('Rappel par SMS'));
    await tester.tap(find.text('Paiements'));
    await tester.tap(find.text('Patient ↑'));
    await tester.pumpAndSettle();
    expect(find.text('Patient ↓'), findsOneWidget);
    expect(
      tester.getSemantics(find.text('Paiements')),
      isSemantics(isSelected: true),
    );
    expect(
      tester.getSemantics(find.text('Rappel par SMS')),
      isSemantics(isToggled: false),
    );
  });

  testWidgets('touch targets and labels follow the guidelines', (tester) async {
    await pump(tester, size: const Size(390, 2700));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  });

  testWidgets('a panel is a sheet on a phone and a dialog on a computer', (
    tester,
  ) async {
    for (final (size, type) in [
      (const Size(390, 2700), BottomSheet),
      (const Size(1440, 1640), Dialog),
    ]) {
      await pump(tester, size: size);
      await tester.tap(find.text('Ouvrir'));
      await tester.pumpAndSettle();
      expect(find.byType(type), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Changer le statut'), findsNothing);
    }
  });

  testWidgets('a toast confirms, then leaves', (tester) async {
    await pump(tester, size: const Size(1440, 1640));
    await tester.tap(find.text('Confirmer'));
    await tester.pumpAndSettle();
    expect(find.text('Fiche enregistrée'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Fiche enregistrée'), findsNothing);
  });
}
