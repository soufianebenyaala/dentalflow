import 'package:material_ui/material_ui.dart';

/// A widget that the application frame adds to the title of every page. It
/// lets shared widgets show the synchronization badge without knowing it.
class PageAccessory extends InheritedWidget {
  const PageAccessory({
    super.key,
    required this.accessory,
    required super.child,
  });

  final Widget accessory;

  static Widget? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PageAccessory>()?.accessory;

  @override
  bool updateShouldNotify(PageAccessory oldWidget) =>
      accessory != oldWidget.accessory;
}
