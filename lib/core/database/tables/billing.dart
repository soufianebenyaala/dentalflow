import 'package:dentalflow/core/database/converters.dart';
import 'package:dentalflow/core/database/tables/synced_table.dart';
import 'package:drift/drift.dart';

@TableIndex(name: 'invoices_patient', columns: {#patientId})
@TableIndex(
  name: 'invoices_practice_invoice_date',
  columns: {#practiceId, #invoiceDate},
)
@DataClassName('InvoiceRow')
class Invoices extends Table with SyncedTable, PracticeTable {
  TextColumn get patientId => text()();
  TextColumn get planId => text().nullable()();
  TextColumn get number => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('draft'))();
  TextColumn get invoiceDate => text().map(const DayConverter())();
  IntColumn get issuedAt =>
      integer().map(const InstantConverter()).nullable()();
  IntColumn get vatRateBp => integer().nullable()();
  IntColumn get totalMillimes => integer().withDefault(const Constant(0))();
  IntColumn get vatMillimes => integer().withDefault(const Constant(0))();
  IntColumn get paidMillimes => integer().withDefault(const Constant(0))();
  TextColumn get note => text().nullable()();
  TextColumn get cancelReason => text().nullable()();
}

@TableIndex(name: 'invoice_items_invoice', columns: {#invoiceId})
@DataClassName('InvoiceItemRow')
class InvoiceItems extends Table with SyncedTable, PracticeTable {
  TextColumn get invoiceId => text()();
  TextColumn get serviceId => text().nullable()();
  TextColumn get treatmentItemId => text().nullable()();
  TextColumn get label => text()();
  IntColumn get tooth => integer().nullable()();
  IntColumn get quantity => integer().withDefault(const Constant(1))();
  IntColumn get unitPriceMillimes => integer()();
  IntColumn get position => integer().withDefault(const Constant(0))();
}

@TableIndex(name: 'payments_invoice', columns: {#invoiceId})
@TableIndex(name: 'payments_practice_paid_at', columns: {#practiceId, #paidAt})
@DataClassName('PaymentRow')
class Payments extends Table with SyncedTable, PracticeTable {
  TextColumn get invoiceId => text()();
  TextColumn get receiptNumber => text().nullable()();
  IntColumn get amountMillimes => integer()();
  TextColumn get method => text()();
  TextColumn get reference => text().nullable()();
  IntColumn get paidAt => integer().map(const InstantConverter())();
  TextColumn get reversesId => text().nullable()();
}
