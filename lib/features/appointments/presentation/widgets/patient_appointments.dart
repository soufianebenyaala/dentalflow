import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/appointments/presentation/cubit/patient_appointments_cubit.dart';
import 'package:dentalflow/features/appointments/presentation/widgets/appointment_card.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The appointments of a patient, in their record.
class PatientAppointments extends StatelessWidget {
  const PatientAppointments({super.key, required this.patientId});

  final String patientId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<PatientAppointmentsCubit>().state;
    return switch (state) {
      PatientAppointmentsState(failed: true) => DfAlert(
        title: l10n.agendaLoadFailed,
        icon: DfIcons.warning,
        tone: DfTone.alert,
      ),
      PatientAppointmentsState(appointments: null) => DfListSkeleton(
        label: l10n.openingData,
      ),
      PatientAppointmentsState(appointments: <Appointment>[]) => DfMessageState(
        icon: DfIcons.calendar,
        title: l10n.noVisitTitle,
        body: l10n.noVisitBody,
        action: DfButton(
          label: l10n.newAppointment,
          onPressed: () =>
              context.go(Routes.newAppointment(patientId: patientId)),
        ),
      ),
      PatientAppointmentsState(:final appointments?) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.sm,
        children: [
          for (final appointment in appointments)
            AppointmentCard(
              appointment,
              ofPatient: true,
              onTap: () => context.go(Routes.appointment(appointment.id)),
            ),
        ],
      ),
    };
  }
}
