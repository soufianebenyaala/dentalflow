import 'package:dentalflow/features/authentication/domain/local_code.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/session_cubit.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class LocalCodeState extends Equatable {
  const LocalCodeState({
    this.isSet = false,
    this.saving = false,
    this.refused = false,
  });

  final bool isSet;
  final bool saving;

  /// The code is too short or too simple.
  final bool refused;

  @override
  List<Object?> get props => [isSet, saving, refused];
}

/// Sets or removes the local code.
class LocalCodeCubit extends Cubit<LocalCodeState> {
  LocalCodeCubit(this._session) : super(const LocalCodeState());

  final SessionCubit _session;

  Future<void> load() async {
    final isSet = await _session.hasLocalCode();
    if (!isClosed) emit(LocalCodeState(isSet: isSet));
  }

  Future<void> save(String code) async {
    if (state.saving) return;
    if (!LocalCodeRules.isValid(code)) {
      return emit(const LocalCodeState(refused: true));
    }
    emit(const LocalCodeState(saving: true));
    await _session.saveLocalCode(code);
    if (!isClosed) emit(const LocalCodeState(isSet: true));
  }

  Future<void> remove() async {
    await _session.removeLocalCode();
    if (!isClosed) emit(const LocalCodeState());
  }
}
