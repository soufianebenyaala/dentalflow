import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_logo.dart';
import 'package:material_ui/material_ui.dart';

/// Meaning of a status. Each always comes with an icon and a label, never with
/// color alone.
enum DfTone { neutral, quiet, positive, attention, alert, active }

(Color background, Color foreground) toneColors(AppColors c, DfTone tone) =>
    switch (tone) {
      DfTone.neutral => (c.quiet, c.heading),
      DfTone.quiet => (c.quiet, c.secondary),
      DfTone.positive => (c.positive, c.link),
      DfTone.attention => (c.attention, c.onAttention),
      DfTone.alert => (c.alert, c.onAlert),
      DfTone.active => (c.primary, c.onPrimary),
    };

class DfBadge extends StatelessWidget {
  const DfBadge({
    super.key,
    required this.label,
    required this.icon,
    this.tone = DfTone.neutral,
    this.struck = false,
  });

  /// Cancelled things are struck through.
  final bool struck;
  final String label;
  final DfIcons icon;
  final DfTone tone;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = toneColors(context.colors, tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          DfIcon(icon, size: 13, color: foreground),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: context.type.labelSmall!.copyWith(
                color: foreground,
                decoration: struck ? TextDecoration.lineThrough : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class DfAlert extends StatelessWidget {
  const DfAlert({
    super.key,
    required this.title,
    required this.icon,
    this.body,
    this.tone = DfTone.neutral,
  });

  final String title;
  final String? body;
  final DfIcons icon;
  final DfTone tone;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = toneColors(context.colors, tone);
    return Semantics(
      liveRegion: tone == DfTone.alert,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(Corner.table),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 11,
          children: [
            DfIcon(icon, color: foreground),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: context.type.labelMedium!.copyWith(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: foreground,
                    ),
                  ),
                  if (body != null)
                    Text(
                      body!,
                      style: context.type.bodySmall!.copyWith(
                        fontWeight: FontWeight.w500,
                        color: foreground,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Empty and error states: what happened and what to do next.
class DfMessageState extends StatelessWidget {
  const DfMessageState({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });

  final DfIcons icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(Space.huge),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              DfIcon(icon, size: 44, color: context.colors.heading),
              PositionedDirectional(
                top: -7,
                end: -9,
                child: NowMarker(size: 16, color: context.colors.accent),
              ),
            ],
          ),
          const SizedBox(height: Space.lg),
          Text(
            title,
            textAlign: TextAlign.center,
            style: context.type.titleMedium,
          ),
          const SizedBox(height: Space.xs),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Text(
              body,
              textAlign: TextAlign.center,
              style: context.type.bodyLarge,
            ),
          ),
          if (action != null) ...[const SizedBox(height: Space.xl), action!],
        ],
      ),
    ),
  );
}
