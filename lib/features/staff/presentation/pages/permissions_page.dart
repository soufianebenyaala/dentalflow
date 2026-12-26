import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_choice.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/practice_labels.dart';
import 'package:dentalflow/features/staff/presentation/cubit/permissions_cubit.dart';
import 'package:dentalflow/features/staff/presentation/widgets/permission_table.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// One role at a time. A desktop shows all of them on the page of the team.
class PermissionsPage extends StatelessWidget {
  const PermissionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<PermissionsCubit>().state;
    final cubit = context.read<PermissionsCubit>();
    final editable = PermissionsCubit.editable.contains(state.role);
    return DfPage(
      title: l10n.staffPermissions,
      parent: (
        label: l10n.navStaff,
        current: l10n.staffPermissions,
        onOpen: () => context.go(Routes.staff),
      ),
      scrollable: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.lg,
        children: [
          DfSegments<PracticeRole>(
            value: state.role,
            options: {
              for (final role in PracticeRole.values) role: l10n.roleName(role),
            },
            onChanged: cubit.show,
          ),
          Expanded(
            child: ListView(
              children: [
                if (!editable) ...[
                  DfAlert(
                    title: l10n.staffFullAccess,
                    body: l10n.staffOwnerFixed,
                    icon: DfIcons.lock,
                  ),
                  const SizedBox(height: Space.lg),
                ],
                PermissionList(state.role),
                const SizedBox(height: Space.lg),
                Text(l10n.staffPermissionsNote, style: context.type.bodySmall),
              ],
            ),
          ),
          if (editable) const SavePermissionsButton(),
        ],
      ),
    );
  }
}
