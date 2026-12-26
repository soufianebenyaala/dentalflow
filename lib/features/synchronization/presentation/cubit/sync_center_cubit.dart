import 'dart:async';

import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/synchronization/domain/sync_overview.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class SyncCenterState extends Equatable {
  const SyncCenterState({this.overview, this.isBusy = false});

  /// Null until read.
  final SyncOverview? overview;
  final bool isBusy;

  @override
  List<Object?> get props => [overview, isBusy];
}

/// What waits for the server, and the decisions of the person.
class SyncCenterCubit extends Cubit<SyncCenterState> {
  SyncCenterCubit(this._repository) : super(const SyncCenterState()) {
    _subscription = _repository.watch().listen(
      (overview) =>
          emit(SyncCenterState(overview: overview, isBusy: state.isBusy)),
    );
  }

  final SyncOverviewRepository _repository;
  late final StreamSubscription<SyncOverview> _subscription;

  Future<bool> solve(SyncConflict conflict, {required bool keepMine}) =>
      _run(() => _repository.solve(conflict, keepMine: keepMine));

  Future<bool> retry(SyncRefusal refusal) =>
      _run(() => _repository.retry(refusal));

  Future<bool> discard(SyncRefusal refusal) =>
      _run(() => _repository.discard(refusal));

  Future<bool> _run(Future<Result<void>> Function() action) async {
    emit(SyncCenterState(overview: state.overview, isBusy: true));
    final answer = await action();
    if (!isClosed) emit(SyncCenterState(overview: state.overview));
    return answer is Ok;
  }

  @override
  Future<void> close() {
    unawaited(_subscription.cancel());
    return super.close();
  }
}
