import 'dart:io';

import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/database/database_opener.dart';
import 'package:dentalflow/core/session/account_workspace.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:uuid/uuid.dart';

import 'fake_server.dart';
import 'sync_harness.dart';

/// The member that [FakeServer.addMember] creates.
const offlineDentist = 'm-$userId-$practiceId';

/// The encrypted database and the queue of a dentist without a network, as in
/// the application.
class OfflineAccount {
  OfflineAccount._(this._directory, this.workspace);

  final Directory _directory;
  final AccountWorkspace workspace;

  AppDatabase get db => workspace.services.database;

  static Future<OfflineAccount> open() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final directory = Directory.systemTemp.createTempSync('account');
    final workspace = AccountWorkspace(
      opener: DatabaseOpener(
        directory: directory,
        keys: _MemoryKeys(),
        now: DateTime.now,
      ),
      remote: FakeServer()..addMember(practiceId),
      connectivity: () => const Stream.empty(),
      newId: const Uuid().v4,
      now: DateTime.now,
    );
    await workspace.open(userId);
    await workspace.services.engine.refreshMemberships();
    return OfflineAccount._(directory, workspace);
  }

  Future<void> addPatient(String id, String fullName) => db
      .into(db.patients)
      .insert(
        PatientsCompanion.insert(
          id: id,
          practiceId: practiceId,
          fullName: fullName,
        ),
      );

  Future<void> close() async {
    await workspace.close();
    _directory.deleteSync(recursive: true);
  }
}

class _MemoryKeys implements DatabaseKeyStore {
  final _keys = <String, String>{};

  @override
  Future<void> delete(String accountId) async => _keys.remove(accountId);

  @override
  Future<String?> read(String accountId) async => _keys[accountId];

  @override
  Future<void> write(String accountId, String key) async =>
      _keys[accountId] = key;
}
