import 'package:dentalflow/app/theme/dental_colors.dart';
import 'package:dentalflow/features/odontogram/domain/dental_chart.dart';
import 'package:dentalflow/features/odontogram/domain/tooth.dart';
import 'package:dentalflow/features/odontogram/presentation/odontogram_labels.dart';
import 'package:dentalflow/features/odontogram/presentation/widgets/tooth_shapes.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_parsing/path_parsing.dart';

/// The drawing frame of a tooth on the canvas of the design.
typedef _Frame = ({Size size, Offset neck, double scale});

_Frame _frameOf(Tooth tooth) => tooth.isPrimary
    ? (
        size: const Size(64, 104),
        neck: Offset(32, tooth.isUpper ? 66.7 : 37.3),
        scale: 4.6,
      )
    : (
        size: const Size(50, 124),
        neck: Offset(25, tooth.isUpper ? 76 : 48),
        scale: 4,
      );

double toothAspect(Dentition dentition) =>
    dentition == Dentition.primary ? 64 / 104 : 50 / 124;

final _paths = <String, Path>{};

Path _path(String data) => _paths[data] ??= () {
  final proxy = _PathProxy();
  writeSvgPathDataToPath(data, proxy);
  return proxy.path;
}();

/// A tooth from the side, with its roots.
class ToothPainter extends CustomPainter {
  const ToothPainter(this.tooth, this.look, this.colors);

  final Tooth tooth;
  final ToothLook look;
  final DentalColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = _frameOf(tooth);
    final shape = toothShapes[tooth.onRightSide.number]!;
    canvas.scale(size.width / frame.size.width);
    final missing = look.has(ToothCondition.missing);
    if (missing) {
      canvas.saveLayer(
        Offset.zero & frame.size,
        Paint()
          ..color = const Color.from(alpha: 0.22, red: 0, green: 0, blue: 0),
      );
    }
    canvas
      ..save()
      ..translate(frame.neck.dx, frame.neck.dy)
      ..scale(
        tooth.isLeft ? -frame.scale : frame.scale,
        tooth.isUpper ? frame.scale : -frame.scale,
      );
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.95 / frame.scale
      ..strokeJoin = StrokeJoin.round
      ..color = colors.outline;
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = colors.ink;
    if (look.has(ToothCondition.implant)) {
      final path = _path(implantShape);
      canvas
        ..drawPath(path, Paint()..color = colors.implant)
        ..drawPath(path, ink..strokeWidth = 0.7);
    } else {
      for (final root in shape.roots) {
        canvas
          ..drawPath(_path(root), Paint()..color = colors.root)
          ..drawPath(_path(root), outline);
      }
      if (look.has(ToothCondition.rootCanal)) {
        canvas.drawPath(_path(shape.canal), ink..strokeWidth = 1);
      }
    }
    final crown = _path(shape.crown);
    canvas
      ..drawPath(
        crown,
        Paint()
          ..color = look.has(ToothCondition.crown)
              ? colors.crown
              : colors.enamel,
      )
      ..drawPath(crown, outline)
      ..restore();
    if (missing) canvas.restore();
    if (look.has(ToothCondition.toExtract)) {
      final Size(:width, :height) = frame.size;
      final box = Rect.fromLTRB(
        width * 0.18,
        height * 0.2,
        width * 0.82,
        height * 0.8,
      );
      final cross = Paint()
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..color = colors.extraction;
      canvas
        ..drawLine(box.topLeft, box.bottomRight, cross)
        ..drawLine(box.topRight, box.bottomLeft, cross);
    }
  }

  @override
  bool shouldRepaint(ToothPainter old) =>
      old.tooth != tooth || old.look != look || old.colors != colors;
}

/// The five surfaces seen from above.
class SurfacesPainter extends CustomPainter {
  const SurfacesPainter(this.tooth, this.look, this.colors);

  final Tooth tooth;
  final ToothLook look;
  final DentalColors colors;

  static const _side = 30.0;
  static const _shapes = {
    SurfacePlace.top: [
      Offset(1, 1),
      Offset(29, 1),
      Offset(21, 9),
      Offset(9, 9),
    ],
    SurfacePlace.bottom: [
      Offset(1, 29),
      Offset(29, 29),
      Offset(21, 21),
      Offset(9, 21),
    ],
    SurfacePlace.right: [
      Offset(29, 1),
      Offset(29, 29),
      Offset(21, 21),
      Offset(21, 9),
    ],
    SurfacePlace.left: [
      Offset(1, 1),
      Offset(1, 29),
      Offset(9, 21),
      Offset(9, 9),
    ],
    SurfacePlace.center: [
      Offset(9, 9),
      Offset(21, 9),
      Offset(21, 21),
      Offset(9, 21),
    ],
  };

  /// The part of the drawing under a point, from 0 to 1 on both axes.
  static SurfacePlace placeAt(Offset point) {
    final (x, y) = (point.dx - 0.5, point.dy - 0.5);
    if (x.abs() <= 0.2 && y.abs() <= 0.2) return SurfacePlace.center;
    if (x.abs() > y.abs()) {
      return x < 0 ? SurfacePlace.left : SurfacePlace.right;
    }
    return y < 0 ? SurfacePlace.top : SurfacePlace.bottom;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _side);
    final alpha = look.has(ToothCondition.missing) ? 0.22 : 1.0;
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..color = colors.outline.withValues(alpha: alpha);
    final empty = look.has(ToothCondition.crown)
        ? colors.crown
        : colors.surface;
    for (final MapEntry(key: place, value: points) in _shapes.entries) {
      final condition = look.surfaces[tooth.surfaceAt(place)];
      final path = Path()..addPolygon(points, true);
      canvas
        ..drawPath(
          path,
          Paint()
            ..color = (condition == null ? empty : colors.of(condition))
                .withValues(alpha: alpha),
        )
        ..drawPath(path, outline);
    }
  }

  @override
  bool shouldRepaint(SurfacesPainter old) =>
      old.tooth != tooth || old.look != look || old.colors != colors;
}

class _PathProxy extends PathProxy {
  final path = Path();

  @override
  void close() => path.close();

  @override
  void cubicTo(
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
  ) => path.cubicTo(x1, y1, x2, y2, x3, y3);

  @override
  void lineTo(double x, double y) => path.lineTo(x, y);

  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
}
