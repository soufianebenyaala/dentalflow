import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/features/medical_records/domain/consultation.dart';
import 'package:dentalflow/features/medical_records/presentation/consultation_labels.dart';
import 'package:material_ui/material_ui.dart';

/// What was written, to read.
class ConsultationText extends StatelessWidget {
  const ConsultationText(this.consultation, {super.key});

  final Consultation consultation;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        for (final field in ConsultationField.values)
          if (consultation.text(field).trim() case final text
              when text.isNotEmpty)
            _part(context, l10n.fieldName(field), text),
        if (consultation.nextVisit case final visit?
            when visit != NextVisit.none)
          _part(context, l10n.nextCheck, l10n.nextVisitName(visit)),
      ],
    );
  }

  Widget _part(BuildContext context, String title, String text) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 3,
    children: [
      Text(
        title,
        style: context.type.labelMedium!.copyWith(color: context.colors.link),
      ),
      Text(text, style: context.type.bodyMedium),
    ],
  );
}
