import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_page_accessory.dart';
import 'package:material_ui/material_ui.dart';

/// Title and content of a section, with the margins of each layout.
class DfPage extends StatelessWidget {
  const DfPage({
    super.key,
    required this.title,
    required this.child,
    this.actions = const [],
    this.scrollable = true,
  });

  final String title;
  final Widget child;
  final List<Widget> actions;

  /// False when [child] scrolls by itself or fills the height.
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final desktop = Breakpoint.isDesktop(context);
    final header = Row(
      spacing: Space.sm,
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: desktop
                  ? context.type.headlineMedium
                  : context.type.headlineSmall,
            ),
          ),
        ),
        ...actions,
        // The desktop has it in its top bar.
        if (!desktop) ?PageAccessory.of(context),
      ],
    );
    final padding = EdgeInsets.all(desktop ? Space.xxl : 20);
    if (!scrollable) {
      return Padding(
        padding: padding,
        child: Column(
          spacing: Space.xl,
          children: [
            header,
            Expanded(child: child),
          ],
        ),
      );
    }
    return ListView(
      padding: padding,
      children: [
        header,
        const SizedBox(height: Space.xl),
        child,
      ],
    );
  }
}

class DfCard extends StatelessWidget {
  const DfCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Space.xl),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: context.colors.surface,
      borderRadius: BorderRadius.circular(Corner.card),
      border: Border.all(color: context.colors.line),
    ),
    child: child,
  );
}
