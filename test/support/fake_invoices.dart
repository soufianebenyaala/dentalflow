import 'dart:async';

import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/billing/domain/invoice.dart';
import 'package:dentalflow/features/billing/domain/invoice_repository.dart';

const designProfile = BillingProfile(
  name: 'Cabinet dentaire El Menzah',
  address: '12 rue des Orangers, El Menzah, Tunis',
  phone: '71 000 000',
  taxId: '1234567/A/M/000',
  vatRateBp: 700,
  footer: 'Merci de votre confiance.',
);

Invoice _invoice(
  int number,
  String patient,
  int day,
  int dinars, {
  List<InvoiceLine>? lines,
  List<Payment> payments = const [],
}) => Invoice(
  id: 'f$number',
  patientId: patient == 'Amira Ben Salah' ? 'amira' : 'p$number',
  patientName: patient,
  number: 'FAC-2027-0${'$number'.padLeft(2, '0')}',
  day: DateTime.utc(2027, 1, day),
  isIssued: true,
  vatRateBp: 700,
  lines:
      lines ??
      [
        InvoiceLine(
          id: 'l$number',
          label: 'Soin',
          unitPrice: Money(dinars * 1000),
        ),
      ],
  payments: payments,
);

Payment _payment(
  String id,
  int dinars,
  PaymentMethod method,
  DateTime at,
  int receipt,
) => Payment(
  id: id,
  amount: Money(dinars * 1000),
  method: method,
  paidAt: at,
  receiptNumber: 'REC-2027-0$receipt',
);

/// Morning of the invoices of the design.
final designDay = DateTime(2027, 1, 11, 10, 24);

final designInvoices = [
  _invoice(
    14,
    'Amira Ben Salah',
    11,
    235,
    lines: const [
      InvoiceLine(
        id: 'l1',
        label: 'Obturation composite',
        tooth: 16,
        unitPrice: Money(120000),
      ),
      InvoiceLine(id: 'l2', label: 'Détartrage', unitPrice: Money(80000)),
      InvoiceLine(
        id: 'l3',
        label: 'Radiographie panoramique',
        unitPrice: Money(35000),
      ),
    ],
    payments: [
      _payment(
        'pay',
        100,
        PaymentMethod.cash,
        DateTime(2027, 1, 11, 10, 12),
        31,
      ),
    ],
  ),
  _invoice(13, 'Hedi Chaabane', 8, 420),
  _invoice(12, 'Walid Mejri', 7, 310),
  _invoice(11, 'Rim Ayari', 6, 60),
  _invoice(
    10,
    'Mohamed Trabelsi',
    5,
    90,
    payments: [
      _payment(
        'pay2',
        90,
        PaymentMethod.cash,
        DateTime(2027, 1, 5, 15, 20),
        28,
      ),
    ],
  ),
  _invoice(
    9,
    'Salma Bouazizi',
    4,
    80,
    payments: [
      _payment(
        'pay3',
        80,
        PaymentMethod.transfer,
        DateTime(2027, 1, 4, 11, 5),
        27,
      ),
    ],
  ),
];

class FakeInvoices implements InvoiceRepository {
  FakeInvoices({List<Invoice> all = const [], this.billable = const []})
    : all = [...all];

  List<Invoice> all;
  List<BillableCare> billable;
  Result<void> answer = const Ok(null);
  final _changes = StreamController<void>.broadcast();

  @override
  Stream<List<Invoice>> watchAll(String practiceId) => Stream.multi((listener) {
    void send() => listener.add(all);
    send();
    final subscription = _changes.stream.listen((_) => send());
    listener.onCancel = () async => unawaited(subscription.cancel());
  });

  @override
  Stream<BillingProfile> watchProfile(String practiceId) =>
      Stream.multi((listener) => listener.add(designProfile));

  @override
  Future<List<BillableCare>> billableCare(
    String practiceId,
    String patientId,
  ) async => patientId == 'amira' ? billable : const [];

  Result<void> _write(void Function() action) {
    if (answer is Ok) {
      action();
      _changes.add(null);
    }
    return answer;
  }

  void _replace(String id, Invoice Function(Invoice invoice) change) =>
      all = [for (final i in all) i.id == id ? change(i) : i];

  @override
  Future<Result<void>> save(
    String practiceId,
    Invoice draft, {
    bool issue = false,
  }) async => _write(() {
    final saved = Invoice(
      id: draft.id,
      patientId: draft.patientId,
      patientName: 'Amira Ben Salah',
      planId: draft.planId,
      day: draft.day,
      isIssued: issue,
      vatRateBp: 700,
      lines: draft.lines,
      note: draft.note,
    );
    all = [saved, ...all.where((i) => i.id != draft.id)];
  });

  @override
  Future<Result<void>> deleteDraft(String id) async =>
      _write(() => all = [...all.where((i) => i.id != id)]);

  @override
  Future<Result<void>> cancel(String id, String reason) async => _write(
    () => _replace(
      id,
      (i) => Invoice(
        id: i.id,
        patientId: i.patientId,
        patientName: i.patientName,
        number: i.number,
        day: i.day,
        isCancelled: true,
        vatRateBp: i.vatRateBp,
        lines: i.lines,
        payments: i.payments,
        cancelReason: reason,
      ),
    ),
  );

  void _addPayment(String invoiceId, Payment payment) => _replace(
    invoiceId,
    (i) => Invoice(
      id: i.id,
      patientId: i.patientId,
      patientName: i.patientName,
      number: i.number,
      day: i.day,
      isIssued: true,
      vatRateBp: i.vatRateBp,
      lines: i.lines,
      payments: [payment, ...i.payments],
    ),
  );

  @override
  Future<Result<void>> pay(
    String practiceId,
    String invoiceId,
    Payment payment,
  ) async => _write(() => _addPayment(invoiceId, payment));

  @override
  Future<Result<void>> reverse(
    String practiceId,
    String paymentId, {
    required String id,
  }) async => _write(() {
    final invoice = all.firstWhere(
      (i) => i.payments.any((p) => p.id == paymentId),
    );
    final payment = invoice.payments.firstWhere((p) => p.id == paymentId);
    _addPayment(
      invoice.id,
      Payment(
        id: id,
        amount: Money.zero - payment.amount,
        method: payment.method,
        paidAt: payment.paidAt,
        reversesId: paymentId,
      ),
    );
  });
}
