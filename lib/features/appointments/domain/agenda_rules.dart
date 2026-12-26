import 'package:dentalflow/features/appointments/domain/agenda_setup.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';

/// Where an appointment is drawn when several happen at the same time.
typedef PlacedAppointment = ({Appointment appointment, int lane, int lanes});

abstract final class AgendaRules {
  static DateTime dayOf(DateTime wall) =>
      DateTime.utc(wall.year, wall.month, wall.day);

  static DateTime mondayOf(DateTime day) =>
      dayOf(day).subtract(Duration(days: day.weekday - 1));

  /// From the Monday before the month to the Sunday after it. The end is
  /// excluded.
  static (DateTime, DateTime) monthGrid(DateTime day) {
    final first = mondayOf(DateTime.utc(day.year, day.month));
    final last = DateTime.utc(day.year, day.month + 1, 0);
    return (first, mondayOf(last).add(const Duration(days: 7)));
  }

  /// The days of the week that are open or have an appointment.
  static List<DateTime> weekDays(
    DateTime day,
    OpeningHours hours,
    Iterable<Appointment> appointments,
  ) {
    final monday = mondayOf(day);
    final busy = {for (final appointment in appointments) appointment.day};
    final all = [for (var i = 0; i < 7; i++) monday.add(Duration(days: i))];
    final shown = [
      for (final date in all)
        if (hours.isOpenOn(date) || busy.contains(date) || date == dayOf(day))
          date,
    ];
    // Without opening hours, the week is still shown.
    return shown.length > 1 ? shown : all;
  }

  /// Starts that leave [duration] minutes free for the dentist, in the opening
  /// hours and not in the past.
  static List<int> freeSlots({
    required DateTime day,
    required int duration,
    required AgendaSetup setup,
    required Iterable<Appointment> booked,
    required DateTime now,
  }) {
    final date = dayOf(day);
    final today = dayOf(now);
    if (date.isBefore(today)) return const [];
    final earliest = date == today ? now.hour * 60 + now.minute : 0;
    int rounded(int minute) => (minute / setup.step).ceil() * setup.step;

    final taken = [
      for (final appointment in booked)
        if (appointment.day == date && appointment.status.takesSlot)
          (appointment.startMinute, appointment.endMinute),
    ]..sort((a, b) => a.$1 - b.$1);
    final slots = <int>[];
    for (final period in setup.hours.on(date)) {
      var start = period.start < earliest ? rounded(earliest) : period.start;
      while (start + duration <= period.end) {
        final clash = taken
            .where((t) => t.$1 < start + duration && start < t.$2)
            .firstOrNull;
        if (clash == null) {
          slots.add(start);
          start += duration;
        } else {
          start = rounded(clash.$2);
        }
      }
    }
    return slots;
  }

  /// Puts appointments of one day side by side when they overlap, so that none
  /// hides another.
  static List<PlacedAppointment> place(Iterable<Appointment> appointments) {
    final sorted = [...appointments]
      ..sort((a, b) {
        final byStart = a.start.compareTo(b.start);
        return byStart != 0 ? byStart : a.id.compareTo(b.id);
      });
    final placed = <PlacedAppointment>[];
    var group = <(Appointment, int)>[];
    var laneEnds = <DateTime>[];
    void closeGroup() {
      for (final (appointment, lane) in group) {
        placed.add((
          appointment: appointment,
          lane: lane,
          lanes: laneEnds.length,
        ));
      }
      group = [];
      laneEnds = [];
    }

    for (final appointment in sorted) {
      if (laneEnds.every((end) => !end.isAfter(appointment.start))) {
        closeGroup();
      }
      var lane = laneEnds.indexWhere((end) => !end.isAfter(appointment.start));
      if (lane == -1) {
        lane = laneEnds.length;
        laneEnds.add(appointment.end);
      } else {
        laneEnds[lane] = appointment.end;
      }
      group.add((appointment, lane));
    }
    closeGroup();
    return placed;
  }
}
