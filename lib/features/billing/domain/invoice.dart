import 'package:dentalflow/core/utils/money.dart';
import 'package:equatable/equatable.dart';

enum PaymentMethod { cash, card, cheque, transfer }

enum InvoiceState { draft, unpaid, partial, paid, cancelled }

class InvoiceLine extends Equatable {
  const InvoiceLine({
    required this.id,
    required this.label,
    required this.unitPrice,
    this.quantity = 1,
    this.tooth,
    this.serviceId,
    this.treatmentItemId,
  });

  static const maxQuantity = 999;

  final String id;
  final String label;
  final Money unitPrice;
  final int quantity;

  /// Its international number.
  final int? tooth;
  final String? serviceId;

  /// The finished treatment of a plan that this line invoices.
  final String? treatmentItemId;

  Money get total => unitPrice * quantity;

  InvoiceLine copyWith({int? quantity, Money? unitPrice}) => InvoiceLine(
    id: id,
    label: label,
    unitPrice: unitPrice ?? this.unitPrice,
    quantity: quantity ?? this.quantity,
    tooth: tooth,
    serviceId: serviceId,
    treatmentItemId: treatmentItemId,
  );

  @override
  List<Object?> get props => [
    id,
    label,
    unitPrice,
    quantity,
    tooth,
    serviceId,
    treatmentItemId,
  ];
}

/// Never changed once recorded. A mistake is corrected by a reversal, a payment
/// of the opposite amount.
class Payment extends Equatable {
  const Payment({
    required this.id,
    required this.amount,
    required this.method,
    required this.paidAt,
    this.receiptNumber,
    this.reference = '',
    this.reversesId,
    this.isReversed = false,
    this.isRefused = false,
  });

  final String id;
  final Money amount;
  final PaymentMethod method;
  final DateTime paidAt;

  /// Given by the server.
  final String? receiptNumber;

  /// Of a cheque or a transfer.
  final String reference;
  final String? reversesId;
  final bool isReversed;

  /// The server did not take it, for example because the invoice was already
  /// paid on another device. It does not count.
  final bool isRefused;

  bool get isReversal => reversesId != null;
  bool get canBeReversed => !isReversal && !isReversed && !isRefused;

  @override
  List<Object?> get props => [
    id,
    amount,
    method,
    paidAt,
    receiptNumber,
    reference,
    reversesId,
    isReversed,
    isRefused,
  ];
}

class Invoice extends Equatable {
  const Invoice({
    required this.id,
    required this.patientId,
    required this.day,
    this.patientName = '',
    this.planId,
    this.number,
    this.isIssued = false,
    this.isCancelled = false,
    this.isRefused = false,
    this.vatRateBp = 0,
    this.lines = const [],
    this.payments = const [],
    this.note = '',
    this.cancelReason = '',
  });

  final String id;
  final String patientId;
  final String patientName;
  final String? planId;

  /// Given by the server when the invoice reaches it.
  final String? number;
  final DateTime day;
  final bool isIssued;
  final bool isCancelled;

  /// The server refused to issue it.
  final bool isRefused;

  /// In hundredths of a percent.
  final int vatRateBp;
  final List<InvoiceLine> lines;

  /// The latest first.
  final List<Payment> payments;
  final String note;
  final String cancelReason;

  bool get isDraft => !isIssued && !isCancelled;

  Money get total => lines.fold(Money.zero, (sum, line) => sum + line.total);

  /// The part of the total that is tax: prices include it.
  Money get vat => vatIn(total, vatRateBp);

  static Money vatIn(Money total, int rateBp) =>
      Money((total.millimes * rateBp / (10000 + rateBp)).round());

  Money get paid => payments.fold(
    Money.zero,
    (sum, payment) => payment.isRefused ? sum : sum + payment.amount,
  );

  /// Left to pay. Zero for a draft or a cancelled invoice.
  Money get due => isIssued ? total - paid : Money.zero;

  bool get isOpen =>
      state == InvoiceState.unpaid || state == InvoiceState.partial;

  InvoiceState get state => switch (this) {
    _ when isCancelled => InvoiceState.cancelled,
    _ when !isIssued => InvoiceState.draft,
    _ when due.millimes <= 0 => InvoiceState.paid,
    _ when paid.millimes > 0 => InvoiceState.partial,
    _ => InvoiceState.unpaid,
  };

  Invoice copyWith({
    String? patientId,
    String? Function()? planId,
    DateTime? day,
    List<InvoiceLine>? lines,
    String? note,
  }) => Invoice(
    id: id,
    patientId: patientId ?? this.patientId,
    patientName: patientName,
    planId: planId == null ? this.planId : planId(),
    number: number,
    day: day ?? this.day,
    isIssued: isIssued,
    isCancelled: isCancelled,
    isRefused: isRefused,
    vatRateBp: vatRateBp,
    lines: lines ?? this.lines,
    payments: payments,
    note: note ?? this.note,
    cancelReason: cancelReason,
  );

  @override
  List<Object?> get props => [
    id,
    patientId,
    patientName,
    planId,
    number,
    day,
    isIssued,
    isCancelled,
    isRefused,
    vatRateBp,
    lines,
    payments,
    note,
    cancelReason,
  ];
}

/// Who writes the invoices.
class BillingProfile extends Equatable {
  const BillingProfile({
    this.name = '',
    this.address = '',
    this.phone = '',
    this.taxId = '',
    this.vatRateBp = 0,
    this.footer = '',
  });

  final String name;
  final String address;
  final String phone;
  final String taxId;
  final int vatRateBp;

  /// Printed at the bottom of invoices.
  final String footer;

  @override
  List<Object?> get props => [name, address, phone, taxId, vatRateBp, footer];
}

/// A finished treatment that no invoice has yet.
typedef BillableCare = ({InvoiceLine line, String planId});
