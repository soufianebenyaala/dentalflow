import 'dart:convert';
import 'dart:typed_data';

import 'package:dentalflow/core/utils/money.dart';
import 'package:intl/intl.dart';

/// Tables for a spreadsheet, as French versions of Excel read them: semicolons,
/// decimal commas and a mark for the accents.
abstract final class Csv {
  static const mimeType = 'text/csv';

  static String day(DateTime day) => DateFormat('dd/MM/yyyy').format(day);

  static String amount(Money amount) =>
      (amount.millimes / 1000).toStringAsFixed(3).replaceAll('.', ',');

  static Uint8List encode(List<List<String>> rows) => utf8.encode(
    '\uFEFF${rows.map((row) => row.map(_cell).join(';')).join('\r\n')}\r\n',
  );

  static final _negative = RegExp(r'^-\d+(,\d{3})?$');

  static String _cell(String value) {
    // A spreadsheet must not run a name that looks like a formula.
    final safe =
        value.startsWith(RegExp(r'[=+\-@\t\r]')) && !_negative.hasMatch(value)
        ? "'$value"
        : value;
    return safe.contains(RegExp('[;"\r\n]'))
        ? '"${safe.replaceAll('"', '""')}"'
        : safe;
  }
}
