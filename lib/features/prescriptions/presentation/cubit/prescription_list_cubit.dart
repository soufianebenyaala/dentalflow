import 'dart:async';

import 'package:dentalflow/features/prescriptions/domain/prescription.dart';
import 'package:dentalflow/features/prescriptions/domain/prescription_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class PrescriptionListState extends Equatable {
  const PrescriptionListState({this.all, this.failed = false});

  /// Null while the first reading is running. Most recent first.
  final List<Prescription>? all;
  final bool failed;

  @override
  List<Object?> get props => [all, failed];
}

/// The prescriptions of the practice, or of one patient.
class PrescriptionListCubit extends Cubit<PrescriptionListState> {
  PrescriptionListCubit(
    PrescriptionRepository prescriptions, {
    required String practiceId,
    String? patientId,
  }) : super(const PrescriptionListState()) {
    _subscription = prescriptions
        .watchAll(practiceId, patientId: patientId)
        .listen(
          (all) => emit(PrescriptionListState(all: all)),
          onError: (_) =>
              emit(PrescriptionListState(all: state.all, failed: true)),
        );
  }

  late final StreamSubscription<List<Prescription>> _subscription;

  @override
  Future<void> close() {
    unawaited(_subscription.cancel());
    return super.close();
  }
}
