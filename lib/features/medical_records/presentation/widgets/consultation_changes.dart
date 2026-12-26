import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/features/medical_records/domain/consultation.dart';
import 'package:dentalflow/features/medical_records/presentation/consultation_labels.dart';
import 'package:dentalflow/features/medical_records/presentation/cubit/consultation_changes_cubit.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Who changed what and when, from the server.
class ConsultationChanges extends StatelessWidget {
  const ConsultationChanges({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<ConsultationChangesCubit>().state;
    return switch (state) {
      ConsultationChangesState(unavailable: true) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Space.md,
        children: [
          Text(l10n.changesOffline, style: context.type.bodySmall),
          DfButton(
            label: l10n.retry,
            kind: DfButtonKind.secondary,
            size: DfButtonSize.compact,
            onPressed: context.read<ConsultationChangesCubit>().load,
          ),
        ],
      ),
      ConsultationChangesState(changes: null) => LinearProgressIndicator(
        semanticsLabel: l10n.changesTitle,
      ),
      ConsultationChangesState(changes: <ConsultationChange>[]) => Text(
        l10n.changesNone,
        style: context.type.bodySmall,
      ),
      ConsultationChangesState(:final changes?) => Column(
        children: [
          for (final (index, change) in changes.indexed)
            _change(context, change, last: index == changes.length - 1),
        ],
      ),
    };
  }

  Widget _change(
    BuildContext context,
    ConsultationChange change, {
    required bool last,
  }) {
    final l10n = context.l10n;
    final c = context.colors;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          Column(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.quiet,
                  shape: BoxShape.circle,
                ),
                child: DfIcon(
                  switch (change.kind) {
                    ChangeKind.opened => DfIcons.plus,
                    ChangeKind.edited => DfIcons.edit,
                    ChangeKind.finalized => DfIcons.lock,
                    ChangeKind.deleted => DfIcons.close,
                  },
                  size: 16,
                  color: c.heading,
                ),
              ),
              if (!last) Expanded(child: Container(width: 2, color: c.line)),
            ],
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: Space.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    [
                      Dates.dayMonth(change.at, l10n.localeName),
                      l10n.timeOf(change.at),
                    ].join(l10n.listSeparator),
                    style: context.type.bodySmall,
                  ),
                  Text(
                    l10n.changeText(change),
                    style: context.type.titleSmall!.copyWith(color: c.text),
                  ),
                  if (change.author case final author?)
                    Text(author, style: context.type.bodySmall),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
