import 'package:dentalflow/features/authentication/domain/local_code.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class UnlockState extends Equatable {
  const UnlockState({
    this.checking = false,
    this.usePassword = false,
    this.result,
  });

  final bool checking;
  final bool usePassword;
  final UnlockResult? result;

  @override
  List<Object?> get props => [checking, usePassword, result];
}

class UnlockCubit extends Cubit<UnlockState> {
  UnlockCubit(this._unlock) : super(const UnlockState());

  final Future<UnlockResult> Function(String code) _unlock;

  Future<void> submit(String code) async {
    if (state.checking) return;
    emit(UnlockState(checking: true, result: state.result));
    final result = await _unlock(code);
    if (!isClosed) emit(UnlockState(result: result));
  }

  void showPassword() => emit(const UnlockState(usePassword: true));

  void backToCode() => emit(const UnlockState());
}
