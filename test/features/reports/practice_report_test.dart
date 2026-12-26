import 'dart:convert';
import 'dart:io';

import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/inventory/domain/product.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/reports/domain/practice_report.dart';
import 'package:dentalflow/features/reports/presentation/cubit/reports_cubit.dart';
import 'package:dentalflow/features/reports/presentation/report_pdf.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/design_day.dart';
import '../../support/fake_appointments.dart';
import '../../support/fake_inventory.dart';
import '../../support/fake_invoices.dart';
import '../../support/fake_treatments.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initializeDateFormatting);
  final today = DateTime.utc(2027, 1, 11);
  final report = PracticeReport(
    today: today,
    setup: agendaSetup,
    invoices: designInvoices,
    appointments: [
      ...designAppointments,
      visit('old', 'Rim Ayari', 9, 0, day: -20, status: AppointmentStatus.done),
      visit(
        'gone',
        'Rim Ayari',
        9,
        0,
        day: 5,
        status: AppointmentStatus.noShow,
      ),
    ],
    plans: [amiraPlan],
    products: designProducts,
  );

  test('a period ends today', () {
    expect(ReportPeriod.month.from(today), DateTime.utc(2027));
    expect(ReportPeriod.quarter.from(today), DateTime.utc(2026, 11));
    expect(ReportPeriod.year.from(today), DateTime.utc(2026, 2));
    expect(report.revenueOf(ReportPeriod.month), const Money(270000));
  });

  test('visits are counted by what happened, in the period', () {
    final month = report.visits(ReportPeriod.month);
    expect((month.honoured, month.cancelled, month.absent), (2, 0, 1));
    expect(report.visits(ReportPeriod.quarter).honoured, 3);
  });

  test('closed days are left out of the last days', () {
    final days = [for (final (day, _) in report.lastDays()) day.day];
    // The third and the tenth of January 2027 are Sundays.
    expect(days, [4, 5, 6, 7, 8, 9, 11]);
  });

  test('debts are sorted by age, on both sides of each limit', () {
    PracticeReport on(DateTime day) => report.copyWith(today: day);
    expect(report.debts[DebtAge.week]!.count, 4);
    expect(report.debts[DebtAge.week]!.amount, const Money(925000));
    // Those of the 6th, 7th and 8th are seven days old or more on the 15th.
    expect(on(DateTime.utc(2027, 1, 15)).debts[DebtAge.month]!.count, 3);
    expect(on(DateTime.utc(2027, 2, 5)).debts[DebtAge.older]!.count, 0);
    expect(on(DateTime.utc(2027, 2, 6)).debts[DebtAge.older]!.count, 1);
  });

  test('care, patients and stock', () {
    expect(report.topCare(ReportPeriod.month), [
      ('Détartrage', 1),
      ('Radiographie panoramique', 1),
    ]);
    final patients = report
        .copyWith(
          patients: [
            const Patient(id: 'a', fullName: 'A'),
            Patient(
              id: 'b',
              fullName: 'B',
              createdAt: DateTime.utc(2026, 12, 31),
            ),
            // The first of January in Tunis.
            Patient(
              id: 'c',
              fullName: 'C',
              createdAt: DateTime.utc(2026, 12, 31, 23, 30),
            ),
          ],
        )
        .patientsByMonth(count: 3);
    expect([for (final (_, count) in patients) count], [1, 2, 3]);

    final stock = report.stockValue;
    expect(stock[ProductCategory.restoration]!.value, const Money(205500));
    expect(stock[ProductCategory.anesthesia]!.count, 2);
    expect(stock.containsKey(ProductCategory.other), isFalse);
    expect(report.unpricedProducts, 4);
  });

  test('the PDF is made in the three languages, even without data', () async {
    final folder = Platform.environment['PDF_OUT'];
    for (final language in ['fr', 'ar', 'en']) {
      for (final (name, data) in [
        ('report', report),
        ('empty', PracticeReport(today: today)),
      ]) {
        final bytes = await reportPdf(
          ReportsState(report: data, profile: designProfile),
          lookupAppLocalizations(Locale(language)),
        );
        expect(ascii.decode(bytes.sublist(0, 4)), '%PDF');
        if (folder != null) {
          File('$folder/$name$language.pdf').writeAsBytesSync(bytes);
        }
      }
    }
  });
}
