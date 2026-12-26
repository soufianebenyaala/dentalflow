import 'dart:async';
import 'dart:io';

import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/database/database_opener.dart';
import 'package:dentalflow/core/session/account_workspace.dart';
import 'package:dentalflow/core/sync/sync_status.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

import '../../support/fake_files.dart';
import '../../support/fake_server.dart';
import '../../support/sync_harness.dart';

class MemoryKeys implements DatabaseKeyStore {
  final keys = <String, String>{};

  @override
  Future<void> delete(String accountId) async => keys.remove(accountId);

  @override
  Future<String?> read(String accountId) async => keys[accountId];

  @override
  Future<void> write(String accountId, String key) async =>
      keys[accountId] = key;
}

/// The files, the encryption and the engine together, as in the application.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Directory directory;
  late FakeServer server;
  late AccountWorkspace workspace;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('workspace');
    server = FakeServer()..addMember(practiceId);
    workspace = AccountWorkspace(
      opener: DatabaseOpener(
        directory: directory,
        keys: MemoryKeys(),
        now: DateTime.now,
      ),
      remote: server,
      files: FakeFiles(),
      connectivity: () => const Stream.empty(),
      newId: const Uuid().v4,
      now: DateTime.now,
    );
  });

  tearDown(() async {
    await workspace.close();
    directory.deleteSync(recursive: true);
  });

  Future<void> addPatient(String name) => workspace.services.store.insert(
    workspace.services.database.patients,
    PatientsCompanion.insert(
      id: const Uuid().v4(),
      practiceId: practiceId,
      fullName: name,
    ),
  );

  test('signing out and in again keeps the changes made offline', () async {
    await workspace.open(userId);
    await workspace.services.engine.refreshMemberships();
    await addPatient('Amel');
    expect(await workspace.waitingChanges(), 1);

    await workspace.close();
    expect(await workspace.waitingChanges(), 0);
    await workspace.open(userId);
    expect(await workspace.waitingChanges(), 1);

    final done = workspace.syncStatuses.firstWhere(
      (status) => status.display == SyncDisplay.upToDate,
    );
    await workspace.synchronize();
    await done.timeout(const Duration(seconds: 10));
    expect(await workspace.waitingChanges(), 0);
    expect(server.table('patients').values.single['full_name'], 'Amel');
  });

  test('another account does not see the first one', () async {
    await workspace.open(userId);
    await workspace.services.engine.refreshMemberships();
    await addPatient('Amel');
    await workspace.open('another-account');
    expect(await workspace.waitingChanges(), 0);
    final database = workspace.services.database;
    expect(await database.select(database.patients).get(), isEmpty);
  });

  test('erasing removes the file of the account', () async {
    await workspace.open(userId);
    await workspace.waitingChanges();
    expect(directory.listSync(), isNotEmpty);
    await workspace.erase(userId);
    expect(directory.listSync(), isEmpty);
  });
}
