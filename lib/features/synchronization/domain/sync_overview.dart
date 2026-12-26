import 'package:dentalflow/core/error/result.dart';
import 'package:equatable/equatable.dart';

/// What a waiting change is about, as the person knows it. A line of an
/// invoice belongs to the invoice.
enum SyncSubject {
  patient,
  appointment,
  consultation,
  tooth,
  plan,
  prescription,
  document,
  invoice,
  payment,
  service,
  medication,
  product,
  supplier,
  stock,
  practice,
  member,
  permission,
}

enum SyncAction { created, changed, removed }

/// In order of importance.
enum SyncItemState { conflict, refused, waiting }

/// A record with changes that the server has not confirmed.
class SyncItem extends Equatable {
  const SyncItem({
    required this.id,
    required this.subject,
    required this.action,
    required this.state,
    required this.at,
    this.detail = '',
  });

  /// Of the record.
  final String id;
  final SyncSubject subject;
  final SyncAction action;
  final SyncItemState state;

  /// Of the last change, in the time of the practice.
  final DateTime at;

  /// The patient, or the name of the thing.
  final String detail;

  @override
  List<Object?> get props => [id, subject, action, state, at, detail];
}

enum FieldKind { text, day, instant, money, minutes, rate, yesNo, code, hours }

/// A field that two people changed. The type of the values follows [kind]:
/// `String`, `DateTime`, `Money`, `int`, `bool` or the hours as JSON.
class ConflictField extends Equatable {
  const ConflictField({
    required this.name,
    required this.kind,
    required this.mine,
    required this.theirs,
  });

  /// Name on the server.
  final String name;
  final FieldKind kind;
  final Object? mine;
  final Object? theirs;

  @override
  List<Object?> get props => [name, kind, mine, theirs];
}

/// The same record was changed in two places.
class SyncConflict extends Equatable {
  const SyncConflict({
    required this.seq,
    required this.subject,
    required this.fields,
    required this.mineAt,
    this.detail = '',
    this.otherName,
    this.otherAt,
  });

  /// Of the change in the queue.
  final int seq;
  final SyncSubject subject;
  final String detail;
  final List<ConflictField> fields;
  final DateTime mineAt;

  /// Who made the other version. Null when it is not known.
  final String? otherName;
  final DateTime? otherAt;

  @override
  List<Object?> get props => [
    seq,
    subject,
    detail,
    fields,
    mineAt,
    otherName,
    otherAt,
  ];
}

enum RefusalReason { permission, locked, billing, invalid }

/// A change that the server did not accept.
class SyncRefusal extends Equatable {
  const SyncRefusal({
    required this.seq,
    required this.subject,
    required this.action,
    required this.reason,
    required this.at,
    this.detail = '',
  });

  final int seq;
  final SyncSubject subject;
  final SyncAction action;
  final RefusalReason reason;
  final DateTime at;
  final String detail;

  @override
  List<Object?> get props => [seq, subject, action, reason, at, detail];
}

class SyncOverview extends Equatable {
  const SyncOverview({
    this.items = const [],
    this.more = 0,
    this.conflicts = const [],
    this.refusals = const [],
  });

  /// Problems first, then the latest changes.
  final List<SyncItem> items;

  /// Records with waiting changes that are not in [items].
  final int more;
  final List<SyncConflict> conflicts;
  final List<SyncRefusal> refusals;

  @override
  List<Object?> get props => [items, more, conflicts, refusals];
}

abstract interface class SyncOverviewRepository {
  Stream<SyncOverview> watch();

  /// Keeps one of the two versions, for every field in conflict.
  Future<Result<void>> solve(SyncConflict conflict, {required bool keepMine});

  Future<Result<void>> retry(SyncRefusal refusal);

  /// Gives up the change. The record goes back to the version of the server.
  Future<Result<void>> discard(SyncRefusal refusal);
}
