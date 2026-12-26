import 'package:dentalflow/core/sync/row_codec.dart';
import 'package:equatable/equatable.dart';

/// The two server functions, as the engine sees them. Methods throw
/// [SyncException] when the whole call fails.
abstract interface class SyncRemote {
  /// The practices of the signed-in person, with their own member records.
  Future<RemoteMemberships> memberships();

  Future<PushAnswer> push(List<SyncOperation> operations);

  Future<PullPage> pull(String practiceId, String table, PullCursor after);
}

class RemoteMemberships {
  const RemoteMemberships({required this.members, required this.practices});

  final List<ServerRow> members;
  final List<ServerRow> practices;
}

class SyncOperation extends Equatable {
  const SyncOperation({
    required this.opId,
    required this.table,
    required this.id,
    required this.practiceId,
    required this.isInsert,
    required this.patch,
    required this.base,
  });

  final String opId;
  final String table;
  final String id;
  final String practiceId;
  final bool isInsert;
  final ServerRow patch;
  final ServerRow base;

  Map<String, Object?> toJson() => {
    'op_id': opId,
    'table': table,
    'id': id,
    'practice_id': practiceId,
    'kind': isInsert ? 'insert' : 'update',
    'patch': patch,
    'base': base,
  };

  @override
  List<Object?> get props => [
    opId,
    table,
    id,
    practiceId,
    isInsert,
    patch,
    base,
  ];
}

enum PushStatus { applied, conflict, rejected }

class PushResult {
  const PushResult({
    required this.opId,
    required this.status,
    this.row,
    this.fields,
    this.code,
    this.message,
  });

  factory PushResult.fromJson(Map<String, Object?> json) => PushResult(
    opId: json['op_id']! as String,
    status: PushStatus.values.byName(json['status']! as String),
    row: json['row'] as ServerRow?,
    fields: (json['fields'] as List<Object?>?)?.cast<String>(),
    code: json['code'] as String?,
    message: json['message'] as String?,
  );

  final String opId;
  final PushStatus status;

  /// The record as the server has it now.
  final ServerRow? row;
  final List<String>? fields;
  final String? code;
  final String? message;
}

class PushAnswer {
  const PushAnswer({required this.epoch, required this.results});

  factory PushAnswer.fromJson(Map<String, Object?> json) => PushAnswer(
    epoch: json['epoch']! as String,
    results: [
      for (final result in json['results']! as List<Object?>)
        PushResult.fromJson(result! as Map<String, Object?>),
    ],
  );

  final String epoch;
  final List<PushResult> results;
}

class PullCursor extends Equatable {
  const PullCursor(this.xid, this.id);

  static const start = PullCursor(0, '00000000-0000-0000-0000-000000000000');

  final int xid;
  final String id;

  @override
  List<Object?> get props => [xid, id];
}

class PullPage {
  const PullPage({
    required this.epoch,
    required this.rows,
    required this.cursor,
    required this.hasMore,
  });

  factory PullPage.fromJson(Map<String, Object?> json) => PullPage(
    epoch: json['epoch']! as String,
    rows: (json['rows']! as List<Object?>).cast<ServerRow>(),
    cursor: PullCursor(
      json['cursor_xid']! as int,
      json['cursor_id']! as String,
    ),
    hasMore: json['has_more']! as bool,
  );

  final String epoch;
  final List<ServerRow> rows;
  final PullCursor cursor;
  final bool hasMore;
}

enum SyncProblem {
  /// No answer from the server.
  unreachable,

  /// The session must be renewed before going on.
  sessionExpired,

  /// The server answered that it cannot work now.
  temporary,

  /// An answer that should not happen. Kept for the error report.
  unexpected,
}

class SyncException implements Exception {
  const SyncException(this.problem, [this.message]);

  final SyncProblem problem;
  final String? message;

  @override
  String toString() => 'SyncException(${problem.name}, $message)';
}
