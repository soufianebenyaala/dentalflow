import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/appointments/domain/agenda_setup.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:material_ui/material_ui.dart';

extension AppointmentLabels on AppLocalizations {
  String appointmentStatus(AppointmentStatus status) => switch (status) {
    AppointmentStatus.planned => statusPlanned,
    AppointmentStatus.confirmed => statusConfirmed,
    AppointmentStatus.waiting => statusWaiting,
    AppointmentStatus.inProgress => statusInProgress,
    AppointmentStatus.done => statusDone,
    AppointmentStatus.noShow => statusNoShow,
    AppointmentStatus.cancelled => statusCancelled,
  };

  String cancelReasonName(CancelReason reason) => switch (reason) {
    CancelReason.patient => cancelByPatient,
    CancelReason.practice => cancelByPractice,
    CancelReason.other => cancelOther,
  };

  /// "45 min", "6 h", "6 h 30 min".
  String durationText(int minutes) {
    final (hours, rest) = (minutes ~/ 60, minutes % 60);
    return [
      if (hours > 0) durationHours('$hours'),
      if (rest > 0 || hours == 0) durationMinutes(rest),
    ].join(' ');
  }

  String minuteText(int minute) =>
      isolateLtr(OpeningHours.formatMinute(minute));

  String periodOf(Appointment appointment) => timeRange(
    minuteText(appointment.startMinute),
    minuteText(appointment.endMinute % (24 * 60)),
  );
}

extension AppointmentStatusLook on AppointmentStatus {
  DfTone get tone => switch (this) {
    AppointmentStatus.planned => DfTone.neutral,
    AppointmentStatus.confirmed => DfTone.positive,
    AppointmentStatus.waiting => DfTone.attention,
    AppointmentStatus.inProgress => DfTone.active,
    AppointmentStatus.done || AppointmentStatus.cancelled => DfTone.quiet,
    AppointmentStatus.noShow => DfTone.alert,
  };

  DfIcons get icon => switch (this) {
    AppointmentStatus.planned => DfIcons.calendar,
    AppointmentStatus.confirmed || AppointmentStatus.done => DfIcons.check,
    AppointmentStatus.waiting => DfIcons.clock,
    AppointmentStatus.inProgress => DfIcons.play,
    AppointmentStatus.noShow => DfIcons.warning,
    AppointmentStatus.cancelled => DfIcons.close,
  };
}

class AppointmentBadge extends StatelessWidget {
  const AppointmentBadge(this.status, {super.key});

  final AppointmentStatus status;

  @override
  Widget build(BuildContext context) => DfBadge(
    label: context.l10n.appointmentStatus(status),
    icon: status.icon,
    tone: status.tone,
    struck: status == AppointmentStatus.cancelled,
  );
}
