import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/documents/document_output.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/billing/domain/invoice.dart';
import 'package:dentalflow/features/billing/presentation/billing_labels.dart';
import 'package:dentalflow/features/billing/presentation/billing_pdf.dart';
import 'package:dentalflow/features/billing/presentation/cubit/billing_cubit.dart';
import 'package:dentalflow/features/billing/presentation/widgets/billing_panels.dart';
import 'package:dentalflow/features/billing/presentation/widgets/invoice_list.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// An issued invoice: amounts, treatments and payments.
class InvoiceDetails extends StatelessWidget {
  const InvoiceDetails(
    this.invoice, {
    super.key,
    required this.output,
    this.showsActions = true,
  });

  final Invoice invoice;
  final DocumentOutput output;

  /// False where the page has its own buttons.
  final bool showsActions;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final refused = invoice.payments.any((payment) => payment.isRefused);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Space.xs,
          children: [
            InvoiceBadge(invoice),
            Text(l10n.money(invoice.total), style: context.type.headlineMedium),
            Text(
              [
                isolate(invoice.patientName),
                isolate(l10n.dayText(invoice.day)),
              ].join(l10n.listSeparator),
              style: context.type.bodySmall,
            ),
          ],
        ),
        if (invoice.isRefused)
          DfAlert(
            title: l10n.invoiceRefused,
            body: l10n.invoiceRefusedBody,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          )
        else if (invoice.number == null)
          DfAlert(
            title: l10n.numberPending,
            body: l10n.numberPendingBody,
            icon: DfIcons.clock,
            tone: DfTone.attention,
          ),
        if (refused)
          DfAlert(
            title: l10n.paymentRefused,
            body: l10n.paymentRefusedBody,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          ),
        if (invoice.isCancelled)
          DfAlert(
            title: l10n.stateInvoiceCancelled,
            body: invoice.cancelReason,
            icon: DfIcons.close,
          )
        else
          DfCard(
            padding: const EdgeInsets.all(Space.lg),
            child: Column(
              spacing: Space.md,
              children: [
                Row(
                  children: [
                    for (final (label, amount, color) in [
                      (l10n.amountPaid, invoice.paid, c.text),
                      (
                        l10n.amountDue,
                        invoice.due,
                        invoice.isOpen ? c.onAttention : c.text,
                      ),
                    ])
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(label, style: context.type.bodySmall),
                            Text(
                              l10n.money(amount),
                              style: context.type.titleMedium!.copyWith(
                                color: color,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                ExcludeSemantics(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: invoice.total.isZero
                          ? 0
                          : invoice.paid.millimes / invoice.total.millimes,
                      minHeight: 7,
                      color: c.accent,
                      backgroundColor: c.quiet,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (showsActions) InvoiceActions(invoice, output: output),
        Text(l10n.invoicedCare, style: context.type.titleMedium),
        DfCard(
          padding: const EdgeInsets.symmetric(horizontal: Space.lg),
          child: Column(
            children: [
              for (final line in invoice.lines)
                DfListRow(
                  title: line.label,
                  subtitle: switch ([
                    if (line.tooth case final tooth?)
                      l10n.toothNumber('$tooth'),
                    if (line.quantity > 1)
                      '${line.quantity} × ${l10n.money(line.unitPrice)}',
                  ].join(l10n.listSeparator)) {
                    '' => null,
                    final text => text,
                  },
                  trailing: Text(
                    l10n.money(line.total),
                    style: context.type.titleSmall!.copyWith(color: c.text),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.md),
                child: AmountRow(
                  label: l10n.vatLabel(invoice.vatRateBp),
                  amount: invoice.vat,
                ),
              ),
            ],
          ),
        ),
        if (invoice.note.isNotEmpty)
          Text(invoice.note, style: context.type.bodyMedium),
        if (invoice.payments.isNotEmpty) ...[
          Text(l10n.paymentsTitle, style: context.type.titleMedium),
          DfCard(
            padding: const EdgeInsets.symmetric(horizontal: Space.lg),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  for (final (index, payment) in invoice.payments.indexed)
                    _PaymentRow(
                      payment,
                      last: index == invoice.payments.length - 1,
                    ),
                ],
              ),
            ),
          ),
        ],
        if (invoice.isIssued)
          DfButton(
            label: l10n.cancelInvoice,
            kind: DfButtonKind.ghost,
            onPressed: () => showCancelInvoice(context, invoice),
          ),
      ],
    );
  }
}

class _PaymentRow extends StatelessWidget {
  const _PaymentRow(this.payment, {required this.last});

  final Payment payment;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final struck = payment.isReversed || payment.isRefused;
    return DfListRow(
      icon: DfIcons.card,
      title: payment.isReversal
          ? l10n.reversal
          : l10n.methodName(payment.method),
      subtitle: payment.isRefused
          ? l10n.stateRefused
          : l10n.paidAtText(payment.paidAt),
      last: last,
      onTap: payment.isRefused || payment.isReversal
          ? null
          : () => context.go(Routes.payment(payment.id)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: Space.xs,
        children: [
          Text(
            l10n.money(payment.amount),
            style: context.type.titleSmall!.copyWith(
              color: context.colors.text,
              decoration: struck ? TextDecoration.lineThrough : null,
            ),
          ),
          if (payment.canBeReversed)
            DfIconButton(
              icon: DfIcons.close,
              label: l10n.reversePayment,
              color: context.colors.secondary,
              onPressed: () => showReversal(context, payment),
            ),
        ],
      ),
    );
  }
}

/// Take a payment, print or send.
class InvoiceActions extends StatelessWidget {
  const InvoiceActions(this.invoice, {super.key, required this.output});

  final Invoice invoice;
  final DocumentOutput output;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final hasNumber = invoice.number != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.sm,
      children: [
        if (invoice.isOpen)
          DfButton(
            label: l10n.recordPayment,
            icon: DfIcons.card,
            size: DfButtonSize.large,
            onPressed: () => showPayment(context, invoice),
          ),
        Row(
          spacing: Space.sm,
          children: [
            Expanded(
              child: DfButton(
                label: l10n.print,
                icon: DfIcons.printer,
                kind: DfButtonKind.secondary,
                onPressed: hasNumber
                    ? () => sendInvoice(context, invoice, output, print: true)
                    : null,
              ),
            ),
            Expanded(
              child: DfButton(
                label: l10n.pdf,
                icon: DfIcons.download,
                kind: DfButtonKind.secondary,
                onPressed: hasNumber
                    ? () => sendInvoice(context, invoice, output, print: false)
                    : null,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

Future<void> sendInvoice(
  BuildContext context,
  Invoice invoice,
  DocumentOutput output, {
  required bool print,
}) async {
  final l10n = context.l10n;
  final profile = context.read<BillingCubit>().state.profile;
  final bytes = await invoicePdf(
    invoice,
    profile,
    l10n,
    bundle: DefaultAssetBundle.of(context),
  );
  final worked = print
      ? await output.printPdf(bytes, invoice.number!)
      : await output.sharePdf(bytes, invoice.number!);
  if (!worked && context.mounted) {
    showDfToast(context, print ? l10n.printFailed : l10n.exportFailed);
  }
}
