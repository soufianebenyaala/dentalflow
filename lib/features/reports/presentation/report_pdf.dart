import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/core/documents/pdf_kit.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/billing/presentation/billing_labels.dart';
import 'package:dentalflow/features/inventory/presentation/inventory_labels.dart';
import 'package:dentalflow/features/reports/presentation/cubit/reports_cubit.dart';
import 'package:dentalflow/features/reports/presentation/report_labels.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// The report on paper: every figure as a table, without the charts.
Future<Uint8List> reportPdf(
  ReportsState state,
  AppLocalizations l10n, {
  AssetBundle? bundle,
}) async {
  final arabic = l10n.localeName.startsWith('ar');
  final kit = await (arabic ? PdfKit.loadArabic : PdfKit.load)(
    bundle ?? rootBundle,
  );
  final direction = arabic ? pw.TextDirection.rtl : pw.TextDirection.ltr;
  final report = state.report;
  final visits = report.visits(state.period);
  final debts = report.debts;
  final stock = report.stockValue;

  pw.TextStyle style(
    double size, {
    bool bold = false,
    PdfColor color = PdfKit.text,
  }) => pw.TextStyle(
    fontSize: size,
    color: color,
    fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
  );

  pw.Widget row(List<String> cells, {bool bold = false}) => pw.Container(
    padding: const pw.EdgeInsets.symmetric(vertical: 5),
    decoration: const pw.BoxDecoration(
      border: pw.Border(bottom: pw.BorderSide(color: PdfKit.line)),
    ),
    child: pw.Row(
      children: [
        for (final (index, cell) in cells.indexed)
          pw.Expanded(
            flex: index == 0 ? 3 : 2,
            child: pw.Align(
              alignment: (index == 0) == arabic
                  ? pw.Alignment.centerRight
                  : pw.Alignment.centerLeft,
              child: kit.textOf(cell, style: style(10, bold: bold)),
            ),
          ),
      ],
    ),
  );

  List<pw.Widget> section(
    String title,
    List<List<String>> rows, {
    List<String>? total,
  }) => rows.isEmpty
      ? const []
      : [
          pw.SizedBox(height: 16),
          // The title never ends a page alone.
          pw.Inseparable(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                kit.textOf(
                  title,
                  style: style(13, bold: true, color: PdfKit.navy),
                ),
                pw.SizedBox(height: 4),
                row(rows.first),
              ],
            ),
          ),
          for (final cells in rows.skip(1)) row(cells),
          if (total != null) row(total, bold: true),
        ];

  final document =
      pw.Document(title: l10n.reportTitleOf, author: state.profile.name)
        ..addPage(
          pw.MultiPage(
            theme: kit.theme,
            textDirection: direction,
            pageFormat: PdfPageFormat.a4,
            margin: const pw.EdgeInsets.all(40),
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            footer: (page) => pw.Center(
              child: kit.textOf(
                l10n.pageOf(page.pageNumber, page.pagesCount),
                style: style(8.5, color: PdfKit.secondary),
              ),
            ),
            build: (_) => [
              pw.Row(
                children: [
                  pw.Expanded(
                    child: kit.textOf(
                      state.profile.name,
                      style: style(14, bold: true, color: PdfKit.navy),
                    ),
                  ),
                  kit.logoOf(100),
                ],
              ),
              pw.SizedBox(height: 14),
              kit.textOf(
                l10n.reportTitleOf,
                style: style(18, bold: true, color: PdfKit.navy),
              ),
              kit.textOf(
                l10n.periodText(state.period, report.today),
                style: style(11),
              ),
              kit.textOf(
                l10n.reportMadeOn(Dates.long(report.today, l10n.localeName)),
                style: style(9, color: PdfKit.secondary),
              ),
              if (report.invoices != null) ...[
                ...section(l10n.dashRevenue, [
                  [
                    l10n.periodText(state.period, report.today),
                    l10n.money(report.revenueOf(state.period)),
                  ],
                ]),
                ...section(l10n.reportRevenueByMonth, [
                  for (final (month, amount) in report.revenue.months(
                    report.today,
                    state.months,
                  ))
                    [Dates.month(month, l10n.localeName), l10n.money(amount)],
                ]),
              ],
              ...section(l10n.reportTopCare, [
                for (final (label, count) in report.topCare(
                  state.period,
                  count: 10,
                ))
                  [label, '$count'],
              ]),
              if (report.appointments != null)
                ...section(l10n.reportVisits, [
                  [l10n.reportHonoured, '${visits.honoured}'],
                  [l10n.reportCancelled, '${visits.cancelled}'],
                  [l10n.reportAbsent, '${visits.absent}'],
                ]),
              if (report.invoices != null)
                ...section(
                  l10n.reportDebts,
                  [
                    for (final MapEntry(key: age, :value) in debts.entries)
                      [
                        l10n.ageName(age),
                        '${value.count}',
                        l10n.money(value.amount),
                      ],
                  ],
                  total: [
                    l10n.total,
                    '${debts.values.fold(0, (sum, debt) => sum + debt.count)}',
                    l10n.money(
                      debts.values.fold(
                        Money.zero,
                        (sum, debt) => sum + debt.amount,
                      ),
                    ),
                  ],
                ),
              ...section(l10n.reportStockValue, [
                for (final MapEntry(key: category, :value) in stock.entries)
                  [
                    l10n.categoryName(category),
                    '${value.count}',
                    l10n.money(value.value),
                  ],
              ]),
              if (report.unpricedProducts > 0)
                kit.textOf(
                  l10n.reportUnpriced(report.unpricedProducts),
                  style: style(9, color: PdfKit.secondary),
                ),
            ],
          ),
        );
  return document.save();
}
