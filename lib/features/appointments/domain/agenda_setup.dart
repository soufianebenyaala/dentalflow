import 'package:dentalflow/core/utils/practice_time.dart';
import 'package:equatable/equatable.dart';

/// Minutes from midnight, end excluded.
class OpeningPeriod extends Equatable {
  const OpeningPeriod(this.start, this.end);

  final int start;
  final int end;

  @override
  List<Object?> get props => [start, end];
}

class OpeningHours extends Equatable {
  const OpeningHours(this._days);

  /// Reads `{"mon": [["08:30", "12:00"], ["14:00", "17:30"]], ...}`. What cannot
  /// be read is closed.
  factory OpeningHours.fromJson(Map<String, Object?> json) => OpeningHours([
    for (final key in dayKeys)
      [
        if (json[key] case final List<Object?> periods)
          for (final period in periods)
            if (period case [final String from, final String to])
              if ((parseMinute(from), parseMinute(to))
                  case (final start?, final end?) when start < end)
                OpeningPeriod(start, end),
      ]..sort((a, b) => a.start - b.start),
  ]);

  static const dayKeys = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];

  final List<List<OpeningPeriod>> _days;

  List<OpeningPeriod> on(DateTime day) => _days[day.weekday - 1];

  /// Day of the week from 1, Monday, to 7.
  List<OpeningPeriod> onWeekday(int weekday) => _days[weekday - 1];

  OpeningHours withDay(int weekday, List<OpeningPeriod> periods) =>
      OpeningHours([
        for (final (index, day) in _days.indexed)
          index == weekday - 1 ? periods : day,
      ]);

  Map<String, Object?> toJson() => {
    for (final (index, key) in dayKeys.indexed)
      key: [
        for (final OpeningPeriod(:start, :end) in _days[index])
          [formatMinute(start), formatMinute(end)],
      ],
  };

  bool isOpenOn(DateTime day) => on(day).isNotEmpty;

  bool contains(DateTime day, int start, int end) =>
      on(day).any((period) => period.start <= start && end <= period.end);

  Iterable<OpeningPeriod> get all => _days.expand((periods) => periods);

  /// Null unless the text is a time such as "9:30" or "09:30".
  static int? parseMinute(String text) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(text.trim());
    if (match == null) return null;
    final (hour, minute) = (int.parse(match[1]!), int.parse(match[2]!));
    if (hour > 24 || minute > 59 || hour * 60 + minute > 24 * 60) return null;
    return hour * 60 + minute;
  }

  static String formatMinute(int minute) =>
      '${(minute ~/ 60).toString().padLeft(2, '0')}:'
      '${(minute % 60).toString().padLeft(2, '0')}';

  @override
  List<Object?> get props => [_days];
}

class Dentist extends Equatable {
  const Dentist({required this.id, required this.name});

  final String id;
  final String name;

  @override
  List<Object?> get props => [id, name];
}

/// A treatment of the catalogue, offered as a reason.
class VisitReason extends Equatable {
  const VisitReason({
    required this.serviceId,
    required this.name,
    required this.durationMinutes,
  });

  final String serviceId;
  final String name;
  final int durationMinutes;

  @override
  List<Object?> get props => [serviceId, name, durationMinutes];
}

/// What the agenda needs to know about the practice.
class AgendaSetup extends Equatable {
  const AgendaSetup({
    required this.time,
    required this.hours,
    this.dentists = const [],
    this.reasons = const [],
    this.defaultDuration = 45,
    this.step = 15,
  });

  final PracticeTime time;
  final OpeningHours hours;
  final List<Dentist> dentists;
  final List<VisitReason> reasons;
  final int defaultDuration;

  /// Appointments start on a multiple of these minutes.
  final int step;

  @override
  List<Object?> get props => [
    time.zone,
    hours,
    dentists,
    reasons,
    defaultDuration,
    step,
  ];
}
