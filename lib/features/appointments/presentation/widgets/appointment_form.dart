import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_choice.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_select.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_text_field.dart';
import 'package:dentalflow/features/appointments/domain/agenda_rules.dart';
import 'package:dentalflow/features/appointments/domain/agenda_setup.dart';
import 'package:dentalflow/features/appointments/presentation/appointment_labels.dart';
import 'package:dentalflow/features/appointments/presentation/cubit/appointment_form_cubit.dart';
import 'package:dentalflow/features/appointments/presentation/widgets/day_strip.dart';
import 'package:dentalflow/features/patients/presentation/widgets/patient_picker.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

typedef CreateAppointmentForm = AppointmentFormCubit Function({
  String? appointmentId,
  AppointmentSeed? seed,
});

/// Opens the form over the page: whole, or only the day and the time.
Future<void> openAppointmentPanel(
  BuildContext context,
  AppointmentFormCubit Function() create, {
  required String title,
  bool moveOnly = false,
}) => showDfPanel<void>(
  context,
  title: title,
  width: 520,
  dismissible: moveOnly,
  builder: (panel) => BlocProvider(
    create: (_) => create(),
    child: BlocListener<AppointmentFormCubit, AppointmentFormState>(
      listenWhen: (_, state) => state.status == AppointmentFormStatus.saved,
      listener: (_, _) {
        Navigator.pop(panel);
        if (!context.mounted) return;
        showDfToast(
          context,
          moveOnly
              ? context.l10n.appointmentMoved
              : context.l10n.appointmentSaved,
        );
      },
      child: AppointmentForm(moveOnly: moveOnly),
    ),
  ),
);

class AppointmentForm extends StatelessWidget {
  const AppointmentForm({
    super.key,
    this.moveOnly = false,
    this.fillsHeight = false,
  });

  final bool moveOnly;

  /// In a page, the fields scroll above the button.
  final bool fillsHeight;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<AppointmentFormCubit>().state;
    final cubit = context.read<AppointmentFormCubit>();
    if (state.status == AppointmentFormStatus.loading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(Space.huge),
          child: CircularProgressIndicator(semanticsLabel: l10n.openingData),
        ),
      );
    }
    if (state.status == AppointmentFormStatus.missing) {
      return DfMessageState(
        icon: DfIcons.calendar,
        title: l10n.appointmentMissingTitle,
        body: l10n.appointmentMissingBody,
      );
    }
    final fields = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.xl,
      children: [
        if (state.failure != null)
          DfAlert(
            title: l10n.errorStorage,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          ),
        if (state.setup!.dentists.isEmpty)
          DfAlert(
            title: l10n.noDentistTitle,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          ),
        if (!moveOnly) ...[
          PatientPicker(
            patients: state.patients,
            selectedId: state.draft.patientId,
            error: state.tried && state.draft.patientId == null
                ? l10n.choosePatient
                : null,
            onChanged: (patient) => cubit.edit(
              cubit.state.draft.copyWith(
                patientId: patient.id,
                patientName: patient.fullName,
              ),
            ),
          ),
          _Reason(state),
          _Duration(state),
        ],
        _Slots(state),
        if (!moveOnly) ...[
          if (state.setup!.dentists.isNotEmpty)
            DfSelect<String>(
              label: l10n.dentist,
              value: state.draft.dentistId,
              hint: l10n.choose,
              options: {
                for (final dentist in state.setup!.dentists)
                  dentist.id: dentist.name,
              },
              onChanged: (id) =>
                  cubit.edit(cubit.state.draft.copyWith(dentistId: id)),
            ),
          DfTextField(
            label: l10n.teamNote,
            hint: l10n.optional,
            lines: 2,
            initialValue: state.draft.note,
            onChanged: (text) =>
                cubit.edit(cubit.state.draft.copyWith(note: text)),
          ),
        ],
      ],
    );
    final button = DfButton(
      label: moveOnly
          ? l10n.move
          : state.isNew
          ? l10n.confirmAppointment
          : l10n.save,
      size: DfButtonSize.large,
      expand: true,
      busy: state.status == AppointmentFormStatus.saving,
      onPressed: cubit.save,
    );
    if (!fillsHeight) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        spacing: Space.xl,
        children: [fields, button],
      );
    }
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: Space.xl),
            child: fields,
          ),
        ),
        button,
      ],
    );
  }
}

class _Reason extends StatelessWidget {
  const _Reason(this.state);

  final AppointmentFormState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<AppointmentFormCubit>();
    final draft = state.draft;
    final catalogue = state.setup!.reasons;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.sm,
      children: [
        DfTextField(
          key: ValueKey(state.revision),
          label: l10n.reason,
          hint: l10n.reasonHint,
          initialValue: draft.reason,
          onChanged: (text) =>
              cubit.edit(cubit.state.draft.copyWith(reason: text)),
        ),
        Wrap(
          spacing: Space.sm,
          runSpacing: Space.sm,
          children: [
            // Until the practice has a catalogue, the usual reasons.
            if (catalogue.isEmpty)
              for (final reason in [
                l10n.reasonCheck,
                l10n.reasonScaling,
                l10n.reasonFilling,
                l10n.reasonRoot,
                l10n.reasonExtraction,
              ])
                DfChip(
                  label: reason,
                  exclusive: true,
                  selected: draft.reason == reason,
                  onTap: () => cubit.edit(
                    draft.copyWith(reason: reason),
                    replacesText: true,
                  ),
                )
            else
              for (final reason in catalogue)
                DfChip(
                  label: reason.name,
                  exclusive: true,
                  selected: draft.serviceId == reason.serviceId,
                  onTap: () => cubit.edit(
                    draft.copyWith(
                      serviceId: () => reason.serviceId,
                      reason: reason.name,
                      durationMinutes: reason.durationMinutes,
                    ),
                    replacesText: true,
                  ),
                ),
          ],
        ),
      ],
    );
  }
}

class _Duration extends StatelessWidget {
  const _Duration(this.state);

  final AppointmentFormState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<AppointmentFormCubit>();
    final current = state.draft.durationMinutes;
    final choices = {30, 45, 60, 90, current}.toList()..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Space.sm,
      children: [
        Text(context.l10n.duration, style: context.type.labelMedium),
        DfSegments<int>(
          value: current,
          options: {
            for (final minutes in choices)
              minutes: context.l10n.durationMinutes(minutes),
          },
          onChanged: (minutes) =>
              cubit.edit(cubit.state.draft.copyWith(durationMinutes: minutes)),
        ),
      ],
    );
  }
}

class _Slots extends StatelessWidget {
  const _Slots(this.state);

  final AppointmentFormState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<AppointmentFormCubit>();
    final draft = state.draft;
    final slots = state.slots;
    final chosen = draft.startMinute;
    final isOther = chosen != null && !slots.contains(chosen);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                Dates.month(draft.day, l10n.localeName),
                style: context.type.labelMedium,
              ),
            ),
            DfIconButton(
              icon: DfIcons.chevronLeft,
              label: l10n.previousPeriod,
              onPressed: () =>
                  cubit.chooseDay(draft.day.subtract(const Duration(days: 7))),
            ),
            DfIconButton(
              icon: DfIcons.chevronRight,
              label: l10n.nextPeriod,
              onPressed: () =>
                  cubit.chooseDay(draft.day.add(const Duration(days: 7))),
            ),
          ],
        ),
        DayStrip(
          days: AgendaRules.weekDays(draft.day, state.setup!.hours, const []),
          selected: draft.day,
          outlined: true,
          onChanged: cubit.chooseDay,
        ),
        Text(l10n.freeSlots, style: context.type.labelMedium),
        if (slots.isEmpty)
          Text(
            state.setup!.hours.isOpenOn(draft.day)
                ? l10n.noFreeSlot
                : l10n.closedDay,
            style: context.type.bodySmall,
          )
        else
          Wrap(
            spacing: Space.sm,
            runSpacing: Space.sm,
            children: [
              for (final minute in slots)
                DfChip(
                  label: l10n.minuteText(minute),
                  exclusive: true,
                  selected: minute == chosen,
                  onTap: () => cubit.chooseSlot(minute),
                ),
            ],
          ),
        DfTextField(
          key: ValueKey(('other', state.revision)),
          label: l10n.otherTime,
          hint: l10n.otherTimeHint,
          initialValue: isOther ? OpeningHours.formatMinute(chosen) : null,
          keyboardType: TextInputType.datetime,
          error: state.tried && chosen == null ? l10n.chooseTime : null,
          onChanged: (text) => cubit.edit(
            cubit.state.draft.copyWith(
              startMinute: () => OpeningHours.parseMinute(text),
            ),
          ),
        ),
        if (state.overlaps)
          DfAlert(
            title: l10n.overlapTitle,
            icon: DfIcons.warning,
            tone: DfTone.attention,
          ),
        if (state.isOutsideHours)
          DfAlert(
            title: l10n.outsideHoursTitle,
            icon: DfIcons.clock,
            tone: DfTone.attention,
          ),
      ],
    );
  }
}
