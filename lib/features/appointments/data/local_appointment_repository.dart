import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/session/account_workspace.dart';
import 'package:dentalflow/core/utils/practice_time.dart';
import 'package:dentalflow/features/appointments/domain/agenda_setup.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/appointments/domain/appointment_draft.dart';
import 'package:dentalflow/features/appointments/domain/appointment_repository.dart';
import 'package:drift/drift.dart';

class LocalAppointmentRepository implements AppointmentRepository {
  const LocalAppointmentRepository(this._workspace, {required this._now});

  final AccountWorkspace _workspace;
  final DateTime Function() _now;

  AppDatabase get _db => _workspace.services.database;

  @override
  Stream<AgendaSetup> watchSetup(String practiceId) {
    final db = _db;
    return db
        .customSelect(
          'SELECT 1',
          readsFrom: {db.practices, db.practiceMembers, db.services},
        )
        .watch()
        .asyncMap((_) => _setup(practiceId));
  }

  Future<AgendaSetup> _setup(String practiceId) async {
    final db = _db;
    final practice = await (db.select(
      db.practices,
    )..where((p) => p.id.equals(practiceId))).getSingle();
    final dentists =
        await (db.select(db.practiceMembers)
              ..where(
                (m) =>
                    m.practiceId.equals(practiceId) &
                    m.role.equals('dentist') &
                    m.status.equals('active') &
                    m.deletedAt.isNull(),
              )
              ..orderBy([(m) => OrderingTerm.asc(m.displayName)]))
            .get();
    final services =
        await (db.select(db.services)
              ..where(
                (s) =>
                    s.practiceId.equals(practiceId) &
                    s.isActive.equals(true) &
                    s.deletedAt.isNull(),
              )
              ..orderBy([(s) => OrderingTerm.asc(s.name)]))
            .get();
    return AgendaSetup(
      time: PracticeTime(practice.timezone),
      hours: OpeningHours.fromJson(practice.openingHours),
      defaultDuration: practice.defaultAppointmentMinutes,
      step: practice.calendarStepMinutes,
      dentists: [
        for (final row in dentists) Dentist(id: row.id, name: row.displayName),
      ],
      reasons: [
        for (final row in services)
          VisitReason(
            serviceId: row.id,
            name: row.name,
            durationMinutes: row.durationMinutes,
          ),
      ],
    );
  }

  Future<PracticeTime> _time(String practiceId) async {
    final practice = await (_db.select(
      _db.practices,
    )..where((p) => p.id.equals(practiceId))).getSingle();
    return PracticeTime(practice.timezone);
  }

  /// The zone comes with each row, so that a change of it is followed.
  Stream<List<Appointment>> _watch(
    String practiceId,
    Expression<bool> Function($AppointmentsTable table) where, {
    bool latestFirst = false,
  }) {
    final db = _db;
    final query =
        db.select(db.appointments).join([
            innerJoin(
              db.practices,
              db.practices.id.equalsExp(db.appointments.practiceId),
            ),
            leftOuterJoin(
              db.patients,
              db.patients.id.equalsExp(db.appointments.patientId),
            ),
            leftOuterJoin(
              db.practiceMembers,
              db.practiceMembers.id.equalsExp(db.appointments.dentistId),
            ),
          ])
          ..where(
            db.appointments.practiceId.equals(practiceId) &
                db.appointments.deletedAt.isNull() &
                where(db.appointments),
          )
          ..orderBy([
            OrderingTerm(
              expression: db.appointments.startsAt,
              mode: latestFirst ? OrderingMode.desc : OrderingMode.asc,
            ),
          ]);
    return query.watch().map((rows) {
      final times = <String, PracticeTime>{};
      return [for (final row in rows) _appointment(row, times)];
    });
  }

  Appointment _appointment(
    TypedResult result,
    Map<String, PracticeTime> times,
  ) {
    final row = result.readTable(_db.appointments);
    final zone = result.readTable(_db.practices).timezone;
    return Appointment(
      id: row.id,
      patientId: row.patientId,
      patientName: result.readTableOrNull(_db.patients)?.fullName ?? '',
      dentistId: row.dentistId,
      dentistName:
          result.readTableOrNull(_db.practiceMembers)?.displayName ?? '',
      serviceId: row.serviceId,
      start: (times[zone] ??= PracticeTime(zone)).toWall(row.startsAt),
      durationMinutes: row.durationMinutes,
      reason: row.reason,
      tooth: row.tooth,
      room: row.room,
      note: row.note,
      status: AppointmentStatus.of(row.status),
      cancelReason: CancelReason.values.asNameMap()[row.cancelReason],
    );
  }

  @override
  Stream<List<Appointment>> watchRange(
    String practiceId,
    DateTime from,
    DateTime to,
  ) {
    // A margin of a day around, since no zone is further than that, and then
    // the exact days on the clock of the practice.
    int instant(DateTime day) => day.microsecondsSinceEpoch;
    return _watch(
      practiceId,
      (a) =>
          a.startsAt.isBiggerOrEqualValue(
            instant(from.subtract(const Duration(days: 1))),
          ) &
          a.startsAt.isSmallerThanValue(
            instant(to.add(const Duration(days: 1))),
          ),
    ).map(
      (all) => [
        for (final appointment in all)
          if (!appointment.start.isBefore(from) &&
              appointment.start.isBefore(to))
            appointment,
      ],
    );
  }

  @override
  Stream<Appointment?> watch(String practiceId, String id) =>
      _watch(practiceId, (a) => a.id.equals(id)).map((all) => all.firstOrNull);

  @override
  Stream<List<Appointment>> watchOfPatient(
    String practiceId,
    String patientId,
  ) => _watch(
    practiceId,
    (a) => a.patientId.equals(patientId),
    latestFirst: true,
  );

  @override
  Future<Result<void>> save(String practiceId, AppointmentDraft draft) =>
      _write(() async {
        final (store, table) = (_workspace.services.store, _db.appointments);
        final time = await _time(practiceId);
        final values = AppointmentsCompanion(
          patientId: Value(draft.patientId!),
          dentistId: Value(draft.dentistId!),
          serviceId: Value(draft.serviceId),
          startsAt: Value(time.toInstant(draft.start!)),
          durationMinutes: Value(draft.durationMinutes),
          reason: Value(_optional(draft.reason)),
          note: Value(_optional(draft.note)),
        );
        if (await _row(draft.id) == null) {
          await store.insert(
            table,
            values.copyWith(id: Value(draft.id), practiceId: Value(practiceId)),
          );
        } else {
          await store.update(table, draft.id, values);
        }
      });

  @override
  Future<Result<void>> move(String practiceId, String id, DateTime start) =>
      _write(() async {
        final time = await _time(practiceId);
        await _workspace.services.store.update(
          _db.appointments,
          id,
          AppointmentsCompanion(startsAt: Value(time.toInstant(start))),
        );
      });

  @override
  Future<Result<void>> changeStatus(String id, AppointmentStatus status) =>
      _write(() async {
        final row = await _row(id);
        await _workspace.services.store.update(
          _db.appointments,
          id,
          AppointmentsCompanion(
            status: Value(status.code),
            arrivedAt: switch (status) {
              AppointmentStatus.waiting when row?.arrivedAt == null => Value(
                _now(),
              ),
              AppointmentStatus.planned ||
              AppointmentStatus.confirmed ||
              AppointmentStatus.noShow => const Value(null),
              _ => const Value.absent(),
            },
            cancelReason: const Value(null),
          ),
        );
      });

  @override
  Future<Result<void>> cancel(String id, CancelReason reason) => _write(
    () => _workspace.services.store.update(
      _db.appointments,
      id,
      AppointmentsCompanion(
        status: Value(AppointmentStatus.cancelled.code),
        cancelReason: Value(reason.name),
      ),
    ),
  );

  Future<AppointmentRow?> _row(String id) => (_db.select(
    _db.appointments,
  )..where((a) => a.id.equals(id))).getSingleOrNull();

  Future<Result<void>> _write(Future<void> Function() action) async {
    try {
      await _db.transaction(action);
      return const Ok(null);
    } on Exception catch (error) {
      return Err(StorageFailure('$error'));
    }
  }

  static String? _optional(String text) =>
      text.trim().isEmpty ? null : text.trim();
}
