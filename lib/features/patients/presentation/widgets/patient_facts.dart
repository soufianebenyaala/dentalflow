import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:material_ui/material_ui.dart';

/// Names and values, one per line.
class PatientFacts extends StatelessWidget {
  const PatientFacts(this.facts, {super.key});

  final List<(String name, String value)> facts;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (index, (name, value)) in facts.indexed)
        Container(
          constraints: const BoxConstraints(minHeight: 43),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: index == facts.length - 1
              ? null
              : BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: context.colors.line),
                  ),
                ),
          child: MergeSemantics(
            child: Row(
              spacing: Space.md,
              children: [
                Text(name, style: context.type.bodySmall),
                Expanded(
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: context.type.labelMedium!.copyWith(
                      color: context.colors.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

/// What must be known before treating the patient. Never empty: not having
/// asked about allergies is shown too.
class PatientAlerts extends StatelessWidget {
  const PatientAlerts(this.patient, {super.key});

  final Patient patient;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final allergies = patient.alertsOf(AlertKind.allergy);
    return Column(
      spacing: Space.sm,
      children: [
        for (final alert in allergies)
          DfAlert(
            title: l10n.alertLabel(alert),
            body: alert.details,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          ),
        if (allergies.isEmpty)
          patient.noKnownAllergies
              ? DfAlert(
                  title: l10n.noKnownAllergyTitle,
                  icon: DfIcons.check,
                  tone: DfTone.positive,
                )
              : DfAlert(
                  title: l10n.allergiesUnknownTitle,
                  body: l10n.allergiesUnknownBody,
                  icon: DfIcons.warning,
                  tone: DfTone.attention,
                ),
        for (final alert in patient.alertsOf(AlertKind.condition))
          DfAlert(
            title: l10n.alertLabel(alert),
            body: alert.details,
            icon: DfIcons.warning,
            tone: DfTone.attention,
          ),
      ],
    );
  }
}
