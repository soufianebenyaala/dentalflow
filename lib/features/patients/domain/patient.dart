import 'package:equatable/equatable.dart';

enum Sex { female, male }

enum Coverage { cnam, private, none }

enum AlertKind { allergy, condition, medication }

/// What must be known before treating someone.
class PatientAlert extends Equatable {
  const PatientAlert({
    required this.id,
    required this.kind,
    required this.label,
    this.code,
    this.details,
  });

  final String id;
  final AlertKind kind;
  final String label;

  /// Set for the substances of [KnownAllergy], which medications refer to.
  final String? code;
  final String? details;

  @override
  List<Object?> get props => [id, kind, label, code, details];
}

/// Allergies offered as choices. [name] is the code used by medications.
enum KnownAllergy { penicillin, latex, anesthetics }

class Patient extends Equatable {
  const Patient({
    required this.id,
    required this.fullName,
    this.fileNumber,
    this.birthDate,
    this.sex,
    this.phone,
    this.email,
    this.address,
    this.coverage,
    this.noKnownAllergies = false,
    this.alerts = const [],
    this.createdAt,
  });

  /// Below the age of majority.
  static const adultAge = 18;

  final String id;
  final String fullName;

  /// Given by the server at the first synchronization.
  final String? fileNumber;

  /// Only its day has a meaning.
  final DateTime? birthDate;
  final Sex? sex;
  final String? phone;
  final String? email;
  final String? address;
  final Coverage? coverage;
  final bool noKnownAllergies;

  /// Allergies first, then conditions and medication.
  final List<PatientAlert> alerts;
  final DateTime? createdAt;

  Iterable<PatientAlert> alertsOf(AlertKind kind) =>
      alerts.where((alert) => alert.kind == kind);

  int? ageOn(DateTime today) {
    final birth = birthDate;
    if (birth == null) return null;
    final hadBirthday =
        today.month > birth.month ||
        (today.month == birth.month && today.day >= birth.day);
    return today.year - birth.year - (hadBirthday ? 0 : 1);
  }

  bool isChildOn(DateTime today) => (ageOn(today) ?? adultAge) < adultAge;

  @override
  List<Object?> get props => [
    id,
    fullName,
    fileNumber,
    birthDate,
    sex,
    phone,
    email,
    address,
    coverage,
    noKnownAllergies,
    alerts,
    createdAt,
  ];
}
