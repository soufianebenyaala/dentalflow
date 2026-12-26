import 'dart:async';

import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/odontogram/domain/dental_chart.dart';
import 'package:dentalflow/features/odontogram/domain/odontogram_repository.dart';
import 'package:dentalflow/features/odontogram/domain/tooth.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/patients/domain/patient_summary.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class OdontogramState extends Equatable {
  const OdontogramState({
    this.chart,
    this.record,
    this.failed = false,
    this.dentition = Dentition.permanent,
    this.selected,
    this.surfaces = const {},
    this.condition = ToothCondition.caries,
    this.missesSurface = false,
    this.writeFailed = false,
  });

  /// Null while the first reading is running.
  final DentalChart? chart;
  final PatientRecord? record;
  final bool failed;
  final Dentition dentition;
  final Tooth? selected;

  /// Chosen for the next finding.
  final Set<ToothSurface> surfaces;
  final ToothCondition condition;

  /// Adding was asked without a surface.
  final bool missesSurface;
  final bool writeFailed;

  OdontogramState copyWith({
    DentalChart? chart,
    PatientRecord? record,
    bool? failed,
    Dentition? dentition,
    Tooth? Function()? selected,
    Set<ToothSurface>? surfaces,
    ToothCondition? condition,
    bool missesSurface = false,
    bool? writeFailed,
  }) => OdontogramState(
    chart: chart ?? this.chart,
    record: record ?? this.record,
    failed: failed ?? this.failed,
    dentition: dentition ?? this.dentition,
    selected: selected == null ? this.selected : selected(),
    surfaces: surfaces ?? this.surfaces,
    condition: condition ?? this.condition,
    missesSurface: missesSurface,
    writeFailed: writeFailed ?? this.writeFailed,
  );

  @override
  List<Object?> get props => [
    chart,
    record,
    failed,
    dentition,
    selected,
    surfaces,
    condition,
    missesSurface,
    writeFailed,
  ];
}

class OdontogramCubit extends Cubit<OdontogramState> {
  OdontogramCubit(
    this._odontogram,
    PatientRepository patients, {
    required this._practiceId,
    required this._patientId,
    required this._newId,
    required this._now,
  }) : super(const OdontogramState()) {
    _chart = _odontogram
        .watch(_practiceId, _patientId)
        .listen(
          (chart) => emit(state.copyWith(chart: chart)),
          onError: (_) => emit(state.copyWith(failed: true)),
        );
    _record = patients.watch(_practiceId, _patientId).listen((record) {
      if (record == null) return;
      final age = record.patient.ageOn(_now());
      emit(
        state.copyWith(
          record: record,
          // Only when the page opens: later the person has chosen.
          dentition:
              state.record == null && age != null && age < _firstPermanentAge
              ? Dentition.primary
              : null,
        ),
      );
    }, onError: (_) => emit(state.copyWith(failed: true)));
  }

  /// The first permanent molars come at about six.
  static const _firstPermanentAge = 6;
  static const _pause = Duration(seconds: 1);

  final OdontogramRepository _odontogram;
  final String _practiceId;
  final String _patientId;
  final String Function() _newId;
  final DateTime Function() _now;
  late final StreamSubscription<DentalChart> _chart;
  late final StreamSubscription<PatientRecord?> _record;
  Timer? _timer;
  (Tooth, String)? _unsavedNote;

  DateTime get _today {
    final now = _now().toLocal();
    return DateTime.utc(now.year, now.month, now.day);
  }

  void show(Dentition dentition) {
    if (dentition == state.dentition) return;
    unawaited(saveNote());
    emit(
      state.copyWith(
        dentition: dentition,
        selected: () => null,
        surfaces: const {},
      ),
    );
  }

  /// Touching a surface of the drawing chooses it too.
  void select(Tooth? tooth, {ToothSurface? surface}) {
    if (tooth != state.selected) unawaited(saveNote());
    final same = tooth == state.selected;
    emit(
      state.copyWith(
        selected: () => tooth,
        surfaces: {if (same) ...state.surfaces, ?surface},
      ),
    );
  }

  void toggleSurface(ToothSurface surface) => emit(
    state.copyWith(
      surfaces: state.surfaces.contains(surface)
          ? state.surfaces.difference({surface})
          : {...state.surfaces, surface},
    ),
  );

  void choose(ToothCondition condition) =>
      emit(state.copyWith(condition: condition));

  /// False when it could not be added; the state says why.
  Future<bool> add() async {
    final OdontogramState(:selected, :condition, :surfaces) = state;
    if (selected == null) return false;
    if (condition.hasSurfaces && surfaces.isEmpty) {
      emit(state.copyWith(missesSurface: true));
      return false;
    }
    final added = await _write(
      () => _odontogram.add(
        _practiceId,
        _patientId,
        ToothFinding(
          id: _newId(),
          tooth: selected,
          condition: condition,
          surfaces: condition.hasSurfaces ? surfaces : const {},
          notedAt: _today,
        ),
      ),
    );
    if (added && !isClosed) emit(state.copyWith(surfaces: const {}));
    return added;
  }

  Future<bool> resolve(ToothFinding finding) =>
      _write(() => _odontogram.resolve(finding.id, _today));

  Future<bool> remove(ToothFinding finding) =>
      _write(() => _odontogram.remove(finding.id));

  void editNote(Tooth tooth, String note) {
    _unsavedNote = (tooth, note);
    _timer?.cancel();
    _timer = Timer(_pause, saveNote);
  }

  Future<void> saveNote() async {
    _timer?.cancel();
    final unsaved = _unsavedNote;
    if (unsaved == null) return;
    _unsavedNote = null;
    final (tooth, note) = unsaved;
    final saved = await _write(
      () => _odontogram.saveNote(_practiceId, _patientId, tooth, note),
    );
    // Tried again with the next letter or when the page closes.
    if (!saved) _unsavedNote ??= unsaved;
  }

  Future<bool> _write(Future<Result<void>> Function() action) async {
    final result = await action();
    if (!isClosed) emit(state.copyWith(writeFailed: result is Err));
    return result is Ok;
  }

  @override
  Future<void> close() {
    unawaited(saveNote());
    unawaited(_chart.cancel());
    unawaited(_record.cancel());
    return super.close();
  }
}
