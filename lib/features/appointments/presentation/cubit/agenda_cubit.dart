import 'dart:async';

import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/appointments/domain/agenda_rules.dart';
import 'package:dentalflow/features/appointments/domain/agenda_setup.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/appointments/domain/appointment_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum AgendaView { day, week, month, list }

class AgendaState extends Equatable {
  const AgendaState({
    required this.day,
    required this.now,
    this.view = AgendaView.day,
    this.setup,
    this.month,
    this.dentistId,
    this.selectedId,
    this.failed = false,
    this.writeFailed = false,
  });

  /// The day looked at. The week and the month are those around it.
  final DateTime day;

  /// On the clock of the practice.
  final DateTime now;
  final AgendaView view;

  /// Null while loading, like [month].
  final AgendaSetup? setup;

  /// Every appointment of the weeks of the month.
  final List<Appointment>? month;

  /// Null for all dentists.
  final String? dentistId;

  /// Shown beside the calendar on desktop.
  final String? selectedId;
  final bool failed;
  final bool writeFailed;

  bool get isLoading => setup == null || month == null;

  List<Appointment> get appointments => [
    for (final appointment in month ?? const <Appointment>[])
      if (dentistId == null || appointment.dentistId == dentistId) appointment,
  ];

  List<Appointment> on(DateTime day) => [
    for (final appointment in appointments)
      if (appointment.day == day) appointment,
  ];

  List<DateTime> get weekDays => AgendaRules.weekDays(
    day,
    setup?.hours ?? OpeningHours.fromJson(const {}),
    ofWeek,
  );

  List<Appointment> get ofWeek {
    final monday = AgendaRules.mondayOf(day);
    final next = monday.add(const Duration(days: 7));
    return [
      for (final appointment in appointments)
        if (!appointment.day.isBefore(monday) && appointment.day.isBefore(next))
          appointment,
    ];
  }

  Appointment? get selected =>
      appointments.where((a) => a.id == selectedId).firstOrNull;

  AgendaState copyWith({
    DateTime? day,
    DateTime? now,
    AgendaView? view,
    AgendaSetup? setup,
    List<Appointment>? Function()? month,
    String? Function()? dentistId,
    String? Function()? selectedId,
    bool? failed,
    bool? writeFailed,
  }) => AgendaState(
    day: day ?? this.day,
    now: now ?? this.now,
    view: view ?? this.view,
    setup: setup ?? this.setup,
    month: month == null ? this.month : month(),
    dentistId: dentistId == null ? this.dentistId : dentistId(),
    selectedId: selectedId == null ? this.selectedId : selectedId(),
    failed: failed ?? this.failed,
    writeFailed: writeFailed ?? this.writeFailed,
  );

  @override
  List<Object?> get props => [
    day,
    now,
    view,
    setup,
    month,
    dentistId,
    selectedId,
    failed,
    writeFailed,
  ];
}

class AgendaCubit extends Cubit<AgendaState> {
  AgendaCubit(
    this._appointments, {
    required this._practiceId,
    required this._now,
    AgendaView view = AgendaView.day,
  }) : super(
         AgendaState(day: AgendaRules.dayOf(_now()), now: _now(), view: view),
       ) {
    load();
    _clock = Timer.periodic(const Duration(seconds: 30), (_) => _tick());
  }

  final AppointmentRepository _appointments;
  final String _practiceId;
  final DateTime Function() _now;
  late final Timer _clock;
  StreamSubscription<AgendaSetup>? _setup;
  StreamSubscription<List<Appointment>>? _range;
  (DateTime, DateTime)? _loaded;

  void load() {
    unawaited(_setup?.cancel());
    unawaited(_range?.cancel());
    _loaded = null;
    emit(state.copyWith(failed: false));
    _setup = _appointments.watchSetup(_practiceId).listen((setup) {
      final first = state.setup == null;
      final now = setup.time.toWall(_now());
      emit(
        state.copyWith(
          setup: setup,
          now: now,
          day: first ? AgendaRules.dayOf(now) : null,
        ),
      );
      _follow();
    }, onError: (_) => emit(state.copyWith(failed: true)));
  }

  /// Listens to the weeks of the month of the day looked at.
  void _follow() {
    final range = AgendaRules.monthGrid(state.day);
    if (range == _loaded) return;
    _loaded = range;
    unawaited(_range?.cancel());
    emit(state.copyWith(month: () => null));
    _range = _appointments
        .watchRange(_practiceId, range.$1, range.$2)
        .listen(
          (appointments) => emit(state.copyWith(month: () => appointments)),
          onError: (_) => emit(state.copyWith(failed: true)),
        );
  }

  void _tick() {
    if (state.setup case final setup?) {
      emit(state.copyWith(now: setup.time.toWall(_now())));
    }
  }

  void openDay(DateTime day) {
    emit(state.copyWith(day: AgendaRules.dayOf(day)));
    if (state.setup != null) _follow();
  }

  void openToday() => openDay(state.now);

  /// Goes one day, week or month back or forward.
  void step(int direction) => openDay(switch (state.view) {
    AgendaView.day => state.day.add(Duration(days: direction)),
    AgendaView.week ||
    AgendaView.list => state.day.add(Duration(days: 7 * direction)),
    AgendaView.month => DateTime.utc(
      state.day.year,
      state.day.month + direction,
    ),
  });

  void show(AgendaView view) => emit(state.copyWith(view: view));

  void showDentist(String? id) => emit(state.copyWith(dentistId: () => id));

  void select(String? id) => emit(state.copyWith(selectedId: () => id));

  /// True when the appointment was moved.
  Future<bool> move(Appointment appointment, DateTime start) async {
    if (!appointment.canMove || start == appointment.start) return false;
    final result = await _appointments.move(_practiceId, appointment.id, start);
    if (isClosed) return false;
    emit(state.copyWith(writeFailed: result is Err));
    return result is Ok;
  }

  @override
  Future<void> close() {
    _clock.cancel();
    unawaited(_setup?.cancel());
    unawaited(_range?.cancel());
    return super.close();
  }
}
