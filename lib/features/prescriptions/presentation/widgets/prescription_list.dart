import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:dentalflow/features/prescriptions/presentation/cubit/prescription_list_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The prescriptions, of the practice or of [patientId].
class PrescriptionList extends StatelessWidget {
  const PrescriptionList({super.key, this.patientId, this.selectedId});

  static const _maxRows = 100;

  final String? patientId;
  final String? selectedId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final PrescriptionListState(:all, :failed) = context
        .watch<PrescriptionListCubit>()
        .state;
    if (failed) {
      return DfAlert(
        title: l10n.prescriptionsLoadFailed,
        icon: DfIcons.warning,
        tone: DfTone.alert,
      );
    }
    if (all == null) return DfListSkeleton(label: l10n.openingData);
    final rows = all.take(_maxRows).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        if (rows.isEmpty)
          DfMessageState(
            icon: DfIcons.prescription,
            title: l10n.noPrescription,
            body: l10n.noPrescriptionBody,
          )
        else
          DfCard(
            padding: const EdgeInsets.symmetric(horizontal: Space.lg),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  for (final (index, prescription) in rows.indexed)
                    Semantics(
                      selected: prescription.id == selectedId,
                      child: DfListRow(
                        leading: patientId == null
                            ? DfInitials(prescription.patientName, size: 40)
                            : null,
                        title: patientId == null
                            ? prescription.patientName
                            : prescription.items
                                  .map((item) => item.name)
                                  .join(l10n.listSeparator),
                        subtitle: Dates.long(
                          prescription.prescribedOn,
                          l10n.localeName,
                        ),
                        trailing: DfBadge(
                          label: prescription.isFinalized
                              ? l10n.finalized
                              : l10n.draft,
                          icon: prescription.isFinalized
                              ? DfIcons.lock
                              : DfIcons.edit,
                          tone: prescription.isFinalized
                              ? DfTone.positive
                              : DfTone.neutral,
                        ),
                        last: index == rows.length - 1,
                        onTap: () =>
                            context.go(Routes.prescription(prescription.id)),
                      ),
                    ),
                ],
              ),
            ),
          ),
        if (patientId != null)
          DfButton(
            label: l10n.newPrescription,
            icon: DfIcons.plus,
            kind: rows.isEmpty ? DfButtonKind.primary : DfButtonKind.secondary,
            onPressed: () =>
                context.go(Routes.newPrescription(patientId: patientId)),
          ),
      ],
    );
  }
}
