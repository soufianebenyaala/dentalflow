import 'package:dentalflow/core/database/converters.dart';
import 'package:drift/drift.dart';

/// Columns shared by every table that exists on both sides. Names and meaning
/// are those of the server, see docs/database.md.
///
/// There are no local foreign keys: a record can arrive before its parent.
mixin SyncedTable on Table {
  TextColumn get id => text()();

  /// 0 until the server has confirmed the record once.
  IntColumn get version => integer().withDefault(const Constant(0))();
  IntColumn get createdAt =>
      integer().map(const InstantConverter()).nullable()();
  TextColumn get createdBy => text().nullable()();
  IntColumn get updatedAt =>
      integer().map(const InstantConverter()).nullable()();
  TextColumn get updatedBy => text().nullable()();
  IntColumn get deletedAt =>
      integer().map(const InstantConverter()).nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// A synchronized table whose records belong to one practice.
mixin PracticeTable on SyncedTable {
  TextColumn get practiceId => text()();
}
