import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/settings/domain/local_storage.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class StorageState extends Equatable {
  const StorageState({
    this.storage,
    this.isFreeing = false,
    this.failed = false,
  });

  /// Null until measured.
  final LocalStorage? storage;
  final bool isFreeing;
  final bool failed;

  @override
  List<Object?> get props => [storage, isFreeing, failed];
}

class StorageCubit extends Cubit<StorageState> {
  StorageCubit(this._storage) : super(const StorageState());

  final LocalStorageRepository _storage;

  Future<void> measure() async {
    final answer = await _storage.measure();
    if (isClosed) return;
    emit(switch (answer) {
      Ok(:final value) => StorageState(storage: value),
      Err() => StorageState(storage: state.storage, failed: true),
    });
  }

  Future<bool> free() async {
    emit(StorageState(storage: state.storage, isFreeing: true));
    final answer = await _storage.freeSentFiles();
    if (!isClosed) await measure();
    return answer is Ok;
  }
}
