import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:material_ui/material_ui.dart';

const _barrier = Color(0x6B0D1F30);

/// A short task over the page: a sheet from the bottom on mobile, a dialog on
/// desktop. With [dismissible] false, a tap outside does not lose what was
/// typed. It closes with the page when the session changes.
Future<T?> showDfPanel<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
  double width = 440,
  bool dismissible = true,
}) {
  if (Breakpoint.isDesktop(context)) {
    return showDialog<T>(
      context: context,
      barrierDismissible: dismissible,
      barrierColor: _barrier,
      builder: (context) => Dialog(
        backgroundColor: context.colors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width),
          child: _PanelContent(
            title: title,
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            child: builder(context),
          ),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: dismissible,
    enableDrag: dismissible,
    barrierColor: _barrier,
    backgroundColor: context.colors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (context) => Padding(
      // Stays above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: _PanelContent(
        title: title,
        handle: true,
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
        child: builder(context),
      ),
    ),
  );
}

class _PanelContent extends StatelessWidget {
  const _PanelContent({
    required this.title,
    required this.padding,
    required this.child,
    this.handle = false,
  });

  final String title;
  final EdgeInsets padding;
  final Widget child;
  final bool handle;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: padding,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        if (handle)
          Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: context.colors.line,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        Row(
          spacing: Space.md,
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(title, style: context.type.titleLarge),
              ),
            ),
            DfIconButton(
              icon: DfIcons.close,
              label: context.l10n.close,
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
        child,
      ],
    ),
  );
}

/// Confirms something that just succeeded. Failures use an alert, which stays.
void showDfToast(BuildContext context, String message) {
  final colors = context.colors;
  final style = context.type.labelMedium!.copyWith(color: OnNavy.text);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        backgroundColor: Colors.transparent,
        content: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 340),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: BoxDecoration(
              // Navy in both themes, one step above the page in dark.
              color: Theme.of(context).brightness == Brightness.dark
                  ? OnNavy.selected
                  : colors.sidebar,
              borderRadius: BorderRadius.circular(Corner.table),
              boxShadow: [
                BoxShadow(
                  color: colors.shadow,
                  offset: const Offset(0, 20),
                  blurRadius: 60,
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 10,
              children: [
                const DfIcon(DfIcons.check, size: 18, color: OnNavy.text),
                Flexible(child: Text(message, style: style)),
              ],
            ),
          ),
        ),
      ),
    );
}
