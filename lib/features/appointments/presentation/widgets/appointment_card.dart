import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/appointments/presentation/appointment_labels.dart';
import 'package:material_ui/material_ui.dart';

/// An appointment in a list: time, patient, reason and status.
class AppointmentCard extends StatelessWidget {
  const AppointmentCard(
    this.appointment, {
    super.key,
    required this.onTap,
    this.ofPatient = false,
  });

  final Appointment appointment;
  final VoidCallback onTap;

  /// In the record of a patient, the day replaces the name.
  final bool ofPatient;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final status = appointment.status;
    final over = status == AppointmentStatus.done || !status.takesSlot;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Corner.card),
        side: BorderSide(
          color: status == AppointmentStatus.inProgress ? c.accent : c.line,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(Corner.card),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: IntrinsicHeight(
            child: Row(
              spacing: 13,
              children: [
                ConstrainedBox(
                  // Lines up the names of a list.
                  constraints: const BoxConstraints(minWidth: 56),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.minuteText(appointment.startMinute),
                        style: context.type.titleMedium,
                      ),
                      Text(
                        l10n.durationText(appointment.durationMinutes),
                        style: context.type.bodySmall,
                      ),
                    ],
                  ),
                ),
                Container(width: 1, color: c.line),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      Text(
                        ofPatient
                            ? Dates.long(appointment.start, l10n.localeName)
                            : appointment.patientName,
                        style: context.type.titleSmall!.copyWith(
                          color: over ? c.secondary : c.text,
                        ),
                      ),
                      if (appointment.reason case final reason?)
                        Text(reason, style: context.type.bodySmall),
                      AppointmentBadge(status),
                    ],
                  ),
                ),
                DfIcon(DfIcons.chevronRight, size: 17, color: c.secondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
