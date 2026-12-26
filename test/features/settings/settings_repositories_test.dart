import 'dart:convert';
import 'dart:typed_data';

import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/appointments/domain/agenda_setup.dart';
import 'package:dentalflow/features/settings/data/database_storage_repository.dart';
import 'package:dentalflow/features/settings/data/local_practice_settings_repository.dart';
import 'package:dentalflow/features/settings/domain/local_storage.dart';
import 'package:dentalflow/features/settings/domain/practice_settings.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import '../../support/offline_account.dart';
import '../../support/sync_harness.dart';

void main() {
  late OfflineAccount account;
  setUp(() async => account = await OfflineAccount.open());
  tearDown(() => account.close());

  test('only what changed is queued', () async {
    final settings = LocalPracticeSettingsRepository(account.workspace);
    // The same hours in the order of the server.
    await account.db
        .update(account.db.practices)
        .write(
          const PracticesCompanion(
            openingHours: Value({
              'fri': [
                ['08:30', '12:00'],
              ],
              'mon': [
                ['14:00', '17:30'],
                ['08:30', '12:00'],
              ],
            }),
          ),
        );
    final saved = (await settings.watchPractice(practiceId).first)!;
    expect(saved.hours.onWeekday(1), const [
      OpeningPeriod(510, 720),
      OpeningPeriod(840, 1050),
    ]);
    await settings.savePractice(practiceId, saved);
    expect(await account.db.select(account.db.syncQueue).get(), isEmpty);

    await settings.savePractice(
      practiceId,
      saved.copyWith(vatRateBp: 550, phone: ' 71 000 010 '),
    );
    final queued = (await account.db.select(account.db.syncQueue).get()).single;
    expect(queued.practiceId, practiceId);
    expect(jsonDecode(queued.patch), {
      'vat_rate_bp': 550,
      'phone': '71 000 010',
    });
    expect(
      (await settings.watchPractice(practiceId).first)!.phone,
      '71 000 010',
    );
  });

  test('the person changes their own name', () async {
    final settings = LocalPracticeSettingsRepository(account.workspace);
    final own = (await settings.watchProfile(practiceId).first)!;
    expect(own.isDentist, isTrue);
    await settings.saveProfile(own.copyWith(name: 'Dr L. Mansouri'));
    expect(
      (await settings.watchProfile(practiceId).first)!.name,
      'Dr L. Mansouri',
    );
  });

  test('hours survive being written and read', () {
    final hours = OpeningHours.fromJson(const {
      'sat': [
        ['08:30', '13:00'],
      ],
    });
    expect(OpeningHours.fromJson(hours.toJson()), hours);
    expect(hours.withDay(6, const []), OpeningHours.fromJson(const {}));
  });

  test('rates and prefixes follow the rules of the server', () {
    expect(PracticeRules.parseRate('7'), 700);
    expect(PracticeRules.parseRate(' 5,5 '), 550);
    expect(PracticeRules.parseRate('100'), 10000);
    for (final text in ['', '-1', '101', '100,5', '7.123', 'sept']) {
      expect(PracticeRules.parseRate(text), isNull, reason: text);
    }
    expect(PracticeRules.prefix('FAC2027'), isTrue);
    expect(PracticeRules.prefix('fac'), isFalse);
    expect(PracticeRules.prefix(''), isFalse);
  });

  test('sent files leave the device, waiting ones stay', () async {
    final storage = DatabaseStorageRepository(account.workspace);
    await account.addPatient('p', 'Amira');
    final db = account.db;
    for (final (id, kind, sent) in [
      ('a', 'xray', true),
      ('b', 'photo', false),
    ]) {
      await db
          .into(db.documents)
          .insert(
            DocumentRow(
              id: id,
              practiceId: practiceId,
              patientId: 'p',
              kind: kind,
              title: id,
              mimeType: 'image/jpeg',
              sizeBytes: 200000,
              version: 1,
              createdAt: DateTime.utc(2027),
              updatedAt: DateTime.utc(2027),
            ),
          );
      await db
          .into(db.documentFiles)
          .insert(
            DocumentFilesCompanion.insert(
              documentId: id,
              bytes: Uint8List(200000),
              isSent: Value(sent),
            ),
          );
    }
    LocalStorage read(Result<LocalStorage> answer) =>
        (answer as Ok<LocalStorage>).value;
    final before = read(await storage.measure());
    expect(before.xrays, 200000);
    expect(before.photos, 200000);
    expect(before.free, 200000);

    expect(await storage.freeSentFiles(), isA<Ok<void>>());
    final after = read(await storage.measure());
    expect(after.xrays, 0);
    expect(after.photos, 200000);
    expect(after.free, 0);
    expect(after.total, lessThan(before.total - 150000));
  });
}
