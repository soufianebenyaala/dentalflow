import 'dart:async';

import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/appointments/domain/agenda_rules.dart';
import 'package:dentalflow/features/appointments/domain/agenda_setup.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/appointments/domain/appointment_draft.dart';
import 'package:dentalflow/features/appointments/domain/appointment_repository.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum AppointmentFormStatus { loading, missing, editing, saving, saved }

/// Where a new appointment starts from.
typedef AppointmentSeed = ({
  String? patientId,
  String? dentistId,
  DateTime? start,
});

class AppointmentFormState extends Equatable {
  const AppointmentFormState({
    required this.draft,
    required this.now,
    required this.isNew,
    this.setup,
    this.patients = const [],
    this.booked = const [],
    this.status = AppointmentFormStatus.loading,
    this.tried = false,
    this.revision = 0,
    this.failure,
  });

  final AppointmentDraft draft;

  /// On the clock of the practice.
  final DateTime now;
  final bool isNew;
  final AgendaSetup? setup;
  final List<Patient> patients;

  /// Other appointments of the week shown.
  final List<Appointment> booked;
  final AppointmentFormStatus status;
  final bool tried;

  /// Grows when a choice replaces what was typed, so that fields show it.
  final int revision;
  final Failure? failure;

  Iterable<Appointment> get _ofDentist =>
      booked.where((other) => other.dentistId == draft.dentistId);

  List<int> get slots => draft.dentistId == null || setup == null
      ? const []
      : AgendaRules.freeSlots(
          day: draft.day,
          duration: draft.durationMinutes,
          setup: setup!,
          booked: _ofDentist,
          now: now,
        );

  /// The time chosen is on another appointment of the dentist. It is allowed,
  /// for emergencies, but never silent.
  bool get overlaps {
    final start = draft.start;
    if (start == null) return false;
    final end = start.add(Duration(minutes: draft.durationMinutes));
    return _ofDentist.any(
      (other) =>
          other.status.takesSlot &&
          other.start.isBefore(end) &&
          start.isBefore(other.end),
    );
  }

  bool get isOutsideHours => switch (draft.startMinute) {
    final start? when setup != null => !setup!.hours.contains(
      draft.day,
      start,
      start + draft.durationMinutes,
    ),
    _ => false,
  };

  AppointmentFormState copyWith({
    AppointmentDraft? draft,
    DateTime? now,
    AgendaSetup? setup,
    List<Patient>? patients,
    List<Appointment>? booked,
    AppointmentFormStatus? status,
    bool? tried,
    int? revision,
    Failure? failure,
  }) => AppointmentFormState(
    draft: draft ?? this.draft,
    now: now ?? this.now,
    isNew: isNew,
    setup: setup ?? this.setup,
    patients: patients ?? this.patients,
    booked: booked ?? this.booked,
    status: status ?? this.status,
    tried: tried ?? this.tried,
    revision: revision ?? this.revision,
    failure: failure,
  );

  @override
  List<Object?> get props => [
    draft,
    now,
    isNew,
    setup,
    patients,
    booked,
    status,
    tried,
    revision,
    failure,
  ];
}

/// Plans an appointment, or changes the one of [appointmentId].
class AppointmentFormCubit extends Cubit<AppointmentFormState> {
  AppointmentFormCubit(
    this._appointments,
    this._patients, {
    required this._practiceId,
    required String newId,
    required this._now,
    String? appointmentId,
    this._seed = (patientId: null, dentistId: null, start: null),
    this._memberName,
  }) : super(
         AppointmentFormState(
           draft: AppointmentDraft(
             id: appointmentId ?? newId,
             day: AgendaRules.dayOf(_now()),
           ),
           now: _now(),
           isNew: appointmentId == null,
         ),
       ) {
    unawaited(_load());
  }

  final AppointmentRepository _appointments;
  final PatientRepository _patients;
  final String _practiceId;
  final DateTime Function() _now;
  final AppointmentSeed _seed;

  /// The person signed in, chosen first when they are a dentist.
  final String? _memberName;
  StreamSubscription<List<Appointment>>? _booked;
  DateTime? _week;

  Future<void> _load() async {
    try {
      final setup = await _appointments.watchSetup(_practiceId).first;
      final summaries = await _patients.watchAll(_practiceId).first;
      final existing = state.isNew
          ? null
          : await _appointments.watch(_practiceId, state.draft.id).first;
      if (isClosed) return;
      if (!state.isNew && existing == null) {
        return emit(state.copyWith(status: AppointmentFormStatus.missing));
      }
      final now = setup.time.toWall(_now());
      emit(
        state.copyWith(
          setup: setup,
          now: now,
          patients: [for (final summary in summaries) summary.patient],
          draft: existing == null
              ? _newDraft(setup, now)
              : AppointmentDraft.of(existing),
          status: AppointmentFormStatus.editing,
          revision: state.revision + 1,
        ),
      );
      _followWeek();
    } on Object catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          status: AppointmentFormStatus.missing,
          failure: StorageFailure('$error'),
        ),
      );
    }
  }

  AppointmentDraft _newDraft(AgendaSetup setup, DateTime now) {
    final start = _seed.start;
    final dentist =
        setup.dentists.where((d) => d.id == _seed.dentistId).firstOrNull ??
        setup.dentists.where((d) => d.name == _memberName).firstOrNull ??
        setup.dentists.firstOrNull;
    return AppointmentDraft(
      id: state.draft.id,
      day: AgendaRules.dayOf(start ?? now),
      patientId: _seed.patientId,
      dentistId: dentist?.id,
      durationMinutes: setup.defaultDuration,
      startMinute: start == null || start == AgendaRules.dayOf(start)
          ? null
          : start.hour * 60 + start.minute,
    );
  }

  void _followWeek() {
    final monday = AgendaRules.mondayOf(state.draft.day);
    if (monday == _week) return;
    _week = monday;
    unawaited(_booked?.cancel());
    _booked = _appointments
        .watchRange(_practiceId, monday, monday.add(const Duration(days: 7)))
        .listen(
          (all) => emit(
            state.copyWith(
              booked: [
                for (final appointment in all)
                  if (appointment.id != state.draft.id) appointment,
              ],
            ),
          ),
        );
  }

  /// With [replacesText], the fields show the new values.
  void edit(AppointmentDraft draft, {bool replacesText = false}) => emit(
    state.copyWith(
      draft: draft,
      revision: replacesText ? state.revision + 1 : null,
    ),
  );

  void chooseDay(DateTime day) {
    edit(
      state.draft.copyWith(
        day: AgendaRules.dayOf(day),
        startMinute: () => null,
      ),
      replacesText: true,
    );
    _followWeek();
  }

  void chooseSlot(int minute) =>
      edit(state.draft.copyWith(startMinute: () => minute), replacesText: true);

  Future<void> save() async {
    if (state.status != AppointmentFormStatus.editing) return;
    if (!state.draft.isComplete) return emit(state.copyWith(tried: true));
    emit(state.copyWith(status: AppointmentFormStatus.saving));
    final result = await _appointments.save(_practiceId, state.draft);
    if (isClosed) return;
    emit(switch (result) {
      Ok() => state.copyWith(status: AppointmentFormStatus.saved),
      Err(:final failure) => state.copyWith(
        status: AppointmentFormStatus.editing,
        failure: failure,
      ),
    });
  }

  @override
  Future<void> close() {
    unawaited(_booked?.cancel());
    return super.close();
  }
}
