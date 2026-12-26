import 'dart:math' as math;

import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_logo.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/appointments/domain/agenda_rules.dart';
import 'package:dentalflow/features/appointments/domain/agenda_setup.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/appointments/presentation/appointment_labels.dart';
import 'package:material_ui/material_ui.dart';

/// Days side by side with the hours down. Closed hours are grey, appointments
/// at the same time share the width, and a line shows the current time.
class TimeGrid extends StatelessWidget {
  const TimeGrid({
    super.key,
    required this.days,
    required this.setup,
    required this.appointments,
    required this.now,
    required this.onOpen,
    required this.onSlot,
    this.onOpenDay,
    this.onMove,
    this.selectedId,
    this.compact = false,
  });

  final List<DateTime> days;
  final AgendaSetup setup;
  final List<Appointment> appointments;
  final DateTime now;
  final ValueChanged<Appointment> onOpen;

  /// A free place was pressed.
  final ValueChanged<DateTime> onSlot;
  final ValueChanged<DateTime>? onOpenDay;

  /// Set where appointments can be dragged.
  final void Function(Appointment appointment, DateTime start)? onMove;
  final String? selectedId;

  /// First names only, for the width of a phone.
  final bool compact;

  static const _hourHeight = 56.0;

  double get _gutter => compact ? 34 : 56;

  /// Whole hours around the opening hours and the appointments.
  (int, int) get _hours {
    var (first, last) = (24 * 60, 0);
    for (final period in setup.hours.all) {
      first = math.min(first, period.start);
      last = math.max(last, period.end);
    }
    for (final appointment in appointments) {
      first = math.min(first, appointment.startMinute);
      last = math.max(last, appointment.endMinute);
    }
    if (last == 0) (first, last) = (8 * 60, 18 * 60);
    return (first ~/ 60, math.min(24, (last / 60).ceil()));
  }

  @override
  Widget build(BuildContext context) {
    final (first, last) = _hours;
    final c = context.colors;
    return Column(
      children: [
        Row(
          children: [
            SizedBox(width: _gutter),
            for (final day in days) Expanded(child: _dayLabel(context, day)),
          ],
        ),
        SizedBox(
          height: (last - first) * _hourHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: _gutter,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (var hour = first + 1; hour < last; hour++)
                      PositionedDirectional(
                        top: (hour - first) * _hourHeight - 9,
                        start: compact ? 0 : 4,
                        child: Text(
                          compact
                              ? context.l10n.durationHours('$hour')
                              : context.l10n.minuteText(hour * 60),
                          textScaler: TextScaler.noScaling,
                          style: context.type.bodySmall!.copyWith(
                            fontSize: compact ? 12 : 13,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              for (final day in days)
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      border: BorderDirectional(
                        start: BorderSide(color: c.line),
                      ),
                    ),
                    child: _DayColumn(this, day, first, last),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _dayLabel(BuildContext context, DateTime day) {
    final today = Dates.isSameDay(day, now);
    final number = context.type.titleMedium!.copyWith(
      color: today ? context.colors.link : null,
    );
    final name = Dates.weekdayShort(day, context.l10n.localeName);
    return InkWell(
      onTap: onOpenDay == null ? null : () => onOpenDay!(day),
      child: Container(
        height: compact ? 58 : 54,
        alignment: Alignment.center,
        child: FittedBox(
          child: compact
              ? Column(
                  children: [
                    Text(name, style: context.type.bodySmall),
                    Text('${day.day}', style: number),
                  ],
                )
              : Row(
                  spacing: 4,
                  children: [
                    Text(name, style: context.type.bodySmall),
                    Text('${day.day}', style: number),
                  ],
                ),
        ),
      ),
    );
  }
}

class _DayColumn extends StatelessWidget {
  const _DayColumn(this.grid, this.day, this.firstHour, this.lastHour);

  final TimeGrid grid;
  final DateTime day;
  final int firstHour;
  final int lastHour;

  double _top(int minute) =>
      (minute - firstHour * 60) / 60 * TimeGrid._hourHeight;

  /// The time at a height, on a step of the calendar.
  DateTime _timeAt(double y) {
    final step = grid.setup.step;
    final minute = firstHour * 60 + y / TimeGrid._hourHeight * 60;
    final rounded = (minute / step).floor() * step;
    return day.add(
      Duration(minutes: rounded.clamp(firstHour * 60, lastHour * 60 - step)),
    );
  }

  @override
  Widget build(BuildContext context) => DragTarget<Appointment>(
    onAcceptWithDetails: (details) {
      final box = context.findRenderObject()! as RenderBox;
      // From the middle of a step, so that it falls on the nearest one.
      final half = grid.setup.step / 120 * TimeGrid._hourHeight;
      grid.onMove?.call(
        details.data,
        _timeAt(box.globalToLocal(details.offset).dy + half),
      );
    },
    builder: (context, candidates, _) => LayoutBuilder(
      builder: (context, constraints) => Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapUp: (tap) => grid.onSlot(_timeAt(tap.localPosition.dy)),
            ),
          ),
          ..._background(context, highlighted: candidates.isNotEmpty),
          for (final place in AgendaRules.place([
            for (final appointment in grid.appointments)
              if (appointment.day == day && appointment.status.takesSlot)
                appointment,
          ]))
            _block(context, place, constraints.maxWidth),
          if (Dates.isSameDay(day, grid.now)) ?_nowLine(context),
        ],
      ),
    ),
  );

  List<Widget> _background(BuildContext context, {required bool highlighted}) {
    final c = context.colors;
    var closedFrom = firstHour * 60;
    final closed = <(int, int)>[];
    for (final period in grid.setup.hours.on(day)) {
      if (period.start > closedFrom) closed.add((closedFrom, period.start));
      closedFrom = period.end;
    }
    if (closedFrom < lastHour * 60) closed.add((closedFrom, lastHour * 60));
    return [
      for (final (start, end) in closed)
        Positioned(
          top: _top(start),
          height: _top(end) - _top(start),
          left: 0,
          right: 0,
          child: IgnorePointer(child: ColoredBox(color: c.page)),
        ),
      for (var hour = firstHour; hour < lastHour; hour++)
        Positioned(
          top: _top(hour * 60),
          left: 0,
          right: 0,
          child: IgnorePointer(child: Container(height: 1, color: c.line)),
        ),
      if (highlighted)
        Positioned.fill(
          child: IgnorePointer(
            child: ColoredBox(color: c.accent.withValues(alpha: 0.08)),
          ),
        ),
    ];
  }

  Widget? _nowLine(BuildContext context) {
    final minute = grid.now.hour * 60 + grid.now.minute;
    if (minute < firstHour * 60 || minute > lastHour * 60) return null;
    final accent = context.colors.accent;
    return PositionedDirectional(
      top: _top(minute) - 5,
      start: -6,
      end: 0,
      child: IgnorePointer(
        child: Row(
          children: [
            NowMarker(size: 11, color: accent),
            Expanded(child: Container(height: 2, color: accent)),
          ],
        ),
      ),
    );
  }

  Widget _block(BuildContext context, PlacedAppointment place, double width) {
    final (:appointment, :lane, :lanes) = place;
    final end = math.min(appointment.endMinute, lastHour * 60);
    final height = math.max(20.0, _top(end) - _top(appointment.startMinute));
    final laneWidth = width / lanes;
    final block = _Block(
      appointment,
      compact: grid.compact,
      selected: appointment.id == grid.selectedId,
      twoLines: height >= 38,
      onTap: () => grid.onOpen(appointment),
    );
    return PositionedDirectional(
      top: _top(appointment.startMinute) + 1,
      height: height - 2,
      start: lane * laneWidth + 2,
      width: laneWidth - 4,
      child: grid.onMove == null || !appointment.canMove
          ? block
          : Draggable<Appointment>(
              data: appointment,
              feedback: Opacity(
                opacity: 0.9,
                child: SizedBox(
                  width: laneWidth - 4,
                  height: height - 2,
                  child: block,
                ),
              ),
              childWhenDragging: Opacity(opacity: 0.35, child: block),
              child: block,
            ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block(
    this.appointment, {
    required this.compact,
    required this.selected,
    required this.twoLines,
    required this.onTap,
  });

  final Appointment appointment;
  final bool compact;
  final bool selected;
  final bool twoLines;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (background, foreground) = toneColors(c, appointment.status.tone);
    final style = context.type.labelSmall!.copyWith(
      fontSize: 12.5,
      color: foreground,
    );
    return Semantics(
      button: true,
      label: [
        context.l10n.periodOf(appointment),
        appointment.patientName,
        ?appointment.reason,
        context.l10n.appointmentStatus(appointment.status),
      ].join(', '),
      excludeSemantics: true,
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(
            color: selected ? c.accent : c.line,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 4 : 8,
              vertical: 2,
            ),
            // The height is a duration, so the text cannot grow freely.
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.1,
              child: OverflowBox(
                alignment: AlignmentDirectional.topStart,
                maxHeight: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      compact
                          ? appointment.patientName.split(' ').first
                          : appointment.patientName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style.copyWith(fontWeight: FontWeight.w700),
                    ),
                    if (twoLines && !compact && appointment.reason != null)
                      Text(
                        appointment.reason!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: style.copyWith(fontWeight: FontWeight.w500),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
