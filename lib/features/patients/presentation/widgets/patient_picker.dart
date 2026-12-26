import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_text_field.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/domain/patient_search.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:material_ui/material_ui.dart';

/// Chooses a patient by typing a part of the name or phone.
class PatientPicker extends StatefulWidget {
  const PatientPicker({
    super.key,
    required this.patients,
    required this.selectedId,
    required this.onChanged,
    this.error,
  });

  static const maxRows = 5;

  final List<Patient> patients;
  final String? selectedId;
  final ValueChanged<Patient> onChanged;
  final String? error;

  @override
  State<PatientPicker> createState() => _PatientPickerState();
}

class _PatientPickerState extends State<PatientPicker> {
  String _query = '';
  bool _searching = false;

  void _choose(Patient patient) {
    setState(() {
      _searching = false;
      _query = '';
    });
    widget.onChanged(patient);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final selected = widget.patients
        .where((patient) => patient.id == widget.selectedId)
        .firstOrNull;
    if (selected != null && !_searching) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Text(l10n.columnPatient, style: context.type.labelMedium),
          DfCard(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 4, 6, 4),
            child: DfListRow(
              leading: DfInitials(selected.fullName, size: 40),
              title: selected.fullName,
              subtitle: selected.phone == null
                  ? null
                  : isolateLtr(selected.phone!),
              trailing: DfButton(
                label: l10n.changePatient,
                kind: DfButtonKind.ghost,
                onPressed: () => setState(() => _searching = true),
              ),
              last: true,
            ),
          ),
        ],
      );
    }
    final found = _query.trim().isEmpty
        ? const <Patient>[]
        : widget.patients
              .where((patient) => PatientSearch.matches(patient, _query))
              .take(PatientPicker.maxRows)
              .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.sm,
      children: [
        DfTextField(
          label: l10n.columnPatient,
          hint: l10n.searchPatientHint,
          isRequired: true,
          error: widget.error,
          onChanged: (text) => setState(() => _query = text),
        ),
        if (found.isNotEmpty)
          DfCard(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  for (final (index, patient) in found.indexed)
                    DfListRow(
                      leading: DfInitials(patient.fullName, size: 40),
                      title: patient.fullName,
                      subtitle: patient.phone == null
                          ? null
                          : isolateLtr(patient.phone!),
                      last: index == found.length - 1,
                      onTap: () => _choose(patient),
                    ),
                ],
              ),
            ),
          )
        else if (_query.trim().isNotEmpty)
          Text(l10n.noPatientFoundTitle, style: context.type.bodySmall),
      ],
    );
  }
}
