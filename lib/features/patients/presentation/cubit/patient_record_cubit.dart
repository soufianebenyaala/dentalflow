import 'dart:async';

import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/patients/domain/patient_summary.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

sealed class PatientRecordState extends Equatable {
  const PatientRecordState();

  @override
  List<Object?> get props => [];
}

final class PatientRecordLoading extends PatientRecordState {
  const PatientRecordLoading();
}

/// Not on this device: another practice, removed, or not received yet.
final class PatientRecordMissing extends PatientRecordState {
  const PatientRecordMissing();
}

final class PatientRecordFailed extends PatientRecordState {
  const PatientRecordFailed();
}

final class PatientRecordReady extends PatientRecordState {
  const PatientRecordReady(this.record);

  final PatientRecord record;

  @override
  List<Object?> get props => [record];
}

class PatientRecordCubit extends Cubit<PatientRecordState> {
  PatientRecordCubit(
    PatientRepository patients, {
    required String practiceId,
    required String patientId,
  }) : super(const PatientRecordLoading()) {
    _subscription = patients
        .watch(practiceId, patientId)
        .listen(
          (record) => emit(
            record == null
                ? const PatientRecordMissing()
                : PatientRecordReady(record),
          ),
          onError: (_) => emit(const PatientRecordFailed()),
        );
  }

  late final StreamSubscription<PatientRecord?> _subscription;

  @override
  Future<void> close() {
    unawaited(_subscription.cancel());
    return super.close();
  }
}
