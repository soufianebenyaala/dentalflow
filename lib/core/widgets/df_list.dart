import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:material_ui/material_ui.dart';

/// Line of a list: icon or initials, title, support text and a status.
class DfListRow extends StatelessWidget {
  const DfListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.leading,
    this.trailing,
    this.onTap,
    this.last = false,
  });

  final String title;
  final String? subtitle;
  final DfIcons? icon;

  /// Used instead of [icon].
  final Widget? leading;

  /// A badge or an amount. Without it, a row that opens shows a chevron.
  final Widget? trailing;
  final VoidCallback? onTap;

  /// The last row has no line under it.
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final leading =
        this.leading ??
        (icon == null
            ? null
            : Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.quiet,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: DfIcon(icon!, color: c.heading),
              ));
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: last
            ? null
            : BoxDecoration(
                border: Border(bottom: BorderSide(color: c.line)),
              ),
        child: Row(
          spacing: 13,
          children: [
            ?leading,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    title,
                    style: context.type.titleSmall!.copyWith(
                      fontSize: 15.5,
                      color: c.text,
                    ),
                  ),
                  if (subtitle != null)
                    Text(subtitle!, style: context.type.bodySmall),
                ],
              ),
            ),
            if (trailing != null)
              trailing!
            else if (onTap != null)
              DfIcon(DfIcons.chevronRight, size: 17, color: c.secondary),
          ],
        ),
      ),
    );
  }
}

/// Initials of a person in a circle.
class DfInitials extends StatelessWidget {
  const DfInitials(this.name, {super.key, this.size = 34});

  final String name;
  final double size;

  static String of(String name) {
    final words = name
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty && word.toLowerCase() != 'dr')
        .toList();
    // Two Arabic letters side by side would join into something else.
    final single =
        words.isNotEmpty && RegExp('^[\u0600-\u06FF]').hasMatch(words.first);
    return [
      for (final word in words.take(single ? 1 : 2)) word.characters.first,
    ].join().toUpperCase();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CircleAvatar(
      radius: size / 2,
      backgroundColor: context.colors.positive,
      child: Text(
        of(name),
        textScaler: TextScaler.noScaling,
        style: context.type.labelSmall!.copyWith(
          fontSize: size * 0.37,
          fontWeight: FontWeight.w700,
          color: context.colors.link,
        ),
      ),
    ),
  );
}

/// Loading state: the shape of the list to come.
class DfListSkeleton extends StatelessWidget {
  const DfListSkeleton({super.key, required this.label, this.rows = 3});

  /// Read by screen readers.
  final String label;
  final int rows;

  @override
  Widget build(BuildContext context) {
    Widget block({double? width, required double height}) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.colors.quiet,
        borderRadius: BorderRadius.circular(6),
      ),
    );
    return Semantics(
      label: label,
      child: DfCard(
        padding: const EdgeInsets.all(Space.lg),
        child: Column(
          spacing: Space.xl,
          children: [
            for (var i = 0; i < rows; i++)
              Row(
                spacing: Space.md,
                children: [
                  block(width: 42, height: 42),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: Space.sm,
                      children: [
                        FractionallySizedBox(
                          widthFactor: 0.6,
                          child: block(height: 14),
                        ),
                        FractionallySizedBox(
                          widthFactor: 0.38,
                          child: block(height: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
