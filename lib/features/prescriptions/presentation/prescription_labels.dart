import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/prescriptions/domain/medication.dart';

extension PrescriptionLabels on AppLocalizations {
  /// Offered to a practice whose list is empty. No dose: it is for the dentist
  /// to say.
  List<Medication> get commonMedications => [
    for (final (name, drugClass, codes) in [
      (medParacetamol, classPainkiller, const <String>{}),
      (medIbuprofen, classAntiInflammatory, const <String>{}),
      (medAmoxicillin, classPenicillin, {KnownAllergy.penicillin.name}),
      (medAzithromycin, classMacrolide, const <String>{}),
      (medMetronidazole, classAntibiotic, const <String>{}),
      (medChlorhexidine, classAntiseptic, const <String>{}),
    ])
      Medication(
        id: '',
        name: name,
        drugClass: drugClass,
        contraindicatedFor: codes,
      ),
  ];
}
