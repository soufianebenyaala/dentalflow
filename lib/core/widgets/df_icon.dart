import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// Icons of the design: 24 grid, 1.8 line, rounded ends. The paths are copied
/// from the canvas.
enum DfIcons {
  chevronDown('M5 9l7 7 7-7'),
  home('M4 11 12 4l8 7v8a1 1 0 0 1-1 1h-4v-6H9v6H5a1 1 0 0 1-1-1z'),
  patients(
    'M9 11a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7M2.5 20c.5-3.6 3-5.5 6.500-5.500s6 1.900 6.500 5.500M16 4.500a3.200 3.200 0 0 1 0 6.200M18 14.800c2 .7 3.200 2.400 3.500 5.200',
  ),
  calendar(
    'M5 6h14a1 1 0 0 1 1 1v12a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1V7a1 1 0 0 1 1-1M4 10.500h16M8 3.500V7M16 3.500V7',
  ),
  tooth(
    'M12 6.200C10.700 4.700 9.300 4 7.600 4 5 4 3.500 6 3.500 8.700c0 4 1.800 5 2.200 8.700.2 1.800.7 2.900 1.800 2.900 2.300 0 1.300-5.300 4.500-5.300s2.200 5.300 4.500 5.300c1.100 0 1.600-1.100 1.800-2.900.4-3.700 2.200-4.700 2.200-8.700C20.500 6 19 4 16.400 4c-1.700 0-3.100.7-4.400 2.200',
  ),
  star(
    'M12 4l2.400 5 5.600.7-4.100 3.800 1.100 5.500-5-2.700-5 2.700 1.100-5.500L4 9.700 9.600 9z',
  ),
  stethoscope(
    'M6 4v5a4 4 0 0 0 8 0V4M10 13v3a4 4 0 0 0 8 0v-2M18 14a2 2 0 1 0 0-4 2 2 0 0 0 0 4',
  ),
  prescription('M5 4v16M5 4h5a4 4 0 0 1 0 8H5M9 12l10 8M19 12l-8 8'),
  image('M4 5h16v14H4zM4 16l5-5 4 4 3-3 4 4M15.500 9.500v.1'),
  document('M6 3h8l5 5v13H6zM14 3v5h5M9 13h6M9 17h6'),
  card('M3 6h18v12H3zM3 10h18M7 15h3'),
  box('M4 8l8-4 8 4v8l-8 4-8-4zM4 8l8 4 8-4M12 12v8'),
  chart('M4 20h16M7 16v-5M12 16V6M17 16v-8'),
  person(
    'M12 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8M4 21c.6-4.500 3.700-7 8-7s7.400 2.500 8 7',
  ),
  globe(
    'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18M3 12h18M12 3c5 5 5 13 0 18M12 3c-5 5-5 13 0 18',
  ),
  settings(
    'M12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6M12 3v3M12 18v3M3 12h3M18 12h3M5.600 5.600l2.100 2.100M16.300 16.300l2.100 2.100M18.400 5.600l-2.100 2.100M7.700 16.300l-2.100 2.100',
  ),
  panel('M4 5h16v14H4zM9.500 5v14'),
  cloud('M7 18a4.500 4.500 0 0 1-.5-9A6 6 0 0 1 18 10a4 4 0 0 1 0 8z'),
  clock('M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18M12 7v5.500l3.500 2'),
  sync(
    'M20 11a8 8 0 0 0-14.500-3.500L4 9M4 4v5h5M4 13a8 8 0 0 0 14.500 3.500L20 15M20 20v-5h-5',
  ),
  cloudOff(
    'M7 18a4.500 4.500 0 0 1-.5-9M10 5.500A6 6 0 0 1 18 10a4 4 0 0 1 2 7M3 3l18 18M9 18h7',
  ),
  warning('M12 4 2.500 20h19zM12 10v5M12 17.500v.1'),
  bell('M6 16V11a6 6 0 0 1 12 0v5l1.500 2h-15zM10 21h4'),
  plus('M12 5v14M5 12h14'),
  chevronRight('M9 5l7 7-7 7', directional: true),
  minus('M5 12h14'),
  close('M6 6l12 12M18 6 6 18'),
  check('M4.500 12.500 10 18 20 6.500'),
  chevronLeft('M15 5l-7 7 7 7', directional: true),
  trash('M5 7h14M9 7V4h6v3M7 7l1 13h8l1-13'),
  lock('M6 11h12v9H6zM8.500 11V8a3.500 3.500 0 0 1 7 0v3'),
  eye(
    'M2.500 12S6 5.500 12 5.500 21.500 12 21.500 12 18 18.500 12 18.500 2.500 12 2.500 12M12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6',
  ),
  phone(
    'M6 3.500h3l1.500 4.500L8.500 10a12 12 0 0 0 5.500 5.500l2-2 4.500 1.500v3a2 2 0 0 1-2.200 2C10.500 19.500 4.500 13.500 4 5.700A2 2 0 0 1 6 3.500',
  ),
  grid('M4 5h6v6H4zM14 5h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z'),
  play('M7 5l12 7-12 7z'),
  download('M12 4v11M7 11l5 5 5-5M4 20h16'),
  camera(
    'M4 8h4l1.500-3h5L16 8h4v11H4zM12 16.500a3.500 3.500 0 1 0 0-7 3.500 3.500 0 0 0 0 7',
  ),
  search('M11 18a7 7 0 1 0 0-14 7 7 0 0 0 0 14M16.500 16.500 21 21'),
  database(
    'M12 8c4.400 0 8-1.100 8-2.500S16.400 3 12 3 4 4.100 4 5.500 7.600 8 12 8M4 5.500v13C4 19.900 7.600 21 12 21s8-1.100 8-2.500v-13M4 12c0 1.400 3.600 2.500 8 2.500s8-1.100 8-2.500',
  ),
  moon('M20 14A8.500 8.500 0 0 1 10 4a8.500 8.500 0 1 0 10 10'),
  edit('M4 20h4L20 8l-4-4L4 16zM13.500 6.500l4 4'),
  pill(
    'M10 5.500 5.500 10a4 4 0 0 0 8.500 8.500l4.500-4.500A4 4 0 0 0 10 5.500M9 9l6 6',
  ),
  upload('M12 16V5M7 9l5-5 5 5M4 20h16'),
  table('M4 5h16v14H4zM4 10h16M10 5v14'),
  mail('M4 6h16v12H4zM4 7l8 6 8-6'),
  printer('M7 9V3h10v6M7 17H4v-7h16v7h-3M7 14h10v7H7z'),
  move('M12 3v18M3 12h18M12 3 9 6M12 3l3 3M3 12l3-3M3 12l3 3');

  const DfIcons(this.path, {this.directional = false});

  final String path;

  /// Points forward or back, so it turns around in right to left layouts.
  final bool directional;
}

class DfIcon extends StatelessWidget {
  const DfIcon(this.icon, {super.key, this.size = 20, this.color});

  final DfIcons icon;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => SvgPicture.string(
    '<svg viewBox="0 0 24 24"><path d="${icon.path}" fill="none" '
    'stroke="#000" stroke-width="1.8" stroke-linecap="round" '
    'stroke-linejoin="round"/></svg>',
    width: size,
    height: size,
    matchTextDirection: icon.directional,
    excludeFromSemantics: true,
    colorFilter: ColorFilter.mode(
      color ?? IconTheme.of(context).color ?? Colors.black,
      BlendMode.srcIn,
    ),
  );
}
