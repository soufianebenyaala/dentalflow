import 'package:dentalflow/core/sync/row_codec.dart';
import 'package:dentalflow/core/sync/sync_remote.dart';

/// Server in memory that follows the rules of `sync_push` and `sync_pull`. The
/// real functions are tested in supabase/tests and in
/// test/contract/sync_contract_test.dart.
class FakeServer implements SyncRemote {
  final Map<String, Map<String, ServerRow>> tables = {};
  final Map<String, PushStatus> _done = {};
  final List<List<SyncOperation>> pushes = [];
  String epoch = 'epoch-1';
  int _xid = 100;

  /// Thrown instead of answering.
  SyncProblem? failure;

  /// Applies the next push, then loses the answer.
  bool loseNextAnswer = false;

  /// Codes to refuse a table with.
  final Map<String, String> refusals = {};

  Future<void> Function()? beforePush;

  Map<String, ServerRow> table(String name) => tables[name] ??= {};

  /// A change made by somebody else.
  void write(String table, ServerRow values) {
    final row = this.table(table)[values['id']];
    this.table(table)[values['id']! as String] = {
      ...?row,
      ...values,
      'version': (row?['version'] as int? ?? 0) + 1,
      'sync_xid': ++_xid,
    };
  }

  /// Whose memberships are asked for.
  String user = 'a0000000-0000-0000-0000-000000000001';

  void addMember(
    String practice, {
    String role = 'dentist',
    bool isOwner = true,
  }) {
    write('practices', {'id': practice, 'name': 'Cabinet El Menzah'});
    write('practice_members', {
      'id': 'm-$user-$practice',
      'practice_id': practice,
      'user_id': user,
      'role': role,
      'is_owner': isOwner,
      'status': 'active',
      'display_name': 'Dr Mansouri',
    });
  }

  @override
  Future<RemoteMemberships> memberships() async {
    if (failure case final problem?) throw SyncException(problem);
    final members = table('practice_members').values
        .where((m) => m['user_id'] == user)
        .toList();
    final ids = {for (final member in members) member['practice_id']};
    return RemoteMemberships(
      members: members,
      practices: [
        for (final practice in table('practices').values)
          if (ids.contains(practice['id'])) practice,
      ],
    );
  }

  @override
  Future<PushAnswer> push(List<SyncOperation> operations) async {
    await beforePush?.call();
    if (failure case final problem?) throw SyncException(problem);
    pushes.add(operations);
    final results = [for (final operation in operations) _apply(operation)];
    if (loseNextAnswer) {
      loseNextAnswer = false;
      throw const SyncException(SyncProblem.unreachable);
    }
    return PushAnswer(epoch: epoch, results: results);
  }

  PushResult _apply(SyncOperation o) {
    final row = table(o.table)[o.id];
    if (_done[o.opId] case final status?) {
      return PushResult(opId: o.opId, status: status, row: row);
    }
    PushResult refuse(String code) =>
        PushResult(opId: o.opId, status: PushStatus.rejected, code: code);
    if (refusals[o.table] case final code?) return refuse(code);
    if (o.isInsert) {
      if (row != null) return refuse('23505');
    } else {
      if (row == null) return refuse('42501');
      final fields = [
        for (final MapEntry(:key, :value) in o.patch.entries)
          if ('${row[key]}' != '${o.base[key]}' && '${row[key]}' != '$value')
            key,
      ];
      if (fields.isNotEmpty) {
        _done[o.opId] = PushStatus.conflict;
        return PushResult(
          opId: o.opId,
          status: PushStatus.conflict,
          fields: fields,
          row: row,
        );
      }
    }
    write(o.table, {'id': o.id, 'practice_id': o.practiceId, ...o.patch});
    _done[o.opId] = PushStatus.applied;
    return PushResult(
      opId: o.opId,
      status: PushStatus.applied,
      row: table(o.table)[o.id],
    );
  }

  @override
  Future<PullPage> pull(
    String practiceId,
    String table,
    PullCursor after,
  ) async {
    if (failure case final problem?) throw SyncException(problem);
    final key = table == 'practices' ? 'id' : 'practice_id';
    final rows =
        this
            .table(table)
            .values
            .where((r) => r[key] == practiceId)
            .where((r) => (r['sync_xid']! as int) > after.xid)
            .toList()
          ..sort(
            (a, b) => (a['sync_xid']! as int).compareTo(b['sync_xid']! as int),
          );
    final page = rows.take(2).toList();
    return PullPage(
      epoch: epoch,
      rows: page,
      cursor: page.isEmpty
          ? after
          : PullCursor(
              page.last['sync_xid']! as int,
              page.last['id']! as String,
            ),
      hasMore: page.length == 2,
    );
  }
}
