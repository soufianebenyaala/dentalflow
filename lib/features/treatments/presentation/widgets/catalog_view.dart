import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_select.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_table.dart';
import 'package:dentalflow/core/widgets/df_text_field.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/cubit/access_cubit.dart';
import 'package:dentalflow/features/treatments/domain/care_service.dart';
import 'package:dentalflow/features/treatments/presentation/cubit/treatments_cubit.dart';
import 'package:dentalflow/features/treatments/presentation/treatment_labels.dart';
import 'package:dentalflow/features/treatments/presentation/widgets/treatment_panels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The treatments of the practice, with their price.
class CatalogView extends StatelessWidget {
  const CatalogView({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<TreatmentsCubit>();
    final state = context.watch<TreatmentsCubit>().state;
    final writes = context.watch<AccessCubit>().can(Permission.odontogram);
    final services = state.services;
    if (services == null) return DfListSkeleton(label: l10n.openingData);
    if (services.isEmpty) {
      return DfMessageState(
        icon: DfIcons.star,
        title: l10n.emptyCatalog,
        body: l10n.emptyCatalogBody,
        action: writes ? const CommonCareButton() : null,
      );
    }
    final found = state.found;
    void Function(CareService)? open;
    if (writes) open = (service) => showServicePanel(context, service);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        DfTextField(
          label: l10n.searchCare,
          hint: l10n.careNameHint,
          initialValue: state.query,
          onChanged: cubit.search,
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: Space.sm,
            children: [
              for (final category in [null, ...state.categories])
                DfChip(
                  label: category == null
                      ? l10n.filterAll
                      : l10n.categoryName(category),
                  selected: category == state.category,
                  exclusive: true,
                  onTap: () => cubit.show(category),
                ),
            ],
          ),
        ),
        if (found.isEmpty)
          DfMessageState(
            icon: DfIcons.search,
            title: l10n.noCareFound,
            body: l10n.noCareFoundBody,
          )
        else if (Breakpoint.isDesktop(context))
          DfTable<CareService>(
            rows: found,
            onOpen: open,
            columns: [
              DfColumn(
                label: l10n.careLabel,
                flex: 4,
                cell: (_, service) => Text(service.name),
              ),
              DfColumn(
                label: l10n.category,
                flex: 2,
                cell: (_, service) => Text(l10n.categoryName(service.category)),
              ),
              DfColumn(
                label: l10n.duration,
                flex: 2,
                cell: (_, service) => Text(l10n.serviceLength(service)),
              ),
              DfColumn(
                label: l10n.priceLabel,
                flex: 2,
                end: true,
                cell: (_, service) => Text(l10n.priceOf(service.price)),
              ),
            ],
          )
        else
          DfCard(
            padding: const EdgeInsets.symmetric(horizontal: Space.lg),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  for (final (index, service) in found.indexed)
                    DfListRow(
                      title: service.name,
                      subtitle: l10n.serviceHint(service),
                      last: index == found.length - 1,
                      trailing: Text(
                        l10n.priceOf(service.price),
                        style: context.type.titleSmall!.copyWith(
                          color: context.colors.text,
                        ),
                      ),
                      onTap: open == null ? null : () => open!(service),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
