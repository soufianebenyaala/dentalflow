import 'dart:async';

import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/appointments/domain/appointment_repository.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/patients/domain/patient_summary.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class AppointmentDetailState extends Equatable {
  const AppointmentDetailState({
    this.loaded = false,
    this.appointment,
    this.patient,
    this.writeFailed = false,
  });

  final bool loaded;

  /// Null once [loaded] when it is not on this device.
  final Appointment? appointment;

  /// Comes just after the appointment.
  final Patient? patient;
  final bool writeFailed;

  AppointmentDetailState copyWith({Patient? patient, bool? writeFailed}) =>
      AppointmentDetailState(
        loaded: loaded,
        appointment: appointment,
        patient: patient ?? this.patient,
        writeFailed: writeFailed ?? this.writeFailed,
      );

  @override
  List<Object?> get props => [loaded, appointment, patient, writeFailed];
}

class AppointmentDetailCubit extends Cubit<AppointmentDetailState> {
  AppointmentDetailCubit(
    this._appointments,
    this._patients, {
    required this._practiceId,
    required this._id,
  }) : super(const AppointmentDetailState()) {
    _appointment = _appointments.watch(_practiceId, _id).listen((appointment) {
      emit(
        AppointmentDetailState(
          loaded: true,
          appointment: appointment,
          patient: state.patient,
        ),
      );
      if (appointment != null) _followPatient(appointment.patientId);
    }, onError: (_) => emit(const AppointmentDetailState(loaded: true)));
  }

  final AppointmentRepository _appointments;
  final PatientRepository _patients;
  final String _practiceId;
  final String _id;
  late final StreamSubscription<Appointment?> _appointment;
  StreamSubscription<PatientRecord?>? _patient;
  String? _patientId;

  void _followPatient(String id) {
    if (id == _patientId) return;
    _patientId = id;
    unawaited(_patient?.cancel());
    _patient = _patients.watch(_practiceId, id).listen((record) {
      if (record != null) emit(state.copyWith(patient: record.patient));
    });
  }

  Future<void> changeStatus(AppointmentStatus status) =>
      _write(() => _appointments.changeStatus(_id, status));

  Future<void> cancel(CancelReason reason) =>
      _write(() => _appointments.cancel(_id, reason));

  Future<void> _write(Future<Result<void>> Function() action) async {
    final result = await action();
    if (isClosed) return;
    emit(state.copyWith(writeFailed: result is Err));
  }

  @override
  Future<void> close() {
    unawaited(_appointment.cancel());
    unawaited(_patient?.cancel());
    return super.close();
  }
}
