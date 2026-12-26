import 'package:equatable/equatable.dart';

enum AppointmentStatus {
  planned('planned'),
  confirmed('confirmed'),
  waiting('waiting'),
  inProgress('in_progress'),
  done('done'),
  noShow('no_show'),
  cancelled('cancelled');

  const AppointmentStatus(this.code);

  /// Name on the server.
  final String code;

  static AppointmentStatus of(String code) =>
      values.firstWhere((status) => status.code == code, orElse: () => planned);

  /// The patient is or was expected: it takes a slot.
  bool get takesSlot => this != cancelled && this != noShow;

  /// Says something about the day itself, so not before it.
  bool get isOfTheDay => switch (this) {
    waiting || inProgress || done || noShow => true,
    planned || confirmed || cancelled => false,
  };
}

enum CancelReason { patient, practice, other }

class Appointment extends Equatable {
  const Appointment({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.dentistId,
    required this.start,
    required this.durationMinutes,
    this.dentistName = '',
    this.serviceId,
    this.reason,
    this.tooth,
    this.room,
    this.note,
    this.status = AppointmentStatus.planned,
    this.cancelReason,
  });

  final String id;
  final String patientId;
  final String patientName;
  final String dentistId;
  final String dentistName;
  final String? serviceId;

  /// On the clock of the practice.
  final DateTime start;
  final int durationMinutes;
  final String? reason;
  final int? tooth;
  final String? room;
  final String? note;
  final AppointmentStatus status;
  final CancelReason? cancelReason;

  DateTime get end => start.add(Duration(minutes: durationMinutes));
  DateTime get day => DateTime.utc(start.year, start.month, start.day);
  int get startMinute => start.hour * 60 + start.minute;
  int get endMinute => startMinute + durationMinutes;

  bool overlaps(Appointment other) =>
      start.isBefore(other.end) && other.start.isBefore(end);

  /// Statuses to choose from. A mistake can be corrected, but a cancelled
  /// appointment is planned again first, and nobody arrives before the day.
  List<AppointmentStatus> nextStatuses(DateTime now) {
    if (status == AppointmentStatus.cancelled) {
      return const [AppointmentStatus.planned];
    }
    final today = DateTime.utc(now.year, now.month, now.day);
    return [
      for (final next in AppointmentStatus.values)
        if (next != AppointmentStatus.cancelled &&
            (!next.isOfTheDay || !day.isAfter(today)))
          next,
    ];
  }

  /// What is finished is not moved or cancelled.
  bool get canMove => switch (status) {
    AppointmentStatus.planned ||
    AppointmentStatus.confirmed ||
    AppointmentStatus.waiting ||
    AppointmentStatus.noShow => true,
    _ => false,
  };

  bool get canCancel => switch (status) {
    AppointmentStatus.planned ||
    AppointmentStatus.confirmed ||
    AppointmentStatus.waiting => true,
    _ => false,
  };

  @override
  List<Object?> get props => [
    id,
    patientId,
    patientName,
    dentistId,
    dentistName,
    serviceId,
    start,
    durationMinutes,
    reason,
    tooth,
    room,
    note,
    status,
    cancelReason,
  ];
}
