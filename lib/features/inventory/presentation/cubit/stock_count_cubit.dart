import 'package:dentalflow/features/inventory/domain/product.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// A movement that is not saved yet.
class StockCount extends Equatable {
  const StockCount({
    this.delta = 0,
    this.reason = MovementReason.received,
    this.note = '',
    this.isBusy = false,
  });

  /// Kept instead of the new quantity: a movement that arrives from another
  /// device meanwhile then stays counted.
  final int delta;
  final MovementReason reason;
  final String note;
  final bool isBusy;

  StockCount copyWith({
    int? delta,
    MovementReason? reason,
    String? note,
    bool? isBusy,
  }) => StockCount(
    delta: delta ?? this.delta,
    reason: reason ?? this.reason,
    note: note ?? this.note,
    isBusy: isBusy ?? this.isBusy,
  );

  @override
  List<Object?> get props => [delta, reason, note, isBusy];
}

typedef SaveMovement = Future<bool> Function(
  int delta,
  MovementReason reason,
  String note,
);

class StockCountCubit extends Cubit<StockCount> {
  StockCountCubit(this._save) : super(const StockCount());

  final SaveMovement _save;

  /// The reason follows the direction, unless it is a correction.
  void change(int delta) =>
      emit(state.copyWith(delta: delta, reason: state.reason.fitting(delta)));

  /// A reception cannot remove: the change then starts again.
  void explain(MovementReason reason) => emit(
    state.copyWith(
      reason: reason,
      delta: state.delta == 0 || reason.allows(state.delta) ? null : 0,
    ),
  );

  void write(String note) => emit(state.copyWith(note: note));

  /// Null when there was nothing to save.
  Future<bool?> save() async {
    if (state.isBusy || state.delta == 0) return null;
    emit(state.copyWith(isBusy: true));
    final saved = await _save(state.delta, state.reason, state.note);
    if (!isClosed) {
      emit(saved ? const StockCount() : state.copyWith(isBusy: false));
    }
    return saved;
  }
}
