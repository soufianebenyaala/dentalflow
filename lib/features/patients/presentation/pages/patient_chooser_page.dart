import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_text_field.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/presentation/cubit/patient_list_cubit.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// First step of what is done for one patient, when none is known yet.
class PatientChooserPage extends StatelessWidget {
  const PatientChooserPage({
    super.key,
    required this.title,
    required this.onChosen,
    this.parent,
  });

  final String title;
  final DfPageParent? parent;
  final ValueChanged<Patient> onChosen;

  @override
  Widget build(BuildContext context) => DfPage(
    title: title,
    parent: parent,
    child: Align(
      alignment: AlignmentDirectional.topStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: PatientChooser(onChosen: onChosen),
      ),
    ),
  );
}

class PatientChooser extends StatelessWidget {
  const PatientChooser({super.key, required this.onChosen});

  static const _maxRows = 20;

  final ValueChanged<Patient> onChosen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<PatientListCubit>();
    final state = context.watch<PatientListCubit>().state;
    final rows = state.recent.take(_maxRows).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        DfTextField(
          label: l10n.choosePatientTitle,
          hint: l10n.searchPatientHint,
          initialValue: state.query,
          onChanged: cubit.search,
        ),
        if (state.failed)
          DfAlert(
            title: l10n.patientsLoadFailed,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          )
        else if (state.patients == null)
          DfListSkeleton(label: l10n.openingData)
        else if (rows.isEmpty)
          Text(l10n.noPatientFoundTitle, style: context.type.bodySmall)
        else
          DfCard(
            padding: const EdgeInsets.symmetric(horizontal: Space.lg),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  for (final (index, summary) in rows.indexed)
                    DfListRow(
                      leading: DfInitials(summary.patient.fullName, size: 42),
                      title: summary.patient.fullName,
                      subtitle: switch (summary.patient.phone) {
                        final phone? => isolateLtr(phone),
                        null => null,
                      },
                      last: index == rows.length - 1,
                      onTap: () => onChosen(summary.patient),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
