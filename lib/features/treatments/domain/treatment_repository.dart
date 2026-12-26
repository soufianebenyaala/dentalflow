import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/treatments/domain/care_service.dart';
import 'package:dentalflow/features/treatments/domain/treatment_plan.dart';

abstract interface class ServiceRepository {
  /// The catalogue in use, by name.
  Stream<List<CareService>> watchServices(String practiceId);

  /// Creates or changes.
  Future<Result<void>> saveService(String practiceId, CareService service);

  /// Leaves the catalogue. Plans and appointments that use it keep it.
  Future<Result<void>> archiveService(String id);
}

abstract interface class TreatmentPlanRepository {
  /// The latest first, without the cancelled ones. Of one patient when
  /// [patientId] is given.
  Stream<List<TreatmentPlan>> watchPlans(
    String practiceId, {
    String? patientId,
  });

  Future<Result<void>> createPlan(
    String practiceId, {
    required String id,
    required String patientId,
    required String title,
  });

  Future<Result<void>> renamePlan(String id, String title);

  /// Records that the patient agreed, today.
  Future<Result<void>> acceptPlan(String id);

  Future<Result<void>> cancelPlan(String id);

  Future<Result<void>> addItem(
    String practiceId,
    String planId,
    TreatmentItem item,
  );

  /// When it is done, the signed-in dentist becomes the one who did it.
  Future<Result<void>> changeItemStatus(
    String practiceId,
    String id,
    ItemStatus status,
  );
}
