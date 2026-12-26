import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_text_field.dart';
import 'package:dentalflow/features/patients/domain/patient_search.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:dentalflow/features/prescriptions/domain/medication.dart';
import 'package:dentalflow/features/prescriptions/presentation/cubit/prescription_editor_cubit.dart';
import 'package:dentalflow/features/prescriptions/presentation/prescription_labels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showMedicationChooser(BuildContext context, String itemId) {
  final cubit = context.read<PrescriptionEditorCubit>();
  return showDfPanel<void>(
    context,
    title: context.l10n.chooseMedication,
    builder: (_) =>
        BlocProvider.value(value: cubit, child: _MedicationChooser(itemId)),
  );
}

/// The list of the practice. A medication that matches a recorded allergy says
/// so, and asks again before it is taken.
class _MedicationChooser extends StatefulWidget {
  const _MedicationChooser(this.itemId);

  final String itemId;

  @override
  State<_MedicationChooser> createState() => _MedicationChooserState();
}

class _MedicationChooserState extends State<_MedicationChooser> {
  String _query = '';
  Medication? _doubtful;
  bool _busy = false;

  void _take(Medication medication) {
    context.read<PrescriptionEditorCubit>().choose(widget.itemId, medication);
    Navigator.pop(context);
  }

  void _choose(Medication medication) {
    final state = context.read<PrescriptionEditorCubit>().state;
    if (state.conflictWith(medication) == null) return _take(medication);
    setState(() => _doubtful = medication);
  }

  Future<void> _addToList() async {
    final added = await context.read<PrescriptionEditorCubit>().addToList(
      Medication(id: '', name: _query.trim()),
    );
    if (added != null && mounted) _choose(added);
  }

  Future<void> _addCommon() async {
    setState(() => _busy = true);
    final common = context.l10n.commonMedications;
    final cubit = context.read<PrescriptionEditorCubit>();
    for (final medication in common) {
      if (await cubit.addToList(medication) == null) break;
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<PrescriptionEditorCubit>().state;
    if (_doubtful case final doubtful?) return _confirm(state, doubtful);
    final query = PatientSearch.fold(_query.trim());
    final found = [
      for (final medication in state.medications)
        if (PatientSearch.fold(medication.name).contains(query)) medication,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        if (state.saveFailed)
          DfAlert(
            title: l10n.errorStorage,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          ),
        DfTextField(
          label: l10n.searchMedication,
          hint: l10n.medicationNameHint,
          onChanged: (query) => setState(() => _query = query),
        ),
        if (state.medications.isEmpty && query.isEmpty) ...[
          Text(l10n.emptyMedications, style: context.type.bodyMedium),
          DfButton(
            label: l10n.useCommonMedications,
            icon: DfIcons.plus,
            busy: _busy,
            onPressed: _addCommon,
          ),
        ],
        Material(
          type: MaterialType.transparency,
          child: Column(
            children: [
              for (final (index, medication) in found.indexed)
                DfListRow(
                  icon: DfIcons.pill,
                  title: medication.name,
                  subtitle: switch (state.conflictWith(medication)) {
                    final alert? => l10n.contraindicated(
                      l10n.alertLabel(alert),
                    ),
                    null => medication.drugClass,
                  },
                  trailing: state.conflictWith(medication) == null
                      ? null
                      : DfBadge(
                          label: l10n.allergies,
                          icon: DfIcons.warning,
                          tone: DfTone.alert,
                        ),
                  last: index == found.length - 1,
                  onTap: () => _choose(medication),
                ),
            ],
          ),
        ),
        if (query.isNotEmpty &&
            !found.any((m) => PatientSearch.fold(m.name) == query))
          DfButton(
            label: l10n.addToMyList(_query.trim()),
            icon: DfIcons.plus,
            kind: DfButtonKind.secondary,
            onPressed: _addToList,
          ),
        Text(l10n.allergyCheckNote, style: context.type.bodySmall),
      ],
    );
  }

  Widget _confirm(PrescriptionEditorState state, Medication medication) {
    final l10n = context.l10n;
    final alert = state.conflictWith(medication);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        DfAlert(
          title: l10n.contraindicatedTitle(medication.name),
          body: alert == null
              ? null
              : l10n.contraindicatedBody(l10n.alertLabel(alert)),
          icon: DfIcons.warning,
          tone: DfTone.alert,
        ),
        DfButton(
          label: l10n.chooseAnother,
          size: DfButtonSize.large,
          onPressed: () => setState(() => _doubtful = null),
        ),
        DfButton(
          label: l10n.prescribeAnyway,
          kind: DfButtonKind.destructive,
          size: DfButtonSize.large,
          onPressed: () => _take(medication),
        ),
      ],
    );
  }
}
