import 'dart:async';

import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/domain/patient_draft.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum PatientFormStep { identity, medical, summary }

/// [missing] is a patient to edit that is not on this device.
enum PatientFormStatus { loading, missing, editing, saving, saved }

class PatientFormState extends Equatable {
  const PatientFormState({
    required this.draft,
    required this.isNew,
    this.status = PatientFormStatus.editing,
    this.step = PatientFormStep.identity,
    this.tried = false,
    this.duplicate,
    this.failure,
  });

  final PatientDraft draft;
  final bool isNew;
  final PatientFormStatus status;
  final PatientFormStep step;

  /// Errors are shown after a first attempt to go on.
  final bool tried;

  /// Someone who may be the same person.
  final Patient? duplicate;
  final Failure? failure;

  PatientFormState copyWith({
    PatientDraft? draft,
    PatientFormStatus? status,
    PatientFormStep? step,
    bool? tried,
    Patient? Function()? duplicate,
    Failure? failure,
  }) => PatientFormState(
    draft: draft ?? this.draft,
    isNew: isNew,
    status: status ?? this.status,
    step: step ?? this.step,
    tried: tried ?? this.tried,
    duplicate: duplicate == null ? this.duplicate : duplicate(),
    // A failure is shown until the next action.
    failure: failure,
  );

  @override
  List<Object?> get props => [
    draft,
    isNew,
    status,
    step,
    tried,
    duplicate,
    failure,
  ];
}

/// Creates a patient, or changes the one of [patientId].
class PatientFormCubit extends Cubit<PatientFormState> {
  PatientFormCubit(
    this._patients, {
    required this._practiceId,
    required String newId,
    required this._now,
    String? patientId,
  }) : super(
         PatientFormState(
           draft: PatientDraft(id: patientId ?? newId),
           isNew: patientId == null,
           status: patientId == null
               ? PatientFormStatus.editing
               : PatientFormStatus.loading,
         ),
       ) {
    unawaited(_load());
  }

  final PatientRepository _patients;
  final String _practiceId;
  final DateTime Function() _now;
  List<Patient> _known = const [];

  bool get isIdentityValid => state.draft.isIdentityValid(_now());
  bool get hasBirthDate => state.draft.hasBirthDate(_now());

  Future<void> _load() async {
    try {
      final summaries = await _patients.watchAll(_practiceId).first;
      if (isClosed) return;
      _known = [for (final summary in summaries) summary.patient];
      if (state.isNew) return edit(state.draft);
      final patient = _known
          .where((patient) => patient.id == state.draft.id)
          .firstOrNull;
      emit(
        patient == null
            ? state.copyWith(status: PatientFormStatus.missing)
            : state.copyWith(
                draft: PatientDraft.of(patient),
                status: PatientFormStatus.editing,
              ),
      );
    } on Object catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          status: state.isNew ? null : PatientFormStatus.missing,
          failure: StorageFailure('$error'),
        ),
      );
    }
  }

  void edit(PatientDraft draft) => emit(
    state.copyWith(
      draft: draft,
      duplicate: () => state.isNew ? draft.duplicateIn(_known) : null,
    ),
  );

  /// The steps after the identity need it to be complete.
  void openStep(PatientFormStep step) {
    if (state.status != PatientFormStatus.editing) return;
    if (step != PatientFormStep.identity && !isIdentityValid) {
      return emit(state.copyWith(step: PatientFormStep.identity, tried: true));
    }
    emit(state.copyWith(step: step, tried: false));
  }

  Future<void> save(Map<KnownAllergy, String> allergyNames) async {
    if (state.status != PatientFormStatus.editing) return;
    if (!isIdentityValid) return openStep(PatientFormStep.summary);
    emit(state.copyWith(status: PatientFormStatus.saving));
    final result = await _patients.save(
      _practiceId,
      state.draft,
      allergyNames: allergyNames,
    );
    if (isClosed) return;
    emit(switch (result) {
      Ok() => state.copyWith(status: PatientFormStatus.saved),
      Err(:final failure) => state.copyWith(
        status: PatientFormStatus.editing,
        failure: failure,
      ),
    });
  }
}
