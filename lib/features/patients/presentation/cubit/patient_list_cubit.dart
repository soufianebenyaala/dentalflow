import 'dart:async';

import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/patients/domain/patient_search.dart';
import 'package:dentalflow/features/patients/domain/patient_summary.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class PatientListState extends Equatable {
  const PatientListState({
    this.patients,
    this.failed = false,
    this.query = '',
    this.filter = PatientFilter.all,
    this.sort = PatientSort.name,
    this.ascending = true,
    this.page = 0,
    this.found = const [],
  });

  static const pageSize = 10;

  /// Null while the first reading is running.
  final List<PatientSummary>? patients;
  final bool failed;
  final String query;
  final PatientFilter filter;
  final PatientSort sort;
  final bool ascending;

  /// For the table of the desktop.
  final int page;

  /// What matches the search and the filter, in order.
  final List<PatientSummary> found;

  bool get isNarrowed => query.trim().isNotEmpty || filter != PatientFilter.all;

  int get lastPage => found.isEmpty ? 0 : (found.length - 1) ~/ pageSize;

  List<PatientSummary> get pageRows =>
      found.skip(page * pageSize).take(pageSize).toList();

  /// Last seen or added first, as shown on mobile.
  List<PatientSummary> get recent =>
      PatientSearch.sorted(found, PatientSort.recent, ascending: false);

  PatientListState copyWith({
    List<PatientSummary>? patients,
    bool? failed,
    String? query,
    PatientFilter? filter,
    PatientSort? sort,
    bool? ascending,
    int? page,
    List<PatientSummary>? found,
  }) => PatientListState(
    patients: patients ?? this.patients,
    failed: failed ?? this.failed,
    query: query ?? this.query,
    filter: filter ?? this.filter,
    sort: sort ?? this.sort,
    ascending: ascending ?? this.ascending,
    page: page ?? this.page,
    found: found ?? this.found,
  );

  @override
  List<Object?> get props => [
    patients,
    failed,
    query,
    filter,
    sort,
    ascending,
    page,
    found,
  ];
}

/// The patients of the practice are held in memory, so a search answers at each
/// letter without a request.
class PatientListCubit extends Cubit<PatientListState> {
  PatientListCubit(
    this._patients, {
    required this._practiceId,
    required this._now,
  }) : super(const PatientListState()) {
    load();
  }

  final PatientRepository _patients;
  final String _practiceId;
  final DateTime Function() _now;
  StreamSubscription<List<PatientSummary>>? _subscription;

  void load() {
    unawaited(_subscription?.cancel());
    emit(state.copyWith(failed: false));
    _subscription = _patients
        .watchAll(_practiceId)
        .listen(
          (patients) =>
              _show(state.copyWith(patients: patients, failed: false)),
          onError: (_) => emit(state.copyWith(failed: true)),
        );
  }

  void search(String query) => _show(state.copyWith(query: query, page: 0));

  void filterBy(PatientFilter filter) =>
      _show(state.copyWith(filter: filter, page: 0));

  void sortBy(PatientSort sort) => _show(
    state.copyWith(
      sort: sort,
      ascending: sort != state.sort || !state.ascending,
      page: 0,
    ),
  );

  void openPage(int page) =>
      emit(state.copyWith(page: page.clamp(0, state.lastPage)));

  void _show(PatientListState next) {
    final today = _now();
    final shown = next.copyWith(
      found: PatientSearch.sorted(
        (next.patients ?? const []).where(
          (summary) =>
              PatientSearch.accepts(summary, next.filter, today) &&
              PatientSearch.matches(summary.patient, next.query),
        ),
        next.sort,
        ascending: next.ascending,
      ),
    );
    // Patients may have left the list since the page was opened.
    emit(shown.copyWith(page: shown.page.clamp(0, shown.lastPage)));
  }

  @override
  Future<void> close() {
    unawaited(_subscription?.cancel());
    return super.close();
  }
}
