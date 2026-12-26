import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/domain/patient_summary.dart';

enum PatientFilter { all, balanceDue, medicalAlert, children }

enum PatientSort { name, age, lastVisit, balance, recent }

/// Finds patients the way people type them: without accents, in any order of
/// words, with a part of the phone number, in Latin or Arabic letters.
abstract final class PatientSearch {
  static const _folded = {
    'a': 'àáâãäå',
    'c': 'ç',
    'e': 'èéêë',
    'i': 'ìíîï',
    'n': 'ñ',
    'o': 'òóôõö',
    'u': 'ùúûü',
    'y': 'ýÿ',
    'oe': 'œ',
    'ae': 'æ',
    'ا': 'أإآٱ',
    'ي': 'ى',
    'ه': 'ة',
    // Vowel marks and the lengthening stroke are optional in Arabic.
    '': 'ًٌٍَُِّْـ',
    ' ': "-'’",
  };

  static final _replacements = {
    for (final MapEntry(key: plain, value: accented) in _folded.entries)
      for (final letter in accented.split('')) letter: plain,
  };

  static String fold(String text) => text
      .toLowerCase()
      .split('')
      .map((letter) => _replacements[letter] ?? letter)
      .join()
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static String digits(String text) => text.replaceAll(RegExp('[^0-9]'), '');

  /// The number without the country code, to compare two ways of writing it.
  static String localPhone(String phone) {
    final all = digits(phone).replaceFirst(RegExp('^00'), '');
    return all.length > 8 && all.startsWith('216') ? all.substring(3) : all;
  }

  static bool matches(Patient patient, String query) {
    final text = fold(query);
    if (text.isEmpty) return true;
    if (RegExp(r'^[+0-9 ().-]+$').hasMatch(query.trim())) {
      final number = localPhone(query);
      if (number.isEmpty) return false;
      return digits(patient.phone ?? '').contains(number) ||
          digits(patient.fileNumber ?? '').endsWith(number);
    }
    final name = fold('${patient.fullName} ${patient.fileNumber ?? ''}');
    return text.split(' ').every(name.contains);
  }

  static bool accepts(
    PatientSummary summary,
    PatientFilter filter,
    DateTime today,
  ) => switch (filter) {
    PatientFilter.all => true,
    PatientFilter.balanceDue => summary.balance.millimes > 0,
    PatientFilter.medicalAlert => summary.patient.alerts.isNotEmpty,
    PatientFilter.children => summary.patient.isChildOn(today),
  };

  /// Unknown values come last in both directions.
  static List<PatientSummary> sorted(
    Iterable<PatientSummary> patients,
    PatientSort sort, {
    bool ascending = true,
  }) {
    Comparable<Object>? key(PatientSummary summary) => switch (sort) {
      PatientSort.name => fold(summary.patient.fullName),
      // The oldest have the smallest birth date.
      PatientSort.age => switch (summary.patient.birthDate) {
        final birth? => -birth.millisecondsSinceEpoch,
        null => null,
      },
      PatientSort.lastVisit => summary.lastVisit?.millisecondsSinceEpoch,
      PatientSort.balance => summary.balance.millimes,
      // A new patient has no date yet: the server gives it.
      PatientSort.recent =>
        (summary.lastVisit ?? summary.patient.createdAt)
                ?.millisecondsSinceEpoch ??
            double.maxFinite,
    };
    final keyed = [for (final patient in patients) (key(patient), patient)];
    keyed.sort((a, b) {
      final (x, y) = (a.$1, b.$1);
      if (x == null || y == null) {
        return (x == null ? 1 : 0) - (y == null ? 1 : 0);
      }
      return ascending ? x.compareTo(y) : y.compareTo(x);
    });
    return [for (final (_, patient) in keyed) patient];
  }
}
