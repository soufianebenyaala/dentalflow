import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app.dart';
import '../../support/fakes.dart';

void main() {
  setUpAll(loadFonts);

  for (final size in const [Size(320, 568), Size(840, 600)]) {
    for (final language in AppLanguage.values) {
      testWidgets('entry pages fit ${size.width} in ${language.code}', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final settings = DeviceSettings(language: language);
        for (final location in [
          Routes.welcome,
          Routes.login,
          Routes.register,
          Routes.forgotPassword,
        ]) {
          await TestApp(
            auth: FakeAuth(),
            settings: settings,
          ).pump(tester, size: size, location: location);
          expect(tester.takeException(), isNull, reason: location);
        }
        final locked = TestApp(settings: settings)..codes.code = '204815';
        await locked.pump(tester, size: size);
        expect(tester.takeException(), isNull);
        await TestApp(
          practices: FakePractices(),
          settings: settings,
        ).pump(tester, size: size);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
