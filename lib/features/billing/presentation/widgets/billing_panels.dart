import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_select.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_text_field.dart';
import 'package:dentalflow/features/billing/domain/invoice.dart';
import 'package:dentalflow/features/billing/presentation/billing_labels.dart';
import 'package:dentalflow/features/billing/presentation/cubit/billing_cubit.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Records what the patient gives for [invoice], then offers the receipt.
Future<void> showPayment(BuildContext context, Invoice invoice) {
  final cubit = context.read<BillingCubit>();
  final router = GoRouter.of(context);
  return showDfPanel<void>(
    context,
    title: context.l10n.recordPayment,
    dismissible: false,
    builder: (_) => BlocProvider.value(
      value: cubit,
      child: _PaymentForm(
        invoice,
        onReceipt: (id) => router.go(Routes.payment(id)),
      ),
    ),
  );
}

Future<void> showReversal(BuildContext context, Payment payment) {
  final cubit = context.read<BillingCubit>();
  final l10n = context.l10n;
  return showDfPanel<void>(
    context,
    title: l10n.reversePayment,
    builder: (panel) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        Text(
          '${l10n.methodName(payment.method)}${l10n.listSeparator}'
          '${l10n.money(payment.amount)}',
          style: context.type.titleSmall,
        ),
        Text(l10n.reversePaymentBody, style: context.type.bodyMedium),
        DfButton(
          label: l10n.reversePayment,
          kind: DfButtonKind.destructive,
          size: DfButtonSize.large,
          onPressed: () async {
            Navigator.pop(panel);
            final done = await cubit.reverse(payment);
            if (!context.mounted) return;
            showDfToast(
              context,
              done
                  ? l10n.paymentReversed
                  : l10n.billingFailure(cubit.state.failure!),
            );
          },
        ),
        DfButton(
          label: l10n.keepPayment,
          kind: DfButtonKind.secondary,
          size: DfButtonSize.large,
          onPressed: () => Navigator.pop(panel),
        ),
      ],
    ),
  );
}

Future<void> showCancelInvoice(BuildContext context, Invoice invoice) {
  final cubit = context.read<BillingCubit>();
  return showDfPanel<void>(
    context,
    title: context.l10n.cancelInvoice,
    dismissible: false,
    builder: (_) =>
        BlocProvider.value(value: cubit, child: _CancelForm(invoice)),
  );
}

class _PaymentForm extends StatefulWidget {
  const _PaymentForm(this.invoice, {required this.onReceipt});

  final Invoice invoice;
  final ValueChanged<String> onReceipt;

  @override
  State<_PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends State<_PaymentForm> {
  /// Everything that is due is the most frequent answer.
  late final _amount = TextEditingController(
    text: (widget.invoice.due.millimes / 1000)
        .toStringAsFixed(3)
        .replaceAll('.', ','),
  );
  final _reference = TextEditingController();
  PaymentMethod _method = PaymentMethod.cash;
  String? _error;
  bool _isBusy = false;
  String? _savedId;

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    super.dispose();
  }

  bool get _hasReference =>
      _method == PaymentMethod.cheque || _method == PaymentMethod.transfer;

  Future<void> _save() async {
    if (_isBusy) return;
    final l10n = context.l10n;
    final amount = Money.tryParse(_amount.text);
    final error = switch (amount) {
      null => l10n.invalidAmount,
      _ when amount.isZero => l10n.invalidAmount,
      _ when amount.compareTo(widget.invoice.due) > 0 => l10n.exceedsDue,
      _ => null,
    };
    setState(() => _error = error);
    if (error != null) return;
    setState(() => _isBusy = true);
    final cubit = context.read<BillingCubit>();
    final id = await cubit.pay(
      widget.invoice,
      amount!,
      _method,
      reference: _hasReference ? _reference.text : '',
    );
    if (!mounted) return;
    setState(() {
      _isBusy = false;
      _savedId = id;
      if (id == null) _error = l10n.billingFailure(cubit.state.failure!);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (_savedId case final id?) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          DfAlert(
            title: l10n.paymentSaved,
            body: l10n.receiptReady,
            icon: DfIcons.check,
            tone: DfTone.positive,
          ),
          DfButton(
            label: l10n.viewReceipt,
            size: DfButtonSize.large,
            onPressed: () {
              Navigator.pop(context);
              widget.onReceipt(id);
            },
          ),
          DfButton(
            label: l10n.close,
            kind: DfButtonKind.secondary,
            size: DfButtonSize.large,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        AmountRow(
          label: l10n.amountDue,
          amount: widget.invoice.due,
          strong: true,
        ),
        DfTextField(
          label: l10n.amountReceived,
          controller: _amount,
          help: l10n.amountReceivedHelp,
          error: _error,
          textDirection: TextDirection.ltr,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        DfChips<PaymentMethod>(
          label: l10n.paymentMethod,
          value: _method,
          options: {
            for (final method in PaymentMethod.values)
              method: l10n.methodName(method),
          },
          onChanged: (method) => setState(() => _method = method),
        ),
        if (_hasReference)
          DfTextField(
            label: l10n.paymentReference,
            controller: _reference,
            hint: l10n.paymentReferenceHint,
          ),
        DfButton(
          label: l10n.savePayment,
          size: DfButtonSize.large,
          busy: _isBusy,
          onPressed: _save,
        ),
      ],
    );
  }
}

class _CancelForm extends StatefulWidget {
  const _CancelForm(this.invoice);

  final Invoice invoice;

  @override
  State<_CancelForm> createState() => _CancelFormState();
}

class _CancelFormState extends State<_CancelForm> {
  final _reason = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _cancel() async {
    final l10n = context.l10n;
    if (_reason.text.trim().isEmpty) {
      setState(() => _error = l10n.fieldRequired);
      return;
    }
    final cubit = context.read<BillingCubit>();
    final done = await cubit.cancel(widget.invoice, _reason.text);
    if (!mounted) return;
    if (!done) {
      setState(() => _error = l10n.billingFailure(cubit.state.failure!));
      return;
    }
    showDfToast(context, l10n.invoiceCancelled);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final paid = !widget.invoice.paid.isZero;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        Text(l10n.cancelInvoiceBody, style: context.type.bodyMedium),
        if (paid)
          DfAlert(
            title: l10n.reverseFirst,
            icon: DfIcons.warning,
            tone: DfTone.attention,
          )
        else ...[
          DfTextField(
            label: l10n.cancelReason,
            controller: _reason,
            error: _error,
            isRequired: true,
          ),
          DfButton(
            label: l10n.cancelInvoice,
            kind: DfButtonKind.destructive,
            size: DfButtonSize.large,
            onPressed: _cancel,
          ),
        ],
        DfButton(
          label: l10n.keepInvoice,
          kind: DfButtonKind.secondary,
          size: DfButtonSize.large,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }
}

/// A label and its amount on one line.
class AmountRow extends StatelessWidget {
  const AmountRow({
    super.key,
    required this.label,
    required this.amount,
    this.strong = false,
  });

  final String label;
  final Money amount;
  final bool strong;

  @override
  Widget build(BuildContext context) => Row(
    spacing: Space.md,
    children: [
      Expanded(
        child: Text(
          label,
          style: strong ? context.type.titleMedium : context.type.bodySmall,
        ),
      ),
      Text(
        context.l10n.money(amount),
        style: strong
            ? context.type.titleLarge
            : context.type.titleSmall!.copyWith(color: context.colors.text),
      ),
    ],
  );
}
