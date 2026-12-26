import 'package:flutter/services.dart';

/// Writes the slashes of JJ/MM/AAAA while the digits are typed.
class BirthDateFormatter extends TextInputFormatter {
  const BirthDateFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // "1/" and "1/2/" are accepted for "01/" and "01/02/".
    final padded = newValue.text.replaceAllMapped(
      RegExp(r'(^|/)(\d)(?=/)'),
      (match) => '${match[1]}0${match[2]}',
    );
    var digits = padded.replaceAll(RegExp('[^0-9]'), '');
    if (digits.length > 8) digits = digits.substring(0, 8);
    final text = [
      for (final (start, end) in const [(0, 2), (2, 4), (4, 8)])
        if (digits.length > start)
          digits.substring(start, end.clamp(start, digits.length)),
    ].join('/');
    // A change in the middle keeps the cursor after the same digit.
    final cursor = newValue.selection.end;
    final atEnd = cursor < 0 || cursor >= newValue.text.length;
    if (atEnd) {
      return TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
    final before = newValue.text
        .substring(0, cursor)
        .replaceAll(RegExp('[^0-9]'), '')
        .length;
    final offset = before + (before > 4 ? 2 : (before > 2 ? 1 : 0));
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset.clamp(0, text.length)),
    );
  }
}
