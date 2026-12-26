import 'dart:async';
import 'dart:typed_data';

import 'package:dentalflow/core/documents/document_output.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/prescriptions/domain/medication.dart';
import 'package:dentalflow/features/prescriptions/domain/prescription.dart';
import 'package:dentalflow/features/prescriptions/domain/prescription_repository.dart';

const designPrescriber = Prescriber(
  dentistId: 'd1',
  name: 'Dr Mouna Ferchichi',
  practiceName: 'Cabinet dentaire El Menzah',
  address: '12 rue des Orangers, El Menzah',
  region: 'Tunis',
);

/// The prescription of the design.
final designPrescription = Prescription(
  id: 'rx1',
  patientId: 'amira',
  patientName: 'Amira Ben Salah',
  dentistId: 'd1',
  prescribedOn: DateTime.utc(2027, 1, 11),
  items: const [
    PrescriptionItem(
      id: 'l1',
      name: 'Azithromycine 500 mg',
      dose: '1 comprimé',
      instructions: 'après le repas',
    ),
    PrescriptionItem(
      id: 'l2',
      name: 'Paracétamol 1 g',
      dose: '1 comprimé',
      timesPerDay: 3,
      instructions: 'si douleur',
    ),
    PrescriptionItem(
      id: 'l3',
      name: 'Chlorhexidine 0,12 %',
      dose: 'Bain de bouche',
      timesPerDay: 2,
      days: 7,
    ),
  ],
);

const designMedications = [
  Medication(
    id: 'm1',
    name: 'Amoxicilline 1 g',
    drugClass: 'Antibiotique, pénicilline',
    contraindicatedFor: {'penicillin'},
  ),
  Medication(id: 'm2', name: 'Paracétamol 1 g', drugClass: 'Antalgique'),
];

class FakePrescriptions
    implements PrescriptionRepository, MedicationRepository {
  FakePrescriptions({
    List<Prescription> all = const [],
    List<Medication> medications = const [],
  }) : all = [...all],
       medications = [...medications];

  List<Prescription> all;
  List<Medication> medications;
  Result<void> answer = const Ok(null);
  int writes = 0;
  final _changes = StreamController<void>.broadcast();

  Stream<T> _watch<T>(T Function() read) => Stream.multi((listener) {
    listener.add(read());
    final changes = _changes.stream.listen((_) => listener.add(read()));
    listener.onCancel = () async => unawaited(changes.cancel());
  });

  Prescription? byId(String id) => all.where((p) => p.id == id).firstOrNull;

  @override
  Stream<List<Prescription>> watchAll(String practiceId, {String? patientId}) =>
      _watch(
        () => [
          for (final prescription in all)
            if (patientId == null || prescription.patientId == patientId)
              prescription,
        ],
      );

  @override
  Stream<Prescription?> watch(String practiceId, String id) =>
      _watch(() => byId(id));

  @override
  Future<Prescription?> ofConsultation(String practiceId, String id) async =>
      all.where((p) => p.consultationId == id).firstOrNull;

  @override
  Future<Prescriber?> prescriber(
    String practiceId, {
    String? dentistId,
  }) async => designPrescriber;

  @override
  Future<Result<void>> save(String practiceId, Prescription next) async {
    if (answer case Err()) return answer;
    writes++;
    final saved = next.copyWith(items: next.written.toList());
    all = [
      saved,
      for (final other in all)
        if (other.id != next.id) other,
    ];
    _changes.add(null);
    return answer;
  }

  @override
  Future<Result<void>> deleteDraft(String id) async {
    if (answer case Err()) return answer;
    all = [
      for (final other in all)
        if (other.id != id) other,
    ];
    _changes.add(null);
    return answer;
  }

  @override
  Stream<List<Medication>> watchMedications(String practiceId) =>
      _watch(() => [...medications]);

  @override
  Future<Result<void>> addMedication(
    String practiceId,
    Medication medication,
  ) async {
    if (answer case Err()) return answer;
    medications = [...medications, medication];
    _changes.add(null);
    return answer;
  }
}

class FakeOutput implements DocumentOutput {
  bool works = true;
  final printed = <String>[];
  final shared = <String>[];

  @override
  Future<bool> printPdf(Uint8List bytes, String name) async {
    printed.add(name);
    return works;
  }

  @override
  Future<bool> sharePdf(Uint8List bytes, String name) async {
    shared.add(name);
    return works;
  }

  @override
  Future<bool> printImage(Uint8List bytes, String name) =>
      printPdf(bytes, name);

  @override
  Future<bool> shareFile(Uint8List bytes, String name, String mimeType) =>
      sharePdf(bytes, name);

  /// The pages every PDF has. None means a file that cannot be read.
  List<Uint8List> pages = const [];

  @override
  Stream<Uint8List> pagesOf(Uint8List pdf) => pages.isEmpty
      ? Stream.error(Exception('unreadable'))
      : Stream.fromIterable(pages);
}
