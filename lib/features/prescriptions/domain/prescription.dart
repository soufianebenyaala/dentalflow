import 'package:equatable/equatable.dart';

enum PrescriptionLanguage {
  french('fr'),
  arabic('ar');

  const PrescriptionLanguage(this.code);

  /// Name on the server.
  final String code;
}

class PrescriptionItem extends Equatable {
  const PrescriptionItem({
    required this.id,
    this.medicationId,
    this.name = '',
    this.dose = '',
    this.timesPerDay = 1,
    this.days = 3,
    this.instructions = '',
  });

  final String id;
  final String? medicationId;

  /// Copied from the list, so that a later change never alters it.
  final String name;
  final String dose;

  /// Null when the instructions say it all.
  final int? timesPerDay;
  final int? days;
  final String instructions;

  bool get isEmpty => name.trim().isEmpty;

  PrescriptionItem copyWith({
    String? id,
    String? Function()? medicationId,
    String? name,
    String? dose,
    int? Function()? timesPerDay,
    int? Function()? days,
    String? instructions,
  }) => PrescriptionItem(
    id: id ?? this.id,
    medicationId: medicationId == null ? this.medicationId : medicationId(),
    name: name ?? this.name,
    dose: dose ?? this.dose,
    timesPerDay: timesPerDay == null ? this.timesPerDay : timesPerDay(),
    days: days == null ? this.days : days(),
    instructions: instructions ?? this.instructions,
  );

  @override
  List<Object?> get props => [
    id,
    medicationId,
    name,
    dose,
    timesPerDay,
    days,
    instructions,
  ];
}

class Prescription extends Equatable {
  const Prescription({
    required this.id,
    required this.patientId,
    required this.dentistId,
    required this.prescribedOn,
    this.patientName = '',
    this.consultationId,
    this.language = PrescriptionLanguage.french,
    this.instructions = '',
    this.isFinalized = false,
    this.items = const [],
  });

  final String id;
  final String patientId;
  final String patientName;
  final String dentistId;
  final String? consultationId;

  /// Only its day has a meaning.
  final DateTime prescribedOn;
  final PrescriptionLanguage language;
  final String instructions;

  /// Locked, here and on the server.
  final bool isFinalized;
  final List<PrescriptionItem> items;

  /// Without the lines that were left empty.
  Iterable<PrescriptionItem> get written => items.where((i) => !i.isEmpty);
  bool get canFinalize => !isFinalized && written.isNotEmpty;

  Prescription copyWith({
    PrescriptionLanguage? language,
    String? instructions,
    bool? isFinalized,
    List<PrescriptionItem>? items,
  }) => Prescription(
    id: id,
    patientId: patientId,
    patientName: patientName,
    dentistId: dentistId,
    consultationId: consultationId,
    prescribedOn: prescribedOn,
    language: language ?? this.language,
    instructions: instructions ?? this.instructions,
    isFinalized: isFinalized ?? this.isFinalized,
    items: items ?? this.items,
  );

  /// A new draft with the same content.
  Prescription duplicate({
    required String id,
    required DateTime day,
    required String dentistId,
    required String Function() newId,
  }) => Prescription(
    id: id,
    patientId: patientId,
    patientName: patientName,
    dentistId: dentistId,
    prescribedOn: day,
    language: language,
    instructions: instructions,
    items: [for (final item in items) item.copyWith(id: newId())],
  );

  @override
  List<Object?> get props => [
    id,
    patientId,
    patientName,
    dentistId,
    consultationId,
    prescribedOn,
    language,
    instructions,
    isFinalized,
    items,
  ];
}

/// Who signs, and where.
class Prescriber extends Equatable {
  const Prescriber({
    required this.dentistId,
    required this.name,
    required this.practiceName,
    this.licenseNumber,
    this.address,
    this.region,
    this.phone,
  });

  final String dentistId;
  final String name;
  final String? licenseNumber;
  final String practiceName;
  final String? address;
  final String? region;
  final String? phone;

  @override
  List<Object?> get props => [
    dentistId,
    name,
    licenseNumber,
    practiceName,
    address,
    region,
    phone,
  ];
}
