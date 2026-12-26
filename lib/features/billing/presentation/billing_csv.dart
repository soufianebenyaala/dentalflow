import 'dart:typed_data';

import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/core/utils/csv.dart';
import 'package:dentalflow/features/billing/domain/invoice.dart';
import 'package:dentalflow/features/billing/presentation/billing_labels.dart';
import 'package:dentalflow/features/billing/presentation/cubit/billing_cubit.dart';

/// The invoices and the payments for a spreadsheet.
abstract final class BillingCsv {
  static Uint8List invoices(AppLocalizations l10n, Iterable<Invoice> all) =>
      Csv.encode([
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
            Csv.day(invoice.day),
            Csv.amount(invoice.total),
            Csv.amount(invoice.paid),
            Csv.amount(invoice.due),
            l10n.stateOf(invoice).label,
          ],
      ]);

  static Uint8List payments(
    AppLocalizations l10n,
    Iterable<PaymentEntry> all,
  ) => Csv.encode([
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
        Csv.day(payment.paidAt.toLocal()),
        invoice.patientName,
        invoice.number ?? '',
        l10n.methodName(payment.method),
        payment.reference,
        Csv.amount(payment.amount),
      ],
  ]);
}
