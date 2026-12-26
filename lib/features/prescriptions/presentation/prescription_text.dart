import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:dentalflow/features/prescriptions/domain/prescription.dart';
import 'package:flutter/widgets.dart';

/// Every text of the document, in its own language. The screen and the PDF both
/// read it, so they always say the same thing.
class PrescriptionText {
  PrescriptionText(
    Prescription prescription,
    Prescriber prescriber,
    Patient patient,
  ) : this._(
        prescription,
        prescriber,
        patient,
        lookupAppLocalizations(Locale(prescription.language.code)),
      );

  PrescriptionText._(
    Prescription prescription,
    Prescriber prescriber,
    Patient patient,
    AppLocalizations l10n,
  ) : isArabic = prescription.language == PrescriptionLanguage.arabic,
      dentist = prescriber.name,
      title = l10n.prescription,
      profession = [
        l10n.dentalSurgeon,
        if (prescriber.licenseNumber case final number? when number.isNotEmpty)
          l10n.licenseShort(number),
      ].join(l10n.listSeparator),
      place = _place(prescription, prescriber, l10n),
      patient = _patient(prescription, patient, l10n),
      lines = [
        for (final item in prescription.written)
          (isolate(item.name.trim()), sentence(item, l10n)),
      ],
      instructions = prescription.instructions.trim(),
      signature = l10n.stampAndSignature,
      footer = [
        prescriber.practiceName,
        ?prescriber.address,
        ?prescriber.region,
        ?prescriber.phone,
      ].where((part) => part.isNotEmpty).map(isolate).join(l10n.listSeparator);

  final bool isArabic;
  final String dentist;
  final String profession;
  final String title;
  final String place;
  final String patient;

  /// Name, then how to take it.
  final List<(String, String)> lines;
  final String instructions;
  final String signature;
  final String footer;

  static String _place(
    Prescription prescription,
    Prescriber prescriber,
    AppLocalizations l10n,
  ) {
    final day = Dates.long(prescription.prescribedOn, l10n.localeName);
    final region = prescriber.region;
    return region == null || region.isEmpty
        ? day
        : l10n.placeAndDay(isolate(region), isolate(day));
  }

  static String _patient(
    Prescription prescription,
    Patient patient,
    AppLocalizations l10n,
  ) {
    final name = [
      isolate(patient.fullName),
      if (patient.ageOn(prescription.prescribedOn) case final age?)
        l10n.ageYears(age),
    ].join(l10n.listSeparator);
    return patient.sex == Sex.female
        ? l10n.patientFemale(name)
        : l10n.patientMale(name);
  }

  /// "1 comprimé 3 fois par jour pendant 3 jours, si douleur." Each part is
  /// isolated: a number must never move next to the words of another part when
  /// a dose in French is in an Arabic prescription.
  static String sentence(PrescriptionItem item, AppLocalizations l10n) {
    final how =
        [
              item.dose.trim(),
              if (item.timesPerDay case final times?) l10n.timesPerDay(times),
              if (item.days case final days?) l10n.forDays(days),
            ]
            .where((part) => part.isNotEmpty)
            .map(isolate)
            .join(
              // "3 fois" right after "1 comprimé" would read as "31" in Arabic.
              l10n.localeName.startsWith('ar') ? l10n.listSeparator : ' ',
            );
    final all = [
      how,
      if (item.instructions.trim() case final text when text.isNotEmpty)
        isolate(text),
    ].where((part) => part.isNotEmpty).join(l10n.listSeparator);
    return all.isEmpty || item.instructions.trim().endsWith('.')
        ? all
        : '$all.';
  }
}
