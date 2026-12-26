import 'dart:async';

import 'package:dentalflow/features/medical_records/domain/consultation.dart';
import 'package:dentalflow/features/medical_records/domain/consultation_repository.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/patients/domain/patient_summary.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class PatientConsultationsState extends Equatable {
  const PatientConsultationsState({
    this.patient,
    this.consultations,
    this.failed = false,
  });

  final Patient? patient;

  /// Null while the first reading is running. Most recent first.
  final List<Consultation>? consultations;
  final bool failed;

  /// Replaced by a finalized correction.
  bool isCorrected(Consultation consultation) =>
      consultations?.any(
        (other) => other.isFinalized && other.amendsId == consultation.id,
      ) ??
      false;

  PatientConsultationsState copyWith({
    Patient? patient,
    List<Consultation>? consultations,
    bool? failed,
  }) => PatientConsultationsState(
    patient: patient ?? this.patient,
    consultations: consultations ?? this.consultations,
    failed: failed ?? this.failed,
  );

  @override
  List<Object?> get props => [patient, consultations, failed];
}

class PatientConsultationsCubit extends Cubit<PatientConsultationsState> {
  PatientConsultationsCubit(
    ConsultationRepository consultations,
    PatientRepository patients, {
    required String practiceId,
    required String patientId,
  }) : super(const PatientConsultationsState()) {
    _patient = patients.watch(practiceId, patientId).listen((record) {
      if (record != null) emit(state.copyWith(patient: record.patient));
    }, onError: (_) => emit(state.copyWith(failed: true)));
    _consultations = consultations
        .watchOfPatient(practiceId, patientId)
        .listen(
          (all) => emit(state.copyWith(consultations: all)),
          onError: (_) => emit(state.copyWith(failed: true)),
        );
  }

  late final StreamSubscription<PatientRecord?> _patient;
  late final StreamSubscription<List<Consultation>> _consultations;

  @override
  Future<void> close() {
    unawaited(_patient.cancel());
    unawaited(_consultations.cancel());
    return super.close();
  }
}
