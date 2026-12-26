import 'dart:convert';
import 'dart:math' as math;

import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/database/tables/sync.dart';
import 'package:dentalflow/core/sync/row_codec.dart';
import 'package:dentalflow/core/sync/sync_remote.dart';
import 'package:dentalflow/core/sync/synced_tables.dart';
import 'package:drift/drift.dart';
import 'package:equatable/equatable.dart';

/// How many changes wait, and in what state.
class QueueSummary extends Equatable {
  const QueueSummary({this.pending = 0, this.conflicts = 0, this.rejected = 0});

  final int pending;
  final int conflicts;
  final int rejected;

  int get total => pending + conflicts + rejected;

  @override
  List<Object?> get props => [pending, conflicts, rejected];
}

/// The queue and the local records, always changed together in one
/// transaction. Rules are explained in docs/synchronization.md.
///
/// A record with waiting changes shows the last server version with those
/// changes applied on top. The server version alone is kept in a shadow.
class SyncStore {
  SyncStore(this._db, {required this._newId, required this._now})
    : _codec = RowCodec(_db);

  static const _conflictCode = 'conflict';
  static const _epochKey = 'epoch';
  static const _lastSuccessKey = 'last_success';

  final AppDatabase _db;
  final String Function() _newId;
  final DateTime Function() _now;
  final RowCodec _codec;

  // Local changes -------------------------------------------------------------

  /// Saves a new record and queues it.
  Future<void> insert(SyncedTableInfo table, Insertable<Object?> companion) =>
      _db.transaction(() async {
        final values = _codec.valuesOf(companion);
        final id = values['id']! as String;
        final practiceId = values['practice_id']! as String;
        await _codec.insert(table.actualTableName, {
          ...values,
          'created_at': _now().microsecondsSinceEpoch,
          'updated_at': _now().microsecondsSinceEpoch,
        });
        await _saveShadow(table.actualTableName, id, null);
        final patch = {...values}
          ..remove('id')
          ..remove('practice_id');
        await _enqueue(
          practiceId: practiceId,
          table: table.actualTableName,
          id: id,
          isInsert: true,
          patch: _codec.toServer(table.actualTableName, patch),
          base: const {},
        );
      });

  /// Saves the fields set in [companion] that really change, and queues them.
  /// Returns false when nothing changes. With [mergeWithLast], the change joins
  /// the last entry of the queue when it is about the same record and was never
  /// sent: a text saved while it is typed then leaves as one change.
  Future<bool> update(
    SyncedTableInfo table,
    String id,
    Insertable<Object?> companion, {
    bool mergeWithLast = false,
  }) => _db.transaction(() async {
    final name = table.actualTableName;
    final current = await _codec.read(name, id);
    if (current == null) throw StateError('$name/$id is not on this device');
    final patch = {
      for (final MapEntry(:key, :value) in _codec.valuesOf(companion).entries)
        if (current[key] != value) key: value,
    };
    if (patch.isEmpty) return false;
    if (await _shadow(name, id) == null) {
      await _saveShadow(name, id, _codec.toServer(name, current));
    }
    await _codec.update(name, id, {
      ...patch,
      'updated_at': _now().microsecondsSinceEpoch,
    });
    final sent = _codec.toServer(name, patch);
    final base = _codec.toServer(name, {
      for (final key in patch.keys) key: current[key],
    });
    if (mergeWithLast && await _joinLast(name, id, sent, base)) return true;
    await _enqueue(
      practiceId: (current['practice_id'] ?? id) as String,
      table: name,
      id: id,
      isInsert: false,
      patch: sent,
      base: base,
    );
    return true;
  });

  /// Only the very last entry can grow: what it now refers to is never created
  /// after it. An entry that was sent once keeps its content for good.
  Future<bool> _joinLast(
    String table,
    String id,
    ServerRow patch,
    ServerRow base,
  ) async {
    final last =
        await (_db.select(_db.syncQueue)
              ..orderBy([(q) => OrderingTerm.desc(q.seq)])
              ..limit(1))
            .getSingleOrNull();
    if (last == null ||
        last.entityTable != table ||
        last.entityId != id ||
        last.status != QueueStatus.pending ||
        last.attempts > 0) {
      return false;
    }
    await _write(
      last,
      SyncQueueCompanion(
        patch: Value(jsonEncode({..._decode(last.patch), ...patch})),
        base: last.isInsert
            ? const Value.absent()
            : Value(jsonEncode({...base, ..._decode(last.base)})),
      ),
    );
    return true;
  }

  Future<void> _enqueue({
    required String practiceId,
    required String table,
    required String id,
    required bool isInsert,
    required ServerRow patch,
    required ServerRow base,
  }) => _db
      .into(_db.syncQueue)
      .insert(
        SyncQueueCompanion.insert(
          opId: _newId(),
          practiceId: practiceId,
          entityTable: table,
          entityId: id,
          isInsert: isInsert,
          patch: jsonEncode(patch),
          base: jsonEncode(base),
          createdAt: _now().microsecondsSinceEpoch,
        ),
      );

  // Reading the queue ---------------------------------------------------------

  Stream<QueueSummary> watchSummary() {
    final count = _db.syncQueue.seq.count();
    final query = _db.selectOnly(_db.syncQueue)
      ..addColumns([_db.syncQueue.status, count])
      ..groupBy([_db.syncQueue.status]);
    return query.watch().map((rows) {
      final counts = {
        for (final row in rows)
          row.readWithConverter(_db.syncQueue.status): row.read(count) ?? 0,
      };
      return QueueSummary(
        pending: counts[QueueStatus.pending] ?? 0,
        conflicts: counts[QueueStatus.conflict] ?? 0,
        rejected: counts[QueueStatus.rejected] ?? 0,
      );
    }).distinct();
  }

  Future<int> countWaiting() => _db.syncQueue.count().getSingle();

  /// Entries that need a person, oldest first.
  Stream<List<QueueEntry>> watchProblems() =>
      (_db.select(_db.syncQueue)
            ..where((q) => q.status.equalsValue(QueueStatus.pending).not())
            ..orderBy([(q) => OrderingTerm.asc(q.seq)]))
          .watch();

  /// The next operations to send, in the order they were made.
  ///
  /// It stops before a second change of the same record, because that change
  /// and everything after it may depend on the answer to the first one.
  /// Records with an unsolved problem are passed over. The entries are counted
  /// as sent in the same transaction, so that none grows on its way.
  Future<List<QueueEntry>> takeBatch({int limit = 50}) =>
      _db.transaction(() async {
        final batch = await _nextBatch(limit);
        if (batch.isNotEmpty) await _countAttempt(batch);
        return batch;
      });

  Future<List<QueueEntry>> _nextBatch(int limit) async {
    final entries = await (_db.select(
      _db.syncQueue,
    )..orderBy([(q) => OrderingTerm.asc(q.seq)])).get();
    final blocked = <(String, String)>{};
    final taken = <(String, String)>{};
    final batch = <QueueEntry>[];
    for (final entry in entries) {
      final record = (entry.entityTable, entry.entityId);
      if (entry.status != QueueStatus.pending) blocked.add(record);
      if (blocked.contains(record)) continue;
      if (!taken.add(record) || batch.length == limit) break;
      batch.add(entry);
    }
    return batch;
  }

  Future<void> _countAttempt(List<QueueEntry> batch) => _db.customUpdate(
    'UPDATE sync_queue SET attempts = attempts + 1 '
    'WHERE seq IN (${batch.map((e) => e.seq).join(', ')})',
    updates: {_db.syncQueue},
  );

  // Answers of the server -----------------------------------------------------

  Future<void> applyResult(PushResult result) => _db.transaction(() async {
    final entry = await (_db.select(
      _db.syncQueue,
    )..where((q) => q.opId.equals(result.opId))).getSingleOrNull();
    if (entry == null) return;
    final (table, id) = (entry.entityTable, entry.entityId);
    switch (result.status) {
      case PushStatus.applied:
        await _delete(entry);
        if (result.row case final row?) {
          await _rebase(entry, row);
          await _storeServerRow(table, id, row);
        } else {
          await _settle(table, id);
        }
        if (entry.errorCode != null) await _retryAfter(entry.seq);
      case PushStatus.conflict:
        final row = result.row;
        await _write(
          entry,
          SyncQueueCompanion(
            status: const Value(QueueStatus.conflict),
            conflictFields: Value(
              jsonEncode(result.fields ?? _differences(entry, row)),
            ),
            errorCode: const Value(_conflictCode),
          ),
        );
        if (row != null) await _storeServerRow(table, id, row);
      case PushStatus.rejected:
        await _write(
          entry,
          SyncQueueCompanion(
            status: const Value(QueueStatus.rejected),
            errorCode: Value(result.code ?? 'unknown'),
            errorMessage: Value(result.message),
          ),
        );
    }
  });

  /// The answer to a repeated operation has no field list, so it is found
  /// again the way the server does.
  List<String> _differences(QueueEntry entry, ServerRow? row) {
    final patch = _decode(entry.patch);
    if (row == null) return patch.keys.toList();
    final base = _decode(entry.base);
    Map<String, Object?> local(ServerRow r) =>
        _codec.toLocal(entry.entityTable, r);
    final (s, p, b) = (local(row), local(patch), local(base));
    final fields = [
      for (final key in patch.keys)
        if (s[key] != p[key] && s[key] != b[key]) key,
    ];
    return fields.isEmpty ? patch.keys.toList() : fields;
  }

  /// Later changes of the same fields now start from the confirmed values,
  /// which the server may have adjusted.
  Future<void> _rebase(QueueEntry done, ServerRow row) async {
    final sent = _decode(done.patch);
    for (final entry in await _entriesOf(done.entityTable, done.entityId)) {
      final base = _decode(entry.base);
      final shared = base.keys.where(sent.containsKey).toList();
      if (shared.isEmpty) continue;
      for (final key in shared) {
        base[key] = row[key];
      }
      await _write(entry, SyncQueueCompanion(base: Value(jsonEncode(base))));
    }
  }

  /// Once a problem is solved, what was refused after it gets a new chance.
  Future<void> _retryAfter(int seq) =>
      (_db.update(_db.syncQueue)..where(
            (q) =>
                q.seq.isBiggerThanValue(seq) &
                q.status.equalsValue(QueueStatus.rejected),
          ))
          .write(const SyncQueueCompanion(status: Value(QueueStatus.pending)));

  // Pull ----------------------------------------------------------------------

  Future<PullCursor> cursor(String practiceId, String table) async {
    final row =
        await (_db.select(_db.syncCursors)..where(
              (c) =>
                  c.practiceId.equals(practiceId) & c.entityTable.equals(table),
            ))
            .getSingleOrNull();
    return row == null
        ? PullCursor.start
        : PullCursor(row.afterXid, row.afterId);
  }

  /// Stores a page and moves the cursor in the same transaction, so a stop in
  /// between downloads the page again instead of losing it.
  Future<void> applyPage(String practiceId, String table, PullPage page) =>
      _db.transaction(() async {
        for (final row in page.rows) {
          await _storeServerRow(table, row['id']! as String, row);
        }
        await _db
            .into(_db.syncCursors)
            .insertOnConflictUpdate(
              SyncCursorsCompanion.insert(
                practiceId: practiceId,
                entityTable: table,
                afterXid: page.cursor.xid,
                afterId: page.cursor.id,
              ),
            );
      });

  /// Returns false when the history of the server changed, after a restored
  /// backup. Every cursor is then forgotten and the pull must start again.
  /// Local records and the queue are kept.
  Future<bool> acceptEpoch(String epoch) => _db.transaction(() async {
    final known = await _value(_epochKey);
    if (known == epoch) return true;
    await _setValue(_epochKey, epoch);
    if (known == null) return true;
    await _db.delete(_db.syncCursors).go();
    for (final table in syncedTables.keys) {
      // Restored records can carry lower versions than the ones seen here.
      await _db.customUpdate(
        'UPDATE "$table" SET version = 0',
        updates: {_codec.table(table)},
      );
    }
    return false;
  });

  /// Stores the practices of the person and removes the local copy of those
  /// they no longer belong to. Changes not sent yet stay in the queue.
  Future<void> applyMemberships(String userId, RemoteMemberships remote) =>
      _db.transaction(() async {
        for (final row in remote.practices) {
          await _storeServerRow('practices', row['id']! as String, row);
        }
        for (final row in remote.members) {
          await _storeServerRow('practice_members', row['id']! as String, row);
        }
        final current = {
          for (final row in remote.members)
            if (row['status'] == 'active' && row['deleted_at'] == null)
              row['practice_id'],
        };
        final known = await (_db.select(
          _db.practiceMembers,
        )..where((m) => m.userId.equals(userId))).get();
        for (final member in known) {
          if (current.contains(member.practiceId)) continue;
          for (final table in syncedTables.keys) {
            await _clear(table, member.practiceId);
          }
          await (_db.delete(
            _db.syncCursors,
          )..where((c) => c.practiceId.equals(member.practiceId))).go();
          await (_db.delete(
            _db.syncValues,
          )..where((v) => v.key.equals(_accessKey(member.practiceId)))).go();
        }
      });

  static String _accessKey(String practiceId) => 'access:$practiceId';

  /// Deletes the records of a practice that have no waiting change.
  Future<void> _clear(String table, String practiceId) => _db.customUpdate(
    'DELETE FROM "$table" '
    'WHERE ${table == 'practices' ? 'id' : 'practice_id'} = ? AND id NOT IN '
    '(SELECT entity_id FROM sync_queue WHERE entity_table = ?)',
    variables: [Variable(practiceId), Variable(table)],
    updates: {_codec.table(table)},
    updateKind: UpdateKind.delete,
  );

  /// Clears the tables the person may no longer read, and prepares a complete
  /// download of those they just gained. Records with waiting changes stay.
  Future<void> applyAccess(String practiceId, Set<String> readable) =>
      _db.transaction(() async {
        final key = _accessKey(practiceId);
        final stored = await _value(key);
        if (stored != null) {
          final before = (jsonDecode(stored) as List<Object?>)
              .cast<String>()
              .toSet();
          for (final table in before.difference(readable)) {
            await _clear(table, practiceId);
          }
          final changed = {
            ...before.difference(readable),
            ...readable.difference(before),
          };
          await (_db.delete(_db.syncCursors)..where(
                (c) =>
                    c.practiceId.equals(practiceId) &
                    c.entityTable.isIn(changed),
              ))
              .go();
        }
        await _setValue(key, jsonEncode(readable.toList()..sort()));
      });

  Future<DateTime?> lastSuccess() async {
    final value = await _value(_lastSuccessKey);
    return value == null ? null : DateTime.parse(value);
  }

  Future<void> markSuccess() =>
      _setValue(_lastSuccessKey, _now().toUtc().toIso8601String());

  // Decisions of the person ---------------------------------------------------

  /// The last version confirmed by the server, to show next to the local one.
  Future<ServerRow?> serverVersion(String table, String id) async {
    final shadow = await _shadow(table, id);
    return shadow?.serverRow == null ? null : _decode(shadow!.serverRow!);
  }

  /// Solves a conflict. Fields in [keepMine] are sent again on top of the
  /// server value. The other fields in conflict take the server value.
  Future<void> resolveConflict(QueueEntry entry, Set<String> keepMine) =>
      _db.transaction(() async {
        final server = await serverVersion(entry.entityTable, entry.entityId);
        if (entry.status != QueueStatus.conflict || server == null) {
          throw StateError('not a conflict that can be solved');
        }
        final fields = (jsonDecode(entry.conflictFields!) as List<Object?>)
            .cast<String>();
        final dropped = fields.toSet().difference(keepMine);
        for (final waiting in await _entriesOf(
          entry.entityTable,
          entry.entityId,
        )) {
          if (waiting.seq < entry.seq) continue;
          final patch = _decode(waiting.patch)
            ..removeWhere((key, _) => dropped.contains(key));
          final base = _decode(waiting.base)
            ..removeWhere((key, _) => dropped.contains(key));
          if (patch.isEmpty) {
            await _delete(waiting);
            continue;
          }
          if (waiting.seq == entry.seq) {
            for (final key in fields.where(patch.containsKey)) {
              base[key] = server[key];
            }
          }
          await _write(
            waiting,
            SyncQueueCompanion(
              patch: Value(jsonEncode(patch)),
              base: Value(jsonEncode(base)),
              // The server remembers the answer to the old identifier.
              opId: waiting.seq == entry.seq
                  ? Value(_newId())
                  : const Value.absent(),
              status: waiting.seq == entry.seq
                  ? const Value(QueueStatus.pending)
                  : const Value.absent(),
              conflictFields: waiting.seq == entry.seq
                  ? const Value(null)
                  : const Value.absent(),
            ),
          );
        }
        await _settle(entry.entityTable, entry.entityId);
      });

  /// Tries a refused entry again, after its cause was corrected.
  Future<void> retry(QueueEntry entry) => _write(
    entry,
    const SyncQueueCompanion(status: Value(QueueStatus.pending)),
  );

  /// Gives up a refused change. The record goes back to its server version, or
  /// disappears with all its changes when the server never had it.
  Future<void> discard(QueueEntry entry) => _db.transaction(() async {
    if (entry.status != QueueStatus.rejected) {
      throw StateError('only a refused change can be given up');
    }
    final waiting = await _entriesOf(entry.entityTable, entry.entityId);
    if (entry.isInsert) {
      for (final other in waiting) {
        await _delete(other);
      }
    } else {
      await _delete(entry);
      final server = await serverVersion(entry.entityTable, entry.entityId);
      if (server != null) await _rebase(entry, server);
    }
    await _settle(entry.entityTable, entry.entityId);
  });

  // Records and shadows -------------------------------------------------------

  /// Stores a row received from the server under the waiting changes.
  Future<void> _storeServerRow(String table, String id, ServerRow row) async {
    final current = await _codec.read(table, id);
    final known = current?['version'] as int? ?? 0;
    // An older answer never replaces a newer one.
    if ((row['version'] as int? ?? 0) < known) return _settle(table, id);
    if ((await _entriesOf(table, id)).isEmpty) {
      await _codec.upsert(table, _codec.toLocal(table, row));
      await _deleteShadow(table, id);
    } else {
      await _saveShadow(table, id, row);
      await _settle(table, id);
    }
  }

  /// Rebuilds the local record from its server version and what still waits.
  Future<void> _settle(String table, String id) async {
    final shadow = await _shadow(table, id);
    if (shadow == null) return;
    final waiting = await _entriesOf(table, id);
    final server = shadow.serverRow == null
        ? null
        : _codec.toLocal(table, _decode(shadow.serverRow!));
    if (server != null) {
      await _codec.upsert(table, {
        ...server,
        for (final entry in waiting)
          ..._codec.toLocal(table, _decode(entry.patch)),
      });
    } else if (waiting.isEmpty) {
      await _codec.remove(table, id);
    }
    if (waiting.isEmpty) await _deleteShadow(table, id);
  }

  Future<ShadowRow?> _shadow(String table, String id) =>
      (_db.select(_db.syncShadows)
            ..where((s) => s.entityTable.equals(table) & s.entityId.equals(id)))
          .getSingleOrNull();

  Future<void> _saveShadow(String table, String id, ServerRow? row) => _db
      .into(_db.syncShadows)
      .insertOnConflictUpdate(
        SyncShadowsCompanion.insert(
          entityTable: table,
          entityId: id,
          serverRow: Value(row == null ? null : jsonEncode(row)),
        ),
      );

  Future<void> _deleteShadow(String table, String id) => (_db.delete(
    _db.syncShadows,
  )..where((s) => s.entityTable.equals(table) & s.entityId.equals(id))).go();

  Future<List<QueueEntry>> _entriesOf(String table, String id) =>
      (_db.select(_db.syncQueue)
            ..where((q) => q.entityTable.equals(table) & q.entityId.equals(id))
            ..orderBy([(q) => OrderingTerm.asc(q.seq)]))
          .get();

  Future<void> _write(QueueEntry entry, SyncQueueCompanion values) =>
      (_db.update(
        _db.syncQueue,
      )..where((q) => q.seq.equals(entry.seq))).write(values);

  Future<void> _delete(QueueEntry entry) =>
      (_db.delete(_db.syncQueue)..where((q) => q.seq.equals(entry.seq))).go();

  Future<String?> _value(String key) async => (await (_db.select(
    _db.syncValues,
  )..where((v) => v.key.equals(key))).getSingleOrNull())?.value;

  Future<void> _setValue(String key, String value) => _db
      .into(_db.syncValues)
      .insertOnConflictUpdate(
        SyncValuesCompanion.insert(key: key, value: value),
      );

  static ServerRow _decode(String json) => jsonDecode(json) as ServerRow;
}

/// Waiting time before attempt number [attempt], starting at 1: 2 s, 4 s, 8 s
/// up to 5 minutes, with a variation so that devices do not come back together.
Duration retryDelay(int attempt, math.Random random) {
  final seconds = math.min(300, math.pow(2, math.min(attempt, 9)));
  return Duration(
    milliseconds: (seconds * 1000 * (0.75 + random.nextDouble() / 2)).round(),
  );
}
