import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/app_theme.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/documents/document_output.dart';
import 'package:dentalflow/core/widgets/df_logo.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/features/billing/domain/invoice.dart';
import 'package:dentalflow/features/billing/presentation/billing_labels.dart';
import 'package:dentalflow/features/billing/presentation/billing_pdf.dart';
import 'package:dentalflow/features/billing/presentation/cubit/billing_cubit.dart';
import 'package:dentalflow/features/billing/presentation/widgets/billing_panels.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The receipt as it is printed. Always on white, like paper.
class ReceiptView extends StatelessWidget {
  const ReceiptView(this.entry, this.profile, {super.key});

  final PaymentEntry entry;
  final BillingProfile profile;

  @override
  Widget build(BuildContext context) => Theme(
    data: AppTheme.light,
    child: Builder(
      builder: (context) {
        final c = context.colors;
        final l10n = context.l10n;
        return Container(
          padding: const EdgeInsets.all(Space.xxl),
          decoration: BoxDecoration(
            color: c.surface,
            boxShadow: [BoxShadow(color: c.shadow, blurRadius: 24)],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Space.sm,
            children: [
              const DfLogo(width: 140),
              const SizedBox(height: Space.sm),
              Text(l10n.paymentReceipt, style: context.type.titleLarge),
              Text(
                [
                  isolate(profile.name),
                  if (profile.address.isNotEmpty) isolate(profile.address),
                ].join(l10n.listSeparator),
                style: context.type.bodySmall,
              ),
              const SizedBox(height: Space.xs),
              for (final (label, value) in receiptLines(l10n, entry)) ...[
                Row(
                  spacing: Space.md,
                  children: [
                    Text(label, style: context.type.bodySmall),
                    Expanded(
                      child: Text(
                        value,
                        textAlign: TextAlign.end,
                        style: context.type.titleSmall!.copyWith(color: c.text),
                      ),
                    ),
                  ],
                ),
                Divider(height: 1, color: c.line),
              ],
              const SizedBox(height: Space.xs),
              AmountRow(
                label: l10n.receiptAmount,
                amount: entry.payment.amount,
                strong: true,
              ),
              Text(
                l10n.amountDueIs(l10n.money(entry.invoice.due)),
                style: context.type.bodySmall,
              ),
              Text(l10n.receiptThanks, style: context.type.bodySmall),
            ],
          ),
        );
      },
    ),
  );
}

Future<void> sendReceipt(
  BuildContext context,
  PaymentEntry entry,
  DocumentOutput output, {
  required bool print,
}) async {
  final l10n = context.l10n;
  final profile = context.read<BillingCubit>().state.profile;
  final bytes = await receiptPdf(
    entry,
    profile,
    l10n,
    bundle: DefaultAssetBundle.of(context),
  );
  final name = entry.payment.receiptNumber ?? l10n.receipt;
  final worked = print
      ? await output.printPdf(bytes, name)
      : await output.sharePdf(bytes, name);
  if (!worked && context.mounted) {
    showDfToast(context, print ? l10n.printFailed : l10n.exportFailed);
  }
}
