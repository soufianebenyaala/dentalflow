import 'package:material_ui/material_ui.dart';

/// Spacing steps of the "Foundations" artboard.
abstract final class Space {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 18;
  static const double xxl = 24;
  static const double huge = 32;
  static const double giant = 48;
}

abstract final class Corner {
  static const double badge = 8;
  static const double control = 10;
  static const double table = 12;
  static const double card = 14;
  static const double sheet = 20;
}

/// Widths where the layout changes. See docs/design_system.md.
abstract final class Breakpoint {
  static const double sidebar = 840;
  static const double fullSidebar = 1200;

  static bool isDesktop(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= sidebar;
}

/// Colors by role. Features read them with `context.colors`.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.page,
    required this.surface,
    required this.quiet,
    required this.line,
    required this.control,
    required this.text,
    required this.secondary,
    required this.heading,
    required this.primary,
    required this.onPrimary,
    required this.accent,
    required this.onAccent,
    required this.link,
    required this.positive,
    required this.attention,
    required this.onAttention,
    required this.alert,
    required this.onAlert,
    required this.sidebar,
    required this.shadow,
  });

  static const light = AppColors(
    page: Color(0xFFF5F8FA),
    surface: Color(0xFFFFFFFF),
    quiet: Color(0xFFF0F4F7),
    line: Color(0xFFDFE6EC),
    control: Color(0xFF8296A8),
    text: Color(0xFF1D2939),
    secondary: Color(0xFF667085),
    heading: Color(0xFF12304A),
    primary: Color(0xFF12304A),
    onPrimary: Color(0xFFFFFFFF),
    accent: Color(0xFF13A89E),
    onAccent: Color(0xFF08202F),
    link: Color(0xFF0B7A73),
    positive: Color(0xFFE3F5F2),
    attention: Color(0xFFFFF1D6),
    onAttention: Color(0xFF8A5200),
    alert: Color(0xFFFDECEA),
    onAlert: Color(0xFFB4322A),
    sidebar: Color(0xFF12304A),
    shadow: Color(0x3812304A),
  );

  static const dark = AppColors(
    page: Color(0xFF0A1B2A),
    surface: Color(0xFF12304A),
    quiet: Color(0xFF1A3D5A),
    line: Color(0xFF28496A),
    control: Color(0xFF5D7F9C),
    text: Color(0xFFE8EFF4),
    secondary: Color(0xFFA9BBCA),
    heading: Color(0xFFFFFFFF),
    primary: Color(0xFF65D6C5),
    onPrimary: Color(0xFF0A1B2A),
    accent: Color(0xFF65D6C5),
    onAccent: Color(0xFF08202F),
    link: Color(0xFF65D6C5),
    positive: Color(0xFF174A57),
    attention: Color(0xFF40351F),
    onAttention: Color(0xFFF6C878),
    alert: Color(0xFF472A33),
    onAlert: Color(0xFFFFA59C),
    sidebar: Color(0xFF0D2438),
    shadow: Color(0x80000000),
  );

  final Color page;
  final Color surface;
  final Color quiet;
  final Color line;
  final Color control;
  final Color text;
  final Color secondary;
  final Color heading;
  final Color primary;
  final Color onPrimary;
  final Color accent;
  final Color onAccent;
  final Color link;
  final Color positive;
  final Color attention;
  final Color onAttention;
  final Color alert;
  final Color onAlert;
  final Color sidebar;
  final Color shadow;

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

/// Around an X-ray, in both themes: a bright surround hides its details.
abstract final class OnBlack {
  static const background = Color(0xFF0B1116);
  static const control = Color(0xFF1D2932);
  static const text = Color(0xFFE8EFF4);
  static const secondary = Color(0xFFA9BBCA);
}

/// Colors that stay the same in both themes because they sit on navy.
abstract final class OnNavy {
  static const text = Color(0xFFFFFFFF);
  static const idle = Color(0xFFBACAD8);
  static const secondary = Color(0xFFA9BBCA);
  static const selected = Color(0xFF24506F);
  static const line = Color(0xFF2B4E6B);

  /// What happens now, and links.
  static const accent = Color(0xFF65D6C5);

  /// What must be known, such as an allergy.
  static const attention = Color(0xFFF6C878);
}

extension AppThemeContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
  TextTheme get type => Theme.of(this).textTheme;
}
