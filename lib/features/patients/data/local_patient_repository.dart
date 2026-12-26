import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/session/account_workspace.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/domain/patient_draft.dart';
import 'package:dentalflow/features/patients/domain/patient_repository.dart';
import 'package:dentalflow/features/patients/domain/patient_summary.dart';
import 'package:drift/drift.dart';

class LocalPatientRepository implements PatientRepository {
  const LocalPatientRepository(
    this._workspace, {
    required this._newId,
    required this._now,
  });

  final AccountWorkspace _workspace;
  final String Function() _newId;
  final DateTime Function() _now;

  AppDatabase get _db => _workspace.services.database;

  @override
  Stream<List<PatientSummary>> watchAll(String practiceId) =>
      _watch(() => _summaries(practiceId));

  @override
  Stream<PatientRecord?> watch(String practiceId, String patientId) =>
      _watch(withConsultations: true, () async {
        final summary = (await _summaries(
          practiceId,
          patientId: patientId,
        )).firstOrNull;
        if (summary == null) return null;
        return PatientRecord(
          summary: summary,
          timeline: await _timeline(summary.patient),
        );
      });

  /// Reads again when one of the tables used by patients changes. The query has
  /// no result of use: it makes Drift listen before the first read, so that no
  /// change is missed in between.
  Stream<T> _watch<T>(
    Future<T> Function() read, {
    bool withConsultations = false,
  }) {
    final db = _db;
    return db
        .customSelect(
          'SELECT 1',
          readsFrom: {
            db.patients,
            db.patientAlerts,
            db.invoices,
            db.appointments,
            if (withConsultations) db.consultations,
          },
        )
        .watch()
        .asyncMap((_) => read());
  }

  Future<List<PatientSummary>> _summaries(
    String practiceId, {
    String? patientId,
  }) async {
    final db = _db;
    Expression<bool> mine(
      GeneratedColumn<String> practice,
      Expression<String> id,
    ) {
      final inPractice = practice.equals(practiceId);
      return patientId == null ? inPractice : inPractice & id.equals(patientId);
    }

    final patients =
        await (db.select(db.patients)
              ..where((p) => mine(p.practiceId, p.id) & p.deletedAt.isNull())
              ..orderBy([(p) => OrderingTerm.asc(p.fullName)]))
            .get();

    final alerts = <String, List<PatientAlert>>{};
    for (final row
        in await (db.select(db.patientAlerts)
              ..where(
                (a) => mine(a.practiceId, a.patientId) & a.deletedAt.isNull(),
              )
              ..orderBy([(a) => OrderingTerm.asc(a.createdAt)]))
            .get()) {
      (alerts[row.patientId] ??= []).add(
        PatientAlert(
          id: row.id,
          kind: AlertKind.values.byName(row.kind),
          label: row.label,
          code: row.code,
          details: row.details,
        ),
      );
    }

    final due =
        db.invoices.totalMillimes.sum() - db.invoices.paidMillimes.sum();
    final balances = {
      for (final row
          in await (db.selectOnly(db.invoices)
                ..addColumns([db.invoices.patientId, due])
                ..where(
                  mine(db.invoices.practiceId, db.invoices.patientId) &
                      db.invoices.status.equals('issued') &
                      db.invoices.deletedAt.isNull(),
                )
                ..groupBy([db.invoices.patientId]))
              .get())
        row.read(db.invoices.patientId)!: Money(row.read(due) ?? 0),
    };

    final last = db.appointments.startsAt.max();
    final visits = {
      for (final row
          in await (db.selectOnly(db.appointments)
                ..addColumns([db.appointments.patientId, last])
                ..where(
                  mine(db.appointments.practiceId, db.appointments.patientId) &
                      db.appointments.status.equals('done') &
                      db.appointments.deletedAt.isNull(),
                )
                ..groupBy([db.appointments.patientId]))
              .get())
        row.read(db.appointments.patientId)!:
            DateTime.fromMicrosecondsSinceEpoch(row.read(last)!, isUtc: true),
    };

    return [
      for (final row in patients)
        PatientSummary(
          patient: Patient(
            id: row.id,
            fullName: row.fullName,
            fileNumber: row.fileNumber,
            birthDate: row.birthDate,
            sex: Sex.values.asNameMap()[row.sex],
            phone: row.phone,
            email: row.email,
            address: row.address,
            coverage: Coverage.values.asNameMap()[row.coverage],
            noKnownAllergies: row.noKnownAllergies,
            alerts: [
              for (final kind in AlertKind.values)
                ...?alerts[row.id]?.where((alert) => alert.kind == kind),
            ],
            createdAt: row.createdAt,
          ),
          balance: balances[row.id] ?? Money.zero,
          lastVisit: visits[row.id],
        ),
    ];
  }

  Future<List<TimelineEvent>> _timeline(Patient patient) async {
    final db = _db;
    final visits =
        await (db.select(db.appointments)..where(
              (a) =>
                  a.patientId.equals(patient.id) &
                  a.status.equals('done') &
                  a.deletedAt.isNull(),
            ))
            .get();
    final consultations =
        await (db.select(db.consultations)..where(
              (c) =>
                  c.patientId.equals(patient.id) &
                  c.status.equals('finalized') &
                  c.deletedAt.isNull(),
            ))
            .get();
    // A visit with its consultation is one event.
    final documented = {for (final row in consultations) row.appointmentId};
    return [
      for (final row in visits)
        if (!documented.contains(row.id))
          TimelineEvent(
            kind: TimelineKind.appointment,
            at: row.startsAt,
            label: row.reason,
          ),
      for (final row in consultations)
        TimelineEvent(
          kind: TimelineKind.consultation,
          at: row.consultedAt,
          label: row.diagnosis,
        ),
      if (patient.createdAt case final at?)
        TimelineEvent(kind: TimelineKind.created, at: at),
    ]..sort((a, b) => b.at.compareTo(a.at));
  }

  @override
  Future<Result<void>> save(
    String practiceId,
    PatientDraft draft, {
    required Map<KnownAllergy, String> allergyNames,
  }) async {
    try {
      await _db.transaction(() async {
        await _savePatient(practiceId, draft);
        await _saveAlerts(practiceId, draft, allergyNames);
      });
      return const Ok(null);
    } on Exception catch (error) {
      return Err(StorageFailure('$error'));
    }
  }

  Future<void> _savePatient(String practiceId, PatientDraft draft) async {
    final (:store, :database) = (
      store: _workspace.services.store,
      database: _db,
    );
    final values = PatientsCompanion(
      fullName: Value(draft.fullName.trim()),
      birthDate: Value(PatientDraft.parseDate(draft.birthDate)),
      sex: Value(draft.sex?.name),
      phone: Value(_optional(draft.phone)),
      email: Value(_optional(draft.email)),
      address: Value(_optional(draft.address)),
      coverage: Value(draft.coverage?.name),
      noKnownAllergies: Value(draft.noKnownAllergies),
    );
    final exists = await (database.select(
      database.patients,
    )..where((p) => p.id.equals(draft.id))).getSingleOrNull();
    if (exists == null) {
      await store.insert(
        database.patients,
        values.copyWith(id: Value(draft.id), practiceId: Value(practiceId)),
      );
    } else {
      await store.update(database.patients, draft.id, values);
    }
  }

  /// Keeps the alerts that did not change, with their details.
  Future<void> _saveAlerts(
    String practiceId,
    PatientDraft draft,
    Map<KnownAllergy, String> allergyNames,
  ) async {
    final store = _workspace.services.store;
    final table = _db.patientAlerts;
    final wanted = {
      for (final allergy in draft.knownAllergies)
        (AlertKind.allergy.name, allergy.name, allergyNames[allergy]!),
      for (final (kind, text) in [
        (AlertKind.allergy, draft.otherAllergies),
        (AlertKind.medication, draft.medication),
        (AlertKind.condition, draft.conditions),
      ])
        for (final line in PatientDraft.linesOf(text)) (kind.name, null, line),
    };
    final current = await (_db.select(
      table,
    )..where((a) => a.patientId.equals(draft.id) & a.deletedAt.isNull())).get();
    for (final row in current) {
      final same = wanted.where(
        (alert) =>
            alert.$1 == row.kind &&
            (row.code != null ? alert.$2 == row.code : alert.$3 == row.label),
      );
      if (same.isEmpty) {
        await store.update(
          table,
          row.id,
          PatientAlertsCompanion(deletedAt: Value(_now())),
        );
      } else {
        wanted.remove(same.first);
      }
    }
    for (final (kind, code, label) in wanted) {
      await store.insert(
        table,
        PatientAlertsCompanion.insert(
          id: _newId(),
          practiceId: practiceId,
          patientId: draft.id,
          kind: kind,
          label: label,
          code: Value(code),
          severity: kind == AlertKind.allergy.name
              ? const Value('critical')
              : const Value.absent(),
        ),
      );
    }
  }

  static String? _optional(String text) =>
      text.trim().isEmpty ? null : text.trim();
}
