import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/appointments/presentation/appointment_labels.dart';
import 'package:dentalflow/features/appointments/presentation/cubit/appointment_detail_cubit.dart';
import 'package:dentalflow/features/appointments/presentation/widgets/appointment_form.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:dentalflow/features/patients/presentation/widgets/patient_facts.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/cubit/access_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Everything about an appointment, with what can be done. In the mobile page
/// and in the panel of the desktop calendar.
class AppointmentDetails extends StatelessWidget {
  const AppointmentDetails({
    super.key,
    required this.createForm,
    required this.now,
    this.inPanel = false,
  });

  final CreateAppointmentForm createForm;

  /// On the clock of the practice.
  final DateTime Function() now;
  final bool inPanel;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<AppointmentDetailCubit>().state;
    final appointment = state.appointment;
    if (!state.loaded) return DfListSkeleton(label: l10n.openingData);
    if (appointment == null) {
      return DfMessageState(
        icon: DfIcons.calendar,
        title: l10n.appointmentMissingTitle,
        body: l10n.appointmentMissingBody,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.xl,
      children: [
        if (state.writeFailed)
          DfAlert(
            title: l10n.errorStorage,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            AppointmentBadge(appointment.status),
            Text(
              l10n.periodOf(appointment),
              style: context.type.headlineMedium,
            ),
            Text(
              [
                Dates.weekdayLong(appointment.start, l10n.localeName),
                l10n.durationText(appointment.durationMinutes),
              ].join(l10n.listSeparator),
              style: context.type.bodySmall,
            ),
          ],
        ),
        _patient(context, appointment, state.patient),
        for (final alert
            in state.patient?.alertsOf(AlertKind.allergy) ??
                const <PatientAlert>[])
          DfAlert(
            title: l10n.alertLabel(alert),
            icon: DfIcons.warning,
            tone: DfTone.alert,
          ),
        DfCard(
          padding: const EdgeInsets.symmetric(horizontal: Space.lg),
          child: PatientFacts([
            (l10n.reason, appointment.reason ?? l10n.notProvided),
            (l10n.dentist, appointment.dentistName),
            if (appointment.room case final room?) (l10n.room, room),
            if (appointment.cancelReason case final reason?)
              (l10n.statusCancelled, l10n.cancelReasonName(reason)),
          ]),
        ),
        if (appointment.note case final note?)
          DfCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.sm,
              children: [
                Text(l10n.note, style: context.type.titleSmall),
                Text(note, style: context.type.bodyMedium),
              ],
            ),
          ),
        if (inPanel) _statuses(context, appointment),
        _actions(context, appointment),
      ],
    );
  }

  Widget _patient(
    BuildContext context,
    Appointment appointment,
    Patient? patient,
  ) {
    final canOpen = context.watch<AccessCubit>().can(Permission.patients);
    return DfCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Material(
        type: MaterialType.transparency,
        child: DfListRow(
          leading: DfInitials(appointment.patientName, size: 44),
          title: appointment.patientName,
          subtitle: patient == null
              ? null
              : [
                  if (patient.ageOn(now()) case final age?)
                    context.l10n.ageYears(age),
                  context.l10n.fileLabel(patient),
                ].join(context.l10n.listSeparator),
          last: true,
          onTap: canOpen
              ? () => context.go(Routes.patient(appointment.patientId))
              : null,
        ),
      ),
    );
  }

  Widget _statuses(BuildContext context, Appointment appointment) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: Space.sm,
    children: [
      Text(context.l10n.statusLabel, style: context.type.labelMedium),
      _StatusChoices(
        appointment,
        now: now(),
        onChosen: context.read<AppointmentDetailCubit>().changeStatus,
      ),
    ],
  );

  Widget _actions(BuildContext context, Appointment appointment) {
    final l10n = context.l10n;
    final cubit = context.read<AppointmentDetailCubit>();
    void open({required bool moveOnly}) => openAppointmentPanel(
      context,
      () => createForm(appointmentId: appointment.id),
      title: moveOnly ? l10n.moveAppointment : l10n.editAppointment,
      moveOnly: moveOnly,
    );
    final buttons = [
      if (!inPanel)
        DfButton(
          label: l10n.changeStatus,
          kind: DfButtonKind.secondary,
          expand: true,
          onPressed: () => showDfPanel<void>(
            context,
            title: l10n.changeStatus,
            builder: (panel) => _StatusChoices(
              appointment,
              now: now(),
              onChosen: (status) {
                Navigator.pop(panel);
                cubit.changeStatus(status);
              },
            ),
          ),
        ),
      if (appointment.canMove)
        DfButton(
          label: l10n.move,
          icon: DfIcons.calendar,
          kind: DfButtonKind.secondary,
          expand: true,
          onPressed: () => open(moveOnly: true),
        ),
      DfButton(
        label: l10n.edit,
        icon: DfIcons.edit,
        kind: DfButtonKind.secondary,
        expand: true,
        onPressed: inPanel
            ? () => open(moveOnly: false)
            : () => context.go(Routes.editAppointment(appointment.id)),
      ),
      if (appointment.canCancel)
        DfButton(
          label: l10n.cancel,
          kind: DfButtonKind.destructive,
          expand: true,
          onPressed: () => showDfPanel<void>(
            context,
            title: l10n.cancelAppointmentTitle,
            builder: (panel) => _CancelForm(
              appointment,
              onCancel: (reason) {
                Navigator.pop(panel);
                cubit.cancel(reason);
              },
            ),
          ),
        ),
    ];
    final canConsult =
        context.watch<AccessCubit>().can(Permission.clinicalNotes) &&
        appointment.nextStatuses(now()).contains(AppointmentStatus.inProgress);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        if (canConsult)
          DfButton(
            label: switch (appointment.status) {
              AppointmentStatus.inProgress => l10n.resumeConsultation,
              AppointmentStatus.done => l10n.openConsultation,
              _ => l10n.startConsultation,
            },
            icon: DfIcons.stethoscope,
            kind: DfButtonKind.consultation,
            size: DfButtonSize.large,
            onPressed: () => context.go(
              Routes.newConsultation(
                patientId: appointment.patientId,
                appointmentId: appointment.id,
              ),
            ),
          ),
        for (var i = 0; i < buttons.length; i += 2)
          Row(
            spacing: Space.md,
            children: [
              Expanded(child: buttons[i]),
              if (i + 1 < buttons.length) Expanded(child: buttons[i + 1]),
            ],
          ),
      ],
    );
  }
}

class _StatusChoices extends StatelessWidget {
  const _StatusChoices(
    this.appointment, {
    required this.now,
    required this.onChosen,
  });

  final Appointment appointment;
  final DateTime now;
  final ValueChanged<AppointmentStatus> onChosen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Wrap(
      spacing: Space.sm,
      runSpacing: Space.sm,
      children: [
        for (final status in appointment.nextStatuses(now))
          Semantics(
            button: true,
            selected: status == appointment.status,
            child: Material(
              color: toneColors(c, status.tone).$1,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Corner.badge),
                side: status == appointment.status
                    ? BorderSide(color: c.accent, width: 2)
                    : BorderSide.none,
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(Corner.badge),
                onTap: status == appointment.status
                    ? null
                    : () => onChosen(status),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 7,
                    children: [
                      DfIcon(
                        status.icon,
                        size: 15,
                        color: toneColors(c, status.tone).$2,
                      ),
                      Text(
                        context.l10n.appointmentStatus(status),
                        style: context.type.labelMedium!.copyWith(
                          fontSize: 13,
                          color: toneColors(c, status.tone).$2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _CancelForm extends StatefulWidget {
  const _CancelForm(this.appointment, {required this.onCancel});

  final Appointment appointment;
  final ValueChanged<CancelReason> onCancel;

  @override
  State<_CancelForm> createState() => _CancelFormState();
}

class _CancelFormState extends State<_CancelForm> {
  CancelReason _reason = CancelReason.patient;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        Text(
          l10n.cancelAppointmentBody(
            l10n.minuteText(widget.appointment.startMinute),
          ),
          style: context.type.bodyMedium,
        ),
        RadioGroup<CancelReason>(
          groupValue: _reason,
          onChanged: (reason) => setState(() => _reason = reason ?? _reason),
          child: Column(
            children: [
              for (final reason in CancelReason.values)
                RadioListTile(
                  value: reason,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    l10n.cancelReasonName(reason),
                    style: context.type.bodyMedium,
                  ),
                ),
            ],
          ),
        ),
        DfButton(
          label: l10n.cancelAppointment,
          kind: DfButtonKind.destructive,
          size: DfButtonSize.large,
          onPressed: () => widget.onCancel(_reason),
        ),
        DfButton(
          label: l10n.keepAppointment,
          kind: DfButtonKind.secondary,
          size: DfButtonSize.large,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }
}
