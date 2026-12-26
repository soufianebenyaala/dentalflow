import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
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
    this.parent,
    this.subtitle,
    this.leading,
  });

  final String title;

  /// Under the title. On desktop, a page under another one has a path instead.
  final String? subtitle;

  /// Before the title.
  final Widget? leading;
  final Widget child;
  final List<Widget> actions;

  /// False when [child] scrolls by itself or fills the height.
  final bool scrollable;

  /// The page above: a way back before the title on mobile, a path over the
  /// title on desktop.
  final DfPageParent? parent;

  @override
  Widget build(BuildContext context) {
    // The desktop has its top bar above the page.
    if (Breakpoint.isDesktop(context)) return _content(context);
    return SafeArea(bottom: false, child: _content(context));
  }

  Widget _content(BuildContext context) {
    final desktop = Breakpoint.isDesktop(context);
    final bar = Row(
      spacing: Space.sm,
      children: [
        if (parent != null && !desktop)
          DfIconButton(
            icon: DfIcons.chevronLeft,
            label: context.l10n.back,
            onPressed: parent!.onOpen,
          ),
        ?leading,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: desktop
                      ? context.type.headlineMedium
                      : context.type.headlineSmall,
                ),
              ),
              if (subtitle case final subtitle? when !desktop || parent == null)
                Text(subtitle, style: context.type.bodySmall),
            ],
          ),
        ),
        ...actions,
        // The desktop has it in its top bar, and a page under another one
        // leaves the place to its title.
        if (!desktop && parent == null) ?PageAccessory.of(context),
      ],
    );
    final header = parent == null || !desktop
        ? bar
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [_path(context, parent!), bar],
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

  Widget _path(BuildContext context, DfPageParent parent) => Row(
    spacing: Space.sm,
    children: [
      InkWell(
        onTap: parent.onOpen,
        child: Text(
          parent.label,
          style: context.type.labelMedium!.copyWith(color: context.colors.link),
        ),
      ),
      DfIcon(DfIcons.chevronRight, size: 14, color: context.colors.secondary),
      Flexible(child: Text(parent.current, style: context.type.bodySmall)),
    ],
  );
}

typedef DfPageParent = ({String label, String current, VoidCallback onOpen});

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

/// Where the back button of the system leads from a page that is not above
/// another one in the navigator.
class BackTo extends StatelessWidget {
  const BackTo(this.onBack, {super.key, required this.child});

  final VoidCallback onBack;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) onBack();
    },
    child: child,
  );
}
