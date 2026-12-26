import 'dart:convert';

import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/sync/row_codec.dart';
import 'package:dentalflow/core/sync/sync_remote.dart';
import 'package:dentalflow/core/sync/sync_store.dart';
import 'package:dentalflow/core/sync/synced_tables.dart';
import 'package:drift/drift.dart' show BooleanExpressionOperators;

/// Reads which practices the signed-in person belongs to, and which tables
/// they may read there, from the local copies of memberships and permissions.
class LocalAccess {
  const LocalAccess(this._db, this.userId);

  final AppDatabase _db;
  final String userId;

  Future<List<PracticeMemberRow>> _memberships() =>
      (_db.select(_db.practiceMembers)
            ..where((m) => m.userId.equals(userId))
            ..where((m) => m.status.equals('active') & m.deletedAt.isNull()))
          .get();

  Future<List<String>> practices() async => [
    for (final member in await _memberships()) member.practiceId,
  ];

  Future<Set<String>> readableTables(String practiceId) async {
    final member = (await _memberships())
        .where((m) => m.practiceId == practiceId)
        .firstOrNull;
    if (member == null) return const {};
    final granted = member.isOwner
        ? null
        : {
            for (final row
                in await (_db.select(_db.rolePermissions)..where(
                      (p) =>
                          p.practiceId.equals(practiceId) &
                          p.role.equals(member.role) &
                          p.allowed.equals(true),
                    ))
                    .get())
              row.permission,
          };
    return {
      for (final MapEntry(key: table, value: permissions)
          in syncedTables.entries)
        if (permissions.isEmpty ||
            granted == null ||
            permissions.any(granted.contains))
          table,
    };
  }
}

/// Runs one complete cycle: send everything that waits, then receive what
/// changed. It does not decide when to run, see `SyncCoordinator`.
class SyncEngine {
  SyncEngine({
    required this._store,
    required this._remote,
    required this._access,
  });

  final SyncStore _store;
  final SyncRemote _remote;
  final LocalAccess _access;

  /// Completes when both directions are done. Throws [SyncException] when the
  /// cycle was interrupted; what was received until then is kept.
  Future<void> run() async {
    await refreshMemberships();
    await _push();
    for (final practiceId in await _access.practices()) {
      await _pull(practiceId);
    }
    await _store.markSuccess();
  }

  /// Learns which practices the person joined or left.
  Future<void> refreshMemberships() async =>
      _store.applyMemberships(_access.userId, await _remote.memberships());

  Future<void> _push() async {
    while (true) {
      final batch = await _store.nextBatch();
      if (batch.isEmpty) return;
      await _store.countAttempt(batch);
      final answer = await _remote.push([
        for (final entry in batch)
          SyncOperation(
            opId: entry.opId,
            table: entry.entityTable,
            id: entry.entityId,
            practiceId: entry.practiceId,
            isInsert: entry.isInsert,
            patch: jsonDecode(entry.patch) as ServerRow,
            base: jsonDecode(entry.base) as ServerRow,
          ),
      ]);
      await _store.acceptEpoch(answer.epoch);
      final sent = {for (final entry in batch) entry.opId};
      final answered = {for (final result in answer.results) result.opId};
      if (!answered.containsAll(sent)) {
        // Without this check a missing answer would send the batch forever.
        throw const SyncException(
          SyncProblem.unexpected,
          'the server did not answer every operation',
        );
      }
      for (final result in answer.results) {
        await _store.applyResult(result);
      }
    }
  }

  Future<void> _pull(String practiceId, {bool restarted = false}) async {
    for (final table in syncedTables.keys) {
      final readable = await _access.readableTables(practiceId);
      if (table == _firstRestrictedTable) {
        // Memberships and permissions are up to date from here.
        await _store.applyAccess(practiceId, readable);
      }
      if (!readable.contains(table)) continue;
      var more = true;
      while (more) {
        final page = await _remote.pull(
          practiceId,
          table,
          await _store.cursor(practiceId, table),
        );
        if (!await _store.acceptEpoch(page.epoch)) {
          if (restarted) {
            throw const SyncException(
              SyncProblem.temporary,
              'the server history changed twice',
            );
          }
          return _pull(practiceId, restarted: true);
        }
        await _store.applyPage(practiceId, table, page);
        more = page.hasMore;
      }
    }
  }

  static final _firstRestrictedTable = syncedTables.entries
      .firstWhere((entry) => entry.value.isNotEmpty)
      .key;
}
