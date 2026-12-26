import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/features/staff/presentation/cubit/staff_cubit.dart';
import 'package:dentalflow/features/staff/presentation/widgets/permission_table.dart';
import 'package:dentalflow/features/staff/presentation/widgets/staff_panels.dart';
import 'package:dentalflow/features/staff/presentation/widgets/team_list.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class StaffPage extends StatelessWidget {
  const StaffPage({super.key});

  static const _wide = 960.0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final desktop = Breakpoint.isDesktop(context);
    final hasActivity = context.select(
      (StaffCubit c) => c.state.online != null,
    );
    void invite() => showInvite(context);

    Widget title(String text) => Semantics(
      header: true,
      child: Text(text, style: context.type.titleMedium),
    );

    final activity = DfCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          title(l10n.staffActivity),
          const TeamActivityList(timeline: true),
        ],
      ),
    );

    return DfPage(
      title: l10n.navStaff,
      parent: desktop
          ? null
          : (
              label: l10n.navMore,
              current: l10n.navStaff,
              onOpen: () => context.go(Routes.more),
            ),
      actions: [
        if (desktop) ...[
          const SavePermissionsButton(compact: true),
          DfButton(label: l10n.invite, icon: DfIcons.plus, onPressed: invite),
        ] else
          DfIconButton(
            icon: DfIcons.plus,
            label: l10n.staffInvite,
            filled: true,
            onPressed: invite,
          ),
      ],
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= _wide;
          final main = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.lg,
            children: [
              const TeamOffline(),
              TeamList(table: desktop),
              if (desktop) ...[
                title(l10n.staffPermissions),
                const PermissionTable(),
                Text(l10n.staffPermissionsNote, style: context.type.bodySmall),
                if (!wide && hasActivity) activity,
              ] else ...[
                if (hasActivity) ...[
                  title(l10n.staffRecent),
                  const TeamActivityList(timeline: false),
                ],
                DfButton(
                  label: l10n.staffPermissions,
                  icon: DfIcons.lock,
                  kind: DfButtonKind.secondary,
                  size: DfButtonSize.large,
                  onPressed: () => context.go(Routes.permissions),
                ),
              ],
            ],
          );
          if (!wide || !hasActivity) return main;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Space.xl,
            children: [
              Expanded(child: main),
              SizedBox(width: 280, child: activity),
            ],
          );
        },
      ),
    );
  }
}
