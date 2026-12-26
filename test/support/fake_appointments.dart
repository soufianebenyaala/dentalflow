import 'dart:async';

import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/utils/practice_time.dart';
import 'package:dentalflow/features/appointments/domain/agenda_setup.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/appointments/domain/appointment_draft.dart';
import 'package:dentalflow/features/appointments/domain/appointment_repository.dart';

const _weekday = [
  ['08:30', '12:00'],
  ['14:00', '17:30'],
];

/// The practice of the design: a lunch break, and Saturday morning.
final agendaSetup = AgendaSetup(
  time: PracticeTime(PracticeTime.defaultZone),
  hours: OpeningHours.fromJson(const {
    'mon': _weekday,
    'tue': _weekday,
    'wed': _weekday,
    'thu': _weekday,
    'fri': _weekday,
    'sat': [
      ['08:30', '13:00'],
    ],
  }),
  dentists: const [
    Dentist(id: 'd1', name: 'Dr Mouna Ferchichi'),
    Dentist(id: 'd2', name: 'Dr Sami Rezgui'),
  ],
);

/// On Monday 11 January 2027, unless [day] says otherwise.
Appointment visit(
  String id,
  String patient,
  int hour,
  int minute, {
  int day = 11,
  int duration = 45,
  String reason = 'Détartrage',
  String dentist = 'd1',
  AppointmentStatus status = AppointmentStatus.planned,
}) => Appointment(
  id: id,
  patientId: patient.split(' ').first.toLowerCase(),
  patientName: patient,
  dentistId: dentist,
  dentistName: 'Dr Mouna Ferchichi',
  start: DateTime.utc(2027, 1, day, hour, minute),
  durationMinutes: duration,
  reason: reason,
  status: status,
);

class FakeAppointments implements AppointmentRepository {
  FakeAppointments([List<Appointment> appointments = const []])
    : all = [...appointments];

  List<Appointment> all;
  AgendaSetup setup = agendaSetup;
  Result<void> answer = const Ok(null);
  final _changes = StreamController<void>.broadcast();

  Stream<T> _watch<T>(T Function() read) => Stream.multi((listener) {
    listener.add(read());
    final changes = _changes.stream.listen((_) => listener.add(read()));
    listener.onCancel = () async => unawaited(changes.cancel());
  });

  Appointment byId(String id) => all.firstWhere((a) => a.id == id);

  @override
  Stream<AgendaSetup> watchSetup(String practiceId) => _watch(() => setup);

  @override
  Stream<List<Appointment>> watchRange(
    String practiceId,
    DateTime from,
    DateTime to,
  ) => _watch(
    () => [
      for (final a in all)
        if (!a.start.isBefore(from) && a.start.isBefore(to)) a,
    ]..sort((a, b) => a.start.compareTo(b.start)),
  );

  @override
  Stream<Appointment?> watch(String practiceId, String id) =>
      _watch(() => all.where((a) => a.id == id).firstOrNull);

  @override
  Stream<List<Appointment>> watchOfPatient(
    String practiceId,
    String patientId,
  ) => _watch(() => all.where((a) => a.patientId == patientId).toList());

  Future<Result<void>> _replace(Appointment next) async {
    if (answer case Err()) return answer;
    all = [...all.where((a) => a.id != next.id), next];
    _changes.add(null);
    return const Ok(null);
  }

  Appointment _copy(
    Appointment a, {
    DateTime? start,
    AppointmentStatus? status,
    CancelReason? cancelReason,
  }) => Appointment(
    id: a.id,
    patientId: a.patientId,
    patientName: a.patientName,
    dentistId: a.dentistId,
    dentistName: a.dentistName,
    start: start ?? a.start,
    durationMinutes: a.durationMinutes,
    reason: a.reason,
    note: a.note,
    status: status ?? a.status,
    cancelReason: cancelReason,
  );

  @override
  Future<Result<void>> save(String practiceId, AppointmentDraft draft) =>
      _replace(
        Appointment(
          id: draft.id,
          patientId: draft.patientId!,
          patientName: draft.patientName,
          dentistId: draft.dentistId!,
          start: draft.start!,
          durationMinutes: draft.durationMinutes,
          reason: draft.reason,
          note: draft.note,
        ),
      );

  @override
  Future<Result<void>> move(String practiceId, String id, DateTime start) =>
      _replace(_copy(byId(id), start: start));

  @override
  Future<Result<void>> changeStatus(String id, AppointmentStatus status) =>
      _replace(_copy(byId(id), status: status));

  @override
  Future<Result<void>> cancel(String id, CancelReason reason) => _replace(
    _copy(byId(id), status: AppointmentStatus.cancelled, cancelReason: reason),
  );
}
