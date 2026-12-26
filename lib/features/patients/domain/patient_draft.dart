import 'package:dentalflow/core/utils/validators.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/domain/patient_search.dart';
import 'package:equatable/equatable.dart';

/// What the patient form holds, for a new patient or an existing one.
class PatientDraft extends Equatable {
  const PatientDraft({
    required this.id,
    this.fullName = '',
    this.birthDate = '',
    this.sex,
    this.phone = '',
    this.email = '',
    this.address = '',
    this.coverage,
    this.knownAllergies = const {},
    this.noKnownAllergies = false,
    this.otherAllergies = '',
    this.medication = '',
    this.conditions = '',
  });

  factory PatientDraft.of(Patient patient) {
    String lines(Iterable<PatientAlert> alerts) =>
        alerts.map((alert) => alert.label).join('\n');
    final allergies = patient.alertsOf(AlertKind.allergy);
    final codes = KnownAllergy.values.asNameMap();
    return PatientDraft(
      id: patient.id,
      fullName: patient.fullName,
      birthDate: switch (patient.birthDate) {
        final date? => formatDate(date),
        null => '',
      },
      sex: patient.sex,
      phone: patient.phone ?? '',
      email: patient.email ?? '',
      address: patient.address ?? '',
      coverage: patient.coverage,
      knownAllergies: {for (final allergy in allergies) ?codes[allergy.code]},
      noKnownAllergies: patient.noKnownAllergies,
      otherAllergies: lines(allergies.where((a) => codes[a.code] == null)),
      medication: lines(patient.alertsOf(AlertKind.medication)),
      conditions: lines(patient.alertsOf(AlertKind.condition)),
    );
  }

  final String id;
  final String fullName;

  /// As typed, JJ/MM/AAAA.
  final String birthDate;
  final Sex? sex;
  final String phone;
  final String email;
  final String address;
  final Coverage? coverage;
  final Set<KnownAllergy> knownAllergies;
  final bool noKnownAllergies;

  /// One per line, like [medication] and [conditions].
  final String otherAllergies;
  final String medication;
  final String conditions;

  static String formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/'
      '${date.year.toString().padLeft(4, '0')}';

  /// Null unless the text is a real day, at midnight UTC.
  static DateTime? parseDate(String text) {
    final match = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$')
        .firstMatch(text.trim());
    if (match == null) return null;
    final [day, month, year] = [
      for (var i = 1; i <= 3; i++) int.parse(match.group(i)!),
    ];
    final date = DateTime.utc(year, month, day);
    return date.month == month && date.day == day ? date : null;
  }

  bool get hasName => Validators.notBlank(fullName);

  bool hasBirthDate(DateTime today) {
    final date = parseDate(birthDate);
    return date != null &&
        date.year > 1880 &&
        !date.isAfter(DateTime.utc(today.year, today.month, today.day));
  }

  bool get hasPhone => PatientSearch.digits(phone).length >= 8;

  bool get hasEmail => email.trim().isEmpty || Validators.email(email);

  bool isIdentityValid(DateTime today) =>
      hasName && hasBirthDate(today) && hasPhone && hasEmail;

  static List<String> linesOf(String text) => [
    for (final line in text.split('\n'))
      if (line.trim().isNotEmpty) line.trim(),
  ];

  bool get hasAllergies =>
      knownAllergies.isNotEmpty || linesOf(otherAllergies).isNotEmpty;

  /// The question about allergies has an answer.
  bool get allergiesAnswered => noKnownAllergies || hasAllergies;

  /// "None known" and an allergy exclude each other: the last choice wins.
  PatientDraft toggleAllergy(KnownAllergy allergy) => copyWith(
    knownAllergies: knownAllergies.contains(allergy)
        ? knownAllergies.difference({allergy})
        : {...knownAllergies, allergy},
    noKnownAllergies: false,
  );

  PatientDraft toggleNoKnownAllergies() => copyWith(
    noKnownAllergies: !noKnownAllergies,
    knownAllergies: noKnownAllergies ? null : const {},
    otherAllergies: noKnownAllergies ? null : '',
  );

  /// Patients who may be the same person: same name and birth date, or same
  /// phone. Families share phones, so this is a question and never a refusal.
  Patient? duplicateIn(Iterable<Patient> patients) {
    final name = PatientSearch.fold(fullName);
    final birth = parseDate(birthDate);
    final number = PatientSearch.localPhone(phone);
    for (final patient in patients) {
      if (patient.id == id) continue;
      final samePerson =
          PatientSearch.fold(patient.fullName) == name &&
          patient.birthDate == birth;
      final samePhone =
          number.isNotEmpty &&
          PatientSearch.localPhone(patient.phone ?? '') == number;
      if (samePerson || samePhone) return patient;
    }
    return null;
  }

  PatientDraft copyWith({
    String? fullName,
    String? birthDate,
    Sex? sex,
    String? phone,
    String? email,
    String? address,
    Coverage? coverage,
    Set<KnownAllergy>? knownAllergies,
    bool? noKnownAllergies,
    String? otherAllergies,
    String? medication,
    String? conditions,
  }) => PatientDraft(
    id: id,
    fullName: fullName ?? this.fullName,
    birthDate: birthDate ?? this.birthDate,
    sex: sex ?? this.sex,
    phone: phone ?? this.phone,
    email: email ?? this.email,
    address: address ?? this.address,
    coverage: coverage ?? this.coverage,
    knownAllergies: knownAllergies ?? this.knownAllergies,
    noKnownAllergies: noKnownAllergies ?? this.noKnownAllergies,
    otherAllergies: otherAllergies ?? this.otherAllergies,
    medication: medication ?? this.medication,
    conditions: conditions ?? this.conditions,
  );

  @override
  List<Object?> get props => [
    id,
    fullName,
    birthDate,
    sex,
    phone,
    email,
    address,
    coverage,
    knownAllergies,
    noKnownAllergies,
    otherAllergies,
    medication,
    conditions,
  ];
}
