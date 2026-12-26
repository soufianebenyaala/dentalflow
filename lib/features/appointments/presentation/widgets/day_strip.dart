import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:material_ui/material_ui.dart';

/// The days of a week, one of them chosen.
class DayStrip extends StatelessWidget {
  const DayStrip({
    super.key,
    required this.days,
    required this.selected,
    required this.onChanged,
    this.marked = const {},
    this.outlined = false,
  });

  final List<DateTime> days;
  final DateTime selected;
  final ValueChanged<DateTime> onChanged;

  /// Days with a point under them.
  final Set<DateTime> marked;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      spacing: 6,
      children: [
        for (final day in days)
          Expanded(
            child: Semantics(
              button: true,
              inMutuallyExclusiveGroup: true,
              selected: day == selected,
              label: Dates.weekdayLong(day, context.l10n.localeName),
              excludeSemantics: true,
              child: Material(
                color: day == selected
                    ? c.primary
                    : outlined
                    ? c.surface
                    : Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(Corner.control),
                  side: outlined
                      ? BorderSide(color: day == selected ? c.primary : c.line)
                      : BorderSide.none,
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(Corner.control),
                  onTap: () => onChanged(day),
                  child: Container(
                    height: 60,
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    alignment: Alignment.center,
                    child: FittedBox(
                      child: Column(
                        children: [
                          Text(
                            Dates.weekdayShort(day, context.l10n.localeName),
                            style: context.type.labelSmall!.copyWith(
                              color: day == selected
                                  ? c.onPrimary
                                  : c.secondary,
                            ),
                          ),
                          Text(
                            '${day.day}',
                            style: context.type.titleMedium!.copyWith(
                              color: day == selected ? c.onPrimary : c.heading,
                            ),
                          ),
                          if (!outlined)
                            Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: marked.contains(day)
                                    ? c.accent
                                    : Colors.transparent,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
