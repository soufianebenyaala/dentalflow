import 'package:dentalflow/core/sync/sync_store.dart';
import 'package:equatable/equatable.dart';

/// The six states of the design, in order of priority.
enum SyncDisplay { conflict, retry, offline, running, waiting, upToDate }

class SyncStatus extends Equatable {
  const SyncStatus({
    this.queue = const QueueSummary(),
    this.running = false,
    this.offline = false,
    this.failing = false,
    this.sessionExpired = false,
    this.lastSuccess,
  });

  final QueueSummary queue;
  final bool running;

  /// The last attempt did not reach the server, or there is no network.
  final bool offline;

  /// The server was reached but several attempts failed.
  final bool failing;

  /// Sending waits until the person signs in again.
  final bool sessionExpired;
  final DateTime? lastSuccess;

  SyncDisplay get display {
    if (queue.conflicts > 0) return SyncDisplay.conflict;
    if (queue.rejected > 0 || failing || sessionExpired) {
      return SyncDisplay.retry;
    }
    if (offline) return SyncDisplay.offline;
    if (running) return SyncDisplay.running;
    // A device that never completed a cycle is not up to date.
    if (queue.pending > 0 || lastSuccess == null) return SyncDisplay.waiting;
    return SyncDisplay.upToDate;
  }

  SyncStatus copyWith({
    QueueSummary? queue,
    bool? running,
    bool? offline,
    bool? failing,
    bool? sessionExpired,
    DateTime? lastSuccess,
  }) => SyncStatus(
    queue: queue ?? this.queue,
    running: running ?? this.running,
    offline: offline ?? this.offline,
    failing: failing ?? this.failing,
    sessionExpired: sessionExpired ?? this.sessionExpired,
    lastSuccess: lastSuccess ?? this.lastSuccess,
  );

  @override
  List<Object?> get props => [
    queue,
    running,
    offline,
    failing,
    sessionExpired,
    lastSuccess,
  ];
}
