import 'dart:async';

import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/odontogram/domain/dental_chart.dart';
import 'package:dentalflow/features/odontogram/domain/odontogram_repository.dart';
import 'package:dentalflow/features/odontogram/domain/tooth.dart';

ToothFinding _finding(
  int tooth,
  ToothCondition condition,
  DateTime day, [
  Set<ToothSurface> surfaces = const {},
]) => ToothFinding(
  id: '$tooth-${condition.name}',
  tooth: Tooth(tooth),
  condition: condition,
  notedAt: day,
  surfaces: surfaces,
);

/// The mouth of the design.
final designChart = DentalChart(
  findings: [
    _finding(18, ToothCondition.missing, DateTime.utc(2019, 2, 3)),
    _finding(28, ToothCondition.missing, DateTime.utc(2019, 2, 3)),
    _finding(36, ToothCondition.filling, DateTime.utc(2023, 9, 19), const {
      ToothSurface.occlusal,
    }),
    _finding(14, ToothCondition.filling, DateTime.utc(2024, 3, 14), const {
      ToothSurface.occlusal,
      ToothSurface.distal,
    }),
    _finding(46, ToothCondition.implant, DateTime.utc(2025, 2, 7)),
    _finding(26, ToothCondition.rootCanal, DateTime.utc(2025, 6, 2)),
    _finding(46, ToothCondition.crown, DateTime.utc(2025, 6, 20)),
    _finding(26, ToothCondition.crown, DateTime.utc(2025, 6, 28)),
    _finding(16, ToothCondition.caries, DateTime.utc(2027, 1, 11), const {
      ToothSurface.occlusal,
      ToothSurface.mesial,
    }),
    _finding(24, ToothCondition.caries, DateTime.utc(2027, 1, 11), const {
      ToothSurface.distal,
    }),
    _finding(37, ToothCondition.caries, DateTime.utc(2027, 1, 11), const {
      ToothSurface.occlusal,
    }),
    _finding(48, ToothCondition.toExtract, DateTime.utc(2027, 1, 11)),
    _finding(84, ToothCondition.sealant, DateTime.utc(2027, 1, 11), const {
      ToothSurface.occlusal,
    }),
  ],
  notes: {const Tooth(26): 'Couronne céramique.'},
);

class FakeOdontogram implements OdontogramRepository {
  FakeOdontogram([this.chart = const DentalChart()]);

  DentalChart chart;
  Result<void> answer = const Ok(null);
  final _changes = StreamController<void>.broadcast();

  @override
  Stream<DentalChart> watch(String practiceId, String patientId) =>
      Stream.multi((listener) {
        listener.add(chart);
        final changes = _changes.stream.listen((_) => listener.add(chart));
        listener.onCancel = () async => unawaited(changes.cancel());
      });

  Result<void> _save(DentalChart next) {
    if (answer case Err()) return answer;
    chart = next;
    _changes.add(null);
    return answer;
  }

  @override
  Future<Result<void>> add(
    String practiceId,
    String patientId,
    ToothFinding finding,
  ) async => _save(
    DentalChart(findings: [...chart.findings, finding], notes: chart.notes),
  );

  @override
  Future<Result<void>> resolve(String findingId, DateTime day) async => _save(
    DentalChart(
      findings: [
        for (final f in chart.findings)
          if (f.id == findingId)
            ToothFinding(
              id: f.id,
              tooth: f.tooth,
              condition: f.condition,
              surfaces: f.surfaces,
              notedAt: f.notedAt,
              resolvedAt: day,
            )
          else
            f,
      ],
      notes: chart.notes,
    ),
  );

  @override
  Future<Result<void>> remove(String findingId) async => _save(
    DentalChart(
      findings: [
        for (final f in chart.findings)
          if (f.id != findingId) f,
      ],
      notes: chart.notes,
    ),
  );

  @override
  Future<Result<void>> saveNote(
    String practiceId,
    String patientId,
    Tooth tooth,
    String note,
  ) async => _save(
    DentalChart(findings: chart.findings, notes: {...chart.notes, tooth: note}),
  );
}
