import 'package:equatable/equatable.dart';

enum ConsultationStatus { draft, finalized }

/// The texts of a consultation, in the order of the form.
enum ConsultationField { symptoms, examination, diagnosis, procedures, notes }

enum NextVisit {
  none('none'),
  twoWeeks('2w'),
  threeMonths('3m'),
  sixMonths('6m');

  const NextVisit(this.code);

  /// Name on the server.
  final String code;

  static NextVisit? of(String? code) =>
      values.where((visit) => visit.code == code).firstOrNull;
}

/// What was observed and done during a visit. Times are on the clock of the
/// practice.
class Consultation extends Equatable {
  const Consultation({
    required this.id,
    required this.patientId,
    required this.dentistId,
    required this.consultedAt,
    this.patientName = '',
    this.dentistName = '',
    this.appointmentId,
    this.texts = const {},
    this.nextVisit,
    this.status = ConsultationStatus.draft,
    this.amendsId,
    this.savedAt,
  });

  final String id;
  final String patientId;
  final String patientName;
  final String dentistId;
  final String dentistName;
  final String? appointmentId;
  final DateTime consultedAt;

  /// Only the fields with something written.
  final Map<ConsultationField, String> texts;
  final NextVisit? nextVisit;
  final ConsultationStatus status;

  /// The finalized consultation that this one corrects.
  final String? amendsId;

  /// Null until it is on the device.
  final DateTime? savedAt;

  String text(ConsultationField field) => texts[field] ?? '';

  bool get isFinalized => status == ConsultationStatus.finalized;

  /// Nothing can be locked without a diagnosis.
  bool get canFinalize =>
      !isFinalized && text(ConsultationField.diagnosis).trim().isNotEmpty;

  /// The first words that say what it was about.
  String? get title {
    for (final field in const [
      ConsultationField.diagnosis,
      ConsultationField.procedures,
      ConsultationField.symptoms,
      ConsultationField.examination,
      ConsultationField.notes,
    ]) {
      final line = text(field).trim().split('\n').first;
      // It is used inside other texts.
      if (line.isNotEmpty) return line.replaceFirst(RegExp(r'\.$'), '');
    }
    return null;
  }

  Consultation withText(ConsultationField field, String text) => copyWith(
    texts: text.isEmpty ? ({...texts}..remove(field)) : {...texts, field: text},
  );

  /// A new draft that corrects this one, which stays as it is.
  Consultation amendment(String newId) => Consultation(
    id: newId,
    patientId: patientId,
    patientName: patientName,
    dentistId: dentistId,
    dentistName: dentistName,
    appointmentId: appointmentId,
    consultedAt: consultedAt,
    texts: texts,
    nextVisit: nextVisit,
    amendsId: id,
  );

  /// This one, with what somebody else changed since [base]. What was changed
  /// here since then is kept.
  Consultation rebased({
    required Consultation base,
    required Consultation onto,
  }) {
    T pick<T>(T mine, T before, T theirs) => mine == before ? theirs : mine;
    final merged = <ConsultationField, String>{};
    for (final field in ConsultationField.values) {
      final text = pick(texts[field], base.texts[field], onto.texts[field]);
      if (text != null) merged[field] = text;
    }
    return Consultation(
      id: id,
      patientId: onto.patientId,
      patientName: onto.patientName,
      dentistId: pick(dentistId, base.dentistId, onto.dentistId),
      dentistName: pick(dentistName, base.dentistName, onto.dentistName),
      appointmentId: onto.appointmentId,
      consultedAt: pick(consultedAt, base.consultedAt, onto.consultedAt),
      texts: merged,
      nextVisit: pick(nextVisit, base.nextVisit, onto.nextVisit),
      status: onto.status,
      amendsId: onto.amendsId,
      savedAt: onto.savedAt,
    );
  }

  /// The same content, whatever the names and the time of saving.
  bool sameContentAs(Consultation other) =>
      dentistId == other.dentistId &&
      consultedAt == other.consultedAt &&
      nextVisit == other.nextVisit &&
      ConsultationField.values.every((f) => text(f) == other.text(f));

  Consultation copyWith({
    String? dentistId,
    DateTime? consultedAt,
    Map<ConsultationField, String>? texts,
    NextVisit? nextVisit,
    ConsultationStatus? status,
    DateTime? savedAt,
  }) => Consultation(
    id: id,
    patientId: patientId,
    patientName: patientName,
    dentistId: dentistId ?? this.dentistId,
    dentistName: dentistName,
    appointmentId: appointmentId,
    consultedAt: consultedAt ?? this.consultedAt,
    texts: texts ?? this.texts,
    nextVisit: nextVisit ?? this.nextVisit,
    status: status ?? this.status,
    amendsId: amendsId,
    savedAt: savedAt ?? this.savedAt,
  );

  @override
  List<Object?> get props => [
    id,
    patientId,
    patientName,
    dentistId,
    dentistName,
    appointmentId,
    consultedAt,
    texts,
    nextVisit,
    status,
    amendsId,
    savedAt,
  ];
}

enum ChangeKind { opened, edited, finalized, deleted }

/// Who changed what, and when. The texts themselves are not in the log.
class ConsultationChange extends Equatable {
  const ConsultationChange({
    required this.kind,
    required this.at,
    this.author,
    this.fields = const {},
  });

  /// Saving while typing makes many entries. Those of one person within this
  /// time are one change for the reader.
  static const _together = Duration(minutes: 10);

  final ChangeKind kind;

  /// On the clock of the practice.
  final DateTime at;
  final String? author;
  final Set<ConsultationField> fields;

  /// [changes] and the result start with the most recent.
  static List<ConsultationChange> grouped(List<ConsultationChange> changes) {
    final result = <ConsultationChange>[];
    for (final change in changes) {
      final last = result.lastOrNull;
      if (last != null &&
          last.kind == ChangeKind.edited &&
          change.kind == ChangeKind.edited &&
          last.author == change.author &&
          last.at.difference(change.at) <= _together) {
        result.last = ConsultationChange(
          kind: ChangeKind.edited,
          at: last.at,
          author: last.author,
          fields: {...change.fields, ...last.fields},
        );
      } else {
        result.add(change);
      }
    }
    return result;
  }

  @override
  List<Object?> get props => [kind, at, author, fields];
}
