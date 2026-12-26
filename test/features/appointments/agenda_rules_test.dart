import 'package:dentalflow/core/utils/practice_time.dart';
import 'package:dentalflow/features/appointments/domain/agenda_rules.dart';
import 'package:dentalflow/features/appointments/domain/agenda_setup.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_appointments.dart';

void main() {
  final monday = DateTime.utc(2027, 1, 11);
  final before = DateTime.utc(2027, 1, 10, 9);

  List<String> slots(
    List<Appointment> booked, {
    DateTime? day,
    int duration = 60,
    DateTime? now,
  }) => AgendaRules.freeSlots(
    day: day ?? monday,
    duration: duration,
    setup: agendaSetup,
    booked: booked,
    now: now ?? before,
  ).map(OpeningHours.formatMinute).toList();

  group('free slots', () {
    test('stop before the break and the closing', () {
      expect(slots([]), ['08:30', '09:30', '10:30', '14:00', '15:00', '16:00']);
    });

    test('go around appointments, but not around cancelled ones', () {
      final booked = [
        visit('1', 'A', 9, 0, duration: 40),
        visit('2', 'B', 14, 0, status: AppointmentStatus.cancelled),
        visit('3', 'C', 15, 0, status: AppointmentStatus.noShow),
        visit('4', 'D', 8, 30, day: 12),
      ];
      // 09:40 is rounded to the next step of the calendar.
      expect(slots(booked), ['09:45', '10:45', '14:00', '15:00', '16:00']);
    });

    test('are never in the past', () {
      expect(slots([], now: DateTime.utc(2027, 1, 11, 14, 5)), [
        '14:15',
        '15:15',
        '16:15',
      ]);
      expect(slots([], now: DateTime.utc(2027, 1, 12)), isEmpty);
    });

    test('are empty on a closed day or for too long a visit', () {
      expect(slots([], day: DateTime.utc(2027, 1, 17)), isEmpty);
      expect(slots([], duration: 240), isEmpty);
    });
  });

  test('opening hours that cannot be read are closed', () {
    final hours = OpeningHours.fromJson(const {
      'mon': [
        ['14:00', '17:00'],
        ['08:00', '12:00'],
        ['18:00', '17:00'],
        ['x', '9'],
        'y',
      ],
      'tue': 'always',
    });
    expect(hours.on(monday), const [
      OpeningPeriod(480, 720),
      OpeningPeriod(840, 1020),
    ]);
    expect(hours.isOpenOn(DateTime.utc(2027, 1, 12)), isFalse);
    expect(OpeningHours.parseMinute('24:01'), isNull);
    expect(OpeningHours.parseMinute('9:75'), isNull);
    expect(OpeningHours.parseMinute('9:05'), 545);
  });

  test('two bookings of the same slot are side by side', () {
    final placed = AgendaRules.place([
      visit('1', 'A', 9, 0),
      visit('2', 'B', 9, 0),
      visit('3', 'C', 9, 30),
      visit('4', 'D', 11, 0),
    ]);
    expect(placed.map((p) => (p.appointment.id, p.lane, p.lanes)), [
      ('1', 0, 3),
      ('2', 1, 3),
      ('3', 2, 3),
      ('4', 0, 1),
    ]);
  });

  test('a lane is used again once it is free', () {
    final placed = AgendaRules.place([
      visit('1', 'A', 9, 0, duration: 90),
      visit('2', 'B', 9, 0, duration: 30),
      visit('3', 'C', 9, 30, duration: 30),
    ]);
    expect(placed.map((p) => (p.appointment.id, p.lane, p.lanes)), [
      ('1', 0, 2),
      ('2', 1, 2),
      ('3', 1, 2),
    ]);
  });

  test('statuses follow the day', () {
    final planned = visit('1', 'A', 9, 0);
    expect(planned.nextStatuses(before), const [
      AppointmentStatus.planned,
      AppointmentStatus.confirmed,
    ]);
    expect(
      planned.nextStatuses(monday),
      containsAll(const [
        AppointmentStatus.waiting,
        AppointmentStatus.inProgress,
        AppointmentStatus.done,
        AppointmentStatus.noShow,
      ]),
    );
    final cancelled = visit(
      '1',
      'A',
      9,
      0,
      status: AppointmentStatus.cancelled,
    );
    expect(cancelled.nextStatuses(monday), const [AppointmentStatus.planned]);
    expect(cancelled.canMove, isFalse);
    expect(
      visit('1', 'A', 9, 0, status: AppointmentStatus.done).canCancel,
      isFalse,
    );
  });

  test('the week shows open days and those with an appointment', () {
    Iterable<int> days(List<Appointment> all) => AgendaRules.weekDays(
      monday,
      agendaSetup.hours,
      all,
    ).map((day) => day.day);
    expect(days([]), [11, 12, 13, 14, 15, 16]);
    expect(days([visit('1', 'A', 9, 0, day: 17)]).last, 17);
  });

  test('the month starts on a Monday and ends on a Sunday', () {
    expect(AgendaRules.monthGrid(DateTime.utc(2027, 2, 20)), (
      DateTime.utc(2027, 2),
      DateTime.utc(2027, 3),
    ));
    expect(AgendaRules.monthGrid(monday), (
      DateTime.utc(2026, 12, 28),
      DateTime.utc(2027, 2),
    ));
  });

  test('times are those of the practice, wherever the device is', () {
    final tunis = PracticeTime(PracticeTime.defaultZone);
    final instant = DateTime.utc(2027, 1, 11, 23, 30);
    // Whatever the zone in which the instant is written.
    expect(tunis.toWall(instant), DateTime.utc(2027, 1, 12, 0, 30));
    expect(tunis.toWall(instant.toLocal()), DateTime.utc(2027, 1, 12, 0, 30));
    expect(tunis.toInstant(DateTime.utc(2027, 1, 12, 0, 30)), instant);
    // Another practice, with summer time.
    final paris = PracticeTime('Europe/Paris');
    expect(
      paris.toInstant(DateTime.utc(2027, 7, 1, 9)),
      DateTime.utc(2027, 7, 1, 7),
    );
    expect(PracticeTime('Nowhere').toWall(instant).hour, 0);
  });
}
