import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_logo.dart';
import 'package:dentalflow/features/appointments/presentation/appointment_labels.dart';
import 'package:dentalflow/features/dashboard/presentation/cubit/dashboard_cubit.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/presentation/call_patient.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/cubit/access_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Who comes next, what must be known about them, and the way to begin.
class NextPatientCard extends StatelessWidget {
  const NextPatientCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<DashboardCubit>().state;
    final next = state.next;
    final small = context.type.bodyMedium!.copyWith(color: OnNavy.idle);
    final title = Row(
      spacing: Space.sm,
      children: [
        const NowMarker(size: 13, color: OnNavy.accent),
        Expanded(child: Text(l10n.dashNextPatient, style: small)),
        if (next != null)
          Text(
            l10n.minuteText(next.startMinute),
            style: context.type.headlineSmall!.copyWith(color: OnNavy.text),
          ),
      ],
    );
    return Container(
      padding: const EdgeInsets.all(Space.xl),
      decoration: BoxDecoration(
        color: context.colors.sidebar,
        borderRadius: BorderRadius.circular(Corner.card),
      ),
      child: next == null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.sm,
              children: [
                title,
                Text(
                  l10n.dashNoNext,
                  style: context.type.titleMedium!.copyWith(color: OnNavy.text),
                ),
                Text(l10n.dashNoNextBody, style: small),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.md,
              children: [
                title,
                Row(
                  spacing: Space.md,
                  children: [
                    DfInitials(next.patientName, size: 48),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            next.patientName,
                            style: context.type.titleMedium!.copyWith(
                              fontSize: 18,
                              color: OnNavy.text,
                            ),
                          ),
                          if (next.reason case final reason?)
                            Text(reason, style: small),
                        ],
                      ),
                    ),
                  ],
                ),
                for (final alert
                    in state.patient(next.patientId)?.patient.alerts ??
                        const <PatientAlert>[])
                  Row(
                    spacing: 7,
                    children: [
                      const DfIcon(
                        DfIcons.warning,
                        size: 15,
                        color: OnNavy.attention,
                      ),
                      Expanded(
                        child: Text(
                          l10n.alertLabel(alert),
                          style: context.type.labelMedium!.copyWith(
                            color: OnNavy.attention,
                          ),
                        ),
                      ),
                    ],
                  ),
                _Actions(
                  patientId: next.patientId,
                  appointmentId: next.id,
                  phone: state.patient(next.patientId)?.patient.phone,
                ),
              ],
            ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.patientId,
    required this.appointmentId,
    required this.phone,
  });

  final String patientId;
  final String appointmentId;
  final String? phone;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final access = context.watch<AccessCubit>();
    final desktop = Breakpoint.isDesktop(context);
    return Row(
      spacing: 10,
      children: [
        Expanded(
          child: access.can(Permission.clinicalNotes)
              ? DfButton(
                  label: l10n.startConsultation,
                  kind: DfButtonKind.consultation,
                  expand: true,
                  onPressed: () => context.go(
                    Routes.newConsultation(
                      patientId: patientId,
                      appointmentId: appointmentId,
                    ),
                  ),
                )
              : DfButton(
                  label: l10n.openAppointment,
                  kind: DfButtonKind.consultation,
                  expand: true,
                  onPressed: () =>
                      context.go(Routes.appointment(appointmentId)),
                ),
        ),
        if (desktop && access.can(Permission.patients))
          _Outlined(
            tooltip: l10n.openRecord,
            onTap: () => context.go(Routes.patient(patientId)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.lg),
              child: Text(
                l10n.dashOpenFile,
                style: context.type.labelLarge!.copyWith(color: OnNavy.text),
              ),
            ),
          )
        else if (phone case final phone? when !desktop)
          _Outlined(
            tooltip: l10n.call,
            onTap: () => callPatient(context, phone),
            child: const SizedBox(
              width: 44,
              child: Center(
                child: DfIcon(DfIcons.phone, size: 18, color: OnNavy.text),
              ),
            ),
          ),
      ],
    );
  }
}

/// A secondary button on the navy card.
class _Outlined extends StatelessWidget {
  const _Outlined({
    required this.tooltip,
    required this.onTap,
    required this.child,
  });

  final String tooltip;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      type: MaterialType.transparency,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Corner.control),
        side: const BorderSide(color: OnNavy.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(Corner.control),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Center(widthFactor: 1, child: child),
        ),
      ),
    ),
  );
}
