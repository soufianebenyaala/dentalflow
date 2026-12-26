import 'dart:io';

import 'package:dentalflow/app/app.dart';
import 'package:dentalflow/app/router/app_router.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:dentalflow/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class MemorySettingsRepository implements DeviceSettingsRepository {
  MemorySettingsRepository([this.settings = const DeviceSettings()]);

  DeviceSettings settings;

  @override
  DeviceSettings read() => settings;

  @override
  Future<void> save(DeviceSettings settings) async => this.settings = settings;
}

const phone = Size(390, 844);
const laptop = Size(1440, 900);

/// Real fonts, so that text takes its real width.
Future<void> loadFonts() async {
  for (final (family, prefix) in [
    ('Plus Jakarta Sans', 'PlusJakartaSans'),
    ('IBM Plex Sans Arabic', 'IBMPlexSansArabic'),
  ]) {
    final loader = FontLoader(family);
    for (final file in Directory('assets/fonts').listSync().whereType<File>()) {
      if (file.path.contains(prefix) && file.path.endsWith('.ttf')) {
        loader.addFont(
          file.readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
        );
      }
    }
    await loader.load();
  }
}

Future<void> pumpApp(
  WidgetTester tester, {
  Size size = phone,
  DeviceSettings settings = const DeviceSettings(language: AppLanguage.french),
  String location = Routes.home,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(tester.view.reset);
  final cubit = SettingsCubit(MemorySettingsRepository(settings));
  final router = createRouter(initialLocation: location);
  addTearDown(cubit.close);
  addTearDown(router.dispose);
  await tester.pumpWidget(DentalFlowApp(router: router, settingsCubit: cubit));
  await tester.pumpAndSettle();
}
