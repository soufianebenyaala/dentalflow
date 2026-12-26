import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/sync/sync_engine.dart';
import 'package:dentalflow/core/sync/sync_remote.dart';
import 'package:dentalflow/core/sync/sync_store.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:uuid/uuid.dart';

const practiceId = 'aaaaaaaa-0000-0000-0000-000000000000';
const userId = 'a0000000-0000-0000-0000-000000000001';

/// One device: a real SQLite database in memory and the real engine.
class Device {
  Device(SyncRemote remote, {String user = userId}) {
    // Several devices, each with its own database.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    store = SyncStore(db, newId: const Uuid().v4, now: DateTime.now);
    access = LocalAccess(db, user);
    engine = SyncEngine(store: store, remote: remote, access: access);
  }

  late final AppDatabase db;
  late final SyncStore store;
  late final LocalAccess access;
  late final SyncEngine engine;

  Future<void> join({String role = 'dentist', bool isOwner = true}) => db
      .into(db.practiceMembers)
      .insertOnConflictUpdate(
        PracticeMembersCompanion.insert(
          id: 'm-$userId',
          practiceId: practiceId,
          userId: access.userId,
          role: role,
          isOwner: Value(isOwner),
          displayName: 'Dr Test',
        ),
      );

  Future<String> addPatient(String name, {String? phone}) async {
    final id = const Uuid().v4();
    await store.insert(
      db.patients,
      PatientsCompanion.insert(
        id: id,
        practiceId: practiceId,
        fullName: name,
        phone: Value(phone),
      ),
    );
    return id;
  }

  Future<bool> edit(String id, PatientsCompanion values) =>
      store.update(db.patients, id, values);

  Future<PatientRow?> patient(String id) =>
      (db.select(db.patients)..where((p) => p.id.equals(id))).getSingleOrNull();

  Future<List<QueueEntry>> queue() => (db.select(
    db.syncQueue,
  )..orderBy([(q) => OrderingTerm.asc(q.seq)])).get();
}
