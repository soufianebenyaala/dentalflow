import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/medical_records/domain/consultation.dart';

/// Works on the device alone, except [changes].
abstract interface class ConsultationRepository {
  /// Most recent first.
  Stream<List<Consultation>> watchOfPatient(
    String practiceId,
    String patientId,
  );

  /// Everything that waits to be finalized, most recent first.
  Stream<List<Consultation>> watchDrafts(String practiceId);

  /// Null when it is not on this device.
  Stream<Consultation?> watch(String practiceId, String id);

  /// The latest consultation written for an appointment.
  Future<Consultation?> ofAppointment(String practiceId, String appointmentId);

  /// Creates the draft, or writes what differs from [base]. The other fields
  /// may have been changed by somebody else, so they are left alone. Refused
  /// with [lockedCode] once finalized.
  Future<Result<void>> save(
    String practiceId,
    Consultation consultation, {
    required Consultation? base,
  });

  Future<Result<void>> deleteDraft(String id);

  /// Kept by the server, so it needs the network. Most recent first.
  Future<Result<List<ConsultationChange>>> changes(
    String practiceId,
    String id,
  );

  static const lockedCode = 'consultation_locked';
}
