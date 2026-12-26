import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/documents/document_output.dart';
import 'package:dentalflow/core/utils/csv.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_choice.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_select.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_table.dart';
import 'package:dentalflow/features/billing/domain/invoice.dart';
import 'package:dentalflow/features/billing/presentation/billing_csv.dart';
import 'package:dentalflow/features/billing/presentation/billing_labels.dart';
import 'package:dentalflow/features/billing/presentation/cubit/billing_cubit.dart';
import 'package:dentalflow/features/billing/presentation/widgets/billing_panels.dart';
import 'package:dentalflow/features/billing/presentation/widgets/receipt_view.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The payments. A wide window shows the receipt beside them.
class PaymentsPage extends StatelessWidget {
  const PaymentsPage({super.key, required this.output, this.paymentId});

  static const _wide = 960.0;
  static const _maxRows = 100;
  static const _maxOpen = 5;

  final DocumentOutput output;
  final String? paymentId;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= _wide;
      if (paymentId != null && !wide) {
        return BackTo(
          () => context.go(Routes.payments),
          child: _single(context),
        );
      }
      return Breakpoint.isDesktop(context)
          ? _table(context, wide: wide)
          : _mobile(context);
    },
  );

  Widget? _status(BuildContext context, BillingState state) {
    final l10n = context.l10n;
    if (state.failed) {
      return DfAlert(
        title: l10n.billingLoadFailed,
        icon: DfIcons.warning,
        tone: DfTone.alert,
      );
    }
    return state.all == null ? DfListSkeleton(label: l10n.openingData) : null;
  }

  Widget _mobile(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<BillingCubit>().state;
    final labels = {
      BillingPeriod.today: l10n.periodToday,
      BillingPeriod.week: l10n.periodWeek,
      BillingPeriod.month: l10n.periodMonth,
    };
    final entries = state.paymentsOf(state.period);
    final open = state.open;
    return DfPage(
      title: l10n.navPayments,
      child:
          _status(context, state) ??
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.lg,
            children: [
              DfSegments<BillingPeriod>(
                value: state.period,
                options: labels,
                onChanged: context.read<BillingCubit>().showPeriod,
              ),
              DfCard(
                padding: const EdgeInsets.all(Space.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.money(sumOf(entries)),
                      style: context.type.headlineMedium,
                    ),
                    Text(
                      l10n.paymentCount(entries.length),
                      style: context.type.bodySmall,
                    ),
                  ],
                ),
              ),
              if (entries.isEmpty)
                DfMessageState(
                  icon: DfIcons.card,
                  title: l10n.noPayment,
                  body: l10n.noPaymentBody,
                )
              else ...[
                Text(labels[state.period]!, style: context.type.titleMedium),
                _rows([
                  for (final (index, entry) in entries.take(_maxRows).indexed)
                    DfListRow(
                      icon: DfIcons.card,
                      title: entry.invoice.patientName,
                      subtitle: [
                        if (entry.payment.isReversal)
                          l10n.reversal
                        else
                          l10n.methodName(entry.payment.method),
                        if (state.period == BillingPeriod.today)
                          l10n.timeText(entry.payment.paidAt)
                        else
                          l10n.paidAtText(entry.payment.paidAt),
                      ].join(l10n.listSeparator),
                      trailing: _amount(context, entry.payment.amount),
                      last: index == entries.take(_maxRows).length - 1,
                      onTap: entry.payment.isReversal
                          ? null
                          : () => context.go(Routes.payment(entry.payment.id)),
                    ),
                ]),
              ],
              if (open.isNotEmpty) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.unpaidBalances,
                        style: context.type.titleMedium,
                      ),
                    ),
                    DfButton(
                      label: l10n.seeAll,
                      kind: DfButtonKind.ghost,
                      size: DfButtonSize.compact,
                      onPressed: () => context.go(Routes.invoices),
                    ),
                  ],
                ),
                _rows([
                  for (final (index, invoice) in open.take(_maxOpen).indexed)
                    DfListRow(
                      leading: DfInitials(invoice.patientName, size: 40),
                      title: invoice.patientName,
                      subtitle: l10n.sinceDay(
                        Dates.dayMonth(invoice.day, l10n.localeName),
                      ),
                      trailing: _amount(
                        context,
                        invoice.due,
                        color: context.colors.onAttention,
                      ),
                      last: index == open.take(_maxOpen).length - 1,
                      onTap: () => context.go(Routes.invoice(invoice.id)),
                    ),
                ]),
              ],
            ],
          ),
    );
  }

  Widget _rows(List<Widget> rows) => DfCard(
    padding: const EdgeInsets.symmetric(horizontal: Space.lg),
    child: Material(
      type: MaterialType.transparency,
      child: Column(children: rows),
    ),
  );

  Widget _amount(BuildContext context, Money amount, {Color? color}) => Text(
    context.l10n.money(amount),
    style: context.type.titleSmall!.copyWith(
      color: color ?? context.colors.text,
    ),
  );

  Widget _table(BuildContext context, {required bool wide}) {
    final l10n = context.l10n;
    final state = context.watch<BillingCubit>().state;
    final all = [
      for (final entry in state.payments)
        if (state.method == null || entry.payment.method == state.method) entry,
    ];
    final rows = all.take(_maxRows).toList();
    final selected =
        state.findPayment(paymentId) ??
        all.where((entry) => !entry.payment.isReversal).firstOrNull;
    final table = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        Row(
          spacing: Space.sm,
          children: [
            for (final method in [null, ...PaymentMethod.values])
              DfChip(
                label: method == null
                    ? l10n.methodsAll
                    : l10n.methodName(method),
                selected: method == state.method,
                exclusive: true,
                onTap: () => context.read<BillingCubit>().showMethod(method),
              ),
          ],
        ),
        if (rows.isEmpty)
          DfMessageState(
            icon: DfIcons.card,
            title: l10n.noPayment,
            body: l10n.noPaymentBody,
          )
        else ...[
          DfTable<PaymentEntry>(
            rows: rows,
            onOpen: (entry) {
              if (entry.payment.isReversal) return;
              context.go(Routes.payment(entry.payment.id));
            },
            columns: [
              DfColumn(
                label: l10n.invoiceDate,
                flex: 24,
                cell: (_, row) => Text(l10n.paidAtText(row.payment.paidAt)),
              ),
              DfColumn(
                label: l10n.documentPatient,
                flex: 28,
                cell: (_, row) => Row(
                  spacing: 10,
                  children: [
                    DfInitials(row.invoice.patientName),
                    Flexible(child: Text(row.invoice.patientName)),
                  ],
                ),
              ),
              DfColumn(
                label: l10n.invoice,
                flex: 20,
                cell: (_, row) => Text(l10n.invoiceName(row.invoice)),
              ),
              DfColumn(
                label: l10n.receiptMethod,
                flex: 14,
                cell: (_, row) => Text(
                  row.payment.isReversal
                      ? l10n.reversal
                      : l10n.methodName(row.payment.method),
                ),
              ),
              DfColumn(
                label: l10n.invoiceColumnAmount,
                flex: 18,
                end: true,
                cell: (context, row) => _amount(context, row.payment.amount),
              ),
            ],
          ),
          AmountRow(label: l10n.totalShown, amount: sumOf(rows)),
          if (rows.length < all.length)
            Text(
              l10n.latestOf(rows.length, all.length),
              style: context.type.bodySmall,
            ),
        ],
      ],
    );
    return DfPage(
      title: l10n.navPayments,
      actions: [
        DfButton(
          label: l10n.exportFile,
          icon: DfIcons.download,
          kind: DfButtonKind.secondary,
          onPressed: () async {
            final worked = await output.shareFile(
              BillingCsv.payments(l10n, all),
              '${l10n.navPayments}.csv',
              Csv.mimeType,
            );
            if (!worked && context.mounted) {
              showDfToast(context, l10n.exportFailed);
            }
          },
        ),
      ],
      child:
          _status(context, state) ??
          (wide && selected != null
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: Space.xl,
                  children: [
                    Expanded(child: table),
                    SizedBox(
                      width: 340,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: Space.lg,
                        children: [
                          _Balance(selected.invoice),
                          ReceiptView(selected, state.profile),
                          _ReceiptButtons(selected, output),
                        ],
                      ),
                    ),
                  ],
                )
              : table),
    );
  }

  Widget _single(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<BillingCubit>().state;
    final entry = state.findPayment(paymentId);
    return DfPage(
      title: l10n.receipt,
      scrollable: false,
      parent: (
        label: l10n.navPayments,
        current: l10n.receipt,
        onOpen: () => context.go(Routes.payments),
      ),
      child: entry == null
          ? _status(context, state) ??
                DfMessageState(
                  icon: DfIcons.search,
                  title: l10n.receiptMissing,
                  body: l10n.invoiceMissingBody,
                )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.md,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Space.lg,
                      vertical: Space.sm,
                    ),
                    child: ReceiptView(entry, state.profile),
                  ),
                ),
                SafeArea(top: false, child: _ReceiptButtons(entry, output)),
              ],
            ),
    );
  }
}

class _ReceiptButtons extends StatelessWidget {
  const _ReceiptButtons(this.entry, this.output);

  final PaymentEntry entry;
  final DocumentOutput output;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      spacing: Space.sm,
      children: [
        Expanded(
          child: DfButton(
            label: l10n.share,
            icon: DfIcons.upload,
            kind: DfButtonKind.secondary,
            size: DfButtonSize.large,
            onPressed: () => sendReceipt(context, entry, output, print: false),
          ),
        ),
        Expanded(
          child: DfButton(
            label: l10n.print,
            icon: DfIcons.printer,
            size: DfButtonSize.large,
            onPressed: () => sendReceipt(context, entry, output, print: true),
          ),
        ),
      ],
    );
  }
}

class _Balance extends StatelessWidget {
  const _Balance(this.invoice);

  final Invoice invoice;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return DfCard(
      padding: const EdgeInsets.all(Space.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          Text(
            invoice.isOpen ? l10n.openBalance : l10n.invoiceSettled,
            style: context.type.titleMedium,
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(invoice.patientName, style: context.type.titleSmall),
                    Text(
                      l10n.invoiceName(invoice),
                      style: context.type.bodySmall,
                    ),
                  ],
                ),
              ),
              Text(l10n.money(invoice.due), style: context.type.titleLarge),
            ],
          ),
          if (invoice.isOpen)
            DfButton(
              label: l10n.recordPayment,
              icon: DfIcons.card,
              onPressed: () => showPayment(context, invoice),
            ),
        ],
      ),
    );
  }
}
