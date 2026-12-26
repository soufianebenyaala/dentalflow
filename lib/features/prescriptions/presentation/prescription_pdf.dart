import 'package:dentalflow/core/documents/pdf_kit.dart';
import 'package:dentalflow/features/prescriptions/presentation/prescription_text.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

enum PaperSize {
  a5('A5', PdfPageFormat.a5, 1),
  a4('A4', PdfPageFormat.a4, 1.25);

  const PaperSize(this.label, this.format, this.scale);

  final String label;
  final PdfPageFormat format;

  /// Of the text, larger on a larger page.
  final double scale;
}

/// The printed prescription. A long one continues on the next page with the
/// same header, so that no page can be used alone under another name.
Future<Uint8List> prescriptionPdf(
  PrescriptionText text,
  PaperSize paper, {
  AssetBundle? bundle,
}) async {
  final assets = bundle ?? rootBundle;
  final kit = await (text.isArabic
      ? PdfKit.loadArabic(assets)
      : PdfKit.load(assets));
  pw.TextStyle style(
    double size, {
    PdfColor color = PdfKit.text,
    bool bold = false,
  }) => pw.TextStyle(
    fontSize: size * paper.scale,
    color: color,
    lineSpacing: 2 * paper.scale,
    fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
  );
  pw.Widget gap(double height) => pw.SizedBox(height: height * paper.scale);
  final direction = text.isArabic ? pw.TextDirection.rtl : pw.TextDirection.ltr;
  final document = pw.Document(title: text.title, author: text.dentist)
    ..addPage(
      pw.MultiPage(
        theme: kit.theme,
        textDirection: direction,
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        pageFormat: paper.format,
        margin: pw.EdgeInsets.all(30 * paper.scale),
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
                        text.dentist,
                        style: style(13, color: PdfKit.navy, bold: true),
                      ),
                      kit.textOf(
                        text.profession,
                        style: style(9, color: PdfKit.secondary),
                      ),
                    ],
                  ),
                ),
                kit.logoOf(78 * paper.scale),
              ],
            ),
            gap(8),
            pw.Container(height: 1, color: PdfKit.navy),
            gap(12),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                kit.textOf(
                  text.title,
                  style: style(16, color: PdfKit.navy, bold: true),
                ),
                pw.Spacer(),
                kit.textOf(
                  text.place,
                  style: style(9, color: PdfKit.secondary),
                ),
              ],
            ),
            gap(10),
            kit.textOf(text.patient, style: style(10.5, bold: true)),
            gap(12),
          ],
        ),
        footer: (page) => pw.Column(
          children: [
            pw.Container(height: 0.6, color: PdfKit.line),
            gap(6),
            pw.Center(
              child: kit.textOf(
                page.pagesCount > 1
                    ? '${text.footer} ${page.pageNumber}/${page.pagesCount}'
                    : text.footer,
                textAlign: pw.TextAlign.center,
                style: style(8, color: PdfKit.secondary),
              ),
            ),
          ],
        ),
        build: (_) => [
          for (final (index, (name, how)) in text.lines.indexed)
            pw.Padding(
              padding: pw.EdgeInsets.only(bottom: 10 * paper.scale),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.SizedBox(
                    width: 18 * paper.scale,
                    child: kit.textOf(
                      '${index + 1}.',
                      style: style(11, bold: true),
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        kit.textOf(name, style: style(11, bold: true)),
                        if (how.isNotEmpty) kit.textOf(how, style: style(10)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          if (text.instructions.isNotEmpty)
            kit.textOf(text.instructions, style: style(10)),
          gap(14),
          pw.Align(
            alignment: text.isArabic
                ? pw.Alignment.centerLeft
                : pw.Alignment.centerRight,
            child: kit.textOf(
              text.signature,
              style: style(9, color: PdfKit.secondary),
            ),
          ),
          // Room for the stamp.
          gap(70),
        ],
      ),
    );
  return document.save();
}
