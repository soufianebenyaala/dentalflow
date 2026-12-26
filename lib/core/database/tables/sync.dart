import 'package:drift/drift.dart';

/// Where an entry of the queue stands.
enum QueueStatus {
  /// Will be sent by the next cycle.
  pending,

  /// Somebody else changed the same field. The person chooses.
  conflict,

  /// The server refused it. The person corrects or retries.
  rejected,
}

/// Changes made on this device and not yet confirmed by the server.
@TableIndex(name: 'sync_queue_entity', columns: {#entityTable, #entityId})
@DataClassName('QueueEntry')
class SyncQueue extends Table {
  IntColumn get seq => integer().autoIncrement()();

  /// Identifies the operation on the server, so that sending it twice applies
  /// it once.
  TextColumn get opId => text().unique()();
  TextColumn get practiceId => text()();
  TextColumn get entityTable => text()();
  TextColumn get entityId => text()();
  BoolColumn get isInsert => boolean()();

  /// JSON of the changed fields, and of their values before the change.
  TextColumn get patch => text()();
  TextColumn get base => text()();
  TextColumn get status =>
      textEnum<QueueStatus>().withDefault(Constant(QueueStatus.pending.name))();

  /// JSON list, only for a conflict.
  TextColumn get conflictFields => text().nullable()();
  TextColumn get errorCode => text().nullable()();
  TextColumn get errorMessage => text().nullable()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  IntColumn get createdAt => integer()();
}

/// Last version confirmed by the server for records that have waiting changes.
/// It allows giving up a change and comparing both sides of a conflict.
@DataClassName('ShadowRow')
class SyncShadows extends Table {
  TextColumn get entityTable => text()();
  TextColumn get entityId => text()();

  /// Null when the server does not know the record yet.
  TextColumn get serverRow => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {entityTable, entityId};
}

@DataClassName('SyncCursorRow')
class SyncCursors extends Table {
  TextColumn get practiceId => text()();
  TextColumn get entityTable => text()();
  IntColumn get afterXid => integer()();
  TextColumn get afterId => text()();

  @override
  Set<Column<Object>> get primaryKey => {practiceId, entityTable};
}

/// Small values of the synchronization: epoch, last success, access.
@DataClassName('SyncValueRow')
class SyncValues extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}
