import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/dental_colors.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_choice.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/features/odontogram/domain/dental_chart.dart';
import 'package:dentalflow/features/odontogram/domain/tooth.dart';
import 'package:dentalflow/features/odontogram/presentation/odontogram_labels.dart';
import 'package:dentalflow/features/odontogram/presentation/widgets/tooth_painter.dart';
import 'package:material_ui/material_ui.dart';

typedef ToothTap = void Function(Tooth tooth, ToothSurface? surface);

/// All the teeth when there is room, one side at a time on a phone. The mouth
/// keeps its orientation in Arabic: the right of the patient is on the left.
class ToothChart extends StatefulWidget {
  const ToothChart({
    super.key,
    required this.chart,
    required this.dentition,
    required this.selected,
    required this.onTap,
  });

  static const _wholeWidth = 520.0;

  final DentalChart chart;
  final Dentition dentition;
  final Tooth? selected;
  final ToothTap onTap;

  @override
  State<ToothChart> createState() => _ToothChartState();
}

class _ToothChartState extends State<ToothChart> {
  bool _left = false;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => box.maxWidth >= ToothChart._wholeWidth
        ? _whole(context)
        : _half(context),
  );

  Widget _whole(BuildContext context) {
    final l10n = context.l10n;
    final small = context.type.bodySmall!;
    return DfCard(
      padding: const EdgeInsets.all(20),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          spacing: Space.lg,
          children: [
            Row(
              spacing: Space.md,
              children: [
                Text(l10n.rightSide, style: small),
                Expanded(
                  child: Container(height: 1, color: context.colors.line),
                ),
                Text(l10n.leftSide, style: small),
              ],
            ),
            _jaw(upper: true, sides: const [false, true]),
            Container(height: 1, color: context.colors.line),
            _jaw(upper: false, sides: const [false, true]),
          ],
        ),
      ),
    );
  }

  Widget _half(BuildContext context) {
    final l10n = context.l10n;
    final small = context.type.bodySmall!;
    return DfCard(
      padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          _Overview(widget.chart, widget.dentition),
          Text(l10n.upperJaw, style: small, textAlign: TextAlign.center),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Column(
              spacing: Space.md,
              children: [
                _jaw(upper: true, sides: [_left]),
                Container(height: 1, color: context.colors.line),
                _jaw(upper: false, sides: [_left]),
              ],
            ),
          ),
          Text(l10n.lowerJaw, style: small, textAlign: TextAlign.center),
          DfSegments<bool>(
            value: _left,
            options: {false: l10n.rightSide, true: l10n.leftSide},
            onChanged: (left) => setState(() => _left = left),
          ),
        ],
      ),
    );
  }

  Widget _jaw({required bool upper, required List<bool> sides}) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final left in sides)
        for (final tooth in Tooth.row(
          widget.dentition,
          upper: upper,
          left: left,
        ))
          Expanded(
            child: _ToothButton(
              tooth,
              key: ValueKey(tooth),
              chart: widget.chart,
              selected: tooth == widget.selected,
              onTap: widget.onTap,
            ),
          ),
    ],
  );
}

class _ToothButton extends StatelessWidget {
  const _ToothButton(
    this.tooth, {
    super.key,
    required this.chart,
    required this.selected,
    required this.onTap,
  });

  final Tooth tooth;
  final DentalChart chart;
  final bool selected;
  final ToothTap onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final colors = context.dentalColors;
    final look = chart.lookOf(tooth);
    final parts = [
      AspectRatio(
        aspectRatio: toothAspect(tooth.dentition),
        child: CustomPaint(painter: ToothPainter(tooth, look, colors)),
      ),
      FractionallySizedBox(
        widthFactor: 0.66,
        child: AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(
            builder: (_, box) => GestureDetector(
              onTapUp: (tap) => onTap(
                tooth,
                tooth.surfaceAt(
                  SurfacesPainter.placeAt(tap.localPosition / box.maxWidth),
                ),
              ),
              child: CustomPaint(painter: SurfacesPainter(tooth, look, colors)),
            ),
          ),
        ),
      ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
        decoration: BoxDecoration(
          color: selected ? c.primary : null,
          borderRadius: BorderRadius.circular(6),
        ),
        // The place of a number is as narrow as the tooth.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '${tooth.number}',
            style: context.type.labelMedium!.copyWith(
              height: 1.1,
              color: selected ? c.onPrimary : c.secondary,
            ),
          ),
        ),
      ),
    ];
    return Semantics(
      button: true,
      selected: selected,
      label: context.l10n.toothSemantics(tooth, chart),
      onTap: () => onTap(tooth, null),
      excludeSemantics: true,
      child: Material(
        color: selected ? c.positive : Colors.transparent,
        borderRadius: BorderRadius.circular(Corner.control),
        child: InkWell(
          borderRadius: BorderRadius.circular(Corner.control),
          onTap: () => onTap(tooth, null),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              spacing: 6,
              children: tooth.isUpper ? parts : parts.reversed.toList(),
            ),
          ),
        ),
      ),
    );
  }
}

/// The whole mouth in small, above the side being shown.
class _Overview extends StatelessWidget {
  const _Overview(this.chart, this.dentition);

  final DentalChart chart;
  final Dentition dentition;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        spacing: 4,
        children: [
          for (final upper in [true, false])
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 3,
              children: [
                for (final left in [false, true]) ...[
                  if (left) const SizedBox(width: 2),
                  for (final tooth in Tooth.row(
                    dentition,
                    upper: upper,
                    left: left,
                  ))
                    _dot(context, tooth),
                ],
              ],
            ),
        ],
      ),
    ),
  );

  Widget _dot(BuildContext context, Tooth tooth) {
    final colors = context.dentalColors;
    final look = chart.lookOf(tooth);
    final condition = look.has(ToothCondition.crown)
        ? ToothCondition.crown
        : look.surfaces[ToothSurface.occlusal] ??
              look.surfaces.values.firstOrNull;
    final alpha = look.has(ToothCondition.missing) ? 0.22 : 1.0;
    return Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        color: (condition == null ? colors.surface : colors.of(condition))
            .withValues(alpha: alpha),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: colors.outline.withValues(alpha: alpha),
          width: 1.5,
        ),
      ),
    );
  }
}
