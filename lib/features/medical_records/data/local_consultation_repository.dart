import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/session/account_workspace.dart';
import 'package:dentalflow/core/utils/practice_time.dart';
import 'package:dentalflow/features/medical_records/data/audit_source.dart';
import 'package:dentalflow/features/medical_records/domain/consultation.dart';
import 'package:dentalflow/features/medical_records/domain/consultation_repository.dart';
import 'package:drift/drift.dart';

class LocalConsultationRepository implements ConsultationRepository {
  const LocalConsultationRepository(
    this._workspace,
    this._audit, {
    required this._now,
  });

  final AccountWorkspace _workspace;
  final AuditSource _audit;
  final DateTime Function() _now;

  AppDatabase get _db => _workspace.services.database;

  JoinedSelectStatement<HasResultSet, dynamic> _query(
    String practiceId,
    Expression<bool> Function($ConsultationsTable table) where,
  ) {
    final db = _db;
    return db.select(db.consultations).join([
        innerJoin(
          db.practices,
          db.practices.id.equalsExp(db.consultations.practiceId),
        ),
        leftOuterJoin(
          db.patients,
          db.patients.id.equalsExp(db.consultations.patientId),
        ),
        leftOuterJoin(
          db.practiceMembers,
          db.practiceMembers.id.equalsExp(db.consultations.dentistId),
        ),
      ])
      ..where(
        db.consultations.practiceId.equals(practiceId) &
            db.consultations.deletedAt.isNull() &
            where(db.consultations),
      )
      ..orderBy([
        OrderingTerm.desc(db.consultations.consultedAt),
        // A correction has the date of what it corrects.
        OrderingTerm.desc(db.consultations.createdAt),
      ]);
  }

  Stream<List<Consultation>> _watch(
    String practiceId,
    Expression<bool> Function($ConsultationsTable table) where,
  ) => _query(
    practiceId,
    where,
  ).watch().map((rows) => rows.map(_consultation).toList());

  Consultation _consultation(TypedResult result) {
    final row = result.readTable(_db.consultations);
    final time = PracticeTime(result.readTable(_db.practices).timezone);
    return Consultation(
      id: row.id,
      patientId: row.patientId,
      patientName: result.readTableOrNull(_db.patients)?.fullName ?? '',
      dentistId: row.dentistId,
      dentistName:
          result.readTableOrNull(_db.practiceMembers)?.displayName ?? '',
      appointmentId: row.appointmentId,
      consultedAt: time.toWall(row.consultedAt),
      texts: {
        ConsultationField.symptoms: ?row.symptoms,
        ConsultationField.examination: ?row.examination,
        ConsultationField.diagnosis: ?row.diagnosis,
        ConsultationField.procedures: ?row.procedures,
        ConsultationField.notes: ?row.notes,
      },
      nextVisit: NextVisit.of(row.nextVisit),
      status: ConsultationStatus.values.byName(row.status),
      amendsId: row.amendsId,
      savedAt: switch (row.updatedAt) {
        final at? => time.toWall(at),
        null => null,
      },
    );
  }

  @override
  Stream<List<Consultation>> watchOfPatient(
    String practiceId,
    String patientId,
  ) => _watch(practiceId, (c) => c.patientId.equals(patientId));

  @override
  Stream<List<Consultation>> watchDrafts(String practiceId) =>
      _watch(practiceId, (c) => c.status.equals(ConsultationStatus.draft.name));

  @override
  Stream<Consultation?> watch(String practiceId, String id) =>
      _watch(practiceId, (c) => c.id.equals(id)).map((all) => all.firstOrNull);

  @override
  Future<Consultation?> ofAppointment(
    String practiceId,
    String appointmentId,
  ) async {
    final rows = await _query(
      practiceId,
      (c) => c.appointmentId.equals(appointmentId),
    ).get();
    return rows.map(_consultation).firstOrNull;
  }

  @override
  Future<Result<void>> save(
    String practiceId,
    Consultation next, {
    required Consultation? base,
  }) => _write(() async {
    final (store, table) = (_workspace.services.store, _db.consultations);
    final row = await _row(next.id);
    if (row?.status == ConsultationStatus.finalized.name) {
      return const Err(ValidationFailure(ConsultationRepository.lockedCode));
    }
    final practice = await (_db.select(
      _db.practices,
    )..where((p) => p.id.equals(practiceId))).getSingle();
    final time = PracticeTime(practice.timezone);
    final before = row == null ? null : base;

    Value<T> changed<T>(T Function(Consultation consultation) read) {
      final value = read(next);
      return before != null && read(before) == value
          ? const Value.absent()
          : Value(value);
    }

    Value<String?> text(ConsultationField field) =>
        changed((c) => c.text(field).trim().isEmpty ? null : c.text(field));

    final consultedAt = changed((c) => c.consultedAt);
    final values = ConsultationsCompanion(
      dentistId: changed((c) => c.dentistId),
      consultedAt: consultedAt.present
          ? Value(time.toInstant(consultedAt.value))
          : const Value.absent(),
      symptoms: text(ConsultationField.symptoms),
      examination: text(ConsultationField.examination),
      diagnosis: text(ConsultationField.diagnosis),
      procedures: text(ConsultationField.procedures),
      notes: text(ConsultationField.notes),
      nextVisit: changed((c) => c.nextVisit?.code),
      status: Value(next.status.name),
      finalizedAt: next.isFinalized ? Value(_now()) : const Value.absent(),
    );
    if (row == null) {
      await store.insert(
        table,
        values.copyWith(
          id: Value(next.id),
          practiceId: Value(practiceId),
          patientId: Value(next.patientId),
          appointmentId: Value(next.appointmentId),
          amendsId: Value(next.amendsId),
        ),
      );
    } else {
      await store.update(table, next.id, values, mergeWithLast: true);
    }
    return const Ok(null);
  });

  @override
  Future<Result<void>> deleteDraft(String id) => _write(() async {
    if ((await _row(id))?.status == ConsultationStatus.finalized.name) {
      return const Err(ValidationFailure(ConsultationRepository.lockedCode));
    }
    await _workspace.services.store.update(
      _db.consultations,
      id,
      ConsultationsCompanion(deletedAt: Value(_now())),
    );
    return const Ok(null);
  });

  @override
  Future<Result<List<ConsultationChange>>> changes(
    String practiceId,
    String id,
  ) async {
    final result = await _audit.read(practiceId, 'consultations', id);
    switch (result) {
      case Err(:final failure):
        return Err(failure);
      case Ok(value: final entries):
        final db = _db;
        final practice = await (db.select(
          db.practices,
        )..where((p) => p.id.equals(practiceId))).getSingle();
        final members = await (db.select(
          db.practiceMembers,
        )..where((m) => m.practiceId.equals(practiceId))).get();
        final names = {for (final m in members) m.userId: m.displayName};
        final time = PracticeTime(practice.timezone);
        return Ok(
          ConsultationChange.grouped([
            for (final entry in entries)
              ConsultationChange(
                kind: switch (entry.action) {
                  'insert' => ChangeKind.opened,
                  'delete' => ChangeKind.deleted,
                  _ when entry.fields.contains('finalized_at') =>
                    ChangeKind.finalized,
                  _ => ChangeKind.edited,
                },
                at: time.toWall(entry.at),
                author: names[entry.actorId],
                fields: {
                  for (final field in ConsultationField.values)
                    if (entry.fields.contains(field.name)) field,
                },
              ),
          ]),
        );
    }
  }

  Future<ConsultationRow?> _row(String id) => (_db.select(
    _db.consultations,
  )..where((c) => c.id.equals(id))).getSingleOrNull();

  Future<Result<void>> _write(Future<Result<void>> Function() action) async {
    try {
      return await _db.transaction(action);
    } on Exception catch (error) {
      return Err(StorageFailure('$error'));
    }
  }
}
