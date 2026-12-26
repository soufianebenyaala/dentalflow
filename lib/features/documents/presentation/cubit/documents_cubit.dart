import 'dart:async';

import 'package:dentalflow/core/documents/file_source.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/documents/domain/document_repository.dart';
import 'package:dentalflow/features/documents/domain/patient_document.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/patients/domain/patient_summary.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class DocumentsState extends Equatable {
  const DocumentsState({
    this.patientName = '',
    this.all,
    this.kind,
    this.failed = false,
    this.writeFailed = false,
  });

  final String patientName;

  /// Null while the first reading is running. The latest first.
  final List<PatientDocument>? all;

  /// The only kind shown, or null for all.
  final DocumentKind? kind;
  final bool failed;
  final bool writeFailed;

  List<PatientDocument> get shown => [
    for (final document in all ?? const <PatientDocument>[])
      if (kind == null || document.kind == kind) document,
  ];

  int countOf(DocumentKind? kind) =>
      all?.where((d) => kind == null || d.kind == kind).length ?? 0;

  PatientDocument? find(String? id) =>
      all?.where((document) => document.id == id).firstOrNull;

  DocumentsState copyWith({
    String? patientName,
    List<PatientDocument>? all,
    DocumentKind? Function()? kind,
    bool? failed,
    bool? writeFailed,
  }) => DocumentsState(
    patientName: patientName ?? this.patientName,
    all: all ?? this.all,
    kind: kind == null ? this.kind : kind(),
    failed: failed ?? this.failed,
    writeFailed: writeFailed ?? this.writeFailed,
  );

  @override
  List<Object?> get props => [patientName, all, kind, failed, writeFailed];
}

/// The documents of one patient.
class DocumentsCubit extends Cubit<DocumentsState> {
  DocumentsCubit(
    this._documents,
    PatientRepository patients, {
    required this._practiceId,
    required this._patientId,
    required this._newId,
    required this._now,
  }) : super(const DocumentsState()) {
    _all = _documents
        .watchOfPatient(_practiceId, _patientId)
        .listen(
          (all) => emit(state.copyWith(all: all)),
          onError: (_) => emit(state.copyWith(failed: true)),
        );
    _record = patients.watch(_practiceId, _patientId).listen((record) {
      if (record == null) return;
      emit(state.copyWith(patientName: record.patient.fullName));
    }, onError: (_) => emit(state.copyWith(failed: true)));
  }

  final DocumentRepository _documents;
  final String _practiceId;
  final String _patientId;
  final String Function() _newId;
  final DateTime Function() _now;
  late final StreamSubscription<List<PatientDocument>> _all;
  late final StreamSubscription<PatientRecord?> _record;

  DateTime get today {
    final now = _now().toLocal();
    return DateTime.utc(now.year, now.month, now.day);
  }

  void show(DocumentKind? kind) => emit(state.copyWith(kind: () => kind));

  Future<bool> add(
    SourceFile file,
    FileFormat format, {
    required DocumentKind kind,
    required String title,
    required DateTime day,
  }) => _write(
    _documents.add(
      _practiceId,
      id: _newId(),
      patientId: _patientId,
      kind: kind,
      title: title,
      day: day,
      format: format,
      bytes: file.bytes,
    ),
  );

  Future<bool> edit(String id, {String? title, String? caption}) =>
      _write(_documents.edit(id, title: title, caption: caption));

  Future<bool> remove(String id) => _write(_documents.remove(id));

  Future<bool> _write(Future<Result<void>> action) async {
    final worked = await action is Ok;
    if (!isClosed) emit(state.copyWith(writeFailed: !worked));
    return worked;
  }

  @override
  Future<void> close() {
    unawaited(_all.cancel());
    unawaited(_record.cancel());
    return super.close();
  }
}
