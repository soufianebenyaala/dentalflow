import 'dart:typed_data';

import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/documents/domain/patient_document.dart';

abstract interface class DocumentRepository {
  /// The latest first.
  Stream<List<PatientDocument>> watchOfPatient(
    String practiceId,
    String patientId,
  );

  /// Kept on the device at once, and sent when there is a network.
  Future<Result<void>> add(
    String practiceId, {
    required String id,
    required String patientId,
    required DocumentKind kind,
    required String title,
    required DateTime day,
    required FileFormat format,
    required Uint8List bytes,
  });

  Future<Result<void>> edit(String id, {String? title, String? caption});

  Future<Result<void>> remove(String id);

  /// The content. One that is online only is read once, then stays here.
  Future<Result<Uint8List>> open(String id);
}
