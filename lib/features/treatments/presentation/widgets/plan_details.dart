import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_select.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/cubit/access_cubit.dart';
import 'package:dentalflow/features/treatments/domain/treatment_plan.dart';
import 'package:dentalflow/features/treatments/presentation/cubit/treatments_cubit.dart';
import 'package:dentalflow/features/treatments/presentation/treatment_labels.dart';
import 'package:dentalflow/features/treatments/presentation/widgets/treatment_panels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Progress, agreement and treatments of a plan.
class PlanDetails extends StatefulWidget {
  const PlanDetails(this.plan, {super.key});

  final TreatmentPlan plan;

  @override
  State<PlanDetails> createState() => _PlanDetailsState();
}

class _PlanDetailsState extends State<PlanDetails> {
  ItemStatus? _shown;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final plan = widget.plan;
    final writes = context.watch<AccessCubit>().can(Permission.odontogram);
    final writeFailed = context.select(
      (TreatmentsCubit cubit) => cubit.state.writeFailed,
    );
    final items = [
      for (final item in plan.items)
        if (_shown == null || item.status == _shown) item,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        if (writeFailed)
          DfAlert(
            title: l10n.errorStorage,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          ),
        DfCard(padding: const EdgeInsets.all(18), child: _Progress(plan)),
        _stage(context),
        if (plan.items.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: Space.sm,
              children: [
                for (final (status, label) in [
                  (null, l10n.filterAll),
                  (ItemStatus.planned, l10n.filterPlanned),
                  (ItemStatus.inProgress, l10n.filterInProgress),
                  (ItemStatus.done, l10n.filterDone),
                ])
                  DfChip(
                    label: label,
                    selected: status == _shown,
                    exclusive: true,
                    onTap: () => setState(() => _shown = status),
                  ),
              ],
            ),
          ),
        if (items.isEmpty)
          Text(
            plan.items.isEmpty ? l10n.planEmpty : l10n.noCareHere,
            style: context.type.bodySmall,
          )
        else
          DfCard(
            padding: const EdgeInsets.symmetric(horizontal: Space.lg),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  for (final (index, item) in items.indexed)
                    _ItemRow(
                      item,
                      last: index == items.length - 1,
                      onTap: () =>
                          context.go(Routes.planItem(plan.id, item.id)),
                    ),
                ],
              ),
            ),
          ),
        if (plan.doneCount > 0 &&
            context.watch<AccessCubit>().can(Permission.billing))
          DfButton(
            label: l10n.createInvoice,
            icon: DfIcons.document,
            kind: DfButtonKind.secondary,
            onPressed: () => context.go(
              Routes.newInvoice(patientId: plan.patientId, planId: plan.id),
            ),
          ),
        if (writes) ...[
          if (plan.stage == PlanStage.waiting && plan.items.isNotEmpty)
            DfButton(
              label: l10n.acceptPlan,
              size: DfButtonSize.large,
              onPressed: () => _accept(context),
            ),
          DfButton(
            label: l10n.addCare,
            icon: DfIcons.plus,
            kind: DfButtonKind.secondary,
            onPressed: () => showItemPanel(
              context,
              patientId: plan.patientId,
              planId: plan.id,
            ),
          ),
          DfButton(
            label: l10n.navOdontogram,
            icon: DfIcons.tooth,
            kind: DfButtonKind.secondary,
            onPressed: () => context.go(
              Routes.odontogramOf(plan.patientId, from: Routes.plan(plan.id)),
            ),
          ),
          DfButton(
            label: l10n.cancelPlan,
            kind: DfButtonKind.ghost,
            onPressed: () => _cancel(context),
          ),
        ],
      ],
    );
  }

  Widget _stage(BuildContext context) {
    final l10n = context.l10n;
    final plan = widget.plan;
    return switch (plan.stage) {
      PlanStage.waiting => DfAlert(
        title: l10n.planWaiting,
        body: l10n.planWaitingBody,
        icon: DfIcons.edit,
        tone: DfTone.attention,
      ),
      final stage => DfAlert(
        title: l10n.stageName(stage),
        body: plan.acceptedAt == null
            ? null
            : l10n.planAcceptedOn(
                Dates.long(plan.acceptedAt!.toLocal(), l10n.localeName),
              ),
        icon: DfIcons.check,
        tone: DfTone.positive,
      ),
    };
  }

  Future<void> _accept(BuildContext context) => _confirm(
    context,
    title: context.l10n.acceptPlanTitle,
    body: context.l10n.acceptPlanBody(
      widget.plan.total.format(context.l10n.localeName),
    ),
    yes: context.l10n.patientAccepts,
    no: context.l10n.later,
    done: context.l10n.planAccepted,
    action: context.read<TreatmentsCubit>().accept,
  );

  Future<void> _cancel(BuildContext context) => _confirm(
    context,
    title: context.l10n.cancelPlanTitle,
    body: context.l10n.cancelPlanBody,
    yes: context.l10n.cancelPlan,
    no: context.l10n.keepPlan,
    destructive: true,
    action: (plan) async {
      final router = GoRouter.of(context);
      final cancelled = await context.read<TreatmentsCubit>().cancel(plan);
      if (cancelled) router.go(Routes.plans);
      return cancelled;
    },
  );

  Future<void> _confirm(
    BuildContext context, {
    required String title,
    required String body,
    required String yes,
    required String no,
    required Future<bool> Function(TreatmentPlan plan) action,
    String? done,
    bool destructive = false,
  }) => showDfPanel<void>(
    context,
    title: title,
    builder: (panel) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        Text(body, style: context.type.bodyMedium),
        DfButton(
          label: yes,
          size: DfButtonSize.large,
          kind: destructive ? DfButtonKind.destructive : DfButtonKind.primary,
          onPressed: () async {
            Navigator.pop(panel);
            if (await action(widget.plan) && done != null && context.mounted) {
              showDfToast(context, done);
            }
          },
        ),
        DfButton(
          label: no,
          kind: DfButtonKind.secondary,
          size: DfButtonSize.large,
          onPressed: () => Navigator.pop(panel),
        ),
      ],
    ),
  );
}

class _Progress extends StatelessWidget {
  const _Progress(this.plan);

  final TreatmentPlan plan;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = context.type.titleSmall!.copyWith(color: context.colors.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        Text(plan.title, style: context.type.titleMedium),
        Row(
          children: [
            Expanded(
              child: Text(l10n.progressLabel, style: context.type.bodySmall),
            ),
            Text(l10n.progressOf(plan), style: text),
          ],
        ),
        PlanBar(plan),
        Row(
          children: [
            Expanded(
              child: Text(l10n.planTotal, style: context.type.bodySmall),
            ),
            Text(
              plan.total.format(l10n.localeName),
              style: context.type.titleMedium,
            ),
          ],
        ),
        if (context.watch<AccessCubit>().can(Permission.billing))
          Row(
            children: [
              Expanded(
                child: Text(l10n.amountPaid, style: context.type.bodySmall),
              ),
              Text(plan.paid.format(l10n.localeName), style: text),
            ],
          ),
      ],
    );
  }
}

/// The share of the plan that is done. The numbers are always next to it.
class PlanBar extends StatelessWidget {
  const PlanBar(this.plan, {super.key});

  final TreatmentPlan plan;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: LinearProgressIndicator(
        value: plan.progress,
        minHeight: 7,
        color: context.colors.accent,
        backgroundColor: context.colors.quiet,
      ),
    ),
  );
}

class _ItemRow extends StatelessWidget {
  const _ItemRow(this.item, {required this.last, required this.onTap});

  final TreatmentItem item;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final text = context.type.titleSmall!.copyWith(color: c.text);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: Space.md),
        decoration: last
            ? null
            : BoxDecoration(
                border: Border(bottom: BorderSide(color: c.line)),
              ),
        child: Row(
          spacing: Space.md,
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.quiet,
                borderRadius: BorderRadius.circular(11),
              ),
              child: item.isDone || item.tooth == null
                  ? DfIcon(
                      item.isDone ? DfIcons.check : DfIcons.star,
                      size: 18,
                      color: c.heading,
                    )
                  : Text(
                      '${item.tooth!.number}',
                      textScaler: TextScaler.noScaling,
                      style: text,
                    ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(
                    item.isDone ? l10n.itemTitle(item) : item.label,
                    style: text,
                  ),
                  DfBadge(
                    label: l10n.itemStatusName(item.status),
                    icon: item.status.icon,
                    tone: item.status.tone,
                  ),
                ],
              ),
            ),
            Text(l10n.priceOf(item.price), style: text),
          ],
        ),
      ),
    );
  }
}
