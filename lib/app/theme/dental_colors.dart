import 'package:material_ui/material_ui.dart';

/// Colors of the tooth chart, those of the "Odontogramme" artboards. Shape and
/// label always say the same thing as the color.
class DentalColors {
  const DentalColors._({
    required this.caries,
    required this.root,
    required this.enamel,
    required this.surface,
    required this.outline,
    required this.ink,
    required this.implant,
    required this.extraction,
  });

  static const _light = DentalColors._(
    caries: Color(0xFFD4483F),
    root: Color(0xFFE6DFD2),
    enamel: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    outline: Color(0xFF8296A8),
    ink: Color(0xFF12304A),
    implant: Color(0xFFF0F4F7),
    extraction: Color(0xFFB4322A),
  );

  static const _dark = DentalColors._(
    caries: Color(0xFFFF8B80),
    root: Color(0xFFB9B4A6),
    enamel: Color(0xFFF3F7FA),
    surface: Color(0xFF12304A),
    outline: Color(0xFF5D7F9C),
    ink: Color(0xFFFFFFFF),
    implant: Color(0xFF1A3D5A),
    extraction: Color(0xFFFFA59C),
  );

  final Color caries;
  Color get filling => const Color(0xFF13A89E);
  Color get crown => const Color(0xFFE9B949);
  Color get sealant => const Color(0xFF8FB7D9);
  final Color root;
  final Color enamel;
  final Color surface;
  final Color outline;

  /// Root canals and implants.
  final Color ink;
  final Color implant;
  final Color extraction;
}

extension DentalColorsOfTheme on BuildContext {
  DentalColors get dentalColors => Theme.of(this).brightness == Brightness.dark
      ? DentalColors._dark
      : DentalColors._light;
}
