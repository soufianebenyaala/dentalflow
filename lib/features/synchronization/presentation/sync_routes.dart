import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/features/synchronization/domain/sync_overview.dart';
import 'package:dentalflow/features/synchronization/presentation/cubit/sync_center_cubit.dart';
import 'package:dentalflow/features/synchronization/presentation/pages/sync_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Everyone sees their own changes, in every practice of the account.
GoRoute syncRoute({
  required SyncOverviewRepository overview,
  required DateTime Function() now,
}) {
  Widget scope(Widget child) =>
      BlocProvider(create: (_) => SyncCenterCubit(overview), child: child);
  return GoRoute(
    path: Routes.sync,
    builder: (context, _) => BackTo(
      () => context.go(Routes.settings),
      child: scope(SyncPage(now: now)),
    ),
    routes: [
      GoRoute(
        path: 'conflict/:seq',
        builder: (_, state) => scope(
          SyncConflictPage(
            seq: int.tryParse(state.pathParameters['seq']!) ?? 0,
            now: now,
          ),
        ),
      ),
    ],
  );
}
