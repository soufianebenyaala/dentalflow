import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/odontogram/domain/dental_chart.dart';
import 'package:dentalflow/features/odontogram/domain/tooth.dart';

/// Works on the device alone. Synchronization follows on its own.
abstract interface class OdontogramRepository {
  Stream<DentalChart> watch(String practiceId, String patientId);

  /// When the tooth already has the same condition, its surfaces are joined to
  /// it instead of making a second finding.
  Future<Result<void>> add(
    String practiceId,
    String patientId,
    ToothFinding finding,
  );

  /// Treated: it stays in the history.
  Future<Result<void>> resolve(String findingId, DateTime day);

  /// Entered by mistake: it leaves the history too.
  Future<Result<void>> remove(String findingId);

  Future<Result<void>> saveNote(
    String practiceId,
    String patientId,
    Tooth tooth,
    String note,
  );
}
