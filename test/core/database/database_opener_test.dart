import 'dart:convert';
import 'dart:io';

import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/database/database_opener.dart';
import 'package:flutter_test/flutter_test.dart';

class MemoryKeyStore implements DatabaseKeyStore {
  final keys = <String, String>{};

  @override
  Future<String?> read(String accountId) async => keys[accountId];

  @override
  Future<void> write(String accountId, String key) async =>
      keys[accountId] = key;

  @override
  Future<void> delete(String accountId) async => keys.remove(accountId);
}

void main() {
  late Directory directory;
  late MemoryKeyStore keys;
  late DatabaseOpener opener;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('dentalflow');
    keys = MemoryKeyStore();
    opener = DatabaseOpener(
      directory: directory,
      keys: keys,
      now: DateTime.now,
    );
  });

  tearDown(() => directory.deleteSync(recursive: true));

  Future<void> addPatient(AppDatabase db) => db
      .into(db.patients)
      .insert(
        PatientsCompanion.insert(
          id: 'p',
          practiceId: 'x',
          fullName: 'Amira Ben Salah',
        ),
      );

  test('the file is encrypted and opens again with its key', () async {
    var db = await opener.open('one');
    await addPatient(db);
    await db.close();
    final bytes = File('${directory.path}/account_one.db').readAsBytesSync();
    final text = latin1.decode(bytes);
    expect(text, isNot(contains('SQLite format 3')));
    expect(text, isNot(contains('Amira')));
    db = await opener.open('one');
    expect(await db.select(db.patients).get(), hasLength(1));
    await db.close();
  });

  test('two accounts do not share anything', () async {
    final one = await opener.open('one');
    await addPatient(one);
    final two = await opener.open('two');
    expect(await two.select(two.patients).get(), isEmpty);
    expect(keys.keys['one'], isNot(keys.keys['two']));
    await one.close();
    await two.close();
  });

  for (final (name, change) in [
    ('lost', (MemoryKeyStore k) => k.keys.clear()),
    ('wrong', (MemoryKeyStore k) => k.keys['one'] = 'other'),
  ]) {
    test('with a $name key the file is set aside, not deleted', () async {
      var db = await opener.open('one');
      await addPatient(db);
      await db.close();
      change(keys);
      db = await opener.open('one');
      expect(await db.select(db.patients).get(), isEmpty);
      await db.close();
      expect(
        directory.listSync().where((f) => f.path.endsWith('.locked')),
        isNotEmpty,
      );
    });
  }

  test('erasing removes the file and the key', () async {
    final db = await opener.open('one');
    await addPatient(db);
    await db.close();
    await opener.erase('one');
    expect(directory.listSync(), isEmpty);
    expect(keys.keys, isEmpty);
  });
}
