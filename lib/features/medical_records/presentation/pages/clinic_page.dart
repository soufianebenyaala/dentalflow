import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_logo.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/medical_records/domain/consultation.dart';
import 'package:dentalflow/features/medical_records/presentation/consultation_labels.dart';
import 'package:dentalflow/features/medical_records/presentation/cubit/clinic_cubit.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/cubit/access_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The way into everything clinical.
class ClinicPage extends StatelessWidget {
  const ClinicPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<ClinicCubit>().state;
    final desktop = Breakpoint.isDesktop(context);
    final start = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 20,
      children: [
        for (final appointment in state.inTheChair) _InTheChair(appointment),
        const _Actions(),
      ],
    );
    final drafts = _Drafts(state.drafts);
    return DfPage(
      title: desktop ? l10n.navClinicalRecords : l10n.navClinical,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 20,
        children: [
          if (state.failed)
            DfAlert(
              title: l10n.clinicalLoadFailed,
              icon: DfIcons.warning,
              tone: DfTone.alert,
            ),
          if (desktop)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.xxl,
              children: [
                Expanded(child: start),
                Expanded(child: drafts),
              ],
            )
          else ...[
            start,
            drafts,
          ],
        ],
      ),
    );
  }
}

class _InTheChair extends StatelessWidget {
  const _InTheChair(this.appointment);

  final Appointment appointment;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const mint = OnNavy.accent;
    final soft = context.type.bodyMedium!.copyWith(color: OnNavy.idle);
    return Material(
      color: context.colors.sidebar,
      borderRadius: BorderRadius.circular(Corner.card),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go(
          Routes.newConsultation(
            patientId: appointment.patientId,
            appointmentId: appointment.id,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Row(
                spacing: 10,
                children: [
                  const NowMarker(color: mint),
                  Text(l10n.inTheChair, style: soft),
                ],
              ),
              Text(
                appointment.patientName,
                style: context.type.titleLarge!.copyWith(color: OnNavy.text),
              ),
              Text(
                [
                  ?appointment.reason,
                  l10n.sinceTime(l10n.timeOf(appointment.start)),
                ].join(l10n.listSeparator),
                style: soft,
              ),
              const SizedBox(height: 2),
              Row(
                spacing: Space.sm,
                children: [
                  Flexible(
                    child: Text(
                      l10n.resumeConsultation,
                      style: context.type.titleSmall!.copyWith(color: mint),
                    ),
                  ),
                  const DfIcon(DfIcons.chevronRight, size: 16, color: mint),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final access = context.watch<AccessCubit>();
    final rows = [
      if (access.can(Permission.odontogram))
        (
          DfIcons.tooth,
          l10n.navOdontogram,
          l10n.odontogramHint,
          Routes.odontogram,
        ),
      if (access.can(Permission.odontogram))
        (
          DfIcons.star,
          l10n.treatmentPlans,
          l10n.treatmentPlansHint,
          Routes.plans,
        ),
      if (access.can(Permission.prescriptions))
        (
          DfIcons.prescription,
          l10n.navPrescriptions,
          l10n.prescriptionsHint,
          Routes.prescriptions,
        ),
      (
        DfIcons.stethoscope,
        l10n.newConsultation,
        l10n.newConsultationHint,
        Routes.newConsultation(),
      ),
      (
        DfIcons.clock,
        l10n.clinicalHistory,
        l10n.pastConsultations,
        Routes.clinicalPatients,
      ),
    ];
    return DfCard(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            for (final (index, (icon, title, hint, path)) in rows.indexed)
              DfListRow(
                icon: icon,
                title: title,
                subtitle: hint,
                last: index == rows.length - 1,
                onTap: () => context.go(path),
              ),
          ],
        ),
      ),
    );
  }
}

class _Drafts extends StatelessWidget {
  const _Drafts(this.drafts);

  final List<Consultation>? drafts;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        Semantics(
          header: true,
          child: Text(l10n.draftsToFinalize, style: context.type.titleMedium),
        ),
        switch (drafts) {
          null => DfListSkeleton(label: l10n.openingData),
          [] => Text(l10n.noDraft, style: context.type.bodySmall),
          final drafts => DfCard(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  for (final (index, draft) in drafts.indexed)
                    DfListRow(
                      leading: DfInitials(draft.patientName, size: 46),
                      title: draft.patientName,
                      subtitle: [
                        ?draft.title,
                        Dates.dayMonth(draft.consultedAt, l10n.localeName),
                      ].join(l10n.listSeparator),
                      trailing: ConsultationBadge(draft),
                      last: index == drafts.length - 1,
                      onTap: () => context.go(Routes.consultation(draft.id)),
                    ),
                ],
              ),
            ),
          ),
        },
      ],
    );
  }
}
