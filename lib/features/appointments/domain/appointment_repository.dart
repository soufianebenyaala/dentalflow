import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/appointments/domain/agenda_setup.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/appointments/domain/appointment_draft.dart';

/// Works on the device alone. Every time is on the clock of the practice.
abstract interface class AppointmentRepository {
  Stream<AgendaSetup> watchSetup(String practiceId);

  /// From [from], to [to] excluded, by start.
  Stream<List<Appointment>> watchRange(
    String practiceId,
    DateTime from,
    DateTime to,
  );

  /// Null when the appointment is not on this device.
  Stream<Appointment?> watch(String practiceId, String id);

  /// Most recent first.
  Stream<List<Appointment>> watchOfPatient(String practiceId, String patientId);

  Future<Result<void>> save(String practiceId, AppointmentDraft draft);

  Future<Result<void>> move(String practiceId, String id, DateTime start);

  Future<Result<void>> changeStatus(String id, AppointmentStatus status);

  Future<Result<void>> cancel(String id, CancelReason reason);
}
