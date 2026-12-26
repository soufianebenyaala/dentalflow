import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_choice.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/odontogram/presentation/odontogram_labels.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/cubit/access_cubit.dart';
import 'package:dentalflow/features/treatments/domain/treatment_plan.dart';
import 'package:dentalflow/features/treatments/presentation/cubit/treatments_cubit.dart';
import 'package:dentalflow/features/treatments/presentation/pages/treatments_page.dart';
import 'package:dentalflow/features/treatments/presentation/treatment_labels.dart';
import 'package:dentalflow/features/treatments/presentation/widgets/plan_details.dart';
import 'package:dentalflow/features/treatments/presentation/widgets/plan_list.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class _Missing extends StatelessWidget {
  const _Missing();

  @override
  Widget build(BuildContext context) => DfMessageState(
    icon: DfIcons.search,
    title: context.l10n.planMissing,
    body: context.l10n.planMissingBody,
    action: DfButton(
      label: context.l10n.seePlans,
      kind: DfButtonKind.secondary,
      onPressed: () => context.go(Routes.plans),
    ),
  );
}

/// One plan. On desktop it is shown next to the list.
class PlanPage extends StatelessWidget {
  const PlanPage({super.key, required this.planId});

  final String planId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<TreatmentsCubit>().state;
    final plan = state.plan(planId);
    if (Breakpoint.isDesktop(context) &&
        (plan != null || state.plans == null)) {
      return TreatmentsPage(view: TreatmentsView.plans, planId: planId);
    }
    return DfPage(
      title: l10n.treatmentPlan,
      subtitle: plan?.patientName,
      parent: (
        label: l10n.treatmentPlans,
        current: plan?.patientName ?? '',
        onOpen: () => context.go(Routes.plans),
      ),
      child: plan != null
          ? PlanDetails(plan)
          : state.plans == null
          ? DfListSkeleton(label: l10n.openingData)
          : const _Missing(),
    );
  }
}

/// The plans of one patient.
class PatientPlansPage extends StatelessWidget {
  const PatientPlansPage({super.key, required this.patientId});

  final String patientId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return DfPage(
      title: l10n.treatmentPlans,
      parent: (
        label: l10n.choosePatientTitle,
        current: l10n.treatmentPlans,
        onOpen: () => context.go(Routes.planPatients),
      ),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: PlanList(
            patientId: patientId,
            onOpen: (id) => context.go(Routes.plan(id)),
          ),
        ),
      ),
    );
  }
}

/// One treatment of a plan and where it is.
class ItemPage extends StatelessWidget {
  const ItemPage({super.key, required this.planId, required this.itemId});

  final String planId;
  final String itemId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<TreatmentsCubit>().state;
    final plan = state.plan(planId);
    final item = plan?.items.where((item) => item.id == itemId).firstOrNull;
    return DfPage(
      title: l10n.careLabel,
      parent: (
        label: l10n.treatmentPlan,
        current: plan?.patientName ?? '',
        onOpen: () => context.go(Routes.plan(planId)),
      ),
      child: item != null
          ? Align(
              alignment: AlignmentDirectional.topStart,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: _Item(plan!, item),
              ),
            )
          : state.plans == null
          ? DfListSkeleton(label: l10n.openingData)
          : const _Missing(),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item(this.plan, this.item);

  final TreatmentPlan plan;
  final TreatmentItem item;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<TreatmentsCubit>();
    final writeFailed = context.select(
      (TreatmentsCubit cubit) => cubit.state.writeFailed,
    );
    final writes = context.watch<AccessCubit>().can(Permission.odontogram);
    final text = context.type.titleSmall!.copyWith(color: context.colors.text);
    final facts = [
      (l10n.priceLabel, l10n.priceOf(item.price)),
      if (item.durationMinutes case final minutes?)
        (l10n.duration, l10n.durationMinutes(minutes)),
      if (item.dentistName case final name?) (l10n.dentist, name),
      (l10n.columnPatient, plan.patientName),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.xl,
      children: [
        if (writeFailed)
          DfAlert(
            title: l10n.errorStorage,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Space.sm,
          children: [
            DfBadge(
              label: l10n.itemStatusName(item.status),
              icon: item.status.icon,
              tone: item.status.tone,
            ),
            Text(l10n.itemTitle(item), style: context.type.headlineSmall),
            if (item.tooth != null)
              Text(
                [
                  l10n.toothFullName(item.tooth!),
                  if (item.surfaces.isNotEmpty)
                    l10n.surfacesText(item.tooth!, item.surfaces),
                ].join(' · '),
                style: context.type.bodySmall,
              ),
          ],
        ),
        if (writes)
          DfSegments<ItemStatus>(
            value: item.status,
            options: {
              for (final status in ItemStatus.values)
                if (status != ItemStatus.cancelled)
                  status: l10n.itemStatusName(status),
            },
            onChanged: (status) => cubit.changeStatus(item, status),
          ),
        DfCard(
          padding: const EdgeInsets.symmetric(horizontal: Space.lg),
          child: Column(
            children: [
              for (final (index, (label, value)) in facts.indexed)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: index == facts.length - 1
                      ? null
                      : BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: context.colors.line),
                          ),
                        ),
                  child: Row(
                    spacing: Space.md,
                    children: [
                      Text(label, style: context.type.bodySmall),
                      Expanded(
                        child: Text(
                          value,
                          textAlign: TextAlign.end,
                          style: text,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.md,
          children: [
            Text(l10n.careSteps, style: context.type.titleMedium),
            for (final (icon, title, at) in [
              if (item.createdAt case final at?)
                (DfIcons.plus, l10n.stepAdded, at),
              if (item.completedAt case final at?)
                (DfIcons.check, l10n.stepDone, at),
            ])
              Row(
                spacing: Space.md,
                children: [
                  DfIcon(icon, size: 18, color: context.colors.link),
                  Expanded(child: Text(title, style: text)),
                  Text(
                    Dates.long(at.toLocal(), l10n.localeName),
                    style: context.type.bodySmall,
                  ),
                ],
              ),
          ],
        ),
        if (writes) ...[
          DfButton(
            label: l10n.navOdontogram,
            icon: DfIcons.tooth,
            kind: DfButtonKind.secondary,
            onPressed: () => context.go(
              Routes.odontogramOf(
                plan.patientId,
                from: Routes.planItem(plan.id, item.id),
              ),
            ),
          ),
          if (!item.isDone)
            DfButton(
              label: l10n.removeCare,
              kind: DfButtonKind.ghost,
              onPressed: () async {
                final router = GoRouter.of(context);
                final removed = await cubit.changeStatus(
                  item,
                  ItemStatus.cancelled,
                );
                if (!removed) return;
                if (context.mounted) showDfToast(context, l10n.careRemoved);
                router.go(Routes.plan(plan.id));
              },
            ),
        ],
      ],
    );
  }
}
