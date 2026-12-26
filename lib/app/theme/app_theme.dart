import 'package:dentalflow/app/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

abstract final class AppTheme {
  static final light = _build(AppColors.light, Brightness.light);
  static final dark = _build(AppColors.dark, Brightness.dark);

  static ThemeData _build(AppColors c, Brightness brightness) {
    TextStyle style(double size, FontWeight weight, Color color) => TextStyle(
      fontFamily: 'Plus Jakarta Sans',
      fontFamilyFallback: const ['IBM Plex Sans Arabic'],
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: 1.4,
      // Without this, Material adds its own spacing.
      letterSpacing: 0,
    );
    TextStyle title(double size) => style(
      size,
      FontWeight.w700,
      c.heading,
    ).copyWith(height: 1.25, letterSpacing: -0.02 * size);

    final text = TextTheme(
      displaySmall: title(32),
      headlineLarge: title(28),
      headlineMedium: title(26),
      headlineSmall: title(24),
      titleLarge: style(19, FontWeight.w700, c.heading),
      titleMedium: style(17, FontWeight.w700, c.heading),
      titleSmall: style(15, FontWeight.w600, c.heading),
      bodyLarge: style(15.5, FontWeight.w400, c.secondary),
      bodyMedium: style(15, FontWeight.w400, c.text),
      bodySmall: style(13.5, FontWeight.w400, c.secondary),
      labelLarge: style(15, FontWeight.w600, c.heading),
      labelMedium: style(14, FontWeight.w600, c.heading),
      labelSmall: style(12.5, FontWeight.w600, c.secondary),
    );

    OutlineInputBorder field(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(Corner.control),
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      brightness: brightness,
      fontFamily: 'Plus Jakarta Sans',
      fontFamilyFallback: const ['IBM Plex Sans Arabic'],
      scaffoldBackgroundColor: c.page,
      canvasColor: c.surface,
      dividerColor: c.line,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: c.primary,
        onPrimary: c.onPrimary,
        secondary: c.accent,
        onSecondary: c.onAccent,
        error: c.onAlert,
        onError: c.alert,
        surface: c.surface,
        onSurface: c.text,
        outline: c.control,
        outlineVariant: c.line,
        surfaceTint: Colors.transparent,
      ),
      textTheme: text,
      extensions: [c],
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: c.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        hintStyle: text.bodyMedium!.copyWith(color: c.secondary),
        errorStyle: style(13, FontWeight.w600, c.onAlert),
        border: field(c.control),
        enabledBorder: field(c.control),
        focusedBorder: field(c.accent, 2.5),
        errorBorder: field(c.onAlert),
        focusedErrorBorder: field(c.onAlert, 2.5),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Corner.sheet),
        ),
      ),
    );
  }
}
