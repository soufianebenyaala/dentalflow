import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_select.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_text_field.dart';
import 'package:dentalflow/features/odontogram/domain/dental_chart.dart';
import 'package:dentalflow/features/odontogram/domain/tooth.dart';
import 'package:dentalflow/features/odontogram/presentation/cubit/odontogram_cubit.dart';
import 'package:dentalflow/features/odontogram/presentation/odontogram_labels.dart';
import 'package:dentalflow/features/odontogram/presentation/widgets/chart_extras.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// What another feature shows about a tooth and the surfaces chosen on it.
typedef CareOfTooth = Widget Function(Tooth tooth, Set<ToothSurface> surfaces);

/// The selected tooth: its findings, a new one, its note.
class ToothDetails extends StatelessWidget {
  const ToothDetails({super.key, this.care});

  final CareOfTooth? care;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final state = context.watch<OdontogramCubit>().state;
    final cubit = context.read<OdontogramCubit>();
    final OdontogramState(selected: tooth, :chart) = state;
    if (tooth == null || chart == null) {
      return Text(l10n.touchToothHint, style: context.type.bodySmall);
    }
    final findings = chart.activeOf(tooth);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        Row(
          spacing: Space.md,
          children: [
            Container(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              alignment: Alignment.center,
              width: 48,
              decoration: BoxDecoration(
                color: c.primary,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Text(
                '${tooth.number}',
                style: context.type.titleLarge!.copyWith(
                  fontSize: 20,
                  color: c.onPrimary,
                ),
              ),
            ),
            Expanded(
              child: Text(
                l10n.toothFullName(tooth),
                style: context.type.titleSmall!.copyWith(color: c.text),
              ),
            ),
          ],
        ),
        if (state.writeFailed)
          DfAlert(
            title: l10n.errorStorage,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          ),
        if (findings.isEmpty)
          Text(l10n.noFinding, style: context.type.bodySmall)
        else
          Column(
            children: [
              for (final finding in findings) _finding(context, finding),
            ],
          ),
        DfChips<ToothCondition>(
          label: l10n.finding,
          value: state.condition,
          options: {
            for (final condition in ToothCondition.values)
              condition: l10n.conditionName(condition),
          },
          onChanged: cubit.choose,
        ),
        if (state.condition.hasSurfaces) _Surfaces(tooth, state),
        DfButton(
          label: l10n.addFinding,
          icon: DfIcons.plus,
          expand: true,
          onPressed: () async {
            if (await cubit.add() && context.mounted) {
              showDfToast(context, l10n.findingAdded('${tooth.number}'));
            }
          },
        ),
        if (care != null)
          KeyedSubtree(
            key: ValueKey((tooth, 'care')),
            child: care!(tooth, state.surfaces),
          ),
        DfTextField(
          key: ValueKey(tooth),
          label: l10n.clinicalNotes,
          hint: l10n.toothNoteHint,
          lines: 2,
          initialValue: chart.notes[tooth],
          onChanged: (note) => cubit.editNote(tooth, note),
        ),
      ],
    );
  }

  Widget _finding(BuildContext context, ToothFinding finding) {
    final l10n = context.l10n;
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: Row(
        spacing: 10,
        children: [
          ConditionSign(finding.condition),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.conditionName(finding.condition),
                  style: context.type.titleSmall!.copyWith(color: c.text),
                ),
                Text(
                  [
                    if (finding.surfaces.isNotEmpty)
                      l10n.surfacesText(finding.tooth, finding.surfaces),
                    Dates.long(finding.notedAt, l10n.localeName),
                  ].join(l10n.listSeparator),
                  style: context.type.bodySmall,
                ),
              ],
            ),
          ),
          DfIconButton(
            icon: DfIcons.close,
            label: l10n.endFinding,
            color: c.secondary,
            onPressed: () => _askWhy(context, finding),
          ),
        ],
      ),
    );
  }

  Future<void> _askWhy(BuildContext context, ToothFinding finding) {
    final l10n = context.l10n;
    final cubit = context.read<OdontogramCubit>();
    Future<void> end(
      BuildContext panel,
      Future<bool> Function(ToothFinding finding) action,
    ) async {
      Navigator.pop(panel);
      if (await action(finding) && context.mounted) {
        showDfToast(context, l10n.findingRemoved);
      }
    }

    return showDfPanel<void>(
      context,
      title: l10n.endFinding,
      builder: (panel) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          Text(l10n.endFindingBody, style: context.type.bodyMedium),
          DfButton(
            label: l10n.findingTreated,
            icon: DfIcons.check,
            size: DfButtonSize.large,
            onPressed: () => end(panel, cubit.resolve),
          ),
          DfButton(
            label: l10n.findingMistake,
            kind: DfButtonKind.secondary,
            size: DfButtonSize.large,
            onPressed: () => end(panel, cubit.remove),
          ),
        ],
      ),
    );
  }
}

/// The five surfaces, placed as on the drawing.
class _Surfaces extends StatelessWidget {
  const _Surfaces(this.tooth, this.state);

  final Tooth tooth;
  final OdontogramState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget row(List<SurfacePlace?> places) => Row(
      spacing: 6,
      children: [
        for (final place in places)
          Expanded(
            child: place == null
                ? const SizedBox.shrink()
                : _surface(context, tooth.surfaceAt(place)),
          ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.sm,
      children: [
        Text(l10n.surfacesConcerned, style: context.type.labelMedium),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Column(
            spacing: 6,
            children: [
              row(const [null, SurfacePlace.top, null]),
              row(const [
                SurfacePlace.left,
                SurfacePlace.center,
                SurfacePlace.right,
              ]),
              row(const [null, SurfacePlace.bottom, null]),
            ],
          ),
        ),
        if (state.missesSurface)
          DfAlert(
            title: l10n.chooseSurface,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          ),
      ],
    );
  }

  Widget _surface(BuildContext context, ToothSurface surface) {
    final c = context.colors;
    final chosen = state.surfaces.contains(surface);
    return Semantics(
      button: true,
      selected: chosen,
      child: Material(
        color: chosen ? c.primary : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9),
          side: BorderSide(color: chosen ? c.primary : c.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.read<OdontogramCubit>().toggleSurface(surface),
          child: Container(
            constraints: const BoxConstraints(minHeight: 46),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                context.l10n.surfaceName(tooth, surface),
                style: context.type.labelMedium!.copyWith(
                  fontSize: 13.5,
                  color: chosen ? c.onPrimary : c.text,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
