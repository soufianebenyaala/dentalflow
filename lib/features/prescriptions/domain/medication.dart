import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/domain/patient_search.dart';
import 'package:equatable/equatable.dart';

/// A medication of the practice's own list.
class Medication extends Equatable {
  const Medication({
    required this.id,
    required this.name,
    this.drugClass,
    this.contraindicatedFor = const {},
    this.defaultDose,
  });

  final String id;
  final String name;
  final String? drugClass;

  /// Codes of [KnownAllergy].
  final Set<String> contraindicatedFor;
  final String? defaultDose;

  @override
  List<Object?> get props => [
    id,
    name,
    drugClass,
    contraindicatedFor,
    defaultDose,
  ];
}

/// Compares what is prescribed with the recorded allergies. It only knows the
/// codes entered in the list of medications, the names below and the words of
/// the allergy itself: it helps, and never proves that a prescription is safe.
abstract final class AllergyCheck {
  /// Beginnings of the names of penicillins, generic and sold in Tunisia.
  static const _penicillins = [
    'amox',
    'augmentin',
    'clamoxyl',
    'ampicil',
    'penicil',
    'oracillin',
    'oxacil',
    'cloxacil',
    'piperacil',
  ];

  /// Shorter words would match by chance.
  static const _shortestWord = 5;

  /// The allergy that forbids this medication, or null when none is known.
  static PatientAlert? conflict(
    String name,
    Iterable<PatientAlert> alerts, {
    Medication? medication,
  }) {
    final words = PatientSearch.fold(name)
        .split(RegExp('[^a-z\u0600-\u06ff]+'));
    for (final alert in alerts.where((a) => a.kind == AlertKind.allergy)) {
      final code = alert.code;
      if (code != null &&
          (medication?.contraindicatedFor.contains(code) ?? false)) {
        return alert;
      }
      if (code == KnownAllergy.penicillin.name &&
          words.any((word) => _penicillins.any(word.startsWith))) {
        return alert;
      }
      final label = PatientSearch.fold(alert.label);
      if (words.any(
        (word) => word.length >= _shortestWord && label.contains(word),
      )) {
        return alert;
      }
    }
    return null;
  }
}
