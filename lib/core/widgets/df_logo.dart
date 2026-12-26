import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// The logo files are exported from the design and never redrawn.
class DfLogo extends StatelessWidget {
  const DfLogo({super.key, required this.width, this.onNavy});

  final double width;

  /// Uses the reversed version. By default it follows the theme.
  final bool? onNavy;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    _reversed(context, onNavy)
        ? 'assets/brand/logo_reversed.svg'
        : 'assets/brand/logo.svg',
    width: width,
    height: width * 400 / 2383,
    semanticsLabel: 'DentalFlow',
  );
}

class DfSymbol extends StatelessWidget {
  const DfSymbol({super.key, required this.size, this.onNavy});

  final double size;
  final bool? onNavy;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    _reversed(context, onNavy)
        ? 'assets/brand/symbol_reversed.svg'
        : 'assets/brand/symbol.svg',
    width: size,
    height: size,
    semanticsLabel: 'DentalFlow',
  );
}

bool _reversed(BuildContext context, bool? onNavy) =>
    onNavy ?? Theme.of(context).brightness == Brightness.dark;

/// The teal cusp of the symbol, which marks the current place. Decorative:
/// something else must always carry the same information.
class NowMarker extends StatelessWidget {
  const NowMarker({super.key, this.size = 9, required this.color});

  final double size;
  final Color color;

  static const _cusp =
      'M221.52 27.78C241.68 10.24 266.82 0 294 0C354 0 400 46 400 106C400 '
      '136.76 394.71 167.21 388.06 198.7C385.68 209.98 373.18 213.24 364.42 '
      '205.74C309.04 158.28 232.39 144.81 216.82 40.81C216.1 36.01 217.85 '
      '30.97 221.52 27.78Z';

  @override
  Widget build(BuildContext context) => SvgPicture.string(
    '<svg viewBox="216 0 184 212"><path d="$_cusp"/></svg>',
    width: size,
    height: size,
    excludeFromSemantics: true,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
  );
}
