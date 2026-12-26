import 'dart:async';

import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/appointments/domain/appointment_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class PatientAppointmentsState extends Equatable {
  const PatientAppointmentsState({this.appointments, this.failed = false});

  /// Null while loading.
  final List<Appointment>? appointments;
  final bool failed;

  @override
  List<Object?> get props => [appointments, failed];
}

class PatientAppointmentsCubit extends Cubit<PatientAppointmentsState> {
  PatientAppointmentsCubit(
    AppointmentRepository appointments, {
    required String practiceId,
    required String patientId,
  }) : super(const PatientAppointmentsState()) {
    _subscription = appointments
        .watchOfPatient(practiceId, patientId)
        .listen(
          (all) => emit(PatientAppointmentsState(appointments: all)),
          onError: (_) => emit(const PatientAppointmentsState(failed: true)),
        );
  }

  late final StreamSubscription<List<Appointment>> _subscription;

  @override
  Future<void> close() {
    unawaited(_subscription.cancel());
    return super.close();
  }
}
