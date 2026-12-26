import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/session_cubit.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/cubit/access_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Gives the practice on screen and what the person may do there. Everything
/// below starts again when the practice changes.
class PracticeScope extends StatelessWidget {
  const PracticeScope({
    super.key,
    required this.practices,
    this.permission,
    required this.builder,
  });

  final PracticeRepository practices;

  /// Without it, the page says that the role has no access. Null for a page
  /// that everyone may open.
  final Permission? permission;
  final Widget Function(BuildContext context, String practiceId) builder;

  @override
  Widget build(BuildContext context) {
    final membership = context.select(
      (SessionCubit session) => switch (session.state) {
        SessionReady(:final current) => current,
        _ => null,
      },
    );
    // The router is already leaving for another page.
    if (membership == null) return const SizedBox.shrink();
    return BlocProvider(
      key: ValueKey(membership),
      create: (_) => AccessCubit(practices.watchPermissions(membership)),
      child: BlocBuilder<AccessCubit, Set<Permission>?>(
        builder: (context, access) => switch (access) {
          null => const SizedBox.shrink(),
          _ when permission == null || access.contains(permission) => builder(
            context,
            membership.practiceId,
          ),
          _ => Scaffold(
            body: DfMessageState(
              icon: DfIcons.lock,
              title: context.l10n.noAccessTitle,
              body: context.l10n.noAccessBody,
            ),
          ),
        },
      ),
    );
  }
}
