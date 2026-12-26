import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/prescriptions/domain/medication.dart';
import 'package:dentalflow/features/prescriptions/domain/prescription.dart';

abstract interface class PrescriptionRepository {
  /// The latest first. Of one patient when [patientId] is given.
  Stream<List<Prescription>> watchAll(String practiceId, {String? patientId});

  Stream<Prescription?> watch(String practiceId, String id);

  /// The one begun from this consultation.
  Future<Prescription?> ofConsultation(String practiceId, String id);

  /// The dentist [dentistId], or the one who is signed in. Null when the
  /// practice has no dentist.
  Future<Prescriber?> prescriber(String practiceId, {String? dentistId});

  /// Creates or changes a draft with its lines. Refused once it is finalized.
  Future<Result<void>> save(String practiceId, Prescription prescription);

  Future<Result<void>> deleteDraft(String id);
}

abstract interface class MedicationRepository {
  /// The list of the practice, by name.
  Stream<List<Medication>> watchMedications(String practiceId);

  Future<Result<void>> addMedication(String practiceId, Medication medication);
}
