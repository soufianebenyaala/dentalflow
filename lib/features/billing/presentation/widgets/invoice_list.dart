import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_select.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_table.dart';
import 'package:dentalflow/features/billing/domain/invoice.dart';
import 'package:dentalflow/features/billing/presentation/billing_labels.dart';
import 'package:dentalflow/features/billing/presentation/cubit/billing_cubit.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Which invoices are listed.
class InvoiceFilters extends StatelessWidget {
  const InvoiceFilters({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<BillingCubit>().state;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: Space.sm,
        children: [
          for (final (value, label) in [
            (null, l10n.invoicesAll),
            (InvoiceState.unpaid, l10n.invoicesUnpaid),
            (InvoiceState.partial, l10n.invoicesPartial),
            (InvoiceState.paid, l10n.invoicesPaid),
            (InvoiceState.draft, l10n.invoicesDraft),
          ])
            DfChip(
              label: label,
              selected: value == state.shown,
              exclusive: true,
              onTap: () => context.read<BillingCubit>().show(value),
            ),
        ],
      ),
    );
  }
}

/// A draft opens in its editor, another invoice in its page.
void openInvoice(BuildContext context, Invoice invoice) => context.go(
  invoice.isDraft ? Routes.editInvoice(invoice.id) : Routes.invoice(invoice.id),
);

/// The invoices as rows, or as a [table]. Only of [patientId] when given.
class InvoiceList extends StatelessWidget {
  const InvoiceList({super.key, this.patientId, this.table = false});

  static const _maxRows = 100;

  final String? patientId;
  final bool table;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<BillingCubit>().state;
    if (state.failed) {
      return DfAlert(
        title: l10n.billingLoadFailed,
        icon: DfIcons.warning,
        tone: DfTone.alert,
      );
    }
    if (state.all == null) return DfListSkeleton(label: l10n.openingData);
    final all = [
      for (final invoice in state.invoices)
        if (patientId == null || invoice.patientId == patientId) invoice,
    ];
    if (all.isEmpty) {
      return DfMessageState(
        icon: DfIcons.document,
        title: l10n.noInvoice,
        body: l10n.noInvoiceBody,
      );
    }
    final rows = all.take(_maxRows).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        if (table)
          DfTable<Invoice>(
            rows: rows,
            onOpen: (invoice) => openInvoice(context, invoice),
            columns: [
              DfColumn(
                label: l10n.invoice,
                flex: 24,
                cell: (context, row) =>
                    Text(l10n.invoiceName(row), style: context.type.titleSmall),
              ),
              DfColumn(
                label: l10n.documentPatient,
                flex: 30,
                cell: (context, row) => Row(
                  spacing: 10,
                  children: [
                    DfInitials(row.patientName),
                    Flexible(child: Text(row.patientName)),
                  ],
                ),
              ),
              DfColumn(
                label: l10n.invoiceDate,
                flex: 18,
                cell: (_, row) =>
                    Text(Dates.dayMonth(row.day, l10n.localeName)),
              ),
              DfColumn(
                label: l10n.total,
                flex: 18,
                end: true,
                cell: (_, row) => Text(l10n.money(row.total)),
              ),
              DfColumn(
                label: l10n.invoiceColumnState,
                flex: 20,
                cell: (_, row) => InvoiceBadge(row),
              ),
            ],
          )
        else
          DfCard(
            padding: const EdgeInsets.symmetric(horizontal: Space.lg),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  for (final (index, invoice) in rows.indexed)
                    DfListRow(
                      title: patientId == null
                          ? invoice.patientName
                          : l10n.invoiceName(invoice),
                      subtitle: [
                        if (patientId == null) l10n.invoiceName(invoice),
                        Dates.dayMonth(invoice.day, l10n.localeName),
                      ].join(l10n.listSeparator),
                      trailing: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        spacing: Space.xs,
                        children: [
                          Text(
                            l10n.money(invoice.total),
                            style: context.type.titleSmall!.copyWith(
                              color: context.colors.text,
                            ),
                          ),
                          InvoiceBadge(invoice),
                        ],
                      ),
                      last: index == rows.length - 1,
                      onTap: () => openInvoice(context, invoice),
                    ),
                ],
              ),
            ),
          ),
        if (rows.length < all.length)
          Text(
            l10n.latestOf(rows.length, all.length),
            style: context.type.bodySmall,
          ),
      ],
    );
  }
}

class InvoiceBadge extends StatelessWidget {
  const InvoiceBadge(this.invoice, {super.key});

  final Invoice invoice;

  @override
  Widget build(BuildContext context) {
    final state = context.l10n.stateOf(invoice);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: 1,
      heightFactor: 1,
      child: DfBadge(label: state.label, icon: state.icon, tone: state.tone),
    );
  }
}
