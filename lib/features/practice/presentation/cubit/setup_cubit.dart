import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/utils/validators.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum SetupStep { invited, practice, dentist, information, team, done }

class SetupState extends Equatable {
  const SetupState({
    required this.draft,
    this.step = SetupStep.practice,
    this.tried = false,
    this.busy = false,
    this.failure,
    this.invitations = const [],
    this.invited = const [],
  });

  final PracticeDraft draft;
  final SetupStep step;
  final bool tried;
  final bool busy;
  final Failure? failure;

  /// Practices that wait for this person.
  final List<Invitation> invitations;

  /// Colleagues invited during this setup.
  final List<(String email, PracticeRole role)> invited;

  bool get isStepValid => switch (step) {
    SetupStep.practice => Validators.notBlank(draft.name),
    SetupStep.dentist =>
      Validators.notBlank(draft.displayName) &&
          Validators.notBlank(draft.licenseNumber),
    SetupStep.information =>
      Validators.notBlank(draft.address) && Validators.notBlank(draft.phone),
    _ => true,
  };

  SetupState copyWith({
    PracticeDraft? draft,
    SetupStep? step,
    bool? tried,
    bool? busy,
    Failure? failure,
    List<Invitation>? invitations,
    List<(String, PracticeRole)>? invited,
  }) => SetupState(
    draft: draft ?? this.draft,
    step: step ?? this.step,
    tried: tried ?? this.tried,
    busy: busy ?? this.busy,
    // A failure is shown until the next action.
    failure: failure,
    invitations: invitations ?? this.invitations,
    invited: invited ?? this.invited,
  );

  @override
  List<Object?> get props => [
    draft,
    step,
    tried,
    busy,
    failure,
    invitations,
    invited,
  ];
}

/// Joins or creates the first practice. The practice is created once its
/// information is complete, before inviting the team.
class SetupCubit extends Cubit<SetupState> {
  SetupCubit(
    this._practices, {
    required this._refresh,
    required String newId,
    String displayName = '',
  }) : super(
         SetupState(
           draft: PracticeDraft(id: newId, displayName: displayName),
         ),
       );

  final PracticeRepository _practices;

  /// Opens the session on the new practice.
  final Future<Result<void>> Function() _refresh;

  Future<void> load() async {
    final answer = await _practices.invitations();
    if (isClosed || state.step != SetupStep.practice) return;
    if (answer case Ok(:final value) when value.isNotEmpty) {
      emit(state.copyWith(step: SetupStep.invited, invitations: value));
    }
  }

  void edit(PracticeDraft draft) => emit(state.copyWith(draft: draft));

  void back() {
    if (state.busy) return;
    final previous = switch (state.step) {
      SetupStep.practice when state.invitations.isNotEmpty => SetupStep.invited,
      SetupStep.dentist => SetupStep.practice,
      SetupStep.information => SetupStep.dentist,
      _ => null,
    };
    if (previous != null) {
      emit(state.copyWith(step: previous, tried: false));
    }
  }

  void createOwn() => emit(state.copyWith(step: SetupStep.practice));

  Future<void> next() async {
    if (state.busy) return;
    if (!state.isStepValid) return emit(state.copyWith(tried: true));
    switch (state.step) {
      case SetupStep.practice:
        emit(state.copyWith(step: SetupStep.dentist, tried: false));
      case SetupStep.dentist:
        emit(state.copyWith(step: SetupStep.information, tried: false));
      case SetupStep.information:
        await _run(
          () async =>
              (await _practices.create(state.draft)).then((_) => _refresh()),
          onDone: (state) => state.copyWith(step: SetupStep.team, tried: false),
        );
      case SetupStep.team:
        emit(state.copyWith(step: SetupStep.done));
      case SetupStep.invited || SetupStep.done:
        break;
    }
  }

  Future<void> join(Invitation invitation) => _run(
    () async => (await _practices.accept(
      invitation,
      state.draft.displayName,
    )).then((_) => _refresh()),
    onDone: (state) => state.copyWith(step: SetupStep.done),
  );

  Future<void> invite(String email, PracticeRole role) => _run(
    () => _practices.invite(state.draft.id, email, role),
    onDone: (state) => state.copyWith(
      invited: [
        ...state.invited.where((entry) => entry.$1 != email),
        (email, role),
      ],
    ),
  );

  Future<void> _run(
    Future<Result<void>> Function() action, {
    required SetupState Function(SetupState state) onDone,
  }) async {
    if (state.busy) return;
    emit(state.copyWith(busy: true));
    final result = await action();
    if (isClosed) return;
    emit(switch (result) {
      Ok() => onDone(state).copyWith(busy: false),
      Err(:final failure) => state.copyWith(busy: false, failure: failure),
    });
  }
}
