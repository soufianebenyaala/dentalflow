import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/domain/patient_draft.dart';
import 'package:dentalflow/features/patients/domain/patient_search.dart';
import 'package:dentalflow/features/patients/domain/patient_summary.dart';
import 'package:dentalflow/features/patients/presentation/widgets/birth_date_formatter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_patients.dart';

void main() {
  final today = DateTime(2026, 12, 26);

  group('search', () {
    bool finds(String name, String query, {String? phone}) =>
        PatientSearch.matches(
          Patient(id: '1', fullName: name, phone: phone),
          query,
        );

    test('ignores accents, case and the order of the words', () {
      expect(finds('Hédi Gharbi', 'gharbi hedi'), isTrue);
      expect(finds('Hedi Gharbi', 'HÉDI'), isTrue);
      expect(finds('Leïla Ben-Amor', 'leila ben am'), isTrue);
      expect(finds('Hédi Gharbi', 'hedi trabelsi'), isFalse);
    });

    test('ignores the variants of Arabic letters', () {
      expect(finds('أميرة بن صالح', 'اميره'), isTrue);
      expect(finds('فَاطِمة', 'فاطمه'), isTrue);
    });

    test('finds a part of the phone, with or without the country code', () {
      const phone = '+216 20 000 118';
      expect(finds('Amira', '000 118', phone: phone), isTrue);
      expect(finds('Amira', '+21620000118', phone: phone), isTrue);
      expect(finds('Amira', '0021620000118', phone: phone), isTrue);
      expect(finds('Amira', '+216 20000118', phone: '20000118'), isTrue);
      expect(finds('Amira', '999', phone: phone), isFalse);
      expect(finds('Amira', '()'), isFalse);
    });

    test('finds a file number', () {
      expect(PatientSearch.matches(amira.patient, 'p-0118'), isTrue);
      expect(PatientSearch.matches(amira.patient, '0118'), isTrue);
    });
  });

  test('the age changes on the birthday, and a child becomes an adult', () {
    final patient = Patient(
      id: '1',
      fullName: 'Rim',
      birthDate: DateTime.utc(2008, 12, 26),
    );
    expect(patient.ageOn(DateTime(2026, 12, 25)), 17);
    expect(patient.isChildOn(DateTime(2026, 12, 25)), isTrue);
    expect(patient.ageOn(today), 18);
    expect(patient.isChildOn(today), isFalse);
    expect(const Patient(id: '1', fullName: 'Rim').isChildOn(today), isFalse);
  });

  test('filters keep the patients concerned', () {
    List<String> keep(PatientFilter filter) => [
      for (final summary in [amira, yassine])
        if (PatientSearch.accepts(summary, filter, today)) summary.patient.id,
    ];
    expect(keep(PatientFilter.all), ['amira', 'yassine']);
    expect(keep(PatientFilter.balanceDue), ['amira']);
    expect(keep(PatientFilter.medicalAlert), ['amira']);
    expect(keep(PatientFilter.children), ['yassine']);
  });

  test('unknown values are last in both orders', () {
    const unknown = PatientSummary(
      patient: Patient(id: 'unknown', fullName: 'Zied'),
      balance: Money.zero,
    );
    List<String> order(PatientSort sort, {bool ascending = true}) => [
      for (final summary in PatientSearch.sorted(
        [unknown, amira, yassine],
        sort,
        ascending: ascending,
      ))
        summary.patient.id,
    ];
    expect(order(PatientSort.age), ['yassine', 'amira', 'unknown']);
    expect(order(PatientSort.age, ascending: false), [
      'amira',
      'yassine',
      'unknown',
    ]);
    expect(order(PatientSort.name), ['amira', 'yassine', 'unknown']);
    // Just created, so without the date given by the server.
    expect(order(PatientSort.recent, ascending: false).first, 'unknown');
  });

  group('draft', () {
    test('accepts only real birth dates that are not in the future', () {
      PatientDraft born(String text) => PatientDraft(id: '1', birthDate: text);
      expect(PatientDraft.parseDate('06/05/1992'), DateTime.utc(1992, 5, 6));
      expect(born('29/02/2024').hasBirthDate(today), isTrue);
      expect(born('29/02/2023').hasBirthDate(today), isFalse);
      expect(born('26/12/2026').hasBirthDate(today), isTrue);
      expect(born('27/12/2026').hasBirthDate(today), isFalse);
      expect(born('06/05/92').hasBirthDate(today), isFalse);
    });

    test('an allergy and "none known" exclude each other', () {
      final none = const PatientDraft(
        id: '1',
        otherAllergies: 'Iode',
      ).toggleAllergy(KnownAllergy.latex).toggleNoKnownAllergies();
      expect(none.noKnownAllergies, isTrue);
      expect(none.hasAllergies, isFalse);
      final latex = none.toggleAllergy(KnownAllergy.latex);
      expect(latex.noKnownAllergies, isFalse);
      expect(latex.knownAllergies, {KnownAllergy.latex});
    });

    test('warns about the same person or the same phone', () {
      final known = [amira.patient];
      const draft = PatientDraft(id: 'new');
      expect(draft.duplicateIn(known), isNull);
      expect(
        draft
            .copyWith(fullName: 'amira ben salah', birthDate: '06/05/1992')
            .duplicateIn(known),
        amira.patient,
      );
      expect(
        draft
            .copyWith(fullName: 'Amira Ben Salah', birthDate: '07/05/1992')
            .duplicateIn(known),
        isNull,
      );
      expect(
        draft.copyWith(phone: '20000118').duplicateIn(known),
        amira.patient,
      );
      expect(PatientDraft.of(amira.patient).duplicateIn(known), isNull);
    });
  });

  test('the slashes of a birth date are written while typing', () {
    String type(String keys) {
      var value = TextEditingValue.empty;
      for (final key in keys.split('')) {
        value = const BirthDateFormatter().formatEditUpdate(
          value,
          TextEditingValue(
            text: value.text + key,
            selection: TextSelection.collapsed(offset: value.text.length + 1),
          ),
        );
      }
      return value.text;
    }

    expect(type('06051992'), '06/05/1992');
    expect(type('06/05/1992'), '06/05/1992');
    expect(type('6/5/1992'), '06/05/1992');
  });

  test('Arabic dates use the month names of Tunisia', () {
    expect(Dates.long(DateTime(1992, 5, 6), 'ar'), '6 ماي 1992');
  });
}
