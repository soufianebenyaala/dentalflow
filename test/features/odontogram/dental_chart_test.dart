import 'package:dentalflow/features/odontogram/domain/dental_chart.dart';
import 'package:dentalflow/features/odontogram/domain/tooth.dart';
import 'package:dentalflow/features/odontogram/presentation/widgets/tooth_painter.dart';
import 'package:dentalflow/features/odontogram/presentation/widgets/tooth_shapes.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_odontogram.dart';

void main() {
  List<Tooth> all(Dentition dentition) => [
    for (final upper in [true, false])
      for (final left in [false, true])
        ...Tooth.row(dentition, upper: upper, left: left),
  ];

  test('32 permanent and 20 primary teeth, in the order of the mouth', () {
    expect(all(Dentition.permanent).toSet(), hasLength(32));
    expect(all(Dentition.primary).toSet(), hasLength(20));
    expect(
      Tooth.row(Dentition.permanent, upper: true, left: false).first.number,
      18,
    );
    expect(
      Tooth.row(Dentition.permanent, upper: false, left: true).last.number,
      38,
    );
    expect(
      Tooth.row(Dentition.primary, upper: false, left: false).first.number,
      85,
    );
  });

  test('every tooth has a drawing', () {
    for (final dentition in Dentition.values) {
      for (final tooth in all(dentition)) {
        expect(toothShapes, contains(tooth.onRightSide.number));
        expect(tooth.dentition, dentition);
      }
    }
  });

  test('mesial is towards the middle, vestibular outwards', () {
    final (upperRight, upperLeft, lowerLeft) = (
      const Tooth(16),
      const Tooth(26),
      const Tooth(36),
    );
    expect(upperRight.surfaceAt(SurfacePlace.right), ToothSurface.mesial);
    expect(upperLeft.surfaceAt(SurfacePlace.left), ToothSurface.mesial);
    expect(upperRight.surfaceAt(SurfacePlace.top), ToothSurface.vestibular);
    expect(lowerLeft.surfaceAt(SurfacePlace.bottom), ToothSurface.vestibular);
    expect(lowerLeft.surfaceAt(SurfacePlace.center), ToothSurface.occlusal);
  });

  test('a touch finds its surface', () {
    expect(
      SurfacesPainter.placeAt(const Offset(0.5, 0.5)),
      SurfacePlace.center,
    );
    expect(SurfacesPainter.placeAt(const Offset(0.1, 0.4)), SurfacePlace.left);
    expect(
      SurfacesPainter.placeAt(const Offset(0.6, 0.95)),
      SurfacePlace.bottom,
    );
  });

  test('kinds follow the place, also for children', () {
    expect(const Tooth(54).kind, ToothKind.firstMolar);
    expect(const Tooth(14).kind, ToothKind.firstPremolar);
    expect(const Tooth(38).kind, ToothKind.thirdMolar);
    expect(const Tooth(23).isFront, isTrue);
    expect(const Tooth(24).isFront, isFalse);
  });

  test('the look has active findings only, the latest on top', () {
    ToothFinding on(ToothCondition condition, {DateTime? resolvedAt}) =>
        ToothFinding(
          id: condition.name,
          tooth: const Tooth(16),
          condition: condition,
          surfaces: const {ToothSurface.occlusal},
          notedAt: DateTime.utc(2027),
          resolvedAt: resolvedAt,
        );
    final chart = DentalChart(
      findings: [
        on(ToothCondition.sealant, resolvedAt: DateTime.utc(2027, 2)),
        on(ToothCondition.caries),
        on(ToothCondition.filling),
      ],
    );
    final look = chart.lookOf(const Tooth(16));
    expect(look.has(ToothCondition.sealant), isFalse);
    expect(look.surfaces[ToothSurface.occlusal], ToothCondition.filling);
    expect(chart.history.last.resolved, isTrue);
  });

  test('the history joins the teeth of a day', () {
    final first = designChart.history.first;
    expect(first.condition, ToothCondition.missing);
    expect(first.teeth.map((tooth) => tooth.number), [18, 28]);
  });
}
