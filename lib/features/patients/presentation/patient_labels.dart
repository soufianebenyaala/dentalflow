import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/domain/patient_search.dart';

extension PatientLabels on AppLocalizations {
  String allergyName(KnownAllergy allergy) => switch (allergy) {
    KnownAllergy.penicillin => allergyPenicillin,
    KnownAllergy.latex => allergyLatex,
    KnownAllergy.anesthetics => allergyAnesthetics,
  };

  Map<KnownAllergy, String> get allergyNames => {
    for (final allergy in KnownAllergy.values) allergy: allergyName(allergy),
  };

  String sexName(Sex sex) => switch (sex) {
    Sex.female => sexFemale,
    Sex.male => sexMale,
  };

  String coverageName(Coverage coverage) => switch (coverage) {
    Coverage.cnam => coverageCnam,
    Coverage.private => coveragePrivate,
    Coverage.none => coverageNone,
  };

  String filterName(PatientFilter filter) => switch (filter) {
    PatientFilter.all => filterAll,
    PatientFilter.balanceDue => filterBalance,
    PatientFilter.medicalAlert => filterAlert,
    PatientFilter.children => filterChildren,
  };

  /// Substances with a code are shown in the language of the reader.
  String alertLabel(PatientAlert alert) {
    final known = KnownAllergy.values.asNameMap()[alert.code];
    final name = known == null ? alert.label : allergyName(known);
    return alert.kind == AlertKind.allergy ? allergyTo(name) : name;
  }

  String get listSeparator => localeName.startsWith('ar') ? '، ' : ', ';

  String fileLabel(Patient patient) => switch (patient.fileNumber) {
    final number? => fileNumber(isolateLtr(number)),
    null => fileNumberPending,
  };
}

/// Keeps a number left to right inside Arabic text.
/// Keeps the inner order of a text of either direction inside a sentence of
/// the other one. The printed documents read these marks too.
String isolate(String text) => '\u2068$text\u2069';

String isolateLtr(String text) => '\u2066$text\u2069';
