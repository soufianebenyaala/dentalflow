import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/features/medical_records/domain/consultation.dart';
import 'package:dentalflow/features/medical_records/presentation/consultation_labels.dart';
import 'package:dentalflow/features/medical_records/presentation/widgets/consultation_text.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:material_ui/material_ui.dart';

/// A consultation in a list: its date, what it was about and its status.
class ConsultationCard extends StatelessWidget {
  const ConsultationCard(
    this.consultation, {
    super.key,
    required this.onTap,
    this.selected = false,
    this.corrected = false,
    this.showsText = false,
  });

  final Consultation consultation;
  final VoidCallback onTap;

  /// The one open next to the list.
  final bool selected;
  final bool corrected;
  final bool showsText;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Corner.card),
          side: BorderSide(color: selected ? c.accent : c.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(Space.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Text(
                  [
                    Dates.long(consultation.consultedAt, l10n.localeName),
                    if (consultation.dentistName.isNotEmpty)
                      consultation.dentistName,
                  ].join(l10n.listSeparator),
                  style: context.type.bodySmall,
                ),
                Text(
                  consultation.title ?? l10n.timelineConsultation,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.titleSmall!.copyWith(color: c.text),
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ConsultationBadge(consultation, corrected: corrected),
                    if (consultation.amendsId != null)
                      Text(l10n.correction, style: context.type.bodySmall),
                  ],
                ),
                if (showsText && consultation.texts.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  ConsultationText(consultation),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
