import 'package:dentalflow/app/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Parts of one record. They scroll sideways when the width is short.
class DfTabs<T> extends StatelessWidget {
  const DfTabs({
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
      width: double.infinity,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          spacing: 22,
          children: [
            for (final MapEntry(:key, value: label) in options.entries)
              Semantics(
                button: true,
                inMutuallyExclusiveGroup: true,
                selected: key == value,
                child: InkWell(
                  onTap: () => onChanged(key),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 46),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          width: 2.5,
                          color: key == value ? c.accent : Colors.transparent,
                        ),
                      ),
                    ),
                    child: Text(
                      label,
                      style: context.type.labelMedium!.copyWith(
                        fontSize: 14.5,
                        color: key == value ? c.heading : c.secondary,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
