import 'package:intl/intl.dart';

/// Days as they are written in Tunisia.
abstract final class Dates {
  /// Arabic month names of Tunisia, which differ from those of the Middle East.
  static const _arabicMonths = [
    'جانفي',
    'فيفري',
    'مارس',
    'أفريل',
    'ماي',
    'جوان',
    'جويلية',
    'أوت',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  /// "6 mai 1992".
  static String long(DateTime day, String locale) => locale.startsWith('ar')
      ? '${day.day} ${_arabicMonths[day.month - 1]} ${day.year}'
      : DateFormat('d MMMM y', locale).format(day);

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
