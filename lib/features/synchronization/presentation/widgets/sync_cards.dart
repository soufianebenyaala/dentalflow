import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/sync/sync_cubit.dart';
import 'package:dentalflow/core/sync/sync_status.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_table.dart';
import 'package:dentalflow/features/synchronization/domain/sync_overview.dart';
import 'package:dentalflow/features/synchronization/presentation/cubit/sync_center_cubit.dart';
import 'package:dentalflow/features/synchronization/presentation/sync_labels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The state in words, with the one thing that can be done about it.
class SyncStateCard extends StatelessWidget {
  const SyncStateCard({super.key, required this.today, this.onReview});

  final DateTime today;

  /// Opens the first conflict. Null where it is already on the page.
  final VoidCallback? onReview;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final status = context.watch<SyncCubit>().state;
    final (:title, :body, :icon, :tone) = l10n.syncMessage(status, today);
    final (background, foreground) = toneColors(context.colors, tone);
    final desktop = Breakpoint.isDesktop(context);
    final Widget? action = switch (status.display) {
      SyncDisplay.running => null,
      SyncDisplay.conflict when onReview == null => null,
      SyncDisplay.conflict => DfButton(
        label: l10n.syncReview,
        size: DfButtonSize.large,
        onPressed: onReview,
      ),
      _ when status.sessionExpired => DfButton(
        label: l10n.syncSignIn,
        size: desktop ? DfButtonSize.medium : DfButtonSize.large,
        onPressed: () => context.go(Routes.renewSessionFrom(Routes.sync)),
      ),
      _ => DfButton(
        label: l10n.syncNow,
        icon: DfIcons.sync,
        kind: status.display == SyncDisplay.upToDate
            ? DfButtonKind.secondary
            : DfButtonKind.primary,
        size: desktop ? DfButtonSize.medium : DfButtonSize.large,
        onPressed: context.read<SyncCubit>().syncNow,
      ),
    };
    final message = Row(
      spacing: Space.md,
      children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: background,
          child: DfIcon(icon, color: foreground),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(title, style: context.type.titleMedium),
              if (body.isNotEmpty) Text(body, style: context.type.bodySmall),
            ],
          ),
        ),
        if (desktop) ?action,
      ],
    );
    return Semantics(
      liveRegion: true,
      child: DfCard(
        padding: const EdgeInsets.all(Space.lg),
        child: desktop
            ? message
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Space.md,
                children: [message, ?action],
              ),
      ),
    );
  }
}

/// Changes that will never leave alone: try again, or give up.
class RefusalList extends StatelessWidget {
  const RefusalList(this.refusals, {super.key, required this.today});

  final List<SyncRefusal> refusals;
  final DateTime today;

  Future<void> _discard(BuildContext context, SyncRefusal refusal) async {
    final l10n = context.l10n;
    final cubit = context.read<SyncCenterCubit>();
    final sure = await showDfPanel<bool>(
      context,
      title: l10n.syncDiscardTitle,
      builder: (panel) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          Text(
            l10n.syncRecord(refusal.subject, refusal.detail),
            style: context.type.titleSmall,
          ),
          Text(
            refusal.action == SyncAction.created
                ? l10n.syncDiscardNew
                : l10n.syncDiscardBody,
            style: context.type.bodyMedium,
          ),
          DfButton(
            label: l10n.syncDiscard,
            kind: DfButtonKind.destructive,
            size: DfButtonSize.large,
            onPressed: () => Navigator.pop(panel, true),
          ),
          DfButton(
            label: l10n.cancel,
            kind: DfButtonKind.secondary,
            size: DfButtonSize.large,
            onPressed: () => Navigator.pop(panel),
          ),
        ],
      ),
    );
    if (sure == null) return;
    final done = await cubit.discard(refusal);
    if (context.mounted) {
      showDfToast(context, done ? l10n.syncDiscarded : l10n.errorStorage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final busy = context.select((SyncCenterCubit c) => c.state.isBusy);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        for (final refusal in refusals)
          DfCard(
            padding: const EdgeInsets.all(Space.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.sm,
              children: [
                Text(
                  l10n.syncRecord(refusal.subject, refusal.detail),
                  style: context.type.titleSmall,
                ),
                Text(
                  l10n.syncAction(
                    refusal.action,
                    l10n.syncMoment(refusal.at, today),
                  ),
                  style: context.type.bodySmall,
                ),
                Text(
                  l10n.syncRefusal(refusal.reason),
                  style: context.type.bodyMedium,
                ),
                Wrap(
                  spacing: Space.sm,
                  runSpacing: Space.sm,
                  children: [
                    DfButton(
                      label: l10n.syncRetry,
                      icon: DfIcons.sync,
                      kind: DfButtonKind.secondary,
                      onPressed: busy
                          ? null
                          : () =>
                                context.read<SyncCenterCubit>().retry(refusal),
                    ),
                    DfButton(
                      label: l10n.syncDiscard,
                      kind: DfButtonKind.ghost,
                      onPressed: busy ? null : () => _discard(context, refusal),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Everything that waits.
class WaitingList extends StatelessWidget {
  const WaitingList(this.overview, {super.key, required this.today});

  final SyncOverview overview;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final SyncOverview(:items, :more) = overview;
    if (items.isEmpty && more == 0) {
      return DfCard(
        padding: const EdgeInsets.symmetric(horizontal: Space.lg, vertical: 2),
        child: DfListRow(
          icon: DfIcons.check,
          title: l10n.syncNothing,
          subtitle: l10n.syncNothingBody,
          last: true,
        ),
      );
    }
    Widget badge(SyncItem item) {
      final (icon, tone) = item.state.look;
      return DfBadge(
        label: l10n.syncItemState(item.state),
        icon: icon,
        tone: tone,
      );
    }

    String when(SyncItem item) =>
        l10n.syncAction(item.action, l10n.syncMoment(item.at, today));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.sm,
      children: [
        if (Breakpoint.isDesktop(context))
          DfTable<SyncItem>(
            rows: items,
            columns: [
              DfColumn(
                label: l10n.syncOperation,
                flex: 5,
                cell: (_, item) =>
                    Text(l10n.syncRecord(item.subject, item.detail)),
              ),
              DfColumn(
                label: l10n.syncWhen,
                flex: 4,
                cell: (_, item) => Text(when(item)),
              ),
              DfColumn(
                label: l10n.fieldStatus,
                flex: 2,
                cell: (_, item) => badge(item),
              ),
            ],
          )
        else
          DfCard(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.lg,
              vertical: 2,
            ),
            child: Column(
              children: [
                for (final (index, item) in items.indexed)
                  DfListRow(
                    icon: item.subject.icon,
                    title: l10n.syncRecord(item.subject, item.detail),
                    subtitle: when(item),
                    trailing: item.state == SyncItemState.waiting
                        ? const SizedBox.shrink()
                        : badge(item),
                    last: index == items.length - 1,
                  ),
              ],
            ),
          ),
        if (more > 0) Text(l10n.syncMore(more), style: context.type.bodySmall),
      ],
    );
  }
}
