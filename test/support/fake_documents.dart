import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dentalflow/core/documents/file_source.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/documents/domain/document_repository.dart';
import 'package:dentalflow/features/documents/domain/patient_document.dart';

/// One transparent pixel.
final png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6'
  'kgAAAABJRU5ErkJggg==',
);
final pdf = Uint8List.fromList(utf8.encode('%PDF-1.4 content'));

PatientDocument _document(
  String id,
  DocumentKind kind,
  String title,
  double megabytes,
  FilePlace place, {
  bool old = false,
  String caption = '',
}) => PatientDocument(
  id: id,
  patientId: 'amira',
  patientName: 'Amira Ben Salah',
  kind: kind,
  title: title,
  sizeBytes: (megabytes * 1024 * 1024).round(),
  place: place,
  day: old ? DateTime.utc(2025, 6, 28) : DateTime.utc(2027, 1, 11),
  caption: caption,
  addedBy: 'Dr Leïla Mansouri',
);

/// The documents of the design.
final designDocuments = [
  _document(
    'pano',
    DocumentKind.xray,
    'Panoramique',
    2.4,
    FilePlace.device,
    caption: 'Lésions visibles sur 16, 24 et 37.',
  ),
  _document(
    'ra16',
    DocumentKind.xray,
    'Rétro-alvéolaire 16',
    0.8,
    FilePlace.waiting,
  ),
  _document('face', DocumentKind.photo, 'Photo, face', 1.6, FilePlace.device),
  _document('quote', DocumentKind.pdf, 'Devis signé', 0.2, FilePlace.device),
  _document(
    'consent',
    DocumentKind.pdf,
    'Consentement',
    0.1,
    FilePlace.online,
    old: true,
  ),
  _document(
    'crown',
    DocumentKind.photo,
    'Photo, après couronne',
    1.9,
    FilePlace.online,
    old: true,
  ),
];

class FakeDocuments implements DocumentRepository {
  FakeDocuments([List<PatientDocument> all = const []]) : all = [...all];

  List<PatientDocument> all;
  final contents = <String, Uint8List>{};
  Failure? openFailure;
  Result<void> answer = const Ok(null);
  final _changes = StreamController<void>.broadcast();

  @override
  Stream<List<PatientDocument>> watchOfPatient(
    String practiceId,
    String patientId,
  ) => Stream.multi((listener) {
    void send() => listener.add([
      for (final document in all)
        if (document.patientId == patientId) document,
    ]);
    send();
    final subscription = _changes.stream.listen((_) => send());
    listener.onCancel = () async => unawaited(subscription.cancel());
  });

  Result<void> _write(void Function() action) {
    if (answer is Ok) {
      action();
      _changes.add(null);
    }
    return answer;
  }

  @override
  Future<Result<void>> add(
    String practiceId, {
    required String id,
    required String patientId,
    required DocumentKind kind,
    required String title,
    required DateTime day,
    required FileFormat format,
    required Uint8List bytes,
  }) async => _write(() {
    contents[id] = bytes;
    all = [
      PatientDocument(
        id: id,
        patientId: patientId,
        patientName: 'Amira Ben Salah',
        kind: kind,
        title: title,
        sizeBytes: bytes.length,
        place: FilePlace.waiting,
        day: day,
      ),
      ...all,
    ];
  });

  @override
  Future<Result<void>> edit(
    String id, {
    String? title,
    String? caption,
  }) async => _write(() {
    all = [
      for (final d in all)
        if (d.id != id)
          d
        else
          PatientDocument(
            id: d.id,
            patientId: d.patientId,
            patientName: d.patientName,
            kind: d.kind,
            title: title ?? d.title,
            sizeBytes: d.sizeBytes,
            place: d.place,
            day: d.day,
            caption: caption ?? d.caption,
            addedBy: d.addedBy,
          ),
    ];
  });

  @override
  Future<Result<void>> remove(String id) async =>
      _write(() => all = [...all.where((d) => d.id != id)]);

  @override
  Future<Result<Uint8List>> open(String id) async => switch (openFailure) {
    final failure? => Err(failure),
    null => Ok(
      contents[id] ??
          (all.any((d) => d.id == id && d.kind == DocumentKind.pdf)
              ? pdf
              : png),
    ),
  };
}

class FakeSource implements FileSource {
  @override
  bool hasCamera = true;

  /// What every choice gives. Null is a person who changed their mind.
  SourceFile? file;
  Exception? failure;

  Future<SourceFile?> _give() async => failure == null ? file : throw failure!;

  @override
  Future<SourceFile?> takePhoto() => _give();
  @override
  Future<SourceFile?> chooseImage() => _give();
  @override
  Future<SourceFile?> chooseFile() => _give();
}
