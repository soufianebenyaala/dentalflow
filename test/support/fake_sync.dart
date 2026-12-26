import 'dart:async';

import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/synchronization/domain/sync_overview.dart';

/// What waits, in memory.
class FakeSyncOverview implements SyncOverviewRepository {
  final _listeners = <MultiStreamController<SyncOverview>>{};
  SyncOverview _overview = const SyncOverview();
  final kept = <(int, bool)>[];
  final retried = <int>[];
  final discarded = <int>[];

  SyncOverview get overview => _overview;
  set overview(SyncOverview next) {
    _overview = next;
    for (final listener in _listeners) {
      listener.add(next);
    }
  }

  @override
  Stream<SyncOverview> watch() => Stream.multi((listener) {
    _listeners.add(listener);
    listener
      ..onCancel = (() => _listeners.remove(listener))
      ..add(_overview);
  });

  @override
  Future<Result<void>> solve(
    SyncConflict conflict, {
    required bool keepMine,
  }) async {
    kept.add((conflict.seq, keepMine));
    overview = SyncOverview(
      items: overview.items,
      refusals: overview.refusals,
      conflicts: [
        for (final other in overview.conflicts)
          if (other.seq != conflict.seq) other,
      ],
    );
    return const Ok(null);
  }

  @override
  Future<Result<void>> retry(SyncRefusal refusal) async {
    retried.add(refusal.seq);
    return const Ok(null);
  }

  @override
  Future<Result<void>> discard(SyncRefusal refusal) async {
    discarded.add(refusal.seq);
    return const Ok(null);
  }
}
