import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/appointments/domain/agenda_setup.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:dentalflow/features/settings/presentation/settings_section.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app.dart';
import '../../support/fakes.dart';

const _tall = Size(390, 1300);
const _desktop = Size(1440, 1000);

void main() {
  setUpAll(loadFonts);

  Future<void> press(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  Future<void> closeToast(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  }

  Finder field(int index) => find.byType(EditableText).at(index);

  testWidgets('phone: from the list to a section and back', (tester) async {
    final app = TestApp();
    await app.pump(tester, location: Routes.settings, size: _tall);
    await press(tester, 'Cabinet');
    await tester.enterText(field(0), '');
    await press(tester, 'Enregistrer');
    expect(find.text('Saisissez un nom'), findsOneWidget);
    await tester.enterText(field(0), 'Cabinet Rezgui');
    await press(tester, 'Enregistrer');
    expect(app.practiceSettings.practice.name, 'Cabinet Rezgui');
    expect(find.text('Réglages enregistrés'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Facturation'), findsOneWidget);
  });

  testWidgets('hours: one day, then the whole week', (tester) async {
    final app = TestApp();
    await app.pump(
      tester,
      location: Routes.settingsOf('hours'),
      size: _desktop,
    );
    final range = find.textContaining('14:00');
    expect(range, findsNWidgets(5));
    await tester.tap(range.first);
    await tester.pumpAndSettle();
    await tester.enterText(field(0), '11:00');
    await press(tester, 'Appliquer');
    expect(find.textContaining('Vérifiez les heures'), findsOneWidget);
    await tester.enterText(field(0), '13:30');
    await press(tester, 'Appliquer du lundi au vendredi');
    await press(tester, 'Enregistrer');
    final hours = app.practiceSettings.practice.hours;
    for (var day = 1; day <= 5; day++) {
      expect(hours.onWeekday(day), const [
        OpeningPeriod(510, 720),
        OpeningPeriod(810, 1050),
      ]);
    }
    expect(hours.onWeekday(6), hasLength(1));
  });

  testWidgets('billing refuses what the server would refuse', (tester) async {
    final app = TestApp();
    await app.pump(
      tester,
      location: Routes.settingsOf('billing'),
      size: _desktop,
    );
    await tester.enterText(field(0), '120');
    await tester.enterText(field(1), 'fa-c');
    await press(tester, 'Enregistrer');
    expect(find.textContaining('Un taux de 0 à 100'), findsOneWidget);
    await tester.enterText(field(0), '5,5');
    await press(tester, 'Enregistrer');
    expect(app.practiceSettings.practice.vatRateBp, 550);
    expect(app.practiceSettings.practice.invoicePrefix, 'FAC');
  });

  testWidgets('security: code, finger, lock and password', (tester) async {
    final app = TestApp();
    app.biometrics.available = true;
    await app.pump(
      tester,
      location: Routes.settingsOf('security'),
      size: _tall,
    );
    expect(find.text('Empreinte ou visage'), findsNothing);
    await press(tester, 'Code local');
    await tester.enterText(field(0), '123456');
    await press(tester, 'Enregistrer');
    expect(app.codes.code, isNull);
    await tester.enterText(field(0), '204815');
    await press(tester, 'Enregistrer');
    expect(app.codes.code, '204815');
    await press(tester, 'Empreinte ou visage');
    expect(app.codes.biometrics, isTrue);
    await press(tester, '15 min');

    await press(tester, 'Déconnecter les autres appareils');
    expect(app.auth.signedOutElsewhere, 1);
    await closeToast(tester);

    await press(tester, 'Changer le mot de passe');
    app.auth.signInAnswer = const Err(
      AuthFailure(AuthFailureReason.invalidCredentials),
    );
    await tester.enterText(field(0), 'faux');
    await tester.enterText(field(1), 'nouveau-mot');
    await tester.enterText(field(2), 'nouveau-mot');
    await press(tester, 'Changer le mot de passe');
    expect(find.text('Mot de passe changé'), findsNothing);
    app.auth.signInAnswer = const Ok(doctor);
    await press(tester, 'Changer le mot de passe');
    expect(find.text('Mot de passe changé'), findsOneWidget);
    await closeToast(tester);

    await press(tester, 'Code local');
    expect(app.codes.code, isNull);
    expect(app.codes.biometrics, isFalse);
  });

  testWidgets('storage frees what the server has', (tester) async {
    final app = TestApp();
    await app.pump(tester, location: Routes.settingsOf('storage'), size: _tall);
    expect(find.text('780,0 Mo'), findsOneWidget);
    await press(tester, 'Libérer l’espace déjà synchronisé');
    expect(find.text('Aucun fichier à libérer.'), findsOneWidget);
  });

  testWidgets('without the permission, only what is personal', (tester) async {
    final app = TestApp();
    app.practices.permissions = {Permission.agenda};
    await app.pump(tester, location: Routes.settings, size: _tall);
    expect(find.text('Facturation'), findsNothing);
    expect(find.text('Sécurité'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    final other = TestApp();
    other.practices.permissions = {Permission.agenda};
    await other.pump(
      tester,
      location: Routes.settingsOf('billing'),
      size: _desktop,
    );
    expect(find.text('Taux de TVA (%)'), findsNothing);
    expect(find.text('Spécialité'), findsOneWidget);
  });

  testWidgets('Arabic with large text fits', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    const settings = DeviceSettings(language: AppLanguage.arabic);
    for (final size in [const Size(390, 2400), const Size(1440, 2000)]) {
      for (final section in SettingsSection.values) {
        final app = TestApp(settings: settings)..codes.code = null;
        await app.pump(
          tester,
          size: size,
          location: Routes.settingsOf(section.name),
        );
        await tester.pumpWidget(const SizedBox());
      }
    }
  });
}
