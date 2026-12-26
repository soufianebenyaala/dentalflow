import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_select.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_text_field.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:dentalflow/features/patients/presentation/widgets/patient_facts.dart';
import 'package:dentalflow/features/prescriptions/domain/prescription.dart';
import 'package:dentalflow/features/prescriptions/presentation/cubit/prescription_editor_cubit.dart';
import 'package:dentalflow/features/prescriptions/presentation/widgets/medication_chooser.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The lines of a draft.
class PrescriptionForm extends StatelessWidget {
  const PrescriptionForm({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<PrescriptionEditorCubit>();
    final state = context.watch<PrescriptionEditorCubit>().state;
    final prescription = state.prescription!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        if (state.saveFailed)
          DfAlert(
            title: l10n.errorStorage,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          ),
        if (state.patient case final patient?) PatientAlerts(patient),
        for (final (index, item) in prescription.items.indexed)
          _Line(
            item,
            key: ValueKey((item.id, state.revision)),
            number: index + 1,
          ),
        if (state.tried && prescription.written.isEmpty)
          DfAlert(
            title: l10n.writeOneMedication,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          ),
        DfButton(
          label: l10n.addMedication,
          icon: DfIcons.plus,
          kind: DfButtonKind.secondary,
          onPressed: cubit.addItem,
        ),
        DfTextField(
          key: ValueKey(('instructions', state.revision)),
          label: l10n.generalInstructions,
          initialValue: prescription.instructions,
          lines: 2,
          onChanged: cubit.editInstructions,
        ),
        Text(l10n.allergyCheckNote, style: context.type.bodySmall),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.item, {super.key, required this.number});

  static const _times = [1, 2, 3, 4];
  static const _days = [1, 2, 3, 5, 7, 10, 14, 30];

  /// The value of "as instructed" in the two choices.
  static const _asInstructed = 0;

  final PrescriptionItem item;
  final int number;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<PrescriptionEditorCubit>();
    final conflict = context.watch<PrescriptionEditorCubit>().state.conflictOf(
      item,
    );

    // Always from the last state: two fields can change between two builds.
    void edit(PrescriptionItem Function(PrescriptionItem item) change) =>
        cubit.editItem(
          change(
            cubit.state.prescription!.items.firstWhere((i) => i.id == item.id),
          ),
        );

    return DfCard(
      padding: const EdgeInsets.all(Space.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.medicationNumber('$number'),
                  style: context.type.titleSmall,
                ),
              ),
              DfIconButton(
                icon: DfIcons.trash,
                label: l10n.removeMedication,
                color: context.colors.secondary,
                onPressed: () => cubit.removeItem(item),
              ),
              DfIconButton(
                icon: DfIcons.search,
                label: l10n.chooseMedication,
                outlined: true,
                onPressed: () => showMedicationChooser(context, item.id),
              ),
            ],
          ),
          DfTextField(
            label: l10n.medicationName,
            hint: l10n.medicationNameHint,
            initialValue: item.name,
            onChanged: (name) => edit((item) => item.copyWith(name: name)),
          ),
          if (conflict != null)
            DfAlert(
              title: l10n.contraindicated(l10n.alertLabel(conflict)),
              icon: DfIcons.warning,
              tone: DfTone.alert,
            ),
          LayoutBuilder(
            builder: (context, box) {
              final dose = DfTextField(
                label: l10n.dose,
                hint: l10n.doseHint,
                initialValue: item.dose,
                onChanged: (dose) => edit((item) => item.copyWith(dose: dose)),
              );
              final frequency = DfSelect<int>(
                label: l10n.frequency,
                value: item.timesPerDay ?? _asInstructed,
                options: {
                  for (final times in {..._times, ?item.timesPerDay})
                    times: l10n.timesPerDay(times),
                  _asInstructed: l10n.asInstructed,
                },
                onChanged: (times) => edit(
                  (item) => item.copyWith(
                    timesPerDay: () => times == _asInstructed ? null : times,
                  ),
                ),
              );
              final duration = DfSelect<int>(
                label: l10n.duration,
                value: item.days ?? _asInstructed,
                options: {
                  for (final days in {..._days, ?item.days})
                    days: l10n.daysCount(days),
                  _asInstructed: l10n.asInstructed,
                },
                onChanged: (days) => edit(
                  (item) => item.copyWith(
                    days: () => days == _asInstructed ? null : days,
                  ),
                ),
              );
              if (box.maxWidth < 420) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Space.md,
                  children: [dose, frequency, duration],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 10,
                children: [
                  Expanded(flex: 3, child: dose),
                  Expanded(flex: 4, child: frequency),
                  Expanded(flex: 3, child: duration),
                ],
              );
            },
          ),
          DfTextField(
            label: l10n.instructions,
            hint: l10n.instructionsHint,
            initialValue: item.instructions,
            onChanged: (text) =>
                edit((item) => item.copyWith(instructions: text)),
          ),
        ],
      ),
    );
  }
}
