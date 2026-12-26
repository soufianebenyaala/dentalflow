import 'package:dentalflow/features/authentication/domain/local_code.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/session_cubit.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class LocalCodeState extends Equatable {
  const LocalCodeState({
    this.isSet = false,
    this.saving = false,
    this.refused = false,
    this.hasBiometrics = false,
    this.usesBiometrics = false,
  });

  final bool isSet;
  final bool saving;

  /// The code is too short or too simple.
  final bool refused;

  /// The device can recognize a fingerprint or a face.
  final bool hasBiometrics;
  final bool usesBiometrics;

  LocalCodeState copyWith({
    bool? isSet,
    bool saving = false,
    bool refused = false,
    bool? usesBiometrics,
  }) => LocalCodeState(
    isSet: isSet ?? this.isSet,
    saving: saving,
    refused: refused,
    hasBiometrics: hasBiometrics,
    usesBiometrics: usesBiometrics ?? this.usesBiometrics,
  );

  @override
  List<Object?> get props => [
    isSet,
    saving,
    refused,
    hasBiometrics,
    usesBiometrics,
  ];
}

/// Sets or removes the local code, and what replaces it.
class LocalCodeCubit extends Cubit<LocalCodeState> {
  LocalCodeCubit(this._session) : super(const LocalCodeState());

  final SessionCubit _session;

  Future<void> load() async {
    final next = LocalCodeState(
      isSet: await _session.hasLocalCode(),
      hasBiometrics: await _session.hasBiometrics(),
      usesBiometrics: await _session.usesBiometrics(),
    );
    if (!isClosed) emit(next);
  }

  Future<void> save(String code) async {
    if (state.saving) return;
    if (!LocalCodeRules.isValid(code)) {
      return emit(state.copyWith(refused: true));
    }
    emit(state.copyWith(saving: true));
    await _session.saveLocalCode(code);
    if (!isClosed) emit(state.copyWith(isSet: true, usesBiometrics: false));
  }

  Future<void> remove() async {
    await _session.removeLocalCode();
    if (!isClosed) emit(state.copyWith(isSet: false, usesBiometrics: false));
  }

  Future<void> useBiometrics({
    required bool value,
    required String reason,
  }) async {
    final done = await _session.useBiometrics(value: value, reason: reason);
    if (done && !isClosed) emit(state.copyWith(usesBiometrics: value));
  }
}
