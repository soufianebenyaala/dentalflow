import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_choice.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/odontogram/domain/tooth.dart';
import 'package:dentalflow/features/odontogram/presentation/cubit/odontogram_cubit.dart';
import 'package:dentalflow/features/odontogram/presentation/widgets/chart_extras.dart';
import 'package:dentalflow/features/odontogram/presentation/widgets/tooth_chart.dart';
import 'package:dentalflow/features/odontogram/presentation/widgets/tooth_details.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The chart with its legend and history. The details of a tooth are next to
/// it when [hasDetailsAside], and open over it otherwise.
class OdontogramBoard extends StatelessWidget {
  const OdontogramBoard({super.key, this.hasDetailsAside = false, this.care});

  final bool hasDetailsAside;
  final CareOfTooth? care;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<OdontogramCubit>().state;
    if (state.failed) {
      return DfAlert(
        title: l10n.odontogramLoadFailed,
        icon: DfIcons.warning,
        tone: DfTone.alert,
      );
    }
    final chart = state.chart;
    if (chart == null) return DfListSkeleton(label: l10n.openingData);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        ToothChart(
          chart: chart,
          dentition: state.dentition,
          selected: state.selected,
          onTap: (tooth, surface) => _open(context, tooth, surface),
        ),
        if (!hasDetailsAside)
          Text(
            l10n.touchToothHint,
            textAlign: TextAlign.center,
            style: context.type.bodySmall,
          ),
        const ChartLegend(),
        DfCard(
          padding: const EdgeInsets.all(Space.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.md,
            children: [
              Text(l10n.careHistory, style: context.type.titleSmall),
              ChartHistory(chart),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _open(
    BuildContext context,
    Tooth tooth,
    ToothSurface? surface,
  ) async {
    final cubit = context.read<OdontogramCubit>()
      ..select(tooth, surface: surface);
    if (hasDetailsAside) return;
    await showDfPanel<void>(
      context,
      title: context.l10n.selectedTooth,
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: ToothDetails(care: care),
      ),
    );
    if (!cubit.isClosed) cubit.select(null);
  }
}

class DentitionChoice extends StatelessWidget {
  const DentitionChoice({super.key});

  @override
  Widget build(BuildContext context) => DfSegments<Dentition>(
    value: context.select((OdontogramCubit cubit) => cubit.state.dentition),
    options: {
      Dentition.permanent: context.l10n.permanentTeeth,
      Dentition.primary: context.l10n.primaryTeeth,
    },
    onChanged: context.read<OdontogramCubit>().show,
  );
}
