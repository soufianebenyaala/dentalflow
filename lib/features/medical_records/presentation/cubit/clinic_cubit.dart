import 'dart:async';

import 'package:dentalflow/features/appointments/domain/agenda_rules.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/appointments/domain/appointment_repository.dart';
import 'package:dentalflow/features/medical_records/domain/consultation.dart';
import 'package:dentalflow/features/medical_records/domain/consultation_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ClinicState extends Equatable {
  const ClinicState({
    this.inTheChair = const [],
    this.drafts,
    this.failed = false,
  });

  /// The visits of today that are in progress.
  final List<Appointment> inTheChair;

  /// Null while the first reading is running.
  final List<Consultation>? drafts;
  final bool failed;

  ClinicState copyWith({
    List<Appointment>? inTheChair,
    List<Consultation>? drafts,
    bool? failed,
  }) => ClinicState(
    inTheChair: inTheChair ?? this.inTheChair,
    drafts: drafts ?? this.drafts,
    failed: failed ?? this.failed,
  );

  @override
  List<Object?> get props => [inTheChair, drafts, failed];
}

/// What needs the dentist now.
class ClinicCubit extends Cubit<ClinicState> {
  ClinicCubit(
    ConsultationRepository consultations,
    this._appointments, {
    required this._practiceId,
    required this._now,
  }) : super(const ClinicState()) {
    _drafts = consultations
        .watchDrafts(_practiceId)
        .listen(
          (drafts) => emit(state.copyWith(drafts: drafts)),
          onError: (_) => emit(state.copyWith(failed: true)),
        );
    unawaited(_followToday());
  }

  final AppointmentRepository _appointments;
  final String _practiceId;
  final DateTime Function() _now;
  late final StreamSubscription<List<Consultation>> _drafts;
  StreamSubscription<List<Appointment>>? _today;

  Future<void> _followToday() async {
    try {
      final setup = await _appointments.watchSetup(_practiceId).first;
      if (isClosed) return;
      final day = AgendaRules.dayOf(setup.time.toWall(_now()));
      _today = _appointments
          .watchRange(_practiceId, day, day.add(const Duration(days: 1)))
          .listen(
            (all) => emit(
              state.copyWith(
                inTheChair: [
                  for (final appointment in all)
                    if (appointment.status == AppointmentStatus.inProgress)
                      appointment,
                ],
              ),
            ),
            onError: (_) => emit(state.copyWith(failed: true)),
          );
    } on Object {
      if (!isClosed) emit(state.copyWith(failed: true));
    }
  }

  @override
  Future<void> close() {
    unawaited(_drafts.cancel());
    unawaited(_today?.cancel());
    return super.close();
  }
}
