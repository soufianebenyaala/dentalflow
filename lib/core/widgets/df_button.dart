import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:material_ui/material_ui.dart';

enum DfButtonKind { primary, secondary, consultation, destructive, ghost }

enum DfButtonSize {
  /// Main action of a mobile screen.
  large(52, 18),
  medium(44, 16),

  /// Two side by side on a phone.
  narrow(44, 12),

  /// Desktop bars and tables only, below the touch size of 44.
  compact(40, 14);

  const DfButtonSize(this.height, this.padding);

  final double height;
  final double padding;
}

class DfButton extends StatelessWidget {
  const DfButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = DfButtonKind.primary,
    this.size = DfButtonSize.medium,
    this.icon,
    this.busy = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final DfButtonKind kind;
  final DfButtonSize size;
  final DfIcons? icon;

  /// Shows a spinner and ignores presses, to avoid sending twice.
  final bool busy;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (background, foreground, border) = switch (kind) {
      DfButtonKind.primary => (c.primary, c.onPrimary, c.primary),
      DfButtonKind.secondary => (c.surface, c.heading, c.line),
      DfButtonKind.consultation => (c.accent, c.onAccent, c.accent),
      DfButtonKind.destructive => (c.alert, c.onAlert, c.alert),
      DfButtonKind.ghost => (Colors.transparent, c.link, Colors.transparent),
    };
    final button = TextButton(
      onPressed: busy ? () {} : onPressed,
      style: ButtonStyle(
        minimumSize: WidgetStatePropertyAll(Size(0, size.height)),
        padding: WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: size.padding, vertical: 6),
        ),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? background.withValues(alpha: background.a * 0.5)
              : background,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? foreground.withValues(alpha: 0.6)
              : foreground,
        ),
        textStyle: WidgetStatePropertyAll(
          size == DfButtonSize.compact
              ? context.type.labelMedium
              : context.type.labelLarge,
        ),
        shape: WidgetStateProperty.resolveWith(
          (states) => RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Corner.control),
            side: states.contains(WidgetState.focused)
                ? BorderSide(
                    color: c.accent,
                    width: 2.5,
                    strokeAlign: BorderSide.strokeAlignOutside,
                  )
                : BorderSide(color: border),
          ),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: Space.sm,
        children: [
          if (busy)
            SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: foreground,
              ),
            )
          else if (icon != null)
            DfIcon(icon!, size: 18, color: foreground),
          Flexible(child: Text(label, textAlign: TextAlign.center)),
        ],
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// A button with only an icon. [label] is read by screen readers and shown as
/// a tooltip.
class DfIconButton extends StatelessWidget {
  const DfIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.size = 44,
    this.outlined = false,
    this.filled = false,
    this.color,
  });

  final DfIcons icon;
  final String label;
  final VoidCallback? onPressed;
  final double size;
  final bool outlined;

  /// The main action of a page.
  final bool filled;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return IconButton(
      tooltip: label,
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      constraints: BoxConstraints.tightFor(width: size, height: size),
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        backgroundColor: filled
            ? c.primary
            : outlined
            ? c.surface
            : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Corner.control),
          side: outlined ? BorderSide(color: c.line) : BorderSide.none,
        ),
      ),
      icon: DfIcon(icon, color: color ?? (filled ? c.onPrimary : c.heading)),
    );
  }
}
