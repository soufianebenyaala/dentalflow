import 'dart:io';

import 'package:dentalflow/core/database/app_database.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a database of the first version opens and keeps its records', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final directory = Directory.systemTemp.createTempSync('migration');
    addTearDown(() => directory.deleteSync(recursive: true));
    final file = File('${directory.path}/data.db');

    final old = AppDatabase(NativeDatabase(file));
    await old
        .into(old.patients)
        .insert(
          PatientsCompanion.insert(
            id: 'p1',
            practiceId: 'a',
            fullName: 'Amira',
          ),
        );
    await old.customStatement('DROP TABLE document_files');
    await old.customStatement('PRAGMA user_version = 1');
    await old.close();

    final db = AppDatabase(NativeDatabase(file));
    expect((await db.select(db.patients).get()).single.fullName, 'Amira');
    expect(await db.select(db.documentFiles).get(), isEmpty);
    await db.close();
  });
}
