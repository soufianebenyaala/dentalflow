import 'dart:convert';
import 'dart:io';

import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/billing/domain/invoice.dart';
import 'package:dentalflow/features/billing/presentation/billing_csv.dart';
import 'package:dentalflow/features/billing/presentation/billing_pdf.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_invoices.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initializeDateFormatting);
  final french = lookupAppLocalizations(const Locale('fr'));
  final invoice = designInvoices.first;
  final entry = (payment: invoice.payments.first, invoice: invoice);

  test('the PDFs are made in the three languages', () async {
    final folder = Platform.environment['PDF_OUT'];
    for (final language in ['fr', 'ar', 'en']) {
      final l10n = lookupAppLocalizations(Locale(language));
      for (final (name, bytes) in [
        ('inv', await invoicePdf(invoice, designProfile, l10n)),
        ('rec', await receiptPdf(entry, designProfile, l10n)),
      ]) {
        expect(ascii.decode(bytes.sublist(0, 4)), '%PDF');
        if (folder != null) {
          File('$folder/$name$language.pdf').writeAsBytesSync(bytes);
        }
      }
    }
  });

  test('a long invoice continues on the next page', () async {
    final long = invoice.copyWith(
      lines: [
        for (var i = 0; i < 60; i++)
          InvoiceLine(id: '$i', label: 'Soin $i', unitPrice: const Money(1000)),
      ],
    );
    final bytes = await invoicePdf(long, designProfile, french);
    expect(latin1.decode(bytes), contains('/Count 3'));
  });

  test('a table opens in a spreadsheet and runs nothing', () {
    final rows = utf8
        .decode(
          BillingCsv.invoices(french, [
            invoice,
            Invoice(
              id: 'x',
              patientId: 'x',
              patientName: '=HYPERLINK("a";"b")',
              day: DateTime.utc(2027),
            ),
          ]),
          allowMalformed: false,
        )
        .split('\r\n');
    expect(
      rows[1],
      'FAC-2027-014;Amira Ben Salah;11/01/2027;235,000;100,000;135,000;'
      'Partielle',
    );
    expect(rows[2], startsWith(";\"'=HYPERLINK(\"\"a\"\";\"\"b\"\")\";"));

    final reversal = Payment(
      id: 'r',
      amount: const Money(-1500),
      method: PaymentMethod.cash,
      paidAt: designDay,
      reversesId: 'pay',
    );
    final payments = utf8.decode(
      BillingCsv.payments(french, [(payment: reversal, invoice: invoice)]),
    );
    expect(payments, contains(';-1,500\r\n'));
  });
}
