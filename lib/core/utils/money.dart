import 'package:equatable/equatable.dart';
import 'package:intl/intl.dart';

/// An amount in Tunisian dinars, stored as whole millimes so that no rounding
/// error can appear.
class Money extends Equatable implements Comparable<Money> {
  const Money(this.millimes);

  static const zero = Money(0);

  final int millimes;

  /// Reads "120", "120,5" or "1 200.500". Returns null for anything else,
  /// including more than three decimals.
  static Money? tryParse(String input) {
    final text = input
        .replaceAll(RegExp(r'[\s\u00A0\u202F]'), '')
        .replaceAll(',', '.');
    final match = RegExp(r'^(\d{1,12})(?:\.(\d{1,3}))?$').firstMatch(text);
    if (match == null) return null;
    final whole = int.parse(match.group(1)!);
    final fraction = int.parse((match.group(2) ?? '').padRight(3, '0'));
    return Money(whole * 1000 + fraction);
  }

  Money operator +(Money other) => Money(millimes + other.millimes);
  Money operator -(Money other) => Money(millimes - other.millimes);
  Money operator *(int quantity) => Money(millimes * quantity);

  bool get isZero => millimes == 0;
  bool get isNegative => millimes < 0;

  /// "120,000 DT", or "1 284 DT" when [compact] and the amount is whole.
  String format(String locale, {bool compact = false}) {
    final digits = compact && millimes % 1000 == 0 ? 0 : 3;
    final number = NumberFormat.decimalPatternDigits(
      // Arabic screens in Tunisia use Western digits, as in the design.
      locale: locale.startsWith('ar') ? 'fr' : locale,
      decimalDigits: digits,
    );
    return '${number.format(millimes / 1000)}\u00A0'
        '${locale.startsWith('ar') ? 'د.ت' : 'DT'}';
  }

  @override
  int compareTo(Money other) => millimes.compareTo(other.millimes);

  @override
  List<Object?> get props => [millimes];
}
