import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:equatable/equatable.dart';

/// What the appointment form holds.
class AppointmentDraft extends Equatable {
  const AppointmentDraft({
    required this.id,
    required this.day,
    this.patientId,
    this.patientName = '',
    this.dentistId,
    this.serviceId,
    this.reason = '',
    this.durationMinutes = 45,
    this.startMinute,
    this.note = '',
  });

  factory AppointmentDraft.of(Appointment appointment) => AppointmentDraft(
    id: appointment.id,
    day: appointment.day,
    patientId: appointment.patientId,
    patientName: appointment.patientName,
    dentistId: appointment.dentistId,
    serviceId: appointment.serviceId,
    reason: appointment.reason ?? '',
    durationMinutes: appointment.durationMinutes,
    startMinute: appointment.startMinute,
    note: appointment.note ?? '',
  );

  final String id;
  final String? patientId;
  final String patientName;
  final String? dentistId;
  final String? serviceId;
  final String reason;
  final int durationMinutes;

  /// On the calendar of the practice.
  final DateTime day;
  final int? startMinute;
  final String note;

  /// Null until a time is chosen.
  DateTime? get start => switch (startMinute) {
    final minute? => day.add(Duration(minutes: minute)),
    null => null,
  };

  bool get isComplete =>
      patientId != null && dentistId != null && startMinute != null;

  AppointmentDraft copyWith({
    String? patientId,
    String? patientName,
    String? dentistId,
    String? Function()? serviceId,
    String? reason,
    int? durationMinutes,
    DateTime? day,
    int? Function()? startMinute,
    String? note,
  }) => AppointmentDraft(
    id: id,
    patientId: patientId ?? this.patientId,
    patientName: patientName ?? this.patientName,
    dentistId: dentistId ?? this.dentistId,
    serviceId: serviceId == null ? this.serviceId : serviceId(),
    reason: reason ?? this.reason,
    durationMinutes: durationMinutes ?? this.durationMinutes,
    day: day ?? this.day,
    startMinute: startMinute == null ? this.startMinute : startMinute(),
    note: note ?? this.note,
  );

  @override
  List<Object?> get props => [
    id,
    patientId,
    patientName,
    dentistId,
    serviceId,
    reason,
    durationMinutes,
    day,
    startMinute,
    note,
  ];
}
