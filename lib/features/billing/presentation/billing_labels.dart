import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/billing/domain/invoice.dart';
import 'package:dentalflow/features/billing/domain/invoice_repository.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:intl/intl.dart';

extension BillingLabels on AppLocalizations {
  String money(Money amount) => amount.format(localeName);

  /// Its number, or why it has none.
  String invoiceName(Invoice invoice) => switch (invoice) {
    Invoice(:final number?) => isolateLtr(number),
    Invoice(isDraft: true) => stateDraft,
    _ => numberPending,
  };

  String vatLabel(int rateBp) =>
      vatIncluded(NumberFormat('0.##', localeName).format(rateBp / 100));

  String methodName(PaymentMethod method) => switch (method) {
    PaymentMethod.cash => methodCash,
    PaymentMethod.card => methodCard,
    PaymentMethod.cheque => methodCheque,
    PaymentMethod.transfer => methodTransfer,
  };

  /// "11/01/2027, 10:12", on the clock of the device.
  String paidAtText(DateTime paidAt) {
    final at = paidAt.toLocal();
    return isolateLtr(
      '${DateFormat('dd/MM/yyyy').format(at)}, '
      '${DateFormat('HH:mm').format(at)}',
    );
  }

  String timeText(DateTime paidAt) =>
      isolateLtr(DateFormat('HH:mm').format(paidAt.toLocal()));

  String dayText(DateTime day) => Dates.long(day, localeName);

  ({String label, DfIcons icon, DfTone tone}) stateOf(Invoice invoice) =>
      invoice.isRefused
      ? (label: stateRefused, icon: DfIcons.warning, tone: DfTone.alert)
      : switch (invoice.state) {
          InvoiceState.draft => (
            label: stateDraft,
            icon: DfIcons.edit,
            tone: DfTone.quiet,
          ),
          InvoiceState.unpaid => (
            label: stateUnpaid,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          ),
          InvoiceState.partial => (
            label: statePartial,
            icon: DfIcons.clock,
            tone: DfTone.attention,
          ),
          InvoiceState.paid => (
            label: statePaid,
            icon: DfIcons.check,
            tone: DfTone.positive,
          ),
          InvoiceState.cancelled => (
            label: stateInvoiceCancelled,
            icon: DfIcons.close,
            tone: DfTone.quiet,
          ),
        };

  String billingFailure(Failure failure) => switch (failure) {
    ValidationFailure(code: BillingRule.noLine) => invoiceNeedsLine,
    ValidationFailure(code: BillingRule.alreadyInvoiced) => careAlreadyInvoiced,
    ValidationFailure(code: BillingRule.exceedsDue) => exceedsDue,
    ValidationFailure(code: BillingRule.hasPayments) => reverseFirst,
    _ => errorStorage,
  };
}
