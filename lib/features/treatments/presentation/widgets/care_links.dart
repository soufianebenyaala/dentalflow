import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/odontogram/domain/tooth.dart';
import 'package:dentalflow/features/treatments/domain/treatment_plan.dart';
import 'package:dentalflow/features/treatments/presentation/cubit/treatments_cubit.dart';
import 'package:dentalflow/features/treatments/presentation/treatment_labels.dart';
import 'package:dentalflow/features/treatments/presentation/widgets/treatment_panels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The treatments of one tooth, shown under its findings.
class ToothCare extends StatelessWidget {
  const ToothCare({
    super.key,
    required this.patientId,
    required this.tooth,
    required this.surfaces,
  });

  final String patientId;
  final Tooth tooth;

  /// Chosen on the chart, taken over by a new treatment.
  final Set<ToothSurface> surfaces;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final plans = context.watch<TreatmentsCubit>().state.plans;
    final items = [
      for (final plan in plans ?? const <TreatmentPlan>[])
        for (final item in plan.items)
          if (item.tooth == tooth) item,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.sm,
      children: [
        Text(l10n.navTreatments, style: context.type.labelMedium),
        for (final item in items)
          Row(
            spacing: Space.sm,
            children: [
              Expanded(
                child: Text(
                  item.label,
                  style: context.type.titleSmall!.copyWith(
                    color: context.colors.text,
                  ),
                ),
              ),
              DfBadge(
                label: l10n.itemStatusName(item.status),
                icon: item.status.icon,
                tone: item.status.tone,
              ),
            ],
          ),
        DfButton(
          label: l10n.addCare,
          icon: DfIcons.plus,
          kind: DfButtonKind.secondary,
          expand: true,
          // The plan in progress is not known before the reading.
          onPressed: plans == null
              ? null
              : () => showItemPanel(
                  context,
                  patientId: patientId,
                  tooth: tooth,
                  surfaces: surfaces,
                ),
        ),
      ],
    );
  }
}

/// What remains to do for a patient. Choosing one marks it as done and gives
/// its name back.
class CareToDo extends StatelessWidget {
  const CareToDo({super.key, required this.onDone});

  final ValueChanged<String> onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<TreatmentsCubit>();
    final TreatmentsState(:plans, :writeFailed) = context
        .watch<TreatmentsCubit>()
        .state;
    if (plans == null) return DfListSkeleton(label: l10n.openingData);
    final items = [
      for (final plan in plans)
        for (final item in plan.items)
          if (!item.isDone) item,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.sm,
      children: [
        if (writeFailed)
          DfAlert(
            title: l10n.errorStorage,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          ),
        Text(
          items.isEmpty ? l10n.nothingToDo : l10n.fromPlanBody,
          style: context.type.bodyMedium,
        ),
        for (final item in items)
          DfButton(
            label: l10n.itemTitle(item),
            kind: DfButtonKind.secondary,
            onPressed: () async {
              if (await cubit.changeStatus(item, ItemStatus.done)) {
                onDone(l10n.itemTitle(item));
              }
            },
          ),
      ],
    );
  }
}
