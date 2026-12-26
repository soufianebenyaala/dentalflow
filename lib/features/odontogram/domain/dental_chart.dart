import 'package:dentalflow/features/odontogram/domain/tooth.dart';
import 'package:equatable/equatable.dart';

enum ToothCondition {
  caries('caries', hasSurfaces: true),
  filling('filling', hasSurfaces: true),
  crown('crown'),
  rootCanal('root_canal'),
  toExtract('to_extract'),
  missing('missing'),
  implant('implant'),
  sealant('sealant', hasSurfaces: true);

  const ToothCondition(this.code, {this.hasSurfaces = false});

  /// Name on the server.
  final String code;

  /// The others are about the whole tooth.
  final bool hasSurfaces;

  static ToothCondition? of(String code) =>
      values.where((condition) => condition.code == code).firstOrNull;
}

class ToothFinding extends Equatable {
  const ToothFinding({
    required this.id,
    required this.tooth,
    required this.condition,
    required this.notedAt,
    this.surfaces = const {},
    this.resolvedAt,
  });

  final String id;
  final Tooth tooth;
  final ToothCondition condition;
  final Set<ToothSurface> surfaces;

  /// Only the day has a meaning.
  final DateTime notedAt;

  /// No longer true since then, after a treatment.
  final DateTime? resolvedAt;

  bool get isActive => resolvedAt == null;

  @override
  List<Object?> get props => [
    id,
    tooth,
    condition,
    surfaces,
    notedAt,
    resolvedAt,
  ];
}

/// How a tooth is drawn.
class ToothLook extends Equatable {
  const ToothLook({this.conditions = const {}, this.surfaces = const {}});

  final Set<ToothCondition> conditions;

  /// What each surface shows. The latest finding covers the older ones.
  final Map<ToothSurface, ToothCondition> surfaces;

  bool has(ToothCondition condition) => conditions.contains(condition);

  @override
  List<Object?> get props => [conditions, surfaces];
}

/// One day in the history of a mouth.
class ChartEvent extends Equatable {
  const ChartEvent({
    required this.day,
    required this.condition,
    required this.teeth,
    this.resolved = false,
  });

  final DateTime day;
  final ToothCondition condition;
  final List<Tooth> teeth;
  final bool resolved;

  @override
  List<Object?> get props => [day, condition, teeth, resolved];
}

class DentalChart extends Equatable {
  const DentalChart({this.findings = const [], this.notes = const {}});

  /// From the oldest.
  final List<ToothFinding> findings;
  final Map<Tooth, String> notes;

  List<ToothFinding> activeOf(Tooth tooth) => [
    for (final finding in findings)
      if (finding.tooth == tooth && finding.isActive) finding,
  ];

  ToothLook lookOf(Tooth tooth) {
    final active = activeOf(tooth);
    return ToothLook(
      conditions: {for (final finding in active) finding.condition},
      surfaces: {
        for (final finding in active)
          for (final surface in finding.surfaces) surface: finding.condition,
      },
    );
  }

  /// Same day and same condition together, from the oldest.
  List<ChartEvent> get history {
    final groups = <(DateTime, ToothCondition, bool), List<Tooth>>{};
    for (final finding in findings) {
      groups
          .putIfAbsent((finding.notedAt, finding.condition, false), () => [])
          .add(finding.tooth);
      if (finding.resolvedAt case final day?) {
        groups
            .putIfAbsent((day, finding.condition, true), () => [])
            .add(finding.tooth);
      }
    }
    return [
      for (final MapEntry(key: (day, condition, resolved), :value)
          in groups.entries)
        ChartEvent(
          day: day,
          condition: condition,
          teeth: value,
          resolved: resolved,
        ),
    ]..sort((a, b) => a.day.compareTo(b.day));
  }

  @override
  List<Object?> get props => [findings, notes];
}
