import 'dart:io';

import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/prescriptions/domain/medication.dart';
import 'package:dentalflow/features/prescriptions/domain/prescription.dart';
import 'package:dentalflow/features/prescriptions/presentation/prescription_pdf.dart';
import 'package:dentalflow/features/prescriptions/presentation/prescription_text.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../../support/fake_patients.dart';
import '../../support/fake_prescriptions.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // The application does it with its own localizations.
  setUpAll(initializeDateFormatting);

  /// Without the marks that keep the parts apart.
  String plain(String text) => text.replaceAll(RegExp('[\u2068\u2069]'), '');

  group('allergy check', () {
    const allergic = [penicillin];

    test('by the code of the medication', () {
      expect(
        AllergyCheck.conflict(
          'Un nom inconnu',
          allergic,
          medication: const Medication(
            id: 'm',
            name: 'Un nom inconnu',
            contraindicatedFor: {'penicillin'},
          ),
        ),
        penicillin,
      );
    });

    test('by a name written by hand, with any case or accent', () {
      for (final name in ['AMOXICILLINE 1 g', 'Augmentin', 'Pénicilline V']) {
        expect(AllergyCheck.conflict(name, allergic), penicillin, reason: name);
      }
      expect(AllergyCheck.conflict('Azithromycine 500 mg', allergic), isNull);
      expect(AllergyCheck.conflict('Amoxicilline', const []), isNull);
    });

    test('by the words of another allergy, never of a condition', () {
      const ibuprofen = PatientAlert(
        id: 'a',
        kind: AlertKind.allergy,
        label: 'Ibuprofène',
      );
      const treated = PatientAlert(
        id: 'b',
        kind: AlertKind.medication,
        label: 'Ibuprofène',
      );
      expect(
        AllergyCheck.conflict('ibuprofene 400 mg', const [ibuprofen]),
        ibuprofen,
      );
      expect(AllergyCheck.conflict('ibuprofene', const [treated]), isNull);
      expect(AllergyCheck.conflict('400 mg', const [ibuprofen]), isNull);
    });
  });

  test('text of the design in French', () {
    final text = PrescriptionText(
      designPrescription,
      designPrescriber,
      amira.patient,
    );
    expect(plain(text.place), 'Tunis, le 11 janvier 2027');
    expect(plain(text.patient), 'Patiente : Amira Ben Salah, 34 ans');
    expect(plain(text.lines.first.$1), 'Azithromycine 500 mg');
    expect(
      plain(text.lines.first.$2),
      '1 comprimé 1 fois par jour pendant 3 jours, après le repas.',
    );
  });

  test('text in Arabic, whatever the language of the application', () {
    final text = PrescriptionText(
      designPrescription.copyWith(language: PrescriptionLanguage.arabic),
      designPrescriber,
      amira.patient,
    );
    expect(text.title, 'وصفة طبية');
    expect(
      text.lines[1].$2,
      '\u20681 comprimé\u2069، \u20683 مرات يوميًا\u2069، '
      '\u2068لمدة 3 أيام\u2069، \u2068si douleur\u2069.',
    );
  });

  test('a line without frequency or duration', () {
    final l10n = lookupAppLocalizations(const Locale('fr'));
    expect(
      plain(
        PrescriptionText.sentence(
          const PrescriptionItem(
            id: 'i',
            timesPerDay: null,
            days: null,
            instructions: 'Matin et soir.',
          ),
          l10n,
        ),
      ),
      'Matin et soir.',
    );
  });

  test('PDF in both languages and sizes', () async {
    for (final language in PrescriptionLanguage.values) {
      for (final paper in PaperSize.values) {
        final bytes = await prescriptionPdf(
          PrescriptionText(
            designPrescription.copyWith(language: language),
            designPrescriber,
            amira.patient,
          ),
          paper,
        );
        expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
        if (Platform.environment['PDF_OUT'] case final out?) {
          File('$out/${language.code}_${paper.label}.pdf')
              .writeAsBytesSync(bytes);
        }
      }
    }
  });
}
