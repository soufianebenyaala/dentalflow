import 'dart:convert';
import 'dart:typed_data';

import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/billing/domain/invoice.dart';
import 'package:dentalflow/features/billing/presentation/billing_labels.dart';
import 'package:dentalflow/features/billing/presentation/cubit/billing_cubit.dart';
import 'package:intl/intl.dart';

/// Tables for a spreadsheet, as French versions of Excel read them: semicolons,
/// decimal commas and a mark for the accents.
abstract final class BillingCsv {
  static const mimeType = 'text/csv';

  static Uint8List invoices(AppLocalizations l10n, Iterable<Invoice> all) =>
      _file([
        [
          l10n.invoice,
          l10n.documentPatient,
          l10n.invoiceDate,
          l10n.total,
          l10n.amountPaid,
          l10n.amountDue,
          l10n.invoiceColumnState,
        ],
        for (final invoice in all)
          [
            invoice.number ?? '',
            invoice.patientName,
            _day(invoice.day),
            _amount(invoice.total),
            _amount(invoice.paid),
            _amount(invoice.due),
            l10n.stateOf(invoice).label,
          ],
      ]);

  static Uint8List payments(
    AppLocalizations l10n,
    Iterable<PaymentEntry> all,
  ) => _file([
    [
      l10n.receipt,
      l10n.invoiceDate,
      l10n.documentPatient,
      l10n.invoice,
      l10n.receiptMethod,
      l10n.paymentReference,
      l10n.invoiceColumnAmount,
    ],
    for (final (:payment, :invoice) in all)
      [
        payment.receiptNumber ?? '',
        _day(payment.paidAt.toLocal()),
        invoice.patientName,
        invoice.number ?? '',
        l10n.methodName(payment.method),
        payment.reference,
        _amount(payment.amount),
      ],
  ]);

  static String _day(DateTime day) => DateFormat('dd/MM/yyyy').format(day);

  static String _amount(Money amount) =>
      (amount.millimes / 1000).toStringAsFixed(3).replaceAll('.', ',');

  static Uint8List _file(List<List<String>> rows) => utf8.encode(
    '\uFEFF${rows.map((row) => row.map(_cell).join(';')).join('\r\n')}\r\n',
  );

  static final _negative = RegExp(r'^-\d+,\d{3}$');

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
