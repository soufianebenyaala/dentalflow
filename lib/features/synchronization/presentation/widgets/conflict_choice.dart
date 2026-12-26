import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:dentalflow/features/synchronization/domain/sync_overview.dart';
import 'package:dentalflow/features/synchronization/presentation/cubit/sync_center_cubit.dart';
import 'package:dentalflow/features/synchronization/presentation/sync_labels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Both versions, and the button that keeps one.
class ConflictChoice extends StatefulWidget {
  const ConflictChoice(this.conflict, {super.key, required this.today});

  final SyncConflict conflict;
  final DateTime today;

  @override
  State<ConflictChoice> createState() => _ConflictChoiceState();
}

class _ConflictChoiceState extends State<ConflictChoice> {
  bool _mine = true;

  Future<void> _keep() async {
    final l10n = context.l10n;
    final done = await context.read<SyncCenterCubit>().solve(
      widget.conflict,
      keepMine: _mine,
    );
    if (mounted) showDfToast(context, done ? l10n.syncKept : l10n.errorStorage);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final conflict = widget.conflict;
    final mine = _Version(
      title: l10n.syncMine,
      subtitle: l10n.syncMineAt(l10n.syncMoment(conflict.mineAt, widget.today)),
      conflict: conflict,
      valueOf: (field) => field.mine,
      selected: _mine,
      onSelect: () => setState(() => _mine = true),
    );
    final other = isolate(conflict.otherName ?? l10n.syncSomeone);
    final theirs = _Version(
      title: l10n.syncTheirs,
      subtitle: switch (conflict.otherAt) {
        null => other,
        final at => l10n.syncTheirsAt(other, l10n.syncMoment(at, widget.today)),
      },
      conflict: conflict,
      valueOf: (field) => field.theirs,
      selected: !_mine,
      onSelect: () => setState(() => _mine = false),
    );
    final button = DfButton(
      label: l10n.syncKeep,
      size: Breakpoint.isDesktop(context)
          ? DfButtonSize.medium
          : DfButtonSize.large,
      busy: context.select((SyncCenterCubit c) => c.state.isBusy),
      onPressed: _keep,
    );
    final note = Text(l10n.syncNothingLost, style: context.type.bodySmall);
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.lg,
        children: constraints.maxWidth < 560
            ? [mine, theirs, note, button]
            : [
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: Space.md,
                    children: [
                      Expanded(child: mine),
                      Expanded(child: theirs),
                    ],
                  ),
                ),
                Row(
                  spacing: Space.md,
                  children: [
                    Expanded(child: note),
                    button,
                  ],
                ),
              ],
      ),
    );
  }
}

class _Version extends StatelessWidget {
  const _Version({
    required this.title,
    required this.subtitle,
    required this.conflict,
    required this.valueOf,
    required this.selected,
    required this.onSelect,
  });

  final String title;
  final String subtitle;
  final SyncConflict conflict;
  final Object? Function(ConflictField field) valueOf;
  final bool selected;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: Material(
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Corner.card),
          side: BorderSide(color: selected ? c.accent : c.line, width: 2),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(Corner.card),
          onTap: onSelect,
          child: Padding(
            padding: const EdgeInsets.all(Space.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  spacing: Space.md,
                  children: [
                    _Dot(selected: selected),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: context.type.titleSmall),
                          Text(subtitle, style: context.type.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Space.sm),
                for (final (index, field) in conflict.fields.indexed)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: index == conflict.fields.length - 1
                        ? null
                        : BoxDecoration(
                            border: Border(bottom: BorderSide(color: c.line)),
                          ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: Space.md,
                      children: [
                        Text(
                          l10n.syncField(field.name),
                          style: context.type.bodySmall,
                        ),
                        Expanded(
                          child: Text(
                            l10n.syncValue(
                              conflict.subject,
                              field,
                              valueOf(field),
                            ),
                            textAlign: TextAlign.end,
                            style: context.type.labelMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: 22,
      height: 22,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: selected ? c.accent : c.control, width: 2),
      ),
      child: selected
          ? DecoratedBox(
              decoration: BoxDecoration(
                color: c.accent,
                shape: BoxShape.circle,
              ),
            )
          : null,
    );
  }
}
