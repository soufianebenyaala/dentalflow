import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_select.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_text_field.dart';
import 'package:dentalflow/features/billing/domain/invoice.dart';
import 'package:dentalflow/features/billing/presentation/billing_labels.dart';
import 'package:dentalflow/features/billing/presentation/cubit/invoice_editor_cubit.dart';
import 'package:dentalflow/features/billing/presentation/widgets/billing_panels.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// A new invoice, or a draft opened again.
class InvoiceEditorPage extends StatelessWidget {
  const InvoiceEditorPage({super.key});

  static const _wide = 960.0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<InvoiceEditorCubit>();
    final state = context.watch<InvoiceEditorCubit>().state;
    void leave() => context.go(Routes.invoices);
    final parent = (
      label: l10n.navInvoices,
      current: l10n.newInvoice,
      onOpen: leave,
    );
    if (state.invoice == null) {
      return DfPage(
        title: l10n.newInvoice,
        parent: parent,
        child: state.status == InvoiceEditorStatus.loading
            ? DfListSkeleton(label: l10n.openingData)
            : DfMessageState(
                icon: DfIcons.search,
                title: l10n.invoiceMissing,
                body: l10n.invoiceMissingBody,
              ),
      );
    }
    return BlocListener<InvoiceEditorCubit, InvoiceEditorState>(
      listenWhen: (before, state) => before.status != state.status,
      listener: (context, state) {
        if (state.status == InvoiceEditorStatus.issued) {
          showDfToast(context, l10n.invoiceCreated);
          context.go(Routes.invoice(state.invoice!.id));
        } else if (state.status == InvoiceEditorStatus.left) {
          leave();
        }
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= _wide;
          return DfPage(
            title: l10n.newInvoice,
            parent: parent,
            actions: [
              if (state.isKnown)
                DfIconButton(
                  icon: DfIcons.trash,
                  label: l10n.deleteDraftInvoice,
                  color: context.colors.secondary,
                  onPressed: cubit.delete,
                ),
            ],
            child: wide
                ? const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: Space.xl,
                    children: [
                      Expanded(child: _Form()),
                      SizedBox(width: 320, child: _Summary()),
                    ],
                  )
                : const Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: Space.lg,
                    children: [_Form(), _Summary()],
                  ),
          );
        },
      ),
    );
  }
}

class _Form extends StatelessWidget {
  const _Form();

  Future<void> _chooseDay(BuildContext context) async {
    final cubit = context.read<InvoiceEditorCubit>();
    final day = cubit.state.invoice!.day;
    final chosen = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(cubit.today.year - 1),
      lastDate: cubit.today,
    );
    if (chosen == null || cubit.isClosed) return;
    cubit.setDay(DateTime.utc(chosen.year, chosen.month, chosen.day));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<InvoiceEditorCubit>();
    final state = context.watch<InvoiceEditorCubit>().state;
    final invoice = state.invoice!;
    final proposed = state.proposed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        DfSelect<String>(
          label: l10n.documentPatient,
          value: state.patients.containsKey(invoice.patientId)
              ? invoice.patientId
              : null,
          hint: l10n.choosePatient,
          options: state.patients,
          onChanged: cubit.choosePatient,
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Text(l10n.invoiceDate, style: context.type.labelMedium),
            InkWell(
              borderRadius: BorderRadius.circular(Corner.control),
              onTap: () => _chooseDay(context),
              child: InputDecorator(
                decoration: const InputDecoration(),
                child: Text(
                  l10n.dayText(invoice.day),
                  style: context.type.bodyMedium,
                ),
              ),
            ),
          ],
        ),
        Text(l10n.navTreatments, style: context.type.titleMedium),
        if (invoice.lines.isEmpty)
          Text(l10n.invoiceNeedsLine, style: context.type.bodySmall)
        else
          DfCard(
            padding: const EdgeInsets.symmetric(horizontal: Space.lg),
            child: Column(
              children: [
                for (final (index, line) in invoice.lines.indexed)
                  _Line(line, last: index == invoice.lines.length - 1),
              ],
            ),
          ),
        if (proposed.isNotEmpty)
          _Choices(
            title: l10n.finishedCare,
            rows: [
              for (final care in proposed)
                (
                  [
                    care.line.label,
                    if (care.line.tooth case final tooth?)
                      l10n.toothNumber('$tooth'),
                  ].join(l10n.listSeparator),
                  care.line.unitPrice,
                  () => cubit.addFinished(care),
                ),
            ],
          ),
        if (state.catalog.isNotEmpty)
          _Choices(
            title: l10n.addFromCatalog,
            rows: [
              for (final service in state.catalog)
                (service.name, service.price, () => cubit.addService(service)),
            ],
          ),
        DfTextField(
          label: l10n.invoiceNote,
          initialValue: invoice.note,
          hint: l10n.optional,
          lines: 2,
          onChanged: cubit.setNote,
        ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.line, {required this.last});

  final InvoiceLine line;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final cubit = context.read<InvoiceEditorCubit>();
    // A treatment of a plan was done once.
    final isCare = line.treatmentItemId != null;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: Space.md),
      decoration: last
          ? null
          : BoxDecoration(
              border: Border(bottom: BorderSide(color: c.line)),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.sm,
        children: [
          Row(
            spacing: Space.md,
            children: [
              Expanded(
                child: Text(
                  [
                    line.label,
                    if (line.tooth case final tooth?)
                      l10n.toothNumber('$tooth'),
                  ].join(l10n.listSeparator),
                  style: context.type.titleSmall!.copyWith(color: c.text),
                ),
              ),
              Text(
                l10n.money(line.total),
                style: context.type.titleSmall!.copyWith(color: c.text),
              ),
            ],
          ),
          Row(
            spacing: Space.md,
            children: [
              DfIconButton(
                icon: isCare || line.quantity == 1
                    ? DfIcons.trash
                    : DfIcons.minus,
                label: isCare || line.quantity == 1
                    ? l10n.removeLine(line.label)
                    : l10n.lessOf,
                outlined: true,
                onPressed: () => cubit.setQuantity(line, line.quantity - 1),
              ),
              if (!isCare) ...[
                Text('${line.quantity}', style: context.type.titleSmall),
                DfIconButton(
                  icon: DfIcons.plus,
                  label: l10n.moreOf,
                  outlined: true,
                  onPressed: () => cubit.setQuantity(line, line.quantity + 1),
                ),
              ],
              Expanded(
                child: Text(
                  l10n.unitPriceIs(l10n.money(line.unitPrice)),
                  style: context.type.bodySmall,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Choices extends StatelessWidget {
  const _Choices({required this.title, required this.rows});

  final String title;
  final List<(String label, Money price, VoidCallback onAdd)> rows;

  @override
  Widget build(BuildContext context) => DfCard(
    padding: const EdgeInsets.fromLTRB(Space.lg, Space.lg, Space.lg, 0),
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: context.type.titleSmall),
          for (final (index, (label, price, onAdd)) in rows.indexed)
            DfListRow(
              title: label,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: Space.sm,
                children: [
                  Text(
                    context.l10n.money(price),
                    style: context.type.bodyMedium,
                  ),
                  const DfIcon(DfIcons.plus, size: 16),
                ],
              ),
              last: index == rows.length - 1,
              onTap: onAdd,
            ),
        ],
      ),
    ),
  );
}

class _Summary extends StatelessWidget {
  const _Summary();

  void _confirm(BuildContext context) {
    final cubit = context.read<InvoiceEditorCubit>();
    final l10n = context.l10n;
    showDfPanel<void>(
      context,
      title: l10n.issueInvoiceTitle,
      builder: (panel) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          AmountRow(
            label: cubit.state.patients[cubit.state.invoice!.patientId] ?? '',
            amount: cubit.state.invoice!.total,
            strong: true,
          ),
          Text(l10n.issueInvoiceBody, style: panel.type.bodyMedium),
          DfButton(
            label: l10n.createInvoice,
            size: DfButtonSize.large,
            onPressed: () {
              Navigator.pop(panel);
              cubit.save(issue: true);
            },
          ),
          DfButton(
            label: l10n.cancel,
            kind: DfButtonKind.secondary,
            size: DfButtonSize.large,
            onPressed: () => Navigator.pop(panel),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<InvoiceEditorCubit>();
    final state = context.watch<InvoiceEditorCubit>().state;
    final total = state.invoice!.total;
    return DfCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          Text(l10n.summary, style: context.type.titleMedium),
          AmountRow(
            label: l10n.vatLabel(state.vatRateBp),
            amount: Invoice.vatIn(total, state.vatRateBp),
          ),
          AmountRow(label: l10n.total, amount: total, strong: true),
          if (state.failure case final failure?)
            DfAlert(
              title: l10n.billingFailure(failure),
              icon: DfIcons.warning,
              tone: DfTone.alert,
            ),
          DfButton(
            label: l10n.createInvoice,
            size: DfButtonSize.large,
            busy: state.status == InvoiceEditorStatus.saving,
            onPressed: state.canSave && !total.isZero
                ? () => _confirm(context)
                : null,
          ),
          DfButton(
            label: l10n.keepDraft,
            kind: DfButtonKind.secondary,
            size: DfButtonSize.large,
            onPressed: state.canSave ? () => cubit.save(issue: false) : null,
          ),
          Text(l10n.vatHint, style: context.type.bodySmall),
        ],
      ),
    );
  }
}
