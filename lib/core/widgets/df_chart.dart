import 'package:dentalflow/app/theme/tokens.dart';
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
