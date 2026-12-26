import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/documents/document_output.dart';
import 'package:dentalflow/core/utils/csv.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/billing/presentation/billing_csv.dart';
import 'package:dentalflow/features/billing/presentation/billing_labels.dart';
import 'package:dentalflow/features/billing/presentation/cubit/billing_cubit.dart';
import 'package:dentalflow/features/billing/presentation/widgets/billing_panels.dart';
import 'package:dentalflow/features/billing/presentation/widgets/invoice_details.dart';
import 'package:dentalflow/features/billing/presentation/widgets/invoice_list.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The invoices. A wide window shows one beside the others.
class InvoicesPage extends StatelessWidget {
  const InvoicesPage({super.key, required this.output, this.invoiceId});

  static const _wide = 960.0;

  final DocumentOutput output;
  final String? invoiceId;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= _wide;
      return invoiceId != null && !wide
          ? BackTo(() => context.go(Routes.invoices), child: _single(context))
          : _list(context, wide: wide);
    },
  );

  Future<void> _export(BuildContext context) async {
    final l10n = context.l10n;
    final worked = await output.shareFile(
      BillingCsv.invoices(l10n, context.read<BillingCubit>().state.invoices),
      '${l10n.navInvoices}.csv',
      Csv.mimeType,
    );
    if (!worked && context.mounted) showDfToast(context, l10n.exportFailed);
  }

  Widget _list(BuildContext context, {required bool wide}) {
    final l10n = context.l10n;
    final state = context.watch<BillingCubit>().state;
    final desktop = Breakpoint.isDesktop(context);
    void create() => context.go(Routes.newInvoice());
    final selected =
        state.find(invoiceId) ??
        state.invoices.where((invoice) => !invoice.isDraft).firstOrNull;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        if (desktop) _Figures(state) else _ToCollect(state),
        const InvoiceFilters(),
        InvoiceList(table: desktop),
      ],
    );
    return DfPage(
      title: l10n.navInvoices,
      actions: [
        if (desktop) ...[
          DfButton(
            label: l10n.exportFile,
            icon: DfIcons.download,
            kind: DfButtonKind.secondary,
            onPressed: () => _export(context),
          ),
          DfButton(
            label: l10n.createAnInvoice,
            icon: DfIcons.plus,
            onPressed: create,
          ),
        ] else
          DfIconButton(
            icon: DfIcons.plus,
            label: l10n.createAnInvoice,
            filled: true,
            onPressed: create,
          ),
      ],
      child: wide && selected != null && !selected.isDraft
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.xl,
              children: [
                Expanded(child: content),
                SizedBox(
                  width: 360,
                  child: DfCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: Space.sm,
                      children: [
                        Text(
                          l10n.invoiceName(selected),
                          style: context.type.titleLarge,
                        ),
                        InvoiceDetails(
                          selected,
                          key: ValueKey(selected.id),
                          output: output,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            )
          : content,
    );
  }

  Widget _single(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<BillingCubit>().state;
    final invoice = state.find(invoiceId);
    final parent = (
      label: l10n.navInvoices,
      current: invoice == null ? l10n.invoice : l10n.invoiceName(invoice),
      onOpen: () => context.go(Routes.invoices),
    );
    if (invoice == null) {
      return DfPage(
        title: l10n.invoice,
        parent: parent,
        child: state.all == null && !state.failed
            ? DfListSkeleton(label: l10n.openingData)
            : DfMessageState(
                icon: DfIcons.search,
                title: l10n.invoiceMissing,
                body: l10n.invoiceMissingBody,
              ),
      );
    }
    return DfPage(
      title: l10n.invoiceName(invoice),
      parent: parent,
      scrollable: false,
      actions: [
        if (invoice.number != null) ...[
          DfIconButton(
            icon: DfIcons.download,
            label: l10n.pdf,
            outlined: true,
            onPressed: () =>
                sendInvoice(context, invoice, output, print: false),
          ),
          DfIconButton(
            icon: DfIcons.printer,
            label: l10n.print,
            outlined: true,
            onPressed: () => sendInvoice(context, invoice, output, print: true),
          ),
        ],
      ],
      child: Column(
        spacing: Space.md,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: InvoiceDetails(
                invoice,
                output: output,
                showsActions: false,
              ),
            ),
          ),
          if (invoice.isOpen)
            SafeArea(
              top: false,
              child: DfButton(
                label: l10n.recordPayment,
                icon: DfIcons.card,
                size: DfButtonSize.large,
                expand: true,
                onPressed: () => showPayment(context, invoice),
              ),
            ),
        ],
      ),
    );
  }
}

class _ToCollect extends StatelessWidget {
  const _ToCollect(this.state);

  final BillingState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return DfCard(
      padding: const EdgeInsets.all(Space.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.toCollect, style: context.type.bodySmall),
          Text(l10n.money(state.toCollect), style: context.type.headlineMedium),
          Text(
            l10n.openInvoices(state.open.length),
            style: context.type.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _Figures extends StatelessWidget {
  const _Figures(this.state);

  final BillingState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final month = state.issuedThisMonth;
    final today = state.paymentsOf(BillingPeriod.today);
    return DfCard(
      padding: const EdgeInsets.all(Space.lg),
      child: Row(
        spacing: Space.lg,
        children: [
          for (final (label, amount, count) in [
            (
              l10n.invoicedThisMonth,
              month.fold(Money.zero, (sum, i) => sum + i.total),
              l10n.invoiceCount(month.length),
            ),
            (
              l10n.toCollect,
              state.toCollect,
              l10n.openInvoices(state.open.length),
            ),
            (
              l10n.collectedToday,
              sumOf(today),
              l10n.paymentCount(today.length),
            ),
          ])
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: context.type.bodySmall),
                  Text(
                    amount.format(l10n.localeName, compact: true),
                    style: context.type.titleLarge,
                  ),
                  Text(count, style: context.type.bodySmall),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The invoices in the record of a patient.
class PatientInvoices extends StatelessWidget {
  const PatientInvoices(this.patientId, {super.key});

  final String patientId;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Space.lg,
    children: [
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: DfButton(
          label: context.l10n.createAnInvoice,
          icon: DfIcons.plus,
          onPressed: () => context.go(Routes.newInvoice(patientId: patientId)),
        ),
      ),
      InvoiceList(patientId: patientId),
    ],
  );
}
