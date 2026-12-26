import 'dart:async';

import 'package:dentalflow/core/sync/sync_status.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Synchronization state for the badge and the synchronization screens.
class SyncCubit extends Cubit<SyncStatus> {
  SyncCubit(Stream<SyncStatus> statuses, this._synchronize)
    : super(const SyncStatus()) {
    _subscription = statuses.listen(emit);
  }

  final Future<void> Function() _synchronize;
  late final StreamSubscription<SyncStatus> _subscription;

  Future<void> syncNow() => _synchronize();

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}
