import 'dart:async';

import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/settings/domain/practice_settings.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class PracticeSettingsState extends Equatable {
  const PracticeSettingsState({
    this.practice,
    this.profile,
    this.isSaving = false,
  });

  /// Null until read.
  final PracticeSettings? practice;
  final OwnProfile? profile;
  final bool isSaving;

  @override
  List<Object?> get props => [practice, profile, isSaving];
}

/// The settings of the practice, and the person as others see them.
class PracticeSettingsCubit extends Cubit<PracticeSettingsState> {
  PracticeSettingsCubit(this._settings, {required this._practiceId})
    : super(const PracticeSettingsState()) {
    _practice = _settings
        .watchPractice(_practiceId)
        .listen((practice) => _emit(practice: practice));
    _profile = _settings
        .watchProfile(_practiceId)
        .listen((profile) => _emit(profile: profile));
  }

  final PracticeSettingsRepository _settings;
  final String _practiceId;
  late final StreamSubscription<PracticeSettings?> _practice;
  late final StreamSubscription<OwnProfile?> _profile;

  void _emit({
    PracticeSettings? practice,
    OwnProfile? profile,
    bool? isSaving,
  }) {
    if (isClosed) return;
    emit(
      PracticeSettingsState(
        practice: practice ?? state.practice,
        profile: profile ?? state.profile,
        isSaving: isSaving ?? state.isSaving,
      ),
    );
  }

  /// [change] starts from what is saved now, so that what another person
  /// changed in another section stays.
  Future<bool> save(PracticeSettings Function(PracticeSettings saved) change) =>
      _run(() => _settings.savePractice(_practiceId, change(state.practice!)));

  Future<bool> saveProfile(OwnProfile profile) =>
      _run(() => _settings.saveProfile(profile));

  Future<bool> _run(Future<Result<void>> Function() action) async {
    _emit(isSaving: true);
    final answer = await action();
    _emit(isSaving: false);
    return answer is Ok;
  }

  @override
  Future<void> close() {
    unawaited(_practice.cancel());
    unawaited(_profile.cancel());
    return super.close();
  }
}
