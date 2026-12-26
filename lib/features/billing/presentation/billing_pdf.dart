import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/core/documents/pdf_kit.dart';
import 'package:dentalflow/features/billing/domain/invoice.dart';
import 'package:dentalflow/features/billing/presentation/billing_labels.dart';
import 'package:dentalflow/features/billing/presentation/cubit/billing_cubit.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

pw.TextStyle _style(
  double size, {
  PdfColor color = PdfKit.text,
  bool bold = false,
}) => pw.TextStyle(
  fontSize: size,
  color: color,
  lineSpacing: 2,
  fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
);

Future<PdfKit> _kit(AppLocalizations l10n, AssetBundle? bundle) =>
    l10n.localeName.startsWith('ar')
    ? PdfKit.loadArabic(bundle ?? rootBundle)
    : PdfKit.load(bundle ?? rootBundle);

pw.TextDirection _direction(AppLocalizations l10n) =>
    l10n.localeName.startsWith('ar')
    ? pw.TextDirection.rtl
    : pw.TextDirection.ltr;

pw.Widget _row(
  PdfKit kit,
  String label,
  String value, {
  double size = 10,
  bool bold = false,
}) => pw.Padding(
  padding: const pw.EdgeInsets.symmetric(vertical: 4),
  child: pw.Row(
    children: [
      pw.Expanded(
        child: kit.textOf(
          label,
          style: _style(
            size,
            bold: bold,
            color: bold ? PdfKit.navy : PdfKit.secondary,
          ),
        ),
      ),
      kit.textOf(value, style: _style(size, bold: true)),
    ],
  ),
);

/// Only for an invoice with its number.
Future<Uint8List> invoicePdf(
  Invoice invoice,
  BillingProfile profile,
  AppLocalizations l10n, {
  AssetBundle? bundle,
}) async {
  final kit = await _kit(l10n, bundle);
  final number = invoice.number!;
  final name = l10n.invoiceTitle(isolateLtr(number));
  pw.Widget cell(String text, {bool bold = false, bool end = false}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 6),
        child: pw.Align(
          alignment: end == (_direction(l10n) == pw.TextDirection.ltr)
              ? pw.Alignment.centerRight
              : pw.Alignment.centerLeft,
          child: kit.textOf(text, style: _style(10, bold: bold)),
        ),
      );
  // A table does not turn around by itself.
  List<pw.Widget> ordered(List<pw.Widget> cells) =>
      _direction(l10n) == pw.TextDirection.rtl
      ? cells.reversed.toList()
      : cells;
  const widths = [
    pw.FlexColumnWidth(5),
    pw.FlexColumnWidth(1.4),
    pw.FlexColumnWidth(2),
    pw.FlexColumnWidth(2),
  ];
  final columns = _direction(l10n) == pw.TextDirection.rtl
      ? widths.reversed.toList()
      : widths;
  final document = pw.Document(title: number, author: profile.name)
    ..addPage(
      pw.MultiPage(
        theme: kit.theme,
        textDirection: _direction(l10n),
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        header: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      kit.textOf(
                        profile.name,
                        style: _style(15, bold: true, color: PdfKit.navy),
                      ),
                      for (final line in [
                        profile.address,
                        if (profile.phone.isNotEmpty) isolateLtr(profile.phone),
                        if (profile.taxId.isNotEmpty)
                          l10n.taxIdIs(isolateLtr(profile.taxId)),
                      ])
                        if (line.isNotEmpty)
                          kit.textOf(
                            line,
                            style: _style(9, color: PdfKit.secondary),
                          ),
                    ],
                  ),
                ),
                kit.logoOf(100),
              ],
            ),
            pw.SizedBox(height: 18),
            pw.Container(height: 1, color: PdfKit.navy),
            pw.SizedBox(height: 14),
            kit.textOf(name, style: _style(18, bold: true, color: PdfKit.navy)),
            pw.SizedBox(height: 4),
            kit.textOf(
              [
                isolate(invoice.patientName),
                isolate(l10n.dayText(invoice.day)),
              ].join(l10n.listSeparator),
              style: _style(11),
            ),
            if (invoice.isCancelled)
              kit.textOf(
                l10n.stateInvoiceCancelled,
                style: _style(13, bold: true),
              ),
            pw.SizedBox(height: 14),
          ],
        ),
        footer: (page) => pw.Center(
          child: kit.textOf(
            [
              if (profile.footer.isNotEmpty) profile.footer,
              if (page.pagesCount > 1)
                l10n.pageOf(page.pageNumber, page.pagesCount),
            ].join('  '),
            textAlign: pw.TextAlign.center,
            style: _style(8.5, color: PdfKit.secondary),
          ),
        ),
        build: (_) => [
          pw.Table(
            border: const pw.TableBorder(
              horizontalInside: pw.BorderSide(color: PdfKit.line),
              bottom: pw.BorderSide(color: PdfKit.line),
            ),
            columnWidths: {...columns.asMap()},
            children: [
              pw.TableRow(
                repeat: true,
                decoration: const pw.BoxDecoration(
                  color: PdfColor.fromInt(0xFFF0F4F7),
                ),
                children: ordered([
                  cell(l10n.invoicedCare, bold: true),
                  cell(l10n.quantity, bold: true, end: true),
                  cell(l10n.unitPrice, bold: true, end: true),
                  cell(l10n.invoiceColumnAmount, bold: true, end: true),
                ]),
              ),
              for (final line in invoice.lines)
                pw.TableRow(
                  children: ordered([
                    cell(
                      [
                        isolate(line.label),
                        if (line.tooth case final tooth?)
                          isolate(l10n.toothNumber('$tooth')),
                      ].join(l10n.listSeparator),
                    ),
                    cell('${line.quantity}', end: true),
                    cell(l10n.money(line.unitPrice), end: true),
                    cell(l10n.money(line.total), end: true),
                  ]),
                ),
            ],
          ),
          pw.SizedBox(height: 12),
          _row(kit, l10n.vatLabel(invoice.vatRateBp), l10n.money(invoice.vat)),
          _row(
            kit,
            l10n.total,
            l10n.money(invoice.total),
            size: 14,
            bold: true,
          ),
          if (!invoice.isCancelled) ...[
            _row(kit, l10n.amountPaid, l10n.money(invoice.paid)),
            _row(kit, l10n.amountDue, l10n.money(invoice.due)),
          ],
          if (invoice.note.isNotEmpty) ...[
            pw.SizedBox(height: 12),
            kit.textOf(invoice.note, style: _style(10)),
          ],
        ],
      ),
    );
  return document.save();
}

/// What the receipt says, on the screen and on paper.
List<(String, String)> receiptLines(AppLocalizations l10n, PaymentEntry entry) {
  final (:payment, :invoice) = entry;
  return [
    (
      l10n.receipt,
      payment.receiptNumber == null
          ? l10n.numberPending
          : isolateLtr(payment.receiptNumber!),
    ),
    (l10n.invoiceDate, l10n.dayText(payment.paidAt.toLocal())),
    (l10n.documentPatient, invoice.patientName),
    (l10n.invoice, l10n.invoiceName(invoice)),
    (l10n.receiptMethod, l10n.methodName(payment.method)),
    if (payment.reference.isNotEmpty)
      (l10n.paymentReference, isolateLtr(payment.reference)),
  ];
}

Future<Uint8List> receiptPdf(
  PaymentEntry entry,
  BillingProfile profile,
  AppLocalizations l10n, {
  AssetBundle? bundle,
}) async {
  final kit = await _kit(l10n, bundle);
  final document = pw.Document(title: l10n.paymentReceipt, author: profile.name)
    ..addPage(
      pw.Page(
        theme: kit.theme,
        textDirection: _direction(l10n),
        pageFormat: PdfPageFormat.a6,
        margin: const pw.EdgeInsets.all(22),
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            kit.logoOf(92),
            pw.SizedBox(height: 12),
            kit.textOf(
              l10n.paymentReceipt,
              style: _style(14, bold: true, color: PdfKit.navy),
            ),
            pw.SizedBox(height: 4),
            kit.textOf(
              [
                profile.name,
                if (profile.address.isNotEmpty) profile.address,
              ].join(', '),
              style: _style(8, color: PdfKit.secondary),
            ),
            pw.SizedBox(height: 10),
            for (final (label, value) in receiptLines(l10n, entry)) ...[
              _row(kit, label, value, size: 9),
              pw.Container(height: 0.6, color: PdfKit.line),
            ],
            pw.SizedBox(height: 10),
            _row(
              kit,
              l10n.receiptAmount,
              l10n.money(entry.payment.amount),
              size: 13,
              bold: true,
            ),
            kit.textOf(
              l10n.amountDueIs(isolate(l10n.money(entry.invoice.due))),
              style: _style(8.5, color: PdfKit.secondary),
            ),
            pw.SizedBox(height: 8),
            kit.textOf(l10n.receiptThanks, style: _style(8.5)),
          ],
        ),
      ),
    );
  return document.save();
}
