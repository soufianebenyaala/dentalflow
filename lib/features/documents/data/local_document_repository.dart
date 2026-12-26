import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/session/account_workspace.dart';
import 'package:dentalflow/core/sync/file_transfer.dart';
import 'package:dentalflow/core/sync/sync_remote.dart';
import 'package:dentalflow/features/documents/domain/document_repository.dart';
import 'package:dentalflow/features/documents/domain/patient_document.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show compute;

class LocalDocumentRepository implements DocumentRepository {
  const LocalDocumentRepository(this._workspace, {required this._now});

  final AccountWorkspace _workspace;
  final DateTime Function() _now;

  AppDatabase get _db => _workspace.services.database;

  @override
  Stream<List<PatientDocument>> watchOfPatient(
    String practiceId,
    String patientId,
  ) {
    final db = _db;
    final (documents, files) = (db.documents, db.documentFiles);
    // Never the content itself, which can be large.
    final query =
        db.select(documents).join([
            innerJoin(
              db.patients,
              db.patients.id.equalsExp(documents.patientId) &
                  db.patients.deletedAt.isNull(),
            ),
            leftOuterJoin(
              files,
              files.documentId.equalsExp(documents.id),
              useColumns: false,
            ),
            leftOuterJoin(
              db.practiceMembers,
              db.practiceMembers.userId.equalsExp(documents.createdBy) &
                  db.practiceMembers.practiceId.equals(practiceId),
            ),
          ])
          ..addColumns([files.isSent])
          ..where(
            documents.practiceId.equals(practiceId) &
                documents.patientId.equals(patientId) &
                documents.deletedAt.isNull(),
          )
          ..orderBy([
            OrderingTerm.desc(documents.takenOn),
            OrderingTerm.desc(documents.createdAt),
          ]);
    return query.watch().map(
      (rows) => [
        for (final result in rows)
          if (result.readTable(documents) case final row)
            PatientDocument(
              id: row.id,
              patientId: row.patientId,
              patientName: result.readTable(db.patients).fullName,
              kind: DocumentKind.values.byName(row.kind),
              title: row.title,
              sizeBytes: row.sizeBytes,
              day: row.takenOn,
              caption: row.caption ?? '',
              addedBy: result.readTableOrNull(db.practiceMembers)?.displayName,
              place: switch (result.read(files.isSent)) {
                true => FilePlace.device,
                false => FilePlace.waiting,
                null when row.uploadedAt != null => FilePlace.online,
                null => FilePlace.elsewhere,
              },
            ),
      ],
    );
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
  }) async {
    final hash = await compute(FileTransfer.hashOf, bytes);
    return _write(() async {
      await _workspace.services.store.insert(
        _db.documents,
        DocumentsCompanion.insert(
          id: id,
          practiceId: practiceId,
          patientId: patientId,
          kind: kind.name,
          title: title.trim(),
          mimeType: format.mimeType,
          sizeBytes: bytes.length,
          sha256: Value(hash),
          takenOn: Value(day),
          // Known at once, before the server answers.
          createdBy: Value(_workspace.services.accountId),
        ),
      );
      await _db
          .into(_db.documentFiles)
          .insert(DocumentFilesCompanion.insert(documentId: id, bytes: bytes));
    });
  }

  @override
  Future<Result<void>> edit(String id, {String? title, String? caption}) =>
      _write(
        () => _workspace.services.store.update(
          _db.documents,
          id,
          DocumentsCompanion(
            title: Value.absentIfNull(title?.trim()),
            caption: caption == null
                ? const Value.absent()
                : Value(caption.trim().isEmpty ? null : caption.trim()),
          ),
        ),
      );

  @override
  Future<Result<void>> remove(String id) => _write(() async {
    await _workspace.services.store.update(
      _db.documents,
      id,
      DocumentsCompanion(deletedAt: Value(_now())),
    );
    await (_db.delete(
      _db.documentFiles,
    )..where((f) => f.documentId.equals(id))).go();
  });

  @override
  Future<Result<Uint8List>> open(String id) async {
    try {
      return Ok(await _workspace.services.files.open(id));
    } on SyncException catch (error) {
      return Err(
        error.problem == SyncProblem.unreachable
            ? const NetworkFailure()
            : StorageFailure('$error'),
      );
    } on Exception catch (error) {
      return Err(StorageFailure('$error'));
    }
  }

  Future<Result<void>> _write(Future<void> Function() action) async {
    try {
      await _db.transaction(action);
      return const Ok(null);
    } on Exception catch (error) {
      return Err(StorageFailure('$error'));
    }
  }
}
