import 'dart:typed_data';

import 'package:dentalflow/core/sync/file_transfer.dart';
import 'package:dentalflow/core/sync/sync_remote.dart';

/// The file storage, in memory.
class FakeFiles implements FileRemote {
  final stored = <String, Uint8List>{};

  /// Thrown by the next calls when set.
  SyncException? failure;

  @override
  Future<void> upload(String path, Uint8List bytes, String mimeType) async {
    if (failure case final failure?) throw failure;
    stored[path] = bytes;
  }

  @override
  Future<Uint8List> download(String path) async {
    if (failure case final failure?) throw failure;
    return stored[path] ?? (throw const SyncException(SyncProblem.unexpected));
  }
}
