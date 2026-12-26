import 'package:dentalflow/app/theme/app_theme.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_logo.dart';
import 'package:dentalflow/features/prescriptions/presentation/prescription_text.dart';
import 'package:material_ui/material_ui.dart';

/// The document as it will be printed: on white paper in both themes, in its
/// own language and direction.
class PrescriptionPaper extends StatelessWidget {
  const PrescriptionPaper(this.text, {super.key});

  final PrescriptionText text;

  @override
  Widget build(BuildContext context) => Theme(
    data: AppTheme.light,
    child: Directionality(
      textDirection: text.isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Builder(builder: _paper),
    ),
  );

  Widget _paper(BuildContext context) {
    final c = context.colors;
    final small = context.type.bodySmall!;
    final strong = context.type.titleSmall!.copyWith(color: c.text);
    return Container(
      constraints: const BoxConstraints(minHeight: 460),
      padding: const EdgeInsets.all(Space.xxl),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Space.md,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(text.dentist, style: context.type.titleMedium),
                    Text(text.profession, style: small),
                  ],
                ),
              ),
              const DfLogo(width: 96),
            ],
          ),
          const SizedBox(height: Space.md),
          Container(height: 1, color: c.primary),
          const SizedBox(height: Space.lg),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: Space.md,
            children: [
              Text(text.title, style: context.type.titleLarge),
              Text(text.place, style: small),
            ],
          ),
          const SizedBox(height: Space.md),
          Text(text.patient, style: strong),
          const SizedBox(height: Space.lg),
          for (final (index, (name, how)) in text.lines.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: Space.sm,
                children: [
                  Text('${index + 1}.', style: strong),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: strong),
                        if (how.isNotEmpty)
                          Text(how, style: context.type.bodyMedium),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          if (text.instructions.isNotEmpty)
            Text(text.instructions, style: context.type.bodyMedium),
          const SizedBox(height: Space.lg),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Text(text.signature, style: small),
          ),
          const SizedBox(height: Space.giant),
          Container(height: 1, color: c.line),
          const SizedBox(height: Space.md),
          Text(text.footer, textAlign: TextAlign.center, style: small),
        ],
      ),
    );
  }
}
