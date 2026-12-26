import 'dart:async';

import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/medical_records/domain/consultation.dart';
import 'package:dentalflow/features/medical_records/domain/consultation_repository.dart';

/// The history of the design.
final amiraDraft = Consultation(
  id: 'c1',
  patientId: 'amira',
  patientName: 'Amira Ben Salah',
  dentistId: 'd1',
  dentistName: 'Dr Mouna Ferchichi',
  consultedAt: DateTime.utc(2027, 1, 11, 10, 31),
  texts: const {
    ConsultationField.symptoms:
        'Sensibilité au froid à droite depuis trois semaines.',
    ConsultationField.examination:
        'Cavité occluso-mésiale sur 16. Test de vitalité positif.',
    ConsultationField.diagnosis: 'Carie dentinaire profonde, dent 16.',
  },
  savedAt: DateTime.utc(2027, 1, 11, 10, 41),
);

final amiraCrown = Consultation(
  id: 'c2',
  patientId: 'amira',
  patientName: 'Amira Ben Salah',
  dentistId: 'd1',
  dentistName: 'Dr Mouna Ferchichi',
  consultedAt: DateTime.utc(2025, 6, 28, 9),
  texts: const {
    ConsultationField.diagnosis: 'Couronne céramique, dent 26',
    ConsultationField.procedures: 'Pose et scellement. Occlusion vérifiée.',
  },
  nextVisit: NextVisit.sixMonths,
  status: ConsultationStatus.finalized,
  savedAt: DateTime.utc(2025, 6, 28, 9, 40),
);

class FakeConsultations implements ConsultationRepository {
  FakeConsultations([List<Consultation> consultations = const []])
    : all = [...consultations];

  List<Consultation> all;
  Result<void> answer = const Ok(null);
  Result<List<ConsultationChange>> log = const Err(NetworkFailure());

  /// How many times something was written.
  int writes = 0;
  final _changes = StreamController<void>.broadcast();

  Stream<T> _watch<T>(T Function() read) => Stream.multi((listener) {
    listener.add(read());
    final changes = _changes.stream.listen((_) => listener.add(read()));
    listener.onCancel = () async => unawaited(changes.cancel());
  });

  List<Consultation> _where(bool Function(Consultation c) test) =>
      all.where(test).toList()
        ..sort((a, b) => b.consultedAt.compareTo(a.consultedAt));

  Consultation byId(String id) => all.firstWhere((c) => c.id == id);

  /// As if it came from another device.
  void receive(Consultation consultation) {
    all = [...all.where((c) => c.id != consultation.id), consultation];
    _changes.add(null);
  }

  @override
  Stream<List<Consultation>> watchOfPatient(
    String practiceId,
    String patientId,
  ) => _watch(() => _where((c) => c.patientId == patientId));

  @override
  Stream<List<Consultation>> watchDrafts(String practiceId) =>
      _watch(() => _where((c) => !c.isFinalized));

  @override
  Stream<Consultation?> watch(String practiceId, String id) =>
      _watch(() => all.where((c) => c.id == id).firstOrNull);

  @override
  Future<Consultation?> ofAppointment(
    String practiceId,
    String appointmentId,
  ) async => _where((c) => c.appointmentId == appointmentId).firstOrNull;

  @override
  Future<Result<void>> save(
    String practiceId,
    Consultation consultation, {
    required Consultation? base,
  }) async {
    if (answer case Err()) return answer;
    writes++;
    receive(consultation.copyWith(savedAt: DateTime.utc(2027, 1, 11, 10, 45)));
    return const Ok(null);
  }

  @override
  Future<Result<void>> deleteDraft(String id) async {
    if (answer case Err()) return answer;
    all = [...all.where((c) => c.id != id)];
    _changes.add(null);
    return const Ok(null);
  }

  @override
  Future<Result<List<ConsultationChange>>> changes(
    String practiceId,
    String id,
  ) async => log;
}
