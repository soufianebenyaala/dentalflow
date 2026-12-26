import 'dart:convert';

import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/database/converters.dart';
import 'package:dentalflow/core/sync/synced_tables.dart';
import 'package:drift/drift.dart';

/// A record as the server writes it in JSON.
typedef ServerRow = Map<String, Object?>;

typedef SyncedTableInfo = TableInfo<Table, Object?>;

/// Converts between server JSON and local SQL values, and reads or writes
/// whole records by table name. Column types come from the Drift tables, so
/// there is no second description to keep up to date.
class RowCodec {
  RowCodec(this._db)
    : _tables = {
        for (final table in _db.allTables)
          if (syncedTables.containsKey(table.actualTableName))
            table.actualTableName: table,
      };

  final AppDatabase _db;
  final Map<String, SyncedTableInfo> _tables;

  SyncedTableInfo table(String name) => _tables[name]!;

  /// Local SQL values of [row]. Columns this version of the application does
  /// not know are left out.
  Map<String, Object?> toLocal(String table, ServerRow row) {
    final columns = _tables[table]!.columnsByName;
    return {
      for (final MapEntry(:key, :value) in row.entries)
        if (columns[key] case final column?) key: _toSql(column, value),
    };
  }

  ServerRow toServer(String table, Map<String, Object?> local) {
    final columns = _tables[table]!.columnsByName;
    return {
      for (final MapEntry(:key, :value) in local.entries)
        key: _toJson(columns[key]!, value),
    };
  }

  /// Values set in a companion, by column name.
  Map<String, Object?> valuesOf(Insertable<Object?> companion) => {
    for (final MapEntry(:key, :value) in companion.toColumns(false).entries)
      key: switch (value) {
        Variable(value: final bool flag) => flag ? 1 : 0,
        Variable(:final value) => value,
        _ => throw ArgumentError('$key is not a plain value'),
      },
  };

  Future<Map<String, Object?>?> read(String table, String id) async {
    final row = await _db
        .customSelect(
          'SELECT * FROM "$table" WHERE id = ?',
          variables: [Variable(id)],
        )
        .getSingleOrNull();
    return row?.data;
  }

  Future<void> upsert(String table, Map<String, Object?> values) {
    final names = values.keys.map((name) => '"$name"');
    final updates = names
        .where((name) => name != '"id"')
        .map((name) => '$name = excluded.$name')
        .join(', ');
    return _db.customInsert(
      'INSERT INTO "$table" (${names.join(', ')}) '
      'VALUES (${List.filled(values.length, '?').join(', ')}) '
      'ON CONFLICT (id) DO UPDATE SET $updates',
      variables: _variables(values.values),
      updates: {_tables[table]!},
    );
  }

  Future<void> insert(String table, Map<String, Object?> values) =>
      _db.customInsert(
        'INSERT INTO "$table" (${values.keys.map((n) => '"$n"').join(', ')}) '
        'VALUES (${List.filled(values.length, '?').join(', ')})',
        variables: _variables(values.values),
        updates: {_tables[table]!},
      );

  Future<void> update(String table, String id, Map<String, Object?> values) =>
      _db.customUpdate(
        'UPDATE "$table" '
        'SET ${values.keys.map((n) => '"$n" = ?').join(', ')} WHERE id = ?',
        variables: _variables([...values.values, id]),
        updates: {_tables[table]!},
        updateKind: UpdateKind.update,
      );

  Future<void> remove(String table, String id) => _db.customUpdate(
    'DELETE FROM "$table" WHERE id = ?',
    variables: [Variable(id)],
    updates: {_tables[table]!},
    updateKind: UpdateKind.delete,
  );

  static List<Variable<Object>> _variables(Iterable<Object?> values) => [
    for (final value in values) Variable<Object>(value),
  ];

  static Object? _toSql(GeneratedColumn<Object> column, Object? json) {
    if (json == null) return null;
    if (_isInstant(column)) {
      return DateTime.parse(json as String).microsecondsSinceEpoch;
    }
    if (_isJson(column)) return jsonEncode(json);
    if (json is bool) return json ? 1 : 0;
    return json;
  }

  static Object? _toJson(GeneratedColumn<Object> column, Object? sql) {
    if (sql == null) return null;
    if (_isInstant(column)) {
      return const InstantConverter().fromSql(sql as int).toIso8601String();
    }
    if (_isJson(column)) return jsonDecode(sql as String);
    if (column.type == DriftSqlType.bool) return sql == 1 || sql == true;
    return sql;
  }

  static bool _isInstant(GeneratedColumn<Object> column) =>
      column is GeneratedColumnWithTypeConverter &&
      column.converter is TypeConverter<DateTime?, int?>;

  static bool _isJson(GeneratedColumn<Object> column) =>
      column is GeneratedColumnWithTypeConverter &&
      (column.converter is TypeConverter<List<String>?, String?> ||
          column.converter is TypeConverter<Map<String, Object?>?, String?>);
}
