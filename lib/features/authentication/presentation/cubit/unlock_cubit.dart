import 'package:dentalflow/features/authentication/domain/local_code.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/session_cubit.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class UnlockState extends Equatable {
  const UnlockState({
    this.checking = false,
    this.usePassword = false,
    this.hasBiometrics = false,
    this.result,
  });

  final bool checking;
  final bool usePassword;

  /// A fingerprint or a face opens the application as well.
  final bool hasBiometrics;
  final UnlockResult? result;

  @override
  List<Object?> get props => [checking, usePassword, hasBiometrics, result];
}

class UnlockCubit extends Cubit<UnlockState> {
  UnlockCubit(this._session) : super(const UnlockState());

  final SessionCubit _session;

  void _emit({
    bool checking = false,
    bool usePassword = false,
    bool? hasBiometrics,
    UnlockResult? result,
  }) {
    if (isClosed) return;
    emit(
      UnlockState(
        checking: checking,
        usePassword: usePassword,
        hasBiometrics: hasBiometrics ?? state.hasBiometrics,
        result: result,
      ),
    );
  }

  Future<void> submit(String code) async {
    if (state.checking) return;
    _emit(checking: true, result: state.result);
    final result = await _session.unlock(code);
    // Too many mistakes remove the code, and what replaced it.
    _emit(result: result, hasBiometrics: result is CodeRevoked ? false : null);
  }

  /// Asks at once, as when the page opens.
  Future<void> startBiometrics(String reason) async {
    if (!await _session.canUnlockWithBiometrics()) return;
    _emit(hasBiometrics: true);
    await recognize(reason);
  }

  Future<void> recognize(String reason) async {
    if (state.checking) return;
    final last = state.result;
    _emit(checking: true, result: last);
    await _session.unlockWithBiometrics(reason);
    _emit(result: last);
  }

  void showPassword() => _emit(usePassword: true);

  void backToCode() => _emit();
}
