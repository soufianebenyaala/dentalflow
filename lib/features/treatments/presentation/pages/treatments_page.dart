import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_tabs.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/cubit/access_cubit.dart';
import 'package:dentalflow/features/treatments/domain/treatment_plan.dart';
import 'package:dentalflow/features/treatments/presentation/cubit/treatments_cubit.dart';
import 'package:dentalflow/features/treatments/presentation/widgets/catalog_view.dart';
import 'package:dentalflow/features/treatments/presentation/widgets/plan_details.dart';
import 'package:dentalflow/features/treatments/presentation/widgets/plan_list.dart';
import 'package:dentalflow/features/treatments/presentation/widgets/treatment_panels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

enum TreatmentsView { plans, catalog, done }

/// The plans, the catalogue and what was done. On desktop the chosen plan is
/// next to the list; on mobile it has its own page.
class TreatmentsPage extends StatelessWidget {
  const TreatmentsPage({super.key, this.view, this.planId});

  /// Null for the first page of the section: the plans on desktop, the
  /// catalogue on mobile, as in the designs.
  final TreatmentsView? view;
  final String? planId;

  static const _asideWidth = 360.0;
  static const _asideFrom = 900.0;

  @override
  Widget build(BuildContext context) {
    final desktop = Breakpoint.isDesktop(context);
    final view =
        this.view ?? (desktop ? TreatmentsView.plans : TreatmentsView.catalog);
    final l10n = context.l10n;
    final state = context.watch<TreatmentsCubit>().state;
    final writes = context.watch<AccessCubit>().can(Permission.odontogram);
    final error = state.failed
        ? DfAlert(
            title: l10n.treatmentsLoadFailed,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          )
        : null;
    final names = {
      TreatmentsView.plans: l10n.treatmentPlans,
      TreatmentsView.catalog: desktop ? l10n.catalog : l10n.careCatalog,
      TreatmentsView.done: l10n.doneCare,
    };
    final content = switch (view) {
      TreatmentsView.catalog => const CatalogView(),
      TreatmentsView.done => DoneList(
        onOpen: (plan, item) => context.go(Routes.planItem(plan.id, item.id)),
      ),
      TreatmentsView.plans => PlanList(
        onOpen: (id) => context.go(Routes.plan(id)),
      ),
    };

    void add() => view == TreatmentsView.catalog
        ? showServicePanel(context)
        : context.go(Routes.planPatients);
    final addLabel = view == TreatmentsView.catalog
        ? l10n.newCare
        : l10n.newPlan;

    if (!desktop) {
      return DfPage(
        title: names[view]!,
        parent: view == TreatmentsView.catalog
            ? null
            : (
                label: l10n.navTreatments,
                current: names[view]!,
                onOpen: () => context.go(Routes.treatments),
              ),
        actions: [
          if (writes)
            DfIconButton(
              icon: DfIcons.plus,
              label: addLabel,
              outlined: true,
              onPressed: add,
            ),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.lg,
          children: [
            ?error,
            content,
            DfButton(
              label: switch (view) {
                TreatmentsView.catalog => l10n.seePlans,
                TreatmentsView.plans => l10n.doneCare,
                TreatmentsView.done => l10n.treatmentPlans,
              },
              kind: DfButtonKind.secondary,
              onPressed: () => context.go(switch (view) {
                TreatmentsView.plans => Routes.doneCare,
                _ => Routes.plans,
              }),
            ),
          ],
        ),
      );
    }

    final plan = view != TreatmentsView.plans
        ? null
        : planId == null
        ? state.plans?.firstOrNull
        : state.plan(planId!);
    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        DfTabs<TreatmentsView>(
          value: view,
          options: names,
          onChanged: (view) => context.go(switch (view) {
            TreatmentsView.plans => Routes.plans,
            TreatmentsView.catalog => Routes.catalog,
            TreatmentsView.done => Routes.doneCare,
          }),
        ),
        ?error,
        content,
      ],
    );
    return DfPage(
      title: l10n.navTreatments,
      actions: [
        if (writes)
          DfButton(label: addLabel, icon: DfIcons.plus, onPressed: add),
      ],
      child: plan == null
          ? main
          : LayoutBuilder(
              builder: (context, box) => box.maxWidth < _asideFrom
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: Space.xl,
                      children: [main, _aside(plan)],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: Space.xl,
                      children: [
                        Expanded(child: main),
                        SizedBox(width: _asideWidth, child: _aside(plan)),
                      ],
                    ),
            ),
    );
  }

  Widget _aside(TreatmentPlan plan) => Builder(
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        Text(plan.patientName, style: context.type.titleLarge),
        PlanDetails(plan, key: ValueKey(plan.id)),
      ],
    ),
  );
}
