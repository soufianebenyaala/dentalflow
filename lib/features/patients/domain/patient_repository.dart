import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/domain/patient_draft.dart';
import 'package:dentalflow/features/patients/domain/patient_summary.dart';

/// Works on the device alone. Synchronization follows on its own.
abstract interface class PatientRepository {
  Stream<List<PatientSummary>> watchAll(String practiceId);

  /// Null when the patient is not on this device.
  Stream<PatientRecord?> watch(String practiceId, String patientId);

  /// Creates the patient, or changes only what differs. [allergyNames] gives
  /// the label of each known allergy in the language of the person.
  Future<Result<void>> save(
    String practiceId,
    PatientDraft draft, {
    required Map<KnownAllergy, String> allergyNames,
  });
}
