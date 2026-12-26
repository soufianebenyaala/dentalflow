import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/features/odontogram/presentation/cubit/odontogram_cubit.dart';
import 'package:dentalflow/features/odontogram/presentation/widgets/odontogram_board.dart';
import 'package:dentalflow/features/odontogram/presentation/widgets/tooth_details.dart';
import 'package:dentalflow/features/patients/domain/patient_summary.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:dentalflow/features/patients/presentation/widgets/patient_facts.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/cubit/access_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class OdontogramPage extends StatelessWidget {
  const OdontogramPage({super.key, required this.now, this.from, this.care});

  final DateTime Function() now;

  /// The consultation it was opened from, to go back to it.
  final String? from;
  final CareOfTooth? care;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<OdontogramCubit>().state;
    final desktop = Breakpoint.isDesktop(context);
    final record = state.record;
    return DfPage(
      title: l10n.navOdontogram,
      subtitle: record?.patient.fullName,
      parent: (
        label: from == null ? l10n.navOdontogram : l10n.timelineConsultation,
        current: record?.patient.fullName ?? '',
        onOpen: () => context.go(from ?? Routes.odontogram),
      ),
      actions: [
        if (desktop) const SizedBox(width: 280, child: DentitionChoice()),
      ],
      child: desktop
          ? LayoutBuilder(
              builder: (context, box) {
                final aside = box.maxWidth >= 860;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 18,
                  children: [
                    if (record != null && box.maxWidth >= 1240)
                      SizedBox(width: 246, child: _Patient(record, now: now)),
                    Expanded(
                      child: OdontogramBoard(
                        hasDetailsAside: aside,
                        care: care,
                      ),
                    ),
                    if (aside)
                      SizedBox(
                        width: 324,
                        child: DfCard(
                          padding: const EdgeInsets.all(20),
                          child: ToothDetails(care: care),
                        ),
                      ),
                  ],
                );
              },
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.lg,
              children: [
                const DentitionChoice(),
                OdontogramBoard(care: care),
              ],
            ),
    );
  }
}

class _Patient extends StatelessWidget {
  const _Patient(this.record, {required this.now});

  static const _maxVisits = 3;

  final PatientRecord record;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final patient = record.patient;
    final text = context.type.titleSmall!.copyWith(color: context.colors.text);
    final visits = record.timeline
        .where((event) => event.kind != TimelineKind.created)
        .take(_maxVisits)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        DfCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.lg,
            children: [
              Row(
                spacing: Space.md,
                children: [
                  DfInitials(patient.fullName, size: 48),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(patient.fullName, style: text),
                        Text(
                          [
                            if (patient.ageOn(now()) case final age?)
                              l10n.ageYears(age),
                            l10n.fileLabel(patient),
                          ].join(l10n.listSeparator),
                          style: context.type.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              PatientAlerts(patient),
            ],
          ),
        ),
        DfCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.md,
            children: [
              if (visits.isNotEmpty) ...[
                Text(l10n.lastVisits, style: context.type.titleMedium),
                for (final visit in visits)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        Dates.long(visit.at.toLocal(), l10n.localeName),
                        style: context.type.bodySmall,
                      ),
                      Text(visit.label ?? l10n.timelineVisit, style: text),
                    ],
                  ),
              ],
              if (context.watch<AccessCubit>().can(Permission.patients))
                DfButton(
                  label: l10n.fullFile,
                  kind: DfButtonKind.secondary,
                  onPressed: () => context.go(Routes.patient(patient.id)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
