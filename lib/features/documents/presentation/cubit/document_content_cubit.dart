import 'dart:async';
import 'dart:typed_data';

import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/documents/domain/document_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

sealed class DocumentContent {
  const DocumentContent();
}

class ContentLoading extends DocumentContent {
  const ContentLoading();
}

class ContentReady extends DocumentContent {
  const ContentReady(this.bytes);

  final Uint8List bytes;
}

class ContentFailed extends DocumentContent {
  const ContentFailed({required this.needsNetwork});

  final bool needsNetwork;
}

/// Reads the file of one document, for its thumbnail or its viewer.
class DocumentContentCubit extends Cubit<DocumentContent> {
  DocumentContentCubit(this._documents, this._id)
    : super(const ContentLoading()) {
    unawaited(load());
  }

  final DocumentRepository _documents;
  final String _id;

  Future<void> load() async {
    emit(const ContentLoading());
    final result = await _documents.open(_id);
    if (isClosed) return;
    emit(switch (result) {
      Ok(:final value) => ContentReady(value),
      Err(:final failure) => ContentFailed(
        needsNetwork: failure is NetworkFailure,
      ),
    });
  }
}
