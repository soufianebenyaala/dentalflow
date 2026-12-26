import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/database/tables/sync.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/billing/data/local_invoice_repository.dart';
import 'package:dentalflow/features/billing/domain/invoice.dart';
import 'package:dentalflow/features/billing/domain/invoice_repository.dart';
import 'package:dentalflow/features/patients/data/local_patient_repository.dart';
import 'package:dentalflow/features/treatments/data/local_treatment_repository.dart';
import 'package:dentalflow/features/treatments/domain/treatment_plan.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import '../../support/offline_account.dart';
import '../../support/sync_harness.dart';

void main() {
  late OfflineAccount account;
  late LocalInvoiceRepository invoices;
  late LocalTreatmentRepository treatments;
  final now = DateTime.utc(2027, 1, 11, 9, 12);

  setUp(() async {
    account = await OfflineAccount.open();
    invoices = LocalInvoiceRepository(account.workspace, now: () => now);
    treatments = LocalTreatmentRepository(account.workspace, now: () => now);
    await account.addPatient('p1', 'Amira Ben Salah');
    await account.db
        .into(account.db.practices)
        .insertOnConflictUpdate(
          PracticesCompanion.insert(
            id: practiceId,
            name: 'Cabinet El Menzah',
            vatRateBp: const Value(700),
          ),
        );
  });
  tearDown(() => account.close());

  Invoice draft(String id, {List<InvoiceLine>? lines, String? planId}) =>
      Invoice(
        id: id,
        patientId: 'p1',
        planId: planId,
        day: DateTime.utc(2027, 1, 11),
        lines:
            lines ??
            [
              InvoiceLine(
                id: '$id-1',
                label: 'Composite',
                unitPrice: const Money(120000),
              ),
              InvoiceLine(
                id: '$id-2',
                label: 'Détartrage',
                unitPrice: const Money(80000),
              ),
              InvoiceLine(
                id: '$id-3',
                label: 'Panoramique',
                unitPrice: const Money(35000),
              ),
            ],
      );
  Payment payment(String id, int millimes) => Payment(
    id: id,
    amount: Money(millimes),
    method: PaymentMethod.cash,
    paidAt: now,
  );
  Future<Invoice> read(String id) async =>
      (await invoices.watchAll(practiceId).first).firstWhere(
        (invoice) => invoice.id == id,
      );
  String? codeOf(Result<void> result) => switch (result) {
    Err(failure: ValidationFailure(:final code)) => code,
    _ => null,
  };

  test('a draft changes until it is issued, without a number', () async {
    await invoices.save(practiceId, draft('i'));
    expect((await read('i')).state, InvoiceState.draft);
    expect((await read('i')).due, Money.zero);

    final lines = draft('i').lines;
    await invoices.save(
      practiceId,
      draft('i', lines: [lines[2], lines[0].copyWith(quantity: 2)]),
      issue: true,
    );
    final issued = await read('i');
    expect(issued.state, InvoiceState.unpaid);
    expect(issued.number, isNull);
    expect(issued.lines.map((l) => (l.label, l.quantity)), [
      ('Panoramique', 1),
      ('Composite', 2),
    ]);
    expect(issued.total, const Money(275000));
    expect(
      codeOf(await invoices.save(practiceId, draft('i'))),
      BillingRule.locked,
    );
    expect(codeOf(await invoices.deleteDraft('i')), BillingRule.locked);
  });

  test('VAT is inside the price', () async {
    await invoices.save(practiceId, draft('i'), issue: true);
    final issued = await read('i');
    expect(issued.total, const Money(235000));
    expect(issued.vat, const Money(15374));
  });

  test('an empty invoice is not issued', () async {
    expect(
      codeOf(
        await invoices.save(practiceId, draft('i', lines: []), issue: true),
      ),
      BillingRule.noLine,
    );
    expect(await invoices.watchAll(practiceId).first, isEmpty);
  });

  test('payments: partial, never too much, reversed, then cancelled', () async {
    await invoices.save(practiceId, draft('i'), issue: true);
    Future<Result<void>> pay(String id, int amount) =>
        invoices.pay(practiceId, 'i', payment(id, amount));

    expect(await pay('a', 100000), isA<Ok<void>>());
    expect((await read('i')).state, InvoiceState.partial);
    expect((await read('i')).due, const Money(135000));
    expect(codeOf(await pay('b', 135001)), BillingRule.exceedsDue);
    expect(codeOf(await pay('b', 0)), BillingRule.exceedsDue);
    await pay('b', 135000);
    expect((await read('i')).state, InvoiceState.paid);

    expect(codeOf(await invoices.cancel('i', 'x')), BillingRule.hasPayments);
    await invoices.reverse(practiceId, 'a', id: 'a-');
    await invoices.reverse(practiceId, 'b', id: 'b-');
    expect(
      codeOf(await invoices.reverse(practiceId, 'a', id: 'again')),
      BillingRule.locked,
    );
    expect((await read('i')).state, InvoiceState.unpaid);
    expect((await read('i')).payments, hasLength(4));
    await invoices.cancel('i', 'Erreur');
    expect((await read('i')).state, InvoiceState.cancelled);
    expect(codeOf(await pay('c', 1000)), BillingRule.locked);
  });

  test('a payment the server refused does not count', () async {
    await invoices.save(practiceId, draft('i'), issue: true);
    await invoices.pay(practiceId, 'i', payment('a', 100000));
    await (account.db.update(account.db.syncQueue)
          ..where((q) => q.entityId.equals('a')))
        .write(const SyncQueueCompanion(status: Value(QueueStatus.rejected)));
    final invoice = await read('i');
    expect(invoice.payments.single.isRefused, isTrue);
    expect(invoice.due, const Money(235000));
    final patients = LocalPatientRepository(
      account.workspace,
      newId: () => 'n',
      now: () => now,
    );
    expect(
      (await patients.watchAll(practiceId).first).single.balance,
      const Money(235000),
    );
  });

  test('a finished treatment is invoiced once, until cancelled', () async {
    await treatments.createPlan(
      practiceId,
      id: 'plan',
      patientId: 'p1',
      title: 'Plan',
    );
    for (final id in ['t1', 't2']) {
      await treatments.addItem(
        practiceId,
        'plan',
        TreatmentItem(id: id, label: id, price: const Money(90000)),
      );
    }
    expect(await invoices.billableCare(practiceId, 'p1'), isEmpty);
    await treatments.changeItemStatus(practiceId, 't1', ItemStatus.done);
    final care = (await invoices.billableCare(practiceId, 'p1')).single;
    expect((care.planId, care.line.treatmentItemId), ('plan', 't1'));

    InvoiceLine line(String id) => InvoiceLine(
      id: id,
      label: 't1',
      unitPrice: const Money(90000),
      treatmentItemId: 't1',
    );
    await invoices.save(
      practiceId,
      draft('i', lines: [line('l1')], planId: 'plan'),
      issue: true,
    );
    expect(await invoices.billableCare(practiceId, 'p1'), isEmpty);
    expect(
      codeOf(await invoices.save(practiceId, draft('j', lines: [line('l2')]))),
      BillingRule.alreadyInvoiced,
    );
    await invoices.pay(practiceId, 'i', payment('a', 40000));
    expect(
      (await treatments.watchPlans(practiceId).first).single.paid,
      const Money(40000),
    );
    await invoices.reverse(practiceId, 'a', id: 'a-');
    await invoices.cancel('i', 'Erreur');
    expect(await invoices.billableCare(practiceId, 'p1'), hasLength(1));
  });
}
