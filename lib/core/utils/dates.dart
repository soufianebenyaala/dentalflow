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

  static const _arabicDays = [
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];

  static bool _isArabic(String locale) => locale.startsWith('ar');

  /// "6 mai 1992".
  static String long(DateTime day, String locale) =>
      '${dayMonth(day, locale)} ${day.year}';

  /// "6 mai", and "1er mai" in French.
  static String dayMonth(DateTime day, String locale) => _isArabic(locale)
      ? '${day.day} ${_arabicMonths[day.month - 1]}'
      : DateFormat(
          day.day == 1 && locale.startsWith('fr') ? "d'er' MMMM" : 'd MMMM',
          locale,
        ).format(day);

  /// "Janvier 2027".
  static String month(DateTime day, String locale) => _isArabic(locale)
      ? '${_arabicMonths[day.month - 1]} ${day.year}'
      : _capital(DateFormat('MMMM y', locale).format(day));

  /// "Janv.".
  static String monthShort(DateTime day, String locale) => _isArabic(locale)
      ? _arabicMonths[day.month - 1]
      : _capital(DateFormat('MMM', locale).format(day));

  /// "Lundi".
  static String weekday(DateTime day, String locale) => _isArabic(locale)
      ? _arabicDays[day.weekday - 1]
      : _capital(DateFormat('EEEE', locale).format(day));

  /// "Lundi 11 janvier".
  static String weekdayLong(DateTime day, String locale) => _isArabic(locale)
      ? '${_arabicDays[day.weekday - 1]} ${dayMonth(day, locale)}'
      : _capital(DateFormat('EEEE d MMMM', locale).format(day));

  /// "Lun".
  static String weekdayShort(DateTime day, String locale) => _isArabic(locale)
      ? _arabicDays[day.weekday - 1]
      : _capital(DateFormat('E', locale).format(day).replaceAll('.', ''));

  /// "11 au 16 janvier", with both months when they differ.
  static String range(
    DateTime first,
    DateTime last,
    String locale,
    String Function(String from, String to) join,
  ) => join(
    first.month == last.month ? '${first.day}' : dayMonth(first, locale),
    dayMonth(last, locale),
  );

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static String _capital(String text) =>
      text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
}
