import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/sync/sync_cubit.dart';
import 'package:dentalflow/core/sync/sync_status.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Synchronization state, always visible. Pressing it synchronizes, or asks to
/// sign in when the session expired. The panel of the design comes with T0023.
class SyncBadge extends StatelessWidget {
  const SyncBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final status = context.watch<SyncCubit>().state;
    final (label, icon, tone) = switch (status.display) {
      SyncDisplay.conflict => (
        l10n.syncConflicts(status.queue.conflicts),
        DfIcons.warning,
        DfTone.attention,
      ),
      SyncDisplay.retry => (
        status.sessionExpired ? l10n.sessionExpiredTitle : l10n.syncError,
        DfIcons.warning,
        DfTone.alert,
      ),
      SyncDisplay.offline => (
        l10n.syncOffline,
        DfIcons.cloudOff,
        DfTone.neutral,
      ),
      SyncDisplay.running => (l10n.syncRunning, DfIcons.sync, DfTone.active),
      SyncDisplay.waiting => (
        status.queue.pending == 0
            ? l10n.syncNever
            : l10n.syncPending(status.queue.pending),
        DfIcons.clock,
        DfTone.attention,
      ),
      SyncDisplay.upToDate => (
        l10n.syncUpToDate,
        DfIcons.cloud,
        DfTone.positive,
      ),
    };
    final (background, foreground) = toneColors(context.colors, tone);
    final desktop = Breakpoint.isDesktop(context);
    final radius = BorderRadius.circular(desktop ? 9 : 22);
    return Tooltip(
      message: l10n.syncNow,
      child: Material(
        color: background,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: status.sessionExpired
              ? () => context.go(
                  Uri(
                    path: Routes.renewSession,
                    queryParameters: {
                      'from': '${GoRouterState.of(context).uri}',
                    },
                  ).toString(),
                )
              : context.read<SyncCubit>().syncNow,
          child: Container(
            constraints: BoxConstraints(minHeight: desktop ? 38 : 44),
            padding: const EdgeInsets.symmetric(horizontal: 13),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: Space.sm,
              children: [
                DfIcon(icon, size: 16, color: foreground),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.labelMedium!.copyWith(
                      fontSize: 13.5,
                      color: foreground,
                    ),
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
