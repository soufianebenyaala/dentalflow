import 'dart:async';

import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/domain/patient_draft.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/patients/domain/patient_summary.dart';

const penicillin = PatientAlert(
  id: 'alert-1',
  kind: AlertKind.allergy,
  label: 'Pénicilline',
  code: 'penicillin',
  details: 'Réaction cutanée en 2016. Préférer un macrolide.',
);

/// Invented people, those of the design.
final amira = PatientSummary(
  patient: Patient(
    id: 'amira',
    fullName: 'Amira Ben Salah',
    fileNumber: 'P-0118',
    birthDate: DateTime.utc(1992, 5, 6),
    sex: Sex.female,
    phone: '+216 20 000 118',
    address: 'El Menzah 6',
    coverage: Coverage.cnam,
    alerts: const [penicillin],
    createdAt: DateTime(2019, 2, 3),
  ),
  balance: const Money(135000),
  lastVisit: DateTime(2026, 6, 28),
);

final yassine = PatientSummary(
  patient: Patient(
    id: 'yassine',
    fullName: 'Yassine Trabelsi',
    fileNumber: 'P-0119',
    birthDate: DateTime.utc(2018, 12, 27),
    sex: Sex.male,
    phone: '98 765 432',
    noKnownAllergies: true,
    createdAt: DateTime(2026, 12, 20),
  ),
);

class FakePatients implements PatientRepository {
  FakePatients([List<PatientSummary> patients = const []])
    : _patients = [...patients];

  List<PatientSummary> _patients;
  Map<String, List<TimelineEvent>> timelines = {};
  Result<void> answer = const Ok(null);
  final saved = <PatientDraft>[];
  final _changes = StreamController<void>.broadcast();

  Stream<T> _watch<T>(T Function() read) => Stream.multi((listener) {
    listener.add(read());
    final changes = _changes.stream.listen((_) => listener.add(read()));
    listener.onCancel = () async => unawaited(changes.cancel());
  });

  @override
  Stream<List<PatientSummary>> watchAll(String practiceId) =>
      _watch(() => [..._patients]);

  @override
  Stream<PatientRecord?> watch(String practiceId, String patientId) =>
      _watch(() {
        final summary = _patients
            .where((summary) => summary.patient.id == patientId)
            .firstOrNull;
        return summary == null
            ? null
            : PatientRecord(
                summary: summary,
                timeline: timelines[patientId] ?? const [],
              );
      });

  @override
  Future<Result<void>> save(
    String practiceId,
    PatientDraft draft, {
    required Map<KnownAllergy, String> allergyNames,
  }) async {
    if (answer case Err()) return answer;
    saved.add(draft);
    _patients = [
      ..._patients.where((summary) => summary.patient.id != draft.id),
      PatientSummary(
        patient: Patient(
          id: draft.id,
          fullName: draft.fullName,
          birthDate: PatientDraft.parseDate(draft.birthDate),
          phone: draft.phone,
          noKnownAllergies: draft.noKnownAllergies,
          alerts: [
            for (final allergy in draft.knownAllergies)
              PatientAlert(
                id: allergy.name,
                kind: AlertKind.allergy,
                label: allergyNames[allergy]!,
                code: allergy.name,
              ),
          ],
        ),
      ),
    ];
    _changes.add(null);
    return const Ok(null);
  }
}
