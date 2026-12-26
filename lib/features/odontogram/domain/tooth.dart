import 'package:equatable/equatable.dart';

enum Dentition { permanent, primary }

enum ToothKind {
  centralIncisor,
  lateralIncisor,
  canine,
  firstPremolar,
  secondPremolar,
  firstMolar,
  secondMolar,
  thirdMolar,
}

/// Where a surface is drawn, seen from the front of the patient.
enum SurfacePlace { top, left, center, right, bottom }

enum ToothSurface {
  /// Towards the lips and cheeks.
  vestibular('V'),

  /// Where the teeth meet. The edge of a front tooth.
  occlusal('O'),

  /// Towards the tongue, or the palate for the upper jaw.
  lingual('L'),

  /// Towards the middle of the mouth.
  mesial('M'),
  distal('D');

  const ToothSurface(this.code);

  /// Name on the server.
  final String code;

  static ToothSurface? of(String code) =>
      values.where((surface) => surface.code == code).firstOrNull;
}

/// A tooth by its FDI number: the quadrant, then the place from the middle.
class Tooth extends Equatable {
  const Tooth(this.number);

  final int number;

  static const _permanentQuadrants = [1, 2, 4, 3];
  static const _primaryQuadrants = [5, 6, 8, 7];

  int get quadrant => number ~/ 10;
  int get place => number % 10;

  bool get isPrimary => quadrant > 4;
  bool get isUpper => const [1, 2, 5, 6].contains(quadrant);

  /// The left side of the patient, drawn on the right.
  bool get isLeft => const [2, 3, 6, 7].contains(quadrant);
  bool get isFront => place <= 3;
  Dentition get dentition =>
      isPrimary ? Dentition.primary : Dentition.permanent;

  ToothKind get kind => switch (place) {
    1 => ToothKind.centralIncisor,
    2 => ToothKind.lateralIncisor,
    3 => ToothKind.canine,
    4 => isPrimary ? ToothKind.firstMolar : ToothKind.firstPremolar,
    5 => isPrimary ? ToothKind.secondMolar : ToothKind.secondPremolar,
    6 => ToothKind.firstMolar,
    7 => ToothKind.secondMolar,
    _ => ToothKind.thirdMolar,
  };

  /// The same tooth on the right side, whose drawing is mirrored.
  Tooth get onRightSide => isLeft
      ? Tooth(const {2: 1, 3: 4, 6: 5, 7: 8}[quadrant]! * 10 + place)
      : this;

  /// Mesial is always towards the middle, and vestibular outwards.
  ToothSurface surfaceAt(SurfacePlace place) => switch (place) {
    SurfacePlace.center => ToothSurface.occlusal,
    SurfacePlace.top =>
      isUpper ? ToothSurface.vestibular : ToothSurface.lingual,
    SurfacePlace.bottom =>
      isUpper ? ToothSurface.lingual : ToothSurface.vestibular,
    SurfacePlace.left => isLeft ? ToothSurface.mesial : ToothSurface.distal,
    SurfacePlace.right => isLeft ? ToothSurface.distal : ToothSurface.mesial,
  };

  /// A half of a jaw, from left to right on the screen.
  static List<Tooth> row(
    Dentition dentition, {
    required bool upper,
    required bool left,
  }) {
    final quadrants = dentition == Dentition.primary
        ? _primaryQuadrants
        : _permanentQuadrants;
    final quadrant = quadrants[(upper ? 0 : 2) + (left ? 1 : 0)];
    final count = dentition == Dentition.primary ? 5 : 8;
    final places = [for (var i = 1; i <= count; i++) i];
    return [
      for (final place in left ? places : places.reversed)
        Tooth(quadrant * 10 + place),
    ];
  }

  @override
  List<Object?> get props => [number];
}
