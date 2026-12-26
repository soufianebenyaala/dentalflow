import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/synchronization/domain/sync_overview.dart';
import 'package:dentalflow/features/synchronization/presentation/cubit/sync_center_cubit.dart';
import 'package:dentalflow/features/synchronization/presentation/sync_labels.dart';
import 'package:dentalflow/features/synchronization/presentation/widgets/conflict_choice.dart';
import 'package:dentalflow/features/synchronization/presentation/widgets/sync_cards.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The state of the synchronization, the choices it needs and what waits.
class SyncPage extends StatelessWidget {
  const SyncPage({super.key, required this.now});

  final DateTime Function() now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final overview = context.watch<SyncCenterCubit>().state.overview;
    final desktop = Breakpoint.isDesktop(context);
    final today = now();
    final first = overview?.conflicts.firstOrNull;
    Widget title(String text) => Semantics(
      header: true,
      child: Text(text, style: context.type.titleMedium),
    );
    return DfPage(
      title: l10n.syncTitle,
      parent: (
        label: l10n.navSettings,
        current: l10n.syncTitle,
        onOpen: () => context.go(Routes.settings),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.lg,
        children: [
          SyncStateCard(
            today: today,
            onReview: desktop || first == null
                ? null
                : () => context.go(Routes.syncConflict(first.seq)),
          ),
          if (overview == null)
            DfListSkeleton(label: l10n.openingData)
          else ...[
            if (desktop)
              for (final conflict in overview.conflicts)
                DfCard(
                  key: ValueKey(conflict.seq),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: Space.md,
                    children: [
                      title(
                        l10n.syncConflictTitle(
                          l10n.syncRecord(conflict.subject, conflict.detail),
                        ),
                      ),
                      Text(
                        l10n.syncConflictBody,
                        style: context.type.bodySmall,
                      ),
                      ConflictChoice(conflict, today: today),
                    ],
                  ),
                ),
            if (overview.refusals.isNotEmpty) ...[
              title(l10n.syncRefused),
              RefusalList(overview.refusals, today: today),
            ],
            title(l10n.syncOperations),
            WaitingList(overview, today: today),
          ],
        ],
      ),
    );
  }
}

/// One conflict, on a phone.
class SyncConflictPage extends StatelessWidget {
  const SyncConflictPage({super.key, required this.seq, required this.now});

  final int seq;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final overview = context.watch<SyncCenterCubit>().state.overview;
    void back() => context.go(Routes.sync);
    final SyncConflict? conflict = overview?.conflicts
        .where((conflict) => conflict.seq == seq)
        .firstOrNull;
    return DfPage(
      title: l10n.syncConflict,
      parent: (label: l10n.syncTitle, current: l10n.syncConflict, onOpen: back),
      child: switch (conflict) {
        null when overview == null => DfListSkeleton(label: l10n.openingData),
        null => DfMessageState(
          icon: DfIcons.check,
          title: l10n.syncConflictGone,
          body: l10n.syncConflictGoneBody,
        ),
        final conflict => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.lg,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.xs,
              children: [
                Text(
                  l10n.syncRecord(conflict.subject, conflict.detail),
                  style: context.type.titleLarge,
                ),
                Text(l10n.syncConflictBody, style: context.type.bodySmall),
              ],
            ),
            ConflictChoice(conflict, today: now()),
          ],
        ),
      },
    );
  }
}
