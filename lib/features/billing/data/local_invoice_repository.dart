import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/database/invoice_ledger.dart';
import 'package:dentalflow/core/database/tables/sync.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/session/account_workspace.dart';
import 'package:dentalflow/core/sync/sync_store.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/billing/domain/invoice.dart';
import 'package:dentalflow/features/billing/domain/invoice_repository.dart';
import 'package:drift/drift.dart';

class LocalInvoiceRepository implements InvoiceRepository {
  const LocalInvoiceRepository(this._workspace, {required this._now});

  final AccountWorkspace _workspace;
  final DateTime Function() _now;

  AppDatabase get _db => _workspace.services.database;
  SyncStore get _store => _workspace.services.store;

  @override
  Stream<List<Invoice>> watchAll(String practiceId) {
    final db = _db;
    return db
        .customSelect(
          'SELECT 1',
          readsFrom: {...InvoiceLedger.tables(db), db.patients, db.practices},
        )
        .watch()
        .asyncMap((_) => _read(practiceId));
  }

  Future<List<Invoice>> _read(String practiceId, {String? id}) async {
    final db = _db;
    final (invoices, items, payments) = (
      db.invoices,
      db.invoiceItems,
      db.payments,
    );
    final rows =
        await (db.select(invoices).join([
                innerJoin(
                  db.patients,
                  db.patients.id.equalsExp(invoices.patientId),
                ),
              ])
              ..where(
                invoices.practiceId.equals(practiceId) &
                    invoices.deletedAt.isNull() &
                    (id == null
                        ? const Constant(true)
                        : invoices.id.equals(id)),
              )
              ..orderBy([
                OrderingTerm.desc(invoices.invoiceDate),
                OrderingTerm.desc(invoices.createdAt),
              ]))
            .get();
    final lines = <String, List<InvoiceLine>>{};
    for (final row
        in await (db.select(items)
              ..where(
                (l) =>
                    l.practiceId.equals(practiceId) &
                    l.deletedAt.isNull() &
                    (id == null
                        ? const Constant(true)
                        : l.invoiceId.equals(id)),
              )
              ..orderBy([(l) => OrderingTerm.asc(l.position)]))
            .get()) {
      (lines[row.invoiceId] ??= []).add(
        InvoiceLine(
          id: row.id,
          label: row.label,
          unitPrice: Money(row.unitPriceMillimes),
          quantity: row.quantity,
          tooth: row.tooth,
          serviceId: row.serviceId,
          treatmentItemId: row.treatmentItemId,
        ),
      );
    }
    final refused = {
      for (final entry
          in await (db.select(db.syncQueue)..where(
                (q) =>
                    q.entityTable.isIn(['invoices', 'payments']) &
                    q.status.equalsValue(QueueStatus.rejected),
              ))
              .get())
        entry.entityId,
    };
    final paymentRows =
        await (db.select(payments)
              ..where(
                (p) =>
                    p.practiceId.equals(practiceId) &
                    (id == null
                        ? const Constant(true)
                        : p.invoiceId.equals(id)),
              )
              ..orderBy([(p) => OrderingTerm.desc(p.paidAt)]))
            .get();
    final reversed = {
      for (final row in paymentRows)
        if (!refused.contains(row.id)) ?row.reversesId,
    };
    final paid = <String, List<Payment>>{};
    for (final row in paymentRows) {
      (paid[row.invoiceId] ??= []).add(
        Payment(
          id: row.id,
          amount: Money(row.amountMillimes),
          method: PaymentMethod.values.byName(row.method),
          paidAt: row.paidAt,
          receiptNumber: row.receiptNumber,
          reference: row.reference ?? '',
          reversesId: row.reversesId,
          isReversed: reversed.contains(row.id),
          isRefused: refused.contains(row.id),
        ),
      );
    }
    final rate = (await _practice(practiceId).getSingleOrNull())?.vatRateBp;
    return [
      for (final result in rows)
        if (result.readTable(invoices) case final row)
          Invoice(
            id: row.id,
            patientId: row.patientId,
            patientName: result.readTable(db.patients).fullName,
            planId: row.planId,
            number: row.number,
            day: row.invoiceDate,
            isIssued: row.status == 'issued',
            isCancelled: row.status == 'cancelled',
            isRefused: refused.contains(row.id),
            // Of the practice until the server writes the one it used.
            vatRateBp: row.vatRateBp ?? rate ?? 0,
            lines: lines[row.id] ?? const [],
            payments: paid[row.id] ?? const [],
            note: row.note ?? '',
            cancelReason: row.cancelReason ?? '',
          ),
    ];
  }

  SimpleSelectStatement<$PracticesTable, PracticeRow> _practice(String id) =>
      _db.select(_db.practices)..where((p) => p.id.equals(id));

  @override
  Stream<BillingProfile> watchProfile(String practiceId) =>
      _practice(practiceId).watchSingleOrNull().map(
        (row) => BillingProfile(
          name: row?.name ?? '',
          address: [?row?.address, ?row?.region].join(', '),
          phone: row?.phone ?? '',
          taxId: row?.taxId ?? '',
          vatRateBp: row?.vatRateBp ?? 0,
          footer: row?.invoiceFooter ?? '',
        ),
      );

  /// Treatments already on an invoice that counts, other than [except].
  Future<Set<String>> _invoicedCare(String practiceId, {String? except}) async {
    final (invoices, items) = (_db.invoices, _db.invoiceItems);
    final rows =
        await (_db.selectOnly(items).join([
                innerJoin(invoices, invoices.id.equalsExp(items.invoiceId)),
              ])
              ..addColumns([items.treatmentItemId])
              ..where(
                items.practiceId.equals(practiceId) &
                    items.treatmentItemId.isNotNull() &
                    items.deletedAt.isNull() &
                    invoices.deletedAt.isNull() &
                    invoices.status.equals('cancelled').not() &
                    invoices.id.equals(except ?? '').not(),
              ))
            .get();
    return {for (final row in rows) row.read(items.treatmentItemId)!};
  }

  @override
  Future<List<BillableCare>> billableCare(
    String practiceId,
    String patientId,
  ) async {
    final (plans, items) = (_db.treatmentPlans, _db.treatmentItems);
    final invoiced = await _invoicedCare(practiceId);
    final rows =
        await (_db.select(items).join([
                innerJoin(
                  plans,
                  plans.id.equalsExp(items.planId),
                  useColumns: false,
                ),
              ])
              ..where(
                plans.practiceId.equals(practiceId) &
                    plans.patientId.equals(patientId) &
                    plans.deletedAt.isNull() &
                    items.deletedAt.isNull() &
                    items.status.equals('done'),
              )
              ..orderBy([OrderingTerm.asc(items.completedAt)]))
            .get();
    return [
      for (final result in rows)
        if (result.readTable(items) case final row
            when !invoiced.contains(row.id))
          (
            planId: row.planId,
            line: InvoiceLine(
              id: row.id,
              label: row.label,
              unitPrice: Money(row.priceMillimes),
              tooth: row.tooth,
              serviceId: row.serviceId,
              treatmentItemId: row.id,
            ),
          ),
    ];
  }

  @override
  Future<Result<void>> save(
    String practiceId,
    Invoice draft, {
    bool issue = false,
  }) => _write(() async {
    final known = await _invoice(draft.id);
    if (known != null && known.status != 'draft') {
      throw const _Refused(BillingRule.locked);
    }
    if (issue && draft.total.millimes <= 0) {
      throw const _Refused(BillingRule.noLine);
    }
    final invoiced = await _invoicedCare(practiceId, except: draft.id);
    if (draft.lines.any((line) => invoiced.contains(line.treatmentItemId))) {
      throw const _Refused(BillingRule.alreadyInvoiced);
    }

    final invoices = _db.invoices;
    final values = InvoicesCompanion(
      patientId: Value(draft.patientId),
      planId: Value(draft.planId),
      invoiceDate: Value(draft.day),
      note: Value(draft.note.trim().isEmpty ? null : draft.note.trim()),
    );
    if (known == null) {
      await _store.insert(
        invoices,
        values.copyWith(id: Value(draft.id), practiceId: Value(practiceId)),
      );
    } else {
      await _store.update(invoices, draft.id, values);
    }

    final items = _db.invoiceItems;
    final before = {
      for (final row
          in await (_db.select(items)..where(
                (l) => l.invoiceId.equals(draft.id) & l.deletedAt.isNull(),
              ))
              .get())
        row.id,
    };
    for (final (position, line) in draft.lines.indexed) {
      final values = InvoiceItemsCompanion(
        quantity: Value(line.quantity),
        unitPriceMillimes: Value(line.unitPrice.millimes),
        position: Value(position),
      );
      if (before.remove(line.id)) {
        await _store.update(items, line.id, values);
      } else {
        await _store.insert(
          items,
          values.copyWith(
            id: Value(line.id),
            practiceId: Value(practiceId),
            invoiceId: Value(draft.id),
            serviceId: Value(line.serviceId),
            treatmentItemId: Value(line.treatmentItemId),
            label: Value(line.label),
            tooth: Value(line.tooth),
          ),
        );
      }
    }
    for (final id in before) {
      await _store.update(
        items,
        id,
        InvoiceItemsCompanion(deletedAt: Value(_now())),
      );
    }
    if (issue) {
      await _store.update(
        invoices,
        draft.id,
        const InvoicesCompanion(status: Value('issued')),
      );
    }
  });

  @override
  Future<Result<void>> deleteDraft(String id) => _write(() async {
    if ((await _invoice(id))?.status != 'draft') {
      throw const _Refused(BillingRule.locked);
    }
    await _store.update(
      _db.invoices,
      id,
      InvoicesCompanion(deletedAt: Value(_now())),
    );
  });

  @override
  Future<Result<void>> cancel(String id, String reason) => _write(() async {
    final row = await _invoice(id);
    if (row?.status != 'issued') throw const _Refused(BillingRule.locked);
    final invoice = (await _read(row!.practiceId, id: id)).single;
    if (!invoice.paid.isZero) throw const _Refused(BillingRule.hasPayments);
    await _store.update(
      _db.invoices,
      id,
      InvoicesCompanion(
        status: const Value('cancelled'),
        cancelReason: Value(reason.trim()),
      ),
    );
  });

  @override
  Future<Result<void>> pay(
    String practiceId,
    String invoiceId,
    Payment payment,
  ) => _write(() async {
    final invoice = (await _read(practiceId, id: invoiceId)).firstOrNull;
    if (invoice == null || !invoice.isIssued) {
      throw const _Refused(BillingRule.locked);
    }
    if (payment.amount.millimes <= 0 ||
        payment.amount.compareTo(invoice.due) > 0) {
      throw const _Refused(BillingRule.exceedsDue);
    }
    await _insert(practiceId, invoiceId, payment);
  });

  @override
  Future<Result<void>> reverse(
    String practiceId,
    String paymentId, {
    required String id,
  }) => _write(() async {
    final row = await (_db.select(
      _db.payments,
    )..where((p) => p.id.equals(paymentId))).getSingle();
    final invoice = (await _read(practiceId, id: row.invoiceId)).single;
    final payment = invoice.payments.firstWhere((p) => p.id == paymentId);
    if (!payment.canBeReversed) throw const _Refused(BillingRule.locked);
    await _insert(
      practiceId,
      row.invoiceId,
      Payment(
        id: id,
        amount: Money.zero - payment.amount,
        method: payment.method,
        paidAt: _now(),
        reference: payment.reference,
        reversesId: paymentId,
      ),
    );
  });

  Future<void> _insert(String practiceId, String invoiceId, Payment payment) =>
      _store.insert(
        _db.payments,
        PaymentsCompanion.insert(
          id: payment.id,
          practiceId: practiceId,
          invoiceId: invoiceId,
          amountMillimes: payment.amount.millimes,
          method: payment.method.name,
          paidAt: payment.paidAt,
          reference: Value(
            payment.reference.trim().isEmpty ? null : payment.reference.trim(),
          ),
          reversesId: Value(payment.reversesId),
        ),
      );

  Future<InvoiceRow?> _invoice(String id) => (_db.select(
    _db.invoices,
  )..where((i) => i.id.equals(id))).getSingleOrNull();

  Future<Result<void>> _write(Future<void> Function() action) async {
    try {
      await _db.transaction(action);
      return const Ok(null);
    } on _Refused catch (refused) {
      return Err(ValidationFailure(refused.code));
    } on Exception catch (error) {
      return Err(StorageFailure('$error'));
    }
  }
}

class _Refused implements Exception {
  const _Refused(this.code);

  final String code;
}
