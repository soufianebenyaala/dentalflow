import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/session/account_workspace.dart';
import 'package:dentalflow/features/odontogram/domain/dental_chart.dart';
import 'package:dentalflow/features/odontogram/domain/odontogram_repository.dart';
import 'package:dentalflow/features/odontogram/domain/tooth.dart';
import 'package:drift/drift.dart';

class LocalOdontogramRepository implements OdontogramRepository {
  const LocalOdontogramRepository(
    this._workspace, {
    required this._newId,
    required this._now,
  });

  final AccountWorkspace _workspace;
  final String Function() _newId;
  final DateTime Function() _now;

  AppDatabase get _db => _workspace.services.database;

  @override
  Stream<DentalChart> watch(String practiceId, String patientId) {
    final db = _db;
    return db
        .customSelect('SELECT 1', readsFrom: {db.toothFindings, db.toothNotes})
        .watch()
        .asyncMap((_) => _read(practiceId, patientId));
  }

  Future<DentalChart> _read(String practiceId, String patientId) async {
    final findings =
        await (_db.select(_db.toothFindings)
              ..where(
                (f) =>
                    f.practiceId.equals(practiceId) &
                    f.patientId.equals(patientId) &
                    f.deletedAt.isNull(),
              )
              ..orderBy([
                (f) => OrderingTerm.asc(f.notedAt),
                (f) => OrderingTerm.asc(f.createdAt),
              ]))
            .get();
    final notes = await _notes(practiceId, patientId).get();
    return DentalChart(
      findings: [
        for (final row in findings)
          // A condition added by a newer version is left out, not guessed.
          if (ToothCondition.of(row.condition) case final condition?)
            ToothFinding(
              id: row.id,
              tooth: Tooth(row.tooth),
              condition: condition,
              surfaces: {
                for (final code in row.surfaces) ?ToothSurface.of(code),
              },
              notedAt: row.notedAt,
              resolvedAt: row.resolvedAt,
            ),
      ],
      notes: {
        for (final row in notes)
          if (row.body.trim().isNotEmpty) Tooth(row.tooth): row.body,
      },
    );
  }

  SimpleSelectStatement<$ToothNotesTable, ToothNoteRow> _notes(
    String practiceId,
    String patientId,
  ) => _db.select(_db.toothNotes)
    ..where(
      (n) =>
          n.practiceId.equals(practiceId) &
          n.patientId.equals(patientId) &
          n.deletedAt.isNull(),
    )
    ..orderBy([(n) => OrderingTerm.asc(n.createdAt)]);

  @override
  Future<Result<void>> add(
    String practiceId,
    String patientId,
    ToothFinding finding,
  ) => _write(() async {
    final (store, table) = (_workspace.services.store, _db.toothFindings);
    final same =
        await (_db.select(table)
              ..where(
                (f) =>
                    f.practiceId.equals(practiceId) &
                    f.patientId.equals(patientId) &
                    f.tooth.equals(finding.tooth.number) &
                    f.condition.equals(finding.condition.code) &
                    f.resolvedAt.isNull() &
                    f.deletedAt.isNull(),
              )
              ..limit(1))
            .getSingleOrNull();
    final codes = {
      ...?same?.surfaces,
      for (final surface in finding.surfaces) surface.code,
    };
    // Always in the same order, so that equal findings are equal texts.
    final surfaces = Value([
      for (final surface in ToothSurface.values)
        if (codes.contains(surface.code)) surface.code,
    ]);
    if (same != null) {
      await store.update(
        table,
        same.id,
        ToothFindingsCompanion(surfaces: surfaces),
      );
      return;
    }
    await store.insert(
      table,
      ToothFindingsCompanion.insert(
        id: finding.id,
        practiceId: practiceId,
        patientId: patientId,
        tooth: finding.tooth.number,
        condition: finding.condition.code,
        surfaces: surfaces,
        notedAt: finding.notedAt,
      ),
    );
  });

  @override
  Future<Result<void>> resolve(String findingId, DateTime day) => _write(
    () => _workspace.services.store.update(
      _db.toothFindings,
      findingId,
      ToothFindingsCompanion(resolvedAt: Value(day)),
    ),
  );

  @override
  Future<Result<void>> remove(String findingId) => _write(
    () => _workspace.services.store.update(
      _db.toothFindings,
      findingId,
      ToothFindingsCompanion(deletedAt: Value(_now())),
    ),
  );

  @override
  Future<Result<void>> saveNote(
    String practiceId,
    String patientId,
    Tooth tooth,
    String note,
  ) => _write(() async {
    final (store, table) = (_workspace.services.store, _db.toothNotes);
    final rows = await _notes(practiceId, patientId).get();
    // The one that is shown, if two devices wrote the first note together.
    final row = rows.where((n) => n.tooth == tooth.number).lastOrNull;
    if (row != null) {
      await store.update(
        table,
        row.id,
        ToothNotesCompanion(body: Value(note.trim())),
        mergeWithLast: true,
      );
    } else if (note.trim().isNotEmpty) {
      await store.insert(
        table,
        ToothNotesCompanion.insert(
          id: _newId(),
          practiceId: practiceId,
          patientId: patientId,
          tooth: tooth.number,
          body: note.trim(),
        ),
      );
    }
  });

  Future<Result<void>> _write(Future<void> Function() action) async {
    try {
      await _db.transaction(action);
      return const Ok(null);
    } on Exception catch (error) {
      return Err(StorageFailure('$error'));
    }
  }
}
