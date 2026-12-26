import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/billing/domain/invoice.dart';

/// Codes of the `ValidationFailure`s of this repository.
abstract final class BillingRule {
  static const noLine = 'invoice_without_line';
  static const locked = 'invoice_locked';
  static const alreadyInvoiced = 'care_already_invoiced';
  static const exceedsDue = 'payment_exceeds_due';
  static const hasPayments = 'invoice_has_payments';
}

abstract interface class InvoiceRepository {
  /// The latest first.
  Stream<List<Invoice>> watchAll(String practiceId);

  Stream<BillingProfile> watchProfile(String practiceId);

  /// Finished treatments of the plans of a patient, not invoiced yet.
  Future<List<BillableCare>> billableCare(String practiceId, String patientId);

  /// Creates or changes a draft. With [issue], also locks it: the server then
  /// gives its number, as soon as it is reached.
  Future<Result<void>> save(
    String practiceId,
    Invoice draft, {
    bool issue = false,
  });

  Future<Result<void>> deleteDraft(String id);

  /// Only without payments left.
  Future<Result<void>> cancel(String id, String reason);

  /// Never more than what is due.
  Future<Result<void>> pay(
    String practiceId,
    String invoiceId,
    Payment payment,
  );

  /// Writes the opposite of a payment, under the new [id].
  Future<Result<void>> reverse(
    String practiceId,
    String paymentId, {
    required String id,
  });
}
