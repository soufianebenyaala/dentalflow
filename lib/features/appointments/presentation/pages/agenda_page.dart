import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_choice.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_logo.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_select.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/appointments/domain/agenda_rules.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/appointments/presentation/appointment_labels.dart';
import 'package:dentalflow/features/appointments/presentation/cubit/agenda_cubit.dart';
import 'package:dentalflow/features/appointments/presentation/cubit/appointment_detail_cubit.dart';
import 'package:dentalflow/features/appointments/presentation/widgets/appointment_card.dart';
import 'package:dentalflow/features/appointments/presentation/widgets/appointment_details.dart';
import 'package:dentalflow/features/appointments/presentation/widgets/appointment_form.dart';
import 'package:dentalflow/features/appointments/presentation/widgets/day_strip.dart';
import 'package:dentalflow/features/appointments/presentation/widgets/time_grid.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class AgendaPage extends StatelessWidget {
  const AgendaPage({
    super.key,
    required this.createForm,
    required this.createDetail,
  });

  final CreateAppointmentForm createForm;
  final AppointmentDetailCubit Function(String id) createDetail;

  @override
  Widget build(BuildContext context) => Breakpoint.isDesktop(context)
      ? _DesktopAgenda(createForm: createForm, createDetail: createDetail)
      : const _MobileAgenda();
}

/// Loading and failure. Null when there is something to show.
Widget? _insteadOfAgenda(BuildContext context, AgendaState state) {
  final l10n = context.l10n;
  if (state.failed) {
    return DfMessageState(
      icon: DfIcons.warning,
      title: l10n.agendaLoadFailed,
      body: l10n.errorStorage,
      action: DfButton(
        label: l10n.retry,
        onPressed: context.read<AgendaCubit>().load,
      ),
    );
  }
  return state.isLoading ? DfListSkeleton(label: l10n.openingData) : null;
}

String _week(BuildContext context, AgendaState state) {
  final days = state.weekDays;
  return Dates.range(
    days.first,
    days.last,
    context.l10n.localeName,
    context.l10n.dayRange,
  );
}

String _summary(BuildContext context, List<Appointment> appointments) {
  final expected = appointments.where((a) => a.status.takesSlot).toList();
  final minutes = expected.fold(0, (sum, a) => sum + a.durationMinutes);
  final count = context.l10n.appointmentCount(expected.length);
  return minutes == 0
      ? count
      : [
          count,
          context.l10n.careTime(context.l10n.durationText(minutes)),
        ].join(context.l10n.listSeparator);
}

class _Arrows extends StatelessWidget {
  const _Arrows();

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<AgendaCubit>();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DfIconButton(
          icon: DfIcons.chevronLeft,
          label: context.l10n.previousPeriod,
          onPressed: () => cubit.step(-1),
        ),
        DfButton(
          label: context.l10n.today,
          kind: DfButtonKind.ghost,
          onPressed: cubit.openToday,
        ),
        DfIconButton(
          icon: DfIcons.chevronRight,
          label: context.l10n.nextPeriod,
          onPressed: () => cubit.step(1),
        ),
      ],
    );
  }
}

// Mobile ---------------------------------------------------------------------

class _MobileAgenda extends StatelessWidget {
  const _MobileAgenda();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<AgendaCubit>().state;
    final cubit = context.read<AgendaCubit>();
    final isDay = state.view == AgendaView.day;
    final instead = _insteadOfAgenda(context, state);
    return DfPage(
      title: isDay ? l10n.navAgenda : _week(context, state),
      actions: [
        DfIconButton(
          icon: isDay ? DfIcons.table : DfIcons.calendar,
          label: isDay ? l10n.viewWeek : l10n.viewDay,
          outlined: true,
          onPressed: () => cubit.show(isDay ? AgendaView.week : AgendaView.day),
        ),
        DfIconButton(
          icon: DfIcons.plus,
          label: l10n.newAppointment,
          filled: true,
          onPressed: () => context.go(Routes.newAppointment(start: state.day)),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isDay
                      ? Dates.month(state.day, l10n.localeName)
                      : _summary(context, state.ofWeek),
                  style: context.type.bodySmall,
                ),
              ),
              const _Arrows(),
            ],
          ),
          if (instead != null)
            instead
          else if (isDay)
            ..._day(context, state)
          else
            ..._grid(context, state),
        ],
      ),
    );
  }

  List<Widget> _day(BuildContext context, AgendaState state) => [
    DayStrip(
      days: state.weekDays,
      selected: state.day,
      marked: {
        for (final appointment in state.ofWeek)
          if (appointment.status.takesSlot) appointment.day,
      },
      onChanged: context.read<AgendaCubit>().openDay,
    ),
    Text(_summary(context, state.on(state.day)), style: context.type.bodySmall),
    _DayList(state, state.day),
  ];

  List<Widget> _grid(BuildContext context, AgendaState state) => [
    DfCard(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
      child: TimeGrid(
        days: state.weekDays,
        setup: state.setup!,
        appointments: state.ofWeek,
        now: state.now,
        compact: true,
        onOpen: (a) => context.go(Routes.appointment(a.id)),
        onSlot: (start) => context.go(Routes.newAppointment(start: start)),
        onOpenDay: (day) => context.read<AgendaCubit>()
          ..openDay(day)
          ..show(AgendaView.day),
      ),
    ),
    Wrap(
      spacing: Space.sm,
      runSpacing: Space.sm,
      children: [
        for (final status in [
          AppointmentStatus.planned,
          AppointmentStatus.confirmed,
          AppointmentStatus.waiting,
          AppointmentStatus.inProgress,
        ])
          AppointmentBadge(status),
      ],
    ),
  ];
}

/// The appointments of a day in order, with the breaks and the current time.
class _DayList extends StatelessWidget {
  const _DayList(this.state, this.day, {this.onOpen});

  final AgendaState state;
  final DateTime day;
  final ValueChanged<Appointment>? onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final appointments = state.on(day);
    final hours = state.setup!.hours.on(day);
    if (appointments.isEmpty) {
      return DfMessageState(
        icon: DfIcons.calendar,
        title: hours.isEmpty ? l10n.closedDay : l10n.noAppointmentTitle,
        body: l10n.noAppointmentBody,
      );
    }
    final now = state.now;
    final entries = <(int, int, Widget)>[
      for (final appointment in appointments)
        (
          appointment.startMinute,
          1,
          AppointmentCard(
            appointment,
            onTap: () => onOpen == null
                ? context.go(Routes.appointment(appointment.id))
                : onOpen!(appointment),
          ),
        ),
      for (var i = 1; i < hours.length; i++)
        (hours[i - 1].end, 0, _Separator(hours[i - 1].end, l10n.breakTime)),
      if (Dates.isSameDay(day, now))
        (now.hour * 60 + now.minute, 2, _Now(now.hour * 60 + now.minute)),
    ]..sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.sm,
      children: [for (final (_, _, widget) in entries) widget],
    );
  }
}

class _Separator extends StatelessWidget {
  const _Separator(this.minute, this.label);

  final int minute;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    spacing: Space.md,
    children: [
      Text(context.l10n.minuteText(minute), style: context.type.bodySmall),
      Expanded(child: Divider(color: context.colors.line)),
      Text(label, style: context.type.bodySmall),
      Expanded(child: Divider(color: context.colors.line)),
    ],
  );
}

class _Now extends StatelessWidget {
  const _Now(this.minute);

  final int minute;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      spacing: 7,
      children: [
        NowMarker(size: 12, color: c.accent),
        Text(
          context.l10n.minuteText(minute),
          style: context.type.labelSmall!.copyWith(color: c.link),
        ),
        Expanded(child: Container(height: 2, color: c.accent)),
      ],
    );
  }
}

// Desktop --------------------------------------------------------------------

class _DesktopAgenda extends StatelessWidget {
  const _DesktopAgenda({required this.createForm, required this.createDetail});

  final CreateAppointmentForm createForm;
  final AppointmentDetailCubit Function(String id) createDetail;

  void _create(BuildContext context, AgendaState state, {DateTime? start}) =>
      openAppointmentPanel(
        context,
        () => createForm(
          seed: (
            patientId: null,
            dentistId: state.dentistId,
            start: start ?? state.day,
          ),
        ),
        title: context.l10n.newAppointment,
      );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<AgendaCubit>().state;
    final cubit = context.read<AgendaCubit>();
    final instead = _insteadOfAgenda(context, state);
    final dentists = state.setup?.dentists ?? const [];
    return DfPage(
      title: l10n.navAgenda,
      actions: [
        DfButton(
          label: l10n.newAppointment,
          icon: DfIcons.plus,
          onPressed: () => _create(context, state),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.xl,
        children: [
          Wrap(
            spacing: Space.md,
            runSpacing: Space.md,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 340,
                child: DfSegments<AgendaView>(
                  value: state.view,
                  options: {
                    AgendaView.day: l10n.viewDay,
                    AgendaView.week: l10n.viewWeek,
                    AgendaView.month: l10n.viewMonth,
                    AgendaView.list: l10n.viewList,
                  },
                  onChanged: cubit.show,
                ),
              ),
              const _Arrows(),
              Text(_period(context, state), style: context.type.titleSmall),
              if (dentists.length > 1) ...[
                DfChip(
                  label: l10n.allDentists,
                  exclusive: true,
                  selected: state.dentistId == null,
                  onTap: () => cubit.showDentist(null),
                ),
                for (final dentist in dentists)
                  DfChip(
                    label: dentist.name,
                    exclusive: true,
                    selected: state.dentistId == dentist.id,
                    onTap: () => cubit.showDentist(dentist.id),
                  ),
              ],
            ],
          ),
          if (state.writeFailed)
            DfAlert(
              title: l10n.errorStorage,
              icon: DfIcons.warning,
              tone: DfTone.alert,
            ),
          if (instead != null)
            instead
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.lg,
              children: [
                Expanded(child: _calendar(context, state)),
                if (state.selected case final selected?)
                  SizedBox(
                    width: 300,
                    child: BlocProvider(
                      key: ValueKey(selected.id),
                      create: (_) => createDetail(selected.id),
                      child: DfCard(
                        child: AppointmentDetails(
                          createForm: createForm,
                          now: () => state.now,
                          inPanel: true,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  String _period(BuildContext context, AgendaState state) {
    final locale = context.l10n.localeName;
    return switch (state.view) {
      AgendaView.day => Dates.weekdayLong(state.day, locale),
      AgendaView.month => Dates.month(state.day, locale),
      AgendaView.week ||
      AgendaView.list => '${_week(context, state)} ${state.weekDays.last.year}',
    };
  }

  Widget _calendar(BuildContext context, AgendaState state) {
    final cubit = context.read<AgendaCubit>();
    void open(Appointment appointment) => cubit.select(appointment.id);
    return switch (state.view) {
      AgendaView.month => _Month(
        state,
        onOpenDay: (day) {
          cubit
            ..openDay(day)
            ..show(AgendaView.day);
        },
      ),
      AgendaView.list => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.xl,
        children: [
          for (final day in state.weekDays)
            if (state.on(day).isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Space.sm,
                children: [
                  Text(
                    Dates.weekdayLong(day, context.l10n.localeName),
                    style: context.type.titleMedium,
                  ),
                  _DayList(state, day, onOpen: open),
                ],
              ),
          if (state.ofWeek.isEmpty) _DayList(state, state.day),
        ],
      ),
      AgendaView.day || AgendaView.week => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.sm,
        children: [
          DfCard(
            padding: const EdgeInsets.fromLTRB(4, 2, 10, 10),
            child: TimeGrid(
              days: state.view == AgendaView.day ? [state.day] : state.weekDays,
              setup: state.setup!,
              appointments: state.view == AgendaView.day
                  ? state.on(state.day)
                  : state.ofWeek,
              now: state.now,
              selectedId: state.selectedId,
              onOpen: open,
              onSlot: (start) => _create(context, state, start: start),
              onOpenDay: (day) => cubit
                ..openDay(day)
                ..show(AgendaView.day),
              onMove: (appointment, start) async {
                final moved = await cubit.move(appointment, start);
                if (moved && context.mounted) {
                  showDfToast(context, context.l10n.appointmentMoved);
                }
              },
            ),
          ),
          Text(context.l10n.dragToMove, style: context.type.bodySmall),
        ],
      ),
    };
  }
}

/// The weeks of a month with the first appointments of each day.
class _Month extends StatelessWidget {
  const _Month(this.state, {required this.onOpenDay});

  final AgendaState state;
  final ValueChanged<DateTime> onOpenDay;

  static const _shown = 2;

  @override
  Widget build(BuildContext context) {
    final (first, end) = AgendaRules.monthGrid(state.day);
    final weeks = end.difference(first).inDays ~/ 7;
    final c = context.colors;
    return DfCard(
      padding: const EdgeInsets.all(Space.md),
      child: Column(
        children: [
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(Space.sm),
                    child: Text(
                      Dates.weekdayShort(
                        first.add(Duration(days: i)),
                        context.l10n.localeName,
                      ),
                      style: context.type.bodySmall,
                    ),
                  ),
                ),
            ],
          ),
          for (var week = 0; week < weeks; week++)
            Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: _day(
                      context,
                      first.add(Duration(days: week * 7 + i)),
                      c,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _day(BuildContext context, DateTime day, AppColors c) {
    final appointments = [
      for (final appointment in state.on(day))
        if (appointment.status.takesSlot) appointment,
    ];
    final today = Dates.isSameDay(day, state.now);
    final inMonth = day.month == state.day.month;
    final more = appointments.length - _shown;
    return Semantics(
      button: true,
      label: [
        Dates.weekdayLong(day, context.l10n.localeName),
        context.l10n.appointmentCount(appointments.length),
      ].join(', '),
      excludeSemantics: true,
      child: Material(
        color: state.setup!.hours.isOpenOn(day) ? c.surface : c.page,
        shape: Border.all(color: c.line, width: 0.5),
        child: InkWell(
          onTap: () => onOpenDay(day),
          child: Container(
            height: 92,
            padding: const EdgeInsets.all(6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${day.day}',
                  textScaler: TextScaler.noScaling,
                  style: context.type.labelMedium!.copyWith(
                    color: today
                        ? c.link
                        : inMonth
                        ? c.heading
                        : c.secondary,
                  ),
                ),
                for (final appointment in appointments.take(_shown))
                  Text(
                    '${context.l10n.minuteText(appointment.startMinute)} '
                    '${appointment.patientName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: TextScaler.noScaling,
                    style: context.type.bodySmall!.copyWith(fontSize: 12),
                  ),
                if (more > 0)
                  Text(
                    '+$more',
                    textScaler: TextScaler.noScaling,
                    style: context.type.labelSmall!.copyWith(color: c.link),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
