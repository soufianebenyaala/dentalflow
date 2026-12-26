import 'package:crypto/crypto.dart';
import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/sync/sync_remote.dart';
import 'package:dentalflow/core/sync/sync_store.dart';
import 'package:drift/drift.dart';

/// The private file storage of the server. Methods throw [SyncException].
abstract interface class FileRemote {
  /// Succeeds too when the file is already there: its content never changes.
  Future<void> upload(String path, Uint8List bytes, String mimeType);

  Future<Uint8List> download(String path);
}

/// Moves the files of the documents, whose records travel with the others.
///
/// Files are kept inside the encrypted database, so that an X-ray is never
/// readable on a lost device.
class FileTransfer {
  FileTransfer({
    required this._db,
    required this._store,
    required this._remote,
    required this._now,
  });

  final AppDatabase _db;
  final SyncStore _store;
  final FileRemote _remote;
  final DateTime Function() _now;

  /// Files that the server could not give: not asked again until a restart.
  final _missing = <String>{};

  static String pathOf(DocumentRow row) =>
      '${row.practiceId}/${row.patientId}/${row.id}';

  static String hashOf(Uint8List bytes) => '${sha256.convert(bytes)}';

  /// Sends what waits. To call after the records were sent: the server only
  /// takes the file of a document it knows.
  Future<void> run() async {
    await _forgetRemoved();
    final files = _db.documentFiles;
    final waiting =
        await (_db.selectOnly(files)
              ..addColumns([files.documentId])
              ..where(files.isSent.equals(false)))
            .map((row) => row.read(files.documentId)!)
            .get();
    SyncException? refused;
    for (final id in waiting) {
      final document = await _document(id);
      // Version 0: the record itself was not confirmed yet.
      if (document == null || document.version == 0) continue;
      // One at a time: a file can be large.
      final file = await _file(id);
      if (file == null) continue;
      try {
        await _remote.upload(pathOf(document), file.bytes, document.mimeType);
      } on SyncException catch (error) {
        if (error.problem != SyncProblem.unexpected) rethrow;
        // One refused file must not hold back the others.
        refused = error;
        continue;
      }
      await _db.transaction(() async {
        await (_db.update(files)..where((f) => f.documentId.equals(id))).write(
          const DocumentFilesCompanion(isSent: Value(true)),
        );
        await _store.update(
          _db.documents,
          id,
          DocumentsCompanion(uploadedAt: Value(_now())),
        );
      });
    }
    if (refused != null) throw refused;
  }

  /// The content, from this device or from the server. It then stays here.
  Future<Uint8List> open(String documentId) async {
    if (await _file(documentId) case final file?) return file.bytes;
    final document = await _document(documentId);
    if (document == null) {
      throw const SyncException(SyncProblem.unexpected, 'unknown document');
    }
    final bytes = await _remote.download(pathOf(document));
    if (document.sha256 case final expected? when hashOf(bytes) != expected) {
      throw const SyncException(SyncProblem.unexpected, 'damaged file');
    }
    await _db
        .into(_db.documentFiles)
        .insertOnConflictUpdate(
          DocumentFilesCompanion.insert(
            documentId: documentId,
            bytes: bytes,
            isSent: const Value(true),
          ),
        );
    return bytes;
  }

  /// Brings the latest documents of the patients expected about now, so that
  /// they open without a network. A few at a time: the next synchronization
  /// brings the others. Never fails, as nothing depends on it.
  Future<void> keepExpected({int perPatient = 10, int atOnce = 10}) async {
    final now = _now();
    final rows = await _db
        .customSelect(
          'SELECT id FROM (SELECT d.id AS id, row_number() OVER '
          '(PARTITION BY d.patient_id ORDER BY d.created_at DESC) AS rank '
          'FROM documents d WHERE d.deleted_at IS NULL '
          'AND d.uploaded_at IS NOT NULL AND d.patient_id IN '
          '(SELECT a.patient_id FROM appointments a WHERE a.deleted_at IS NULL '
          "AND a.status <> 'cancelled' AND a.starts_at BETWEEN ? AND ?)) "
          'WHERE rank <= ? '
          'AND id NOT IN (SELECT document_id FROM document_files)',
          variables: [
            // Today and tomorrow, whatever the hour.
            Variable(
              now.subtract(const Duration(hours: 12)).microsecondsSinceEpoch,
            ),
            Variable(now.add(const Duration(hours: 36)).microsecondsSinceEpoch),
            Variable(perPatient),
          ],
        )
        .get();
    final wanted = rows
        .map((row) => row.read<String>('id'))
        .where((id) => !_missing.contains(id))
        .take(atOnce);
    for (final id in wanted) {
      try {
        await open(id);
      } on SyncException catch (error) {
        if (error.problem != SyncProblem.unexpected) return;
        _missing.add(id);
      }
    }
  }

  Future<int> countWaiting() =>
      _db.documentFiles.count(where: (f) => f.isSent.equals(false)).getSingle();

  /// Removed documents, and those this person may no longer read.
  Future<void> _forgetRemoved() => _db.customUpdate(
    'DELETE FROM document_files WHERE document_id NOT IN '
    '(SELECT id FROM documents WHERE deleted_at IS NULL)',
    updates: {_db.documentFiles},
    updateKind: UpdateKind.delete,
  );

  Future<DocumentRow?> _document(String id) => (_db.select(
    _db.documents,
  )..where((d) => d.id.equals(id))).getSingleOrNull();

  Future<DocumentFileRow?> _file(String id) => (_db.select(
    _db.documentFiles,
  )..where((f) => f.documentId.equals(id))).getSingleOrNull();
}
