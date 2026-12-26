import 'dart:async';

import 'package:dentalflow/core/sync/sync_coordinator.dart';
import 'package:dentalflow/core/sync/sync_status.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Synchronization state for the badge and the synchronization screens.
class SyncCubit extends Cubit<SyncStatus> {
  SyncCubit(this._coordinator) : super(_coordinator.status) {
    _subscription = _coordinator.statuses.listen(emit);
  }

  final SyncCoordinator _coordinator;
  late final StreamSubscription<SyncStatus> _subscription;

  Future<void> syncNow() => _coordinator.syncNow();

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}
