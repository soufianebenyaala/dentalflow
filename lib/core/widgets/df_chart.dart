import 'package:dentalflow/app/theme/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// A column of [DfBarChart]: [value] gives the height, [text] is written.
typedef DfBar = ({String label, String text, double value});

/// Columns with their value written above. The last one is the current one.
/// The numbers are readable without the drawing.
class DfBarChart extends StatelessWidget {
  const DfBarChart(this.bars, {super.key, this.height = 200});

  final List<DfBar> bars;

  /// Of the highest column.
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final highest = bars.fold(
      0.0,
      (max, bar) => bar.value > max ? bar.value : max,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final (index, bar) in bars.indexed)
          Expanded(
            child: MergeSemantics(
              child: Column(
                spacing: 6,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      bar.text,
                      style: context.type.labelSmall!.copyWith(
                        color: colors.text,
                      ),
                    ),
                  ),
                  Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(maxWidth: 40),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    // Something stays visible at zero.
                    height: highest <= 0
                        ? 2
                        : (height * bar.value / highest).clamp(2, height),
                    decoration: BoxDecoration(
                      color: index == bars.length - 1
                          ? colors.accent
                          : colors.control,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(4),
                      ),
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      bar.label,
                      style: context.type.bodySmall!.copyWith(fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// A share of a whole, as a line. Decorative: the number is always beside it.
class DfMeter extends StatelessWidget {
  const DfMeter(this.value, {super.key, this.height = 8});

  /// From 0 to 1.
  final double value;
  final double height;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: LinearProgressIndicator(
        value: value.clamp(0, 1),
        minHeight: height,
        backgroundColor: context.colors.quiet,
        color: context.colors.accent,
      ),
    ),
  );
}

/// How a number changed, with the last value written. The labels are under it.
class DfLineChart extends StatelessWidget {
  const DfLineChart(this.points, {super.key, this.height = 110});

  final List<DfBar> points;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final last = points.lastOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.xs,
      children: [
        if (last != null)
          Text(
            last.text,
            textAlign: TextAlign.end,
            style: context.type.labelSmall!.copyWith(color: colors.text),
          ),
        ExcludeSemantics(
          child: CustomPaint(
            size: Size.fromHeight(height),
            painter: _LinePainter(
              [for (final point in points) point.value],
              line: colors.accent,
              fill: colors.positive,
              grid: colors.line,
              rightToLeft: Directionality.of(context) == TextDirection.rtl,
            ),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final point in points)
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Semantics(
                    label: '${point.label} ${point.text}',
                    child: ExcludeSemantics(
                      child: Text(
                        point.label,
                        style: context.type.bodySmall!.copyWith(fontSize: 12),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _LinePainter extends CustomPainter {
  const _LinePainter(
    this.values, {
    required this.line,
    required this.fill,
    required this.grid,
    required this.rightToLeft,
  });

  final List<double> values;
  final Color line;
  final Color fill;
  final Color grid;
  final bool rightToLeft;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()..color = grid;
    for (final share in [0.33, 0.66, 1.0]) {
      final y = size.height * share;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    if (values.length < 2) return;
    // From zero, so that the slope does not exaggerate.
    final highest = values.fold(1.0, (max, v) => v > max ? v : max);
    final step = size.width / (values.length - 1);
    final points = [
      for (final (index, value) in values.indexed)
        Offset(
          rightToLeft ? size.width - index * step : index * step,
          size.height - (size.height - 6) * value / highest,
        ),
    ];
    final path = Path()..addPolygon(points, false);
    canvas
      ..drawPath(
        Path.from(path)
          ..lineTo(points.last.dx, size.height)
          ..lineTo(points.first.dx, size.height)
          ..close(),
        Paint()..color = fill,
      )
      ..drawPath(
        path,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      )
      ..drawCircle(points.last, 4, Paint()..color = line);
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      !listEquals(old.values, values) ||
      old.line != line ||
      old.fill != fill ||
      old.grid != grid ||
      old.rightToLeft != rightToLeft;
}
