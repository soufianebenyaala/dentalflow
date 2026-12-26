import 'dart:async';

import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/appointments/domain/agenda_setup.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/appointments/domain/appointment_repository.dart';
import 'package:dentalflow/features/medical_records/domain/consultation.dart';
import 'package:dentalflow/features/medical_records/domain/consultation_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Where a new consultation starts from. A draft already begun for the same
/// appointment or the same correction is opened instead.
typedef ConsultationSeed = ({
  String? patientId,
  String? appointmentId,
  String? amendsId,
});

enum ConsultationEditorStatus { loading, missing, open, finalized, deleted }

class ConsultationEditorState extends Equatable {
  const ConsultationEditorState({
    this.status = ConsultationEditorStatus.loading,
    this.consultation,
    this.dentists = const [],
    this.saving = false,
    this.saveFailed = false,
    this.tried = false,
    this.revision = 0,
  });

  /// [ConsultationEditorStatus.finalized] and `deleted` are the end of the work
  /// done here. A consultation that was already finalized is only `open`.
  final ConsultationEditorStatus status;

  /// Null only while loading or when missing.
  final Consultation? consultation;
  final List<Dentist> dentists;
  final bool saving;
  final bool saveFailed;

  /// Finalizing was asked without a diagnosis.
  final bool tried;

  /// Grows when a text changes other than by typing, so that fields show it.
  final int revision;

  ConsultationEditorState copyWith({
    ConsultationEditorStatus? status,
    Consultation? consultation,
    List<Dentist>? dentists,
    bool? saving,
    bool? saveFailed,
    bool? tried,
    int? revision,
  }) => ConsultationEditorState(
    status: status ?? this.status,
    consultation: consultation ?? this.consultation,
    dentists: dentists ?? this.dentists,
    saving: saving ?? this.saving,
    saveFailed: saveFailed ?? this.saveFailed,
    tried: tried ?? this.tried,
    revision: revision ?? this.revision,
  );

  @override
  List<Object?> get props => [
    status,
    consultation,
    dentists,
    saving,
    saveFailed,
    tried,
    revision,
  ];
}

/// Writes a consultation. What is typed is saved by itself after a short pause,
/// and when the page closes.
class ConsultationEditorCubit extends Cubit<ConsultationEditorState> {
  ConsultationEditorCubit(
    this._consultations,
    this._appointments, {
    required this._practiceId,
    required this._newId,
    required this._now,
    this._id,
    this._seed = (patientId: null, appointmentId: null, amendsId: null),
    this._memberName,
  }) : super(const ConsultationEditorState()) {
    unawaited(_load());
  }

  static const pause = Duration(seconds: 1);

  final ConsultationRepository _consultations;
  final AppointmentRepository _appointments;
  final String _practiceId;
  final String _newId;
  final DateTime Function() _now;
  final String? _id;
  final ConsultationSeed _seed;
  final String? _memberName;

  /// The last version known to be on the device.
  Consultation? _stored;
  Timer? _timer;
  Future<void> _writing = Future.value();
  StreamSubscription<Consultation?>? _subscription;

  Future<void> _load() async {
    try {
      final setup = await _appointments.watchSetup(_practiceId).first;
      final consultation = await _open(setup);
      if (isClosed) return;
      if (consultation == null) {
        return emit(state.copyWith(status: ConsultationEditorStatus.missing));
      }
      emit(
        state.copyWith(
          status: ConsultationEditorStatus.open,
          consultation: consultation,
          dentists: setup.dentists,
          revision: state.revision + 1,
        ),
      );
      _subscription = _consultations
          .watch(_practiceId, consultation.id)
          .listen(_follow, onError: (_) {});
    } on Object {
      if (isClosed) return;
      emit(
        state.copyWith(
          status: ConsultationEditorStatus.missing,
          saveFailed: true,
        ),
      );
    }
  }

  Future<Consultation?> _open(AgendaSetup setup) async {
    Future<Consultation?> byId(String id) =>
        _consultations.watch(_practiceId, id).first;
    if (_id case final id?) return _stored = await byId(id);

    if (_seed.amendsId case final amendsId?) {
      final original = await byId(amendsId);
      if (original == null) return null;
      final all = await _consultations
          .watchOfPatient(_practiceId, original.patientId)
          .first;
      final begun = all
          .where((c) => c.amendsId == amendsId && !c.isFinalized)
          .firstOrNull;
      _stored = begun;
      return begun ?? original.amendment(_newId);
    }

    Appointment? appointment;
    if (_seed.appointmentId case final id?) {
      final begun = await _consultations.ofAppointment(_practiceId, id);
      if (begun != null) return _stored = begun;
      appointment = await _appointments.watch(_practiceId, id).first;
    }
    final patientId = appointment?.patientId ?? _seed.patientId;
    final now = setup.time.toWall(_now());
    final dentistId =
        appointment?.dentistId ??
        (setup.dentists.where((d) => d.name == _memberName).firstOrNull ??
                setup.dentists.firstOrNull)
            ?.id;
    if (patientId == null || dentistId == null) return null;
    if (appointment != null &&
        appointment.status != AppointmentStatus.done &&
        appointment.nextStatuses(now).contains(AppointmentStatus.inProgress)) {
      await _appointments.changeStatus(
        appointment.id,
        AppointmentStatus.inProgress,
      );
    }
    return Consultation(
      id: _newId,
      patientId: patientId,
      patientName: appointment?.patientName ?? '',
      dentistId: dentistId,
      appointmentId: appointment?.id,
      consultedAt: now,
    );
  }

  /// Takes what was saved here or by somebody else.
  void _follow(Consultation? stored) {
    final current = state.consultation;
    if (stored == null ||
        current == null ||
        state.status != ConsultationEditorStatus.open) {
      return;
    }
    final next = stored.isFinalized
        ? stored
        : current.rebased(base: _stored ?? stored, onto: stored);
    _stored = stored;
    emit(
      state.copyWith(
        consultation: next,
        revision: next.sameContentAs(current) ? null : state.revision + 1,
      ),
    );
  }

  /// It is on the device, so other records can refer to it.
  bool get isStored => _stored != null;

  /// The last day a consultation can have.
  DateTime get today {
    final now = _now();
    return DateTime(now.year, now.month, now.day);
  }

  /// With [replacesText], the fields show the new values.
  void edit(Consultation consultation, {bool replacesText = false}) {
    if (state.consultation?.isFinalized ?? true) return;
    emit(
      state.copyWith(
        consultation: consultation,
        revision: replacesText ? state.revision + 1 : null,
      ),
    );
    _timer?.cancel();
    _timer = Timer(pause, save);
  }

  /// Adds a phrase after the text of a field.
  void addPhrase(ConsultationField field, String phrase) {
    final consultation = state.consultation;
    if (consultation == null) return;
    final text = consultation.text(field).trimRight();
    edit(
      consultation.withText(field, text.isEmpty ? phrase : '$text $phrase'),
      replacesText: true,
    );
  }

  /// Saves now what is not saved yet. One at a time, in order.
  Future<void> save() {
    _timer?.cancel();
    return _writing = _writing.then((_) => _saveOnce());
  }

  bool get _isSaved {
    final consultation = state.consultation;
    if (consultation == null || consultation.isFinalized) return true;
    if (_stored case final stored?) return consultation.sameContentAs(stored);
    // Opening a consultation without writing anything leaves no trace.
    return consultation.texts.isEmpty && consultation.nextVisit == null;
  }

  Future<bool> _saveOnce({bool finalize = false}) async {
    if (_isSaved && !finalize) return true;
    final next = finalize
        ? state.consultation!.copyWith(status: ConsultationStatus.finalized)
        : state.consultation!;
    if (!isClosed) emit(state.copyWith(saving: true));
    final result = await _consultations.save(_practiceId, next, base: _stored);
    if (result is Ok) _stored = next;
    if (!isClosed) {
      emit(state.copyWith(saving: false, saveFailed: result is Err));
    }
    return result is Ok;
  }

  Future<void> finalize() async {
    final consultation = state.consultation;
    if (consultation == null || consultation.isFinalized) return;
    if (!consultation.canFinalize) return emit(state.copyWith(tried: true));
    _timer?.cancel();
    await _writing;
    if (isClosed || !await _saveOnce(finalize: true)) return;
    await _finishAppointment(consultation.appointmentId);
    if (isClosed) return;
    emit(state.copyWith(status: ConsultationEditorStatus.finalized));
  }

  Future<void> _finishAppointment(String? id) async {
    if (id == null) return;
    final appointment = await _appointments.watch(_practiceId, id).first;
    if (appointment?.status != AppointmentStatus.inProgress) return;
    await _appointments.changeStatus(id, AppointmentStatus.done);
  }

  Future<void> deleteDraft() async {
    final consultation = state.consultation;
    if (consultation == null || consultation.isFinalized) return;
    _timer?.cancel();
    await _writing;
    if (_stored != null) {
      final result = await _consultations.deleteDraft(consultation.id);
      if (isClosed) return;
      if (result is Err) return emit(state.copyWith(saveFailed: true));
    }
    if (isClosed) return;
    emit(state.copyWith(status: ConsultationEditorStatus.deleted));
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    unawaited(_subscription?.cancel());
    if (state.status == ConsultationEditorStatus.open && !_isSaved) {
      unawaited(save());
    }
    return super.close();
  }
}
