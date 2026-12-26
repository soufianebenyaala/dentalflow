import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:material_ui/material_ui.dart';

class DfSelect<T extends Object> extends StatelessWidget {
  const DfSelect({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.hint,
  });

  final String label;

  /// Null until something is chosen: [hint] is shown.
  final T? value;
  final String? hint;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: [
      ExcludeSemantics(child: Text(label, style: context.type.labelMedium)),
      Semantics(
        label: label,
        child: DropdownButtonFormField<T>(
          initialValue: value,
          hint: hint == null
              ? null
              : Text(
                  hint!,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.bodyMedium!.copyWith(
                    color: context.colors.secondary,
                  ),
                ),
          isExpanded: true,
          icon: DfIcon(
            DfIcons.chevronDown,
            size: 16,
            color: context.colors.secondary,
          ),
          style: context.type.bodyMedium,
          dropdownColor: context.colors.surface,
          items: [
            for (final MapEntry(:key, value: text) in options.entries)
              DropdownMenuItem(
                value: key,
                child: Text(text, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (value) {
            if (value != null) onChanged(value);
          },
        ),
      ),
    ],
  );
}

/// One choice among a few, as chips that wrap.
class DfChips<T> extends StatelessWidget {
  const DfChips({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Space.sm,
      children: [
        Text(label, style: context.type.labelMedium),
        Wrap(
          spacing: Space.sm,
          runSpacing: Space.sm,
          children: [
            for (final MapEntry(:key, value: text) in options.entries)
              DfChip(
                label: text,
                selected: key == value,
                exclusive: true,
                onTap: () => onChanged(key),
              ),
          ],
        ),
      ],
    );
  }
}

/// A choice that is on or off.
class DfChip extends StatelessWidget {
  const DfChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.exclusive = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Choosing it removes the choice of its neighbors.
  final bool exclusive;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      inMutuallyExclusiveGroup: exclusive,
      selected: selected,
      button: true,
      child: Material(
        color: selected ? c.primary : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Corner.control),
          side: BorderSide(color: selected ? c.primary : c.line),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(Corner.control),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: context.type.labelMedium!.copyWith(
                    color: selected ? c.onPrimary : c.heading,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
