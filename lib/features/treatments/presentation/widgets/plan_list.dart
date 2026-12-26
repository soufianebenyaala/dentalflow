import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_table.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/cubit/access_cubit.dart';
import 'package:dentalflow/features/treatments/domain/treatment_plan.dart';
import 'package:dentalflow/features/treatments/presentation/cubit/treatments_cubit.dart';
import 'package:dentalflow/features/treatments/presentation/treatment_labels.dart';
import 'package:dentalflow/features/treatments/presentation/widgets/plan_details.dart';
import 'package:dentalflow/features/treatments/presentation/widgets/treatment_panels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The plans of the practice. With a [patientId], those of the patient and a
/// button for a new one.
class PlanList extends StatelessWidget {
  const PlanList({super.key, required this.onOpen, this.patientId});

  final ValueChanged<String> onOpen;
  final String? patientId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final plans = context.watch<TreatmentsCubit>().state.plans;
    if (plans == null) return DfListSkeleton(label: l10n.openingData);
    final Widget list;
    if (plans.isEmpty) {
      list = DfMessageState(
        icon: DfIcons.star,
        title: l10n.noPlan,
        body: patientId == null ? l10n.noPlanBody : l10n.treatmentPlansHint,
      );
    } else if (Breakpoint.isDesktop(context) && patientId == null) {
      list = _table(context, plans);
    } else {
      list = DfCard(
        padding: const EdgeInsets.symmetric(horizontal: Space.lg),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            children: [
              for (final (index, plan) in plans.indexed)
                DfListRow(
                  leading: patientId == null
                      ? DfInitials(plan.patientName, size: 42)
                      : null,
                  title: patientId == null ? plan.patientName : plan.title,
                  subtitle: [
                    if (patientId == null) plan.title,
                    l10n.progressOf(plan),
                    l10n.stageName(plan.stage),
                  ].join(l10n.listSeparator),
                  last: index == plans.length - 1,
                  trailing: Text(
                    plan.total.format(l10n.localeName),
                    style: context.type.titleSmall!.copyWith(
                      color: context.colors.text,
                    ),
                  ),
                  onTap: () => onOpen(plan.id),
                ),
            ],
          ),
        ),
      );
    }
    final writes = context.watch<AccessCubit>().can(Permission.odontogram);
    if (patientId == null || !writes) return list;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        list,
        DfButton(
          label: l10n.newPlan,
          icon: DfIcons.plus,
          kind: plans.isEmpty ? DfButtonKind.primary : DfButtonKind.secondary,
          onPressed: () =>
              showPlanPanel(context, patientId: patientId!, onCreated: onOpen),
        ),
      ],
    );
  }

  Widget _table(BuildContext context, List<TreatmentPlan> plans) {
    final l10n = context.l10n;
    return DfTable<TreatmentPlan>(
      rows: plans,
      onOpen: (plan) => onOpen(plan.id),
      columns: [
        DfColumn(
          label: l10n.columnPatient,
          flex: 4,
          cell: (_, plan) => NameCell(plan.patientName),
        ),
        DfColumn(
          label: l10n.treatmentPlan,
          flex: 4,
          cell: (_, plan) => Text(plan.title),
        ),
        DfColumn(
          label: l10n.progressLabel,
          flex: 3,
          cell: (_, plan) => Row(
            spacing: 10,
            children: [
              Expanded(child: PlanBar(plan)),
              Text(l10n.progressOf(plan)),
            ],
          ),
        ),
        DfColumn(
          label: l10n.totalLabel,
          flex: 3,
          end: true,
          cell: (_, plan) => Text(plan.total.format(l10n.localeName)),
        ),
      ],
    );
  }
}

/// What was done, the latest first.
class DoneList extends StatelessWidget {
  const DoneList({super.key, required this.onOpen});

  static const _maxRows = 100;

  final void Function(TreatmentPlan plan, TreatmentItem item) onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<TreatmentsCubit>().state;
    if (state.plans == null) return DfListSkeleton(label: l10n.openingData);
    final rows = state.done.take(_maxRows).toList();
    if (rows.isEmpty) {
      return Text(l10n.noCareHere, style: context.type.bodySmall);
    }
    String day(TreatmentItem item) => item.completedAt == null
        ? ''
        : Dates.long(item.completedAt!.toLocal(), l10n.localeName);
    if (!Breakpoint.isDesktop(context)) {
      return DfCard(
        padding: const EdgeInsets.symmetric(horizontal: Space.lg),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            children: [
              for (final (index, (plan, item)) in rows.indexed)
                DfListRow(
                  leading: DfInitials(plan.patientName, size: 42),
                  title: l10n.itemTitle(item),
                  subtitle: [
                    plan.patientName,
                    day(item),
                  ].join(l10n.listSeparator),
                  last: index == rows.length - 1,
                  onTap: () => onOpen(plan, item),
                ),
            ],
          ),
        ),
      );
    }
    return DfTable<(TreatmentPlan, TreatmentItem)>(
      rows: rows,
      onOpen: (row) => onOpen(row.$1, row.$2),
      columns: [
        DfColumn(
          label: l10n.dateLabel,
          flex: 3,
          cell: (_, row) => Text(day(row.$2)),
        ),
        DfColumn(
          label: l10n.columnPatient,
          flex: 4,
          cell: (_, row) => NameCell(row.$1.patientName),
        ),
        DfColumn(
          label: l10n.careLabel,
          flex: 5,
          cell: (_, row) => Text(l10n.itemTitle(row.$2)),
        ),
        DfColumn(
          label: l10n.priceLabel,
          flex: 3,
          end: true,
          cell: (_, row) => Text(l10n.priceOf(row.$2.price)),
        ),
      ],
    );
  }
}

class NameCell extends StatelessWidget {
  const NameCell(this.name, {super.key});

  final String name;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 10,
    children: [
      DfInitials(name),
      Flexible(
        child: Text(
          name,
          style: context.type.titleSmall!.copyWith(color: context.colors.text),
        ),
      ),
    ],
  );
}
