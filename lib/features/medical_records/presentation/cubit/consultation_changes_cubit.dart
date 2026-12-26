import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/medical_records/domain/consultation.dart';
import 'package:dentalflow/features/medical_records/domain/consultation_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ConsultationChangesState extends Equatable {
  const ConsultationChangesState({this.changes, this.unavailable = false});

  /// Null while the server is asked.
  final List<ConsultationChange>? changes;
  final bool unavailable;

  @override
  List<Object?> get props => [changes, unavailable];
}

class ConsultationChangesCubit extends Cubit<ConsultationChangesState> {
  ConsultationChangesCubit(
    this._consultations, {
    required this._practiceId,
    required this._id,
  }) : super(const ConsultationChangesState());

  final ConsultationRepository _consultations;
  final String _practiceId;
  final String _id;

  Future<void> load() async {
    emit(const ConsultationChangesState());
    final result = await _consultations.changes(_practiceId, _id);
    if (isClosed) return;
    emit(switch (result) {
      Ok(:final value) => ConsultationChangesState(changes: value),
      Err() => const ConsultationChangesState(unavailable: true),
    });
  }
}
