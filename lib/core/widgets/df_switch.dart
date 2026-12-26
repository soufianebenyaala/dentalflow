import 'package:dentalflow/app/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A setting that applies at once. The whole line can be pressed.
class DfSwitch extends StatelessWidget {
  const DfSwitch({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.help,
    this.trailing = false,
    this.labelShown = true,
  });

  final String label;
  final String? help;
  final bool value;

  /// The switch after the text, in a list of settings.
  final bool trailing;

  /// False in a table, where the line and the column already say it. The label
  /// is still read aloud.
  final bool labelShown;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        toggled: value,
        label: labelShown ? null : label,
        enabled: onChanged != null,
        child: InkWell(
          borderRadius: BorderRadius.circular(Corner.control),
          onTap: onChanged == null ? null : () => onChanged!(!value),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: !labelShown
                ? _bare(context)
                : Row(
                    spacing: Space.md,
                    children: [
                      if (!trailing) _track(context),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(label, style: context.type.bodyMedium),
                            if (help != null)
                              Text(help!, style: context.type.bodySmall),
                          ],
                        ),
                      ),
                      if (trailing) _track(context),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _bare(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    widthFactor: 1,
    child: _track(context),
  );

  Widget _track(BuildContext context) {
    final c = context.colors;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 46,
      height: 26,
      padding: const EdgeInsets.all(3),
      alignment: value
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      decoration: BoxDecoration(
        color: value ? c.accent : c.control,
        borderRadius: BorderRadius.circular(13),
      ),
      child: const DecoratedBox(
        decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle),
        child: SizedBox.square(dimension: 20),
      ),
    );
  }
}
