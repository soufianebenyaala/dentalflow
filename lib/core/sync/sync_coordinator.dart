import 'dart:async';
import 'dart:math' as math;

import 'package:dentalflow/core/sync/sync_engine.dart';
import 'package:dentalflow/core/sync/sync_remote.dart';
import 'package:dentalflow/core/sync/sync_status.dart';
import 'package:dentalflow/core/sync/sync_store.dart';

/// Decides when to synchronize and reports the state.
///
/// Cycles run at start, shortly after a change, when the network returns,
/// regularly, and on request. Only one runs at a time.
class SyncCoordinator {
  SyncCoordinator({
    required this._engine,
    required this._store,
    required this._connectivity,
    this._sendFiles,
    math.Random? random,
    this.debounce = const Duration(seconds: 2),
    this.interval = const Duration(minutes: 3),
  }) : _random = random ?? math.Random();

  /// Failures in a row before the state changes from waiting to retry.
  static const failuresBeforeWarning = 3;

  final SyncEngine _engine;
  final SyncStore _store;

  /// True when the device has a network. Only a hint: the answer of the server
  /// alone says that a synchronization succeeded.
  final Stream<bool> _connectivity;

  /// Runs after the records, which files depend on.
  final Future<void> Function()? _sendFiles;
  final math.Random _random;
  final Duration debounce;
  final Duration interval;

  final _states = StreamController<SyncStatus>.broadcast();
  final _subscriptions = <StreamSubscription<void>>[];
  Timer? _timer;
  DateTime? _due;
  Future<void>? _current;
  bool _again = false;
  int _failures = 0;
  bool _stopped = false;

  SyncStatus _status = const SyncStatus();
  SyncStatus get status => _status;
  Stream<SyncStatus> get statuses => _states.stream;

  Future<void> start() async {
    _emit(_status.copyWith(lastSuccess: await _store.lastSuccess()));
    if (_stopped) return;
    _subscriptions
      ..add(
        _store.watchSummary().listen((queue) {
          final added = queue.pending > _status.queue.pending;
          _emit(_status.copyWith(queue: queue));
          if (!added) return;
          // A change made during a cycle may have missed its batch.
          if (_current != null) {
            _again = true;
          } else if (_failures == 0) {
            _schedule(debounce);
          }
        }),
      )
      ..add(
        _connectivity.distinct().listen((online) {
          if (online) {
            unawaited(syncNow());
          } else {
            _emit(_status.copyWith(offline: true));
          }
        }),
      );
    unawaited(syncNow());
  }

  /// Runs a cycle now, or returns the one in progress.
  Future<void> syncNow() {
    if (_stopped) return Future.value();
    return _current ??= _cycle().whenComplete(() {
      _current = null;
      if (_again) {
        _again = false;
        if (_failures == 0) _schedule(debounce);
      }
    });
  }

  /// To call once the person has signed in again.
  Future<void> sessionRenewed() {
    _emit(_status.copyWith(sessionExpired: false));
    return syncNow();
  }

  Future<void> _cycle() async {
    _timer?.cancel();
    _due = null;
    _emit(_status.copyWith(running: true));
    try {
      await _engine.run();
      await _sendFiles?.call();
      _failures = 0;
      _emit(
        _status.copyWith(
          running: false,
          offline: false,
          failing: false,
          sessionExpired: false,
          lastSuccess: await _store.lastSuccess(),
        ),
      );
      _schedule(interval);
    } catch (error) {
      final problem = error is SyncException
          ? error.problem
          : SyncProblem.unexpected;
      _failures++;
      final reached = problem != SyncProblem.unreachable;
      _emit(
        _status.copyWith(
          running: false,
          offline: !reached,
          failing: reached && _failures >= failuresBeforeWarning,
          sessionExpired: problem == SyncProblem.sessionExpired,
        ),
      );
      if (problem != SyncProblem.sessionExpired) {
        _schedule(retryDelay(_failures, _random));
      }
    }
  }

  /// Keeps the earliest of the planned runs.
  void _schedule(Duration delay) {
    if (_stopped) return;
    final due = DateTime.now().add(delay);
    if (_due != null && _due!.isBefore(due)) return;
    _timer?.cancel();
    _due = due;
    _timer = Timer(delay, () => unawaited(syncNow()));
  }

  void _emit(SyncStatus next) {
    if (_stopped || next == _status) return;
    _status = next;
    _states.add(next);
  }

  /// Waits for the cycle in progress, so the database can be closed after.
  Future<void> stop() async {
    _stopped = true;
    _timer?.cancel();
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _current;
    await _states.close();
  }
}
