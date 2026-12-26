import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/session/account_workspace.dart';
import 'package:dentalflow/features/settings/domain/local_storage.dart';

/// Everything is in one encrypted database, files included.
class DatabaseStorageRepository implements LocalStorageRepository {
  const DatabaseStorageRepository(this._workspace);

  final AccountWorkspace _workspace;

  AppDatabase get _db => _workspace.services.database;

  @override
  Future<Result<LocalStorage>> measure() => _guard(() async {
    final pages = await _db
        .customSelect(
          'SELECT page_count * page_size AS size '
          'FROM pragma_page_count(), pragma_page_size()',
        )
        .getSingle();
    final files = await _db
        .customSelect(
          'SELECT d.kind AS kind, sum(length(f.bytes)) AS size, '
          'sum(CASE WHEN f.is_sent THEN length(f.bytes) ELSE 0 END) AS sent '
          'FROM document_files f JOIN documents d ON d.id = f.document_id '
          'GROUP BY d.kind',
        )
        .get();
    final sizes = {
      for (final row in files) row.read<String>('kind'): row.read<int>('size'),
    };
    final inFiles = sizes.values.fold(0, (sum, size) => sum + size);
    return LocalStorage(
      records: (pages.read<int>('size') - inFiles).clamp(0, 1 << 62),
      xrays: sizes['xray'] ?? 0,
      photos: sizes['photo'] ?? 0,
      pdfs: sizes['pdf'] ?? 0,
      free: files.fold(0, (sum, row) => sum + row.read<int>('sent')),
    );
  });

  @override
  Future<Result<void>> freeSentFiles() => _guard(() async {
    await (_db.delete(
      _db.documentFiles,
    )..where((f) => f.isSent.equals(true))).go();
    // Without it the file keeps its size.
    await _db.customStatement('VACUUM');
  });

  static Future<Result<T>> _guard<T>(Future<T> Function() action) async {
    try {
      return Ok(await action());
    } on Object catch (error) {
      return Err(StorageFailure('$error'));
    }
  }
}
