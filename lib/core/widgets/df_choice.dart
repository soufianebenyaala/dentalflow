import 'package:dentalflow/app/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Segmented control: one choice among a few, all visible.
class DfSegments<T> extends StatelessWidget {
  const DfSegments({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.quiet,
        borderRadius: BorderRadius.circular(Corner.control),
      ),
      child: Row(
        children: [
          for (final MapEntry(:key, value: label) in options.entries)
            Expanded(
              child: Semantics(
                inMutuallyExclusiveGroup: true,
                selected: key == value,
                button: true,
                child: Material(
                  color: key == value ? c.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(Corner.badge),
                  elevation: key == value ? 1 : 0,
                  shadowColor: c.shadow,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(Corner.badge),
                    onTap: () => onChanged(key),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Center(
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: context.type.labelMedium!.copyWith(
                            color: key == value ? c.heading : c.secondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
