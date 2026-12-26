import 'dart:async';

import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/patients/domain/patient_summary.dart';
import 'package:dentalflow/features/prescriptions/domain/medication.dart';
import 'package:dentalflow/features/prescriptions/domain/prescription.dart';
import 'package:dentalflow/features/prescriptions/domain/prescription_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum PrescriptionEditorStatus { loading, open, missing, deleted }

/// What a new prescription starts from.
typedef PrescriptionSeed = ({
  String? patientId,
  String? consultationId,
  String? copyOf,
});

class PrescriptionEditorState extends Equatable {
  const PrescriptionEditorState({
    this.status = PrescriptionEditorStatus.loading,
    this.prescription,
    this.patient,
    this.prescriber,
    this.medications = const [],
    this.saveFailed = false,
    this.tried = false,
    this.revision = 0,
  });

  final PrescriptionEditorStatus status;
  final Prescription? prescription;
  final Patient? patient;
  final Prescriber? prescriber;
  final List<Medication> medications;
  final bool saveFailed;

  /// Finalizing was asked without any medication.
  final bool tried;

  /// Grows when the fields must show a text that was not typed in them.
  final int revision;

  /// The recorded allergy that forbids this line.
  PatientAlert? conflictOf(PrescriptionItem item) => AllergyCheck.conflict(
    item.name,
    patient?.alerts ?? const [],
    medication: medications.where((m) => m.id == item.medicationId).firstOrNull,
  );

  PatientAlert? conflictWith(Medication medication) => AllergyCheck.conflict(
    medication.name,
    patient?.alerts ?? const [],
    medication: medication,
  );

  PrescriptionEditorState copyWith({
    PrescriptionEditorStatus? status,
    Prescription? prescription,
    Patient? patient,
    Prescriber? prescriber,
    List<Medication>? medications,
    bool? saveFailed,
    bool? tried,
    int? revision,
  }) => PrescriptionEditorState(
    status: status ?? this.status,
    prescription: prescription ?? this.prescription,
    patient: patient ?? this.patient,
    prescriber: prescriber ?? this.prescriber,
    medications: medications ?? this.medications,
    saveFailed: saveFailed ?? this.saveFailed,
    tried: tried ?? this.tried,
    revision: revision ?? this.revision,
  );

  @override
  List<Object?> get props => [
    status,
    prescription,
    patient,
    prescriber,
    medications,
    saveFailed,
    tried,
    revision,
  ];
}

/// Writes one prescription. It saves itself a moment after the last change and
/// when it closes.
class PrescriptionEditorCubit extends Cubit<PrescriptionEditorState> {
  PrescriptionEditorCubit(
    this._prescriptions,
    this._list,
    this._patients, {
    required this._practiceId,
    required this._newId,
    required this._now,
    String? id,
    PrescriptionSeed? seed,
  }) : super(const PrescriptionEditorState()) {
    unawaited(_load(id, seed));
  }

  static const pause = Duration(seconds: 1);

  final PrescriptionRepository _prescriptions;
  final MedicationRepository _list;
  final PatientRepository _patients;
  final String _practiceId;
  final String Function() _newId;
  final DateTime Function() _now;

  Prescription? _stored;
  Timer? _timer;
  Future<void> _writing = Future.value();
  final _subscriptions = <StreamSubscription<Object?>>[];

  DateTime get _today {
    final now = _now().toLocal();
    return DateTime.utc(now.year, now.month, now.day);
  }

  Future<void> _load(String? id, PrescriptionSeed? seed) async {
    try {
      final prescription = await _open(id, seed);
      final prescriber = prescription == null
          ? null
          : await _prescriptions.prescriber(
              _practiceId,
              dentistId: prescription.dentistId,
            );
      if (isClosed) return;
      if (prescription == null || prescriber == null) return _miss();
      emit(
        state.copyWith(
          status: PrescriptionEditorStatus.open,
          prescription: prescription.items.isEmpty && !prescription.isFinalized
              ? prescription.copyWith(items: [PrescriptionItem(id: _newId())])
              : prescription,
          prescriber: prescriber,
          revision: state.revision + 1,
        ),
      );
      _subscriptions.addAll([
        _patients
            .watch(_practiceId, prescription.patientId)
            .listen(_showPatient, onError: (_) {}),
        _list
            .watchMedications(_practiceId)
            .listen(
              (all) => emit(state.copyWith(medications: all)),
              onError: (_) {},
            ),
        _prescriptions
            .watch(_practiceId, prescription.id)
            .listen(_follow, onError: (_) {}),
      ]);
    } on Object {
      if (!isClosed) _miss();
    }
  }

  void _miss() =>
      emit(state.copyWith(status: PrescriptionEditorStatus.missing));

  void _showPatient(PatientRecord? record) {
    if (record != null) emit(state.copyWith(patient: record.patient));
  }

  Future<Prescription?> _open(String? id, PrescriptionSeed? seed) async {
    Future<Prescription?> byId(String id) =>
        _prescriptions.watch(_practiceId, id).first;
    if (id != null) return _stored = await byId(id);
    if (seed?.consultationId case final consultationId?) {
      final begun = await _prescriptions.ofConsultation(
        _practiceId,
        consultationId,
      );
      if (begun != null) return _stored = begun;
    }
    final prescriber = await _prescriptions.prescriber(_practiceId);
    if (prescriber == null) return null;
    if (seed?.copyOf case final copyOf?) {
      final original = await byId(copyOf);
      return original?.duplicate(
        id: _newId(),
        day: _today,
        dentistId: prescriber.dentistId,
        newId: _newId,
      );
    }
    final patientId = seed?.patientId;
    if (patientId == null) return null;
    return Prescription(
      id: _newId(),
      patientId: patientId,
      dentistId: prescriber.dentistId,
      consultationId: seed?.consultationId,
      prescribedOn: _today,
    );
  }

  /// Another device may have locked it.
  void _follow(Prescription? stored) {
    if (stored == null || !stored.isFinalized) return;
    if (state.prescription?.isFinalized ?? true) return;
    _timer?.cancel();
    _stored = stored;
    emit(state.copyWith(prescription: stored, revision: state.revision + 1));
  }

  void _change(Prescription next, {bool replacesText = false}) {
    if (state.prescription?.isFinalized ?? true) return;
    emit(
      state.copyWith(
        prescription: next,
        tried: false,
        revision: replacesText ? state.revision + 1 : null,
      ),
    );
    _timer?.cancel();
    _timer = Timer(pause, save);
  }

  void editItem(PrescriptionItem item) {
    final prescription = state.prescription!;
    // A name typed by hand no longer points at the list.
    final before = prescription.items.firstWhere((i) => i.id == item.id);
    final next = item.name != before.name && item.medicationId != null
        ? item.copyWith(medicationId: () => null)
        : item;
    _change(
      prescription.copyWith(
        items: [
          for (final other in prescription.items)
            if (other.id == item.id) next else other,
        ],
      ),
    );
  }

  /// Takes a medication of the list for the line [itemId].
  void choose(String itemId, Medication medication) {
    final prescription = state.prescription!;
    _change(
      prescription.copyWith(
        items: [
          for (final item in prescription.items)
            if (item.id == itemId)
              item.copyWith(
                medicationId: () => medication.id,
                name: medication.name,
                dose: item.dose.isEmpty ? medication.defaultDose : null,
              )
            else
              item,
        ],
      ),
      replacesText: true,
    );
  }

  void addItem() {
    final prescription = state.prescription!;
    _change(
      prescription.copyWith(
        items: [
          ...prescription.items,
          PrescriptionItem(id: _newId()),
        ],
      ),
    );
  }

  void removeItem(PrescriptionItem item) {
    final prescription = state.prescription!;
    _change(
      prescription.copyWith(
        items: [
          for (final other in prescription.items)
            if (other.id != item.id) other,
        ],
      ),
    );
  }

  void editInstructions(String instructions) =>
      _change(state.prescription!.copyWith(instructions: instructions));

  void changeLanguage(PrescriptionLanguage language) =>
      _change(state.prescription!.copyWith(language: language));

  /// Adds to the list of the practice. The new entry, or null when it failed.
  Future<Medication?> addToList(Medication medication) async {
    final entry = Medication(
      id: _newId(),
      name: medication.name,
      drugClass: medication.drugClass,
      contraindicatedFor: medication.contraindicatedFor,
      defaultDose: medication.defaultDose,
    );
    final result = await _list.addMedication(_practiceId, entry);
    if (!isClosed) emit(state.copyWith(saveFailed: result is Err));
    return result is Ok ? entry : null;
  }

  Future<void> save() {
    _timer?.cancel();
    return _writing = _writing.then((_) => _saveOnce());
  }

  bool get _isSaved {
    final prescription = state.prescription;
    if (prescription == null || prescription.isFinalized) return true;
    // Opening one without writing anything leaves no trace.
    return _stored == null
        ? prescription.written.isEmpty
        : prescription == _stored;
  }

  Future<bool> _saveOnce({bool finalize = false}) async {
    if (_isSaved && !finalize) return true;
    final next = state.prescription!.copyWith(isFinalized: finalize);
    final result = await _prescriptions.save(_practiceId, next);
    if (result is Ok) _stored = next;
    if (!isClosed) {
      emit(
        state.copyWith(
          saveFailed: result is Err,
          prescription: finalize && result is Ok
              ? next.copyWith(items: next.written.toList())
              : null,
        ),
      );
    }
    return result is Ok;
  }

  /// False when it could not be locked; the state says why.
  Future<bool> finalize() async {
    final prescription = state.prescription;
    if (prescription == null || prescription.isFinalized) return false;
    if (!prescription.canFinalize) {
      emit(state.copyWith(tried: true));
      return false;
    }
    _timer?.cancel();
    await _writing;
    return !isClosed && await _saveOnce(finalize: true);
  }

  Future<void> deleteDraft() async {
    final prescription = state.prescription;
    if (prescription == null || prescription.isFinalized) return;
    _timer?.cancel();
    await _writing;
    if (_stored != null) {
      final result = await _prescriptions.deleteDraft(prescription.id);
      if (isClosed) return;
      if (result is Err) return emit(state.copyWith(saveFailed: true));
    }
    if (isClosed) return;
    emit(state.copyWith(status: PrescriptionEditorStatus.deleted));
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    if (state.status == PrescriptionEditorStatus.open && !_isSaved) {
      unawaited(save());
    }
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    return super.close();
  }
}
