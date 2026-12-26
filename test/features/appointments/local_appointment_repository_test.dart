import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/appointments/data/local_appointment_repository.dart';
import 'package:dentalflow/features/appointments/domain/agenda_setup.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/appointments/domain/appointment_draft.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import '../../support/offline_account.dart';
import '../../support/sync_harness.dart';

void main() {
  late OfflineAccount account;
  late LocalAppointmentRepository appointments;
  final now = DateTime.utc(2027, 1, 11, 8, 20);

  setUp(() async {
    account = await OfflineAccount.open();
    appointments = LocalAppointmentRepository(
      account.workspace,
      now: () => now,
    );
    await account.db
        .into(account.db.patients)
        .insert(
          PatientsCompanion.insert(
            id: 'p1',
            practiceId: practiceId,
            fullName: 'Amira Ben Salah',
          ),
        );
  });
  tearDown(() => account.close());

  final draft = AppointmentDraft(
    id: 'a1',
    day: DateTime.utc(2027, 1, 11),
    patientId: 'p1',
    dentistId: offlineDentist,
    startMinute: 9 * 60,
    reason: ' Contrôle ',
  );

  Future<Appointment> only() async =>
      (await appointments
              .watchRange(
                practiceId,
                DateTime.utc(2027, 1, 11),
                DateTime.utc(2027, 1, 12),
              )
              .first)
          .single;

  test('an appointment is saved in the time of the practice, queued', () async {
    expect(await appointments.save(practiceId, draft), isA<Ok<void>>());
    final row = await account.db.select(account.db.appointments).getSingle();
    // 09:00 in Tunis.
    expect(row.startsAt, DateTime.utc(2027, 1, 11, 8));
    expect(await account.workspace.waitingChanges(), 1);

    final saved = await only();
    expect(saved.start, DateTime.utc(2027, 1, 11, 9));
    expect(saved.patientName, 'Amira Ben Salah');
    expect(saved.dentistName, 'Dr Mansouri');
    expect(saved.reason, 'Contrôle');
  });

  test('a day starts and ends at midnight in the practice', () async {
    Future<void> at(String id, DateTime instant) => account.db
        .into(account.db.appointments)
        .insert(
          AppointmentsCompanion.insert(
            id: id,
            practiceId: practiceId,
            patientId: 'p1',
            dentistId: 'd',
            startsAt: instant,
            durationMinutes: 30,
          ),
        );
    await at('before', DateTime.utc(2027, 1, 10, 22, 59));
    await at('first', DateTime.utc(2027, 1, 10, 23));
    await at('after', DateTime.utc(2027, 1, 11, 23));
    expect((await only()).id, 'first');
  });

  test('moving, arriving and cancelling', () async {
    await appointments.save(practiceId, draft);
    await appointments.move(
      practiceId,
      'a1',
      DateTime.utc(2027, 1, 11, 10, 30),
    );
    expect((await only()).start, DateTime.utc(2027, 1, 11, 10, 30));

    await appointments.changeStatus('a1', AppointmentStatus.waiting);
    Future<AppointmentRow> row() =>
        account.db.select(account.db.appointments).getSingle();
    expect((await row()).arrivedAt, now);
    await appointments.changeStatus('a1', AppointmentStatus.confirmed);
    expect((await row()).arrivedAt, isNull);

    await appointments.cancel('a1', CancelReason.patient);
    final cancelled = await only();
    expect(cancelled.status, AppointmentStatus.cancelled);
    expect(cancelled.cancelReason, CancelReason.patient);
    await appointments.changeStatus('a1', AppointmentStatus.planned);
    expect((await only()).cancelReason, isNull);
  });

  test(
    'the setup has the hours, the dentists and the active reasons',
    () async {
      final db = account.db;
      await (db.update(db.practices)).write(
        const PracticesCompanion(
          openingHours: Value({
            'mon': [
              ['08:30', '12:00'],
            ],
          }),
        ),
      );
      for (final (id, active) in [('s1', true), ('s2', false)]) {
        await db
            .into(db.services)
            .insert(
              ServicesCompanion.insert(
                id: id,
                practiceId: practiceId,
                name: 'Soin $id',
                isActive: Value(active),
              ),
            );
      }
      final setup = await appointments.watchSetup(practiceId).first;
      expect(setup.hours.on(DateTime.utc(2027, 1, 11)), const [
        OpeningPeriod(510, 720),
      ]);
      expect(setup.dentists.map((d) => d.name), ['Dr Mansouri']);
      expect(setup.reasons.map((r) => r.name), ['Soin s1']);
    },
  );
}
