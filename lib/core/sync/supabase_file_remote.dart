import 'dart:typed_data';

import 'package:dentalflow/core/sync/file_transfer.dart';
import 'package:dentalflow/core/sync/supabase_sync_remote.dart';
import 'package:dentalflow/core/sync/sync_remote.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseFileRemote implements FileRemote {
  const SupabaseFileRemote(this._client);

  static const _bucket = 'patient-documents';

  /// A large X-ray on a slow line.
  static const _timeout = Duration(minutes: 5);

  final SupabaseClient _client;

  @override
  Future<void> upload(String path, Uint8List bytes, String mimeType) async {
    try {
      await _client.storage
          .from(_bucket)
          .uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(contentType: mimeType),
          )
          .timeout(_timeout);
    } on StorageException catch (error) {
      // Sent before, but the answer was lost.
      if (error.statusCode == '409' || error.error == 'Duplicate') return;
      throw _exceptionOf(error);
    } catch (error) {
      throw syncExceptionOf(error);
    }
  }

  @override
  Future<Uint8List> download(String path) async {
    try {
      return await _client.storage
          .from(_bucket)
          .download(path)
          .timeout(_timeout);
    } on StorageException catch (error) {
      throw _exceptionOf(error);
    } catch (error) {
      throw syncExceptionOf(error);
    }
  }

  static SyncException _exceptionOf(StorageException error) =>
      SyncException(switch (error.statusCode) {
        '401' => SyncProblem.sessionExpired,
        '429' || '500' || '502' || '503' || '504' => SyncProblem.temporary,
        _ => SyncProblem.unexpected,
      }, '${error.statusCode} ${error.message}');
}
