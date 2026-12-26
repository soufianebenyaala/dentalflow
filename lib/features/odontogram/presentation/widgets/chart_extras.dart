import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/dental_colors.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/features/odontogram/domain/dental_chart.dart';
import 'package:dentalflow/features/odontogram/presentation/odontogram_labels.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:material_ui/material_ui.dart';

/// The sign of a condition, as on the teeth: a color or a shape.
class ConditionSign extends StatelessWidget {
  const ConditionSign(this.condition, {super.key});

  final ToothCondition condition;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(14),
    painter: _Sign(condition, context),
  );
}

class _Sign extends CustomPainter {
  _Sign(this.condition, BuildContext context)
    : color = context.dentalColors.of(condition);

  final ToothCondition condition;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    void draw(List<(double, double, double, double)> lines) {
      for (final (x1, y1, x2, y2) in lines) {
        canvas.drawLine(Offset(x1, y1), Offset(x2, y2), line);
      }
    }

    switch (condition) {
      case ToothCondition.rootCanal:
        draw([(7, 1, 7, 13)]);
      case ToothCondition.toExtract:
        draw([(2, 2, 12, 12), (12, 2, 2, 12)]);
      case ToothCondition.missing:
        draw([(2, 7, 12, 7)]);
      case ToothCondition.implant:
        draw([(7, 1, 7, 13), (3, 4, 11, 4), (4, 7, 10, 7), (4.5, 10, 9.5, 10)]);
      case ToothCondition.caries ||
          ToothCondition.filling ||
          ToothCondition.crown ||
          ToothCondition.sealant:
        canvas.drawRRect(
          RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(4)),
          Paint()..color = color,
        );
    }
  }

  @override
  bool shouldRepaint(_Sign old) =>
      old.condition != condition || old.color != color;
}

class ChartLegend extends StatelessWidget {
  const ChartLegend({super.key});

  @override
  Widget build(BuildContext context) => DfCard(
    padding: const EdgeInsets.all(Space.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Space.md,
      children: [
        Text(context.l10n.chartLegend, style: context.type.titleSmall),
        Wrap(
          spacing: 14,
          runSpacing: 9,
          children: [
            for (final condition in ToothCondition.values)
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 7,
                children: [
                  ConditionSign(condition),
                  Flexible(
                    child: Text(
                      context.l10n.conditionName(condition),
                      style: context.type.labelMedium!.copyWith(
                        fontWeight: FontWeight.w500,
                        color: context.colors.text,
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ],
    ),
  );
}

/// What was noted and treated, by day.
class ChartHistory extends StatelessWidget {
  const ChartHistory(this.chart, {super.key});

  final DentalChart chart;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final events = chart.history;
    if (events.isEmpty) {
      return Text(l10n.careHistoryEmpty, style: context.type.bodySmall);
    }
    return Wrap(
      spacing: Space.xl,
      runSpacing: Space.lg,
      children: [
        for (final event in events.reversed)
          SizedBox(
            width: 150,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  Dates.long(event.day, l10n.localeName),
                  style: context.type.bodySmall,
                ),
                Text(
                  [
                    if (event.resolved)
                      l10n.treatedCondition(l10n.conditionName(event.condition))
                    else
                      l10n.conditionName(event.condition),
                    isolateLtr(
                      event.teeth.map((tooth) => tooth.number).join(', '),
                    ),
                  ].join(l10n.listSeparator),
                  style: context.type.titleSmall!.copyWith(
                    color: context.colors.text,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
