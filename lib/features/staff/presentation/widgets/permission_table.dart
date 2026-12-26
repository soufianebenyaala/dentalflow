import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_switch.dart';
import 'package:dentalflow/core/widgets/df_table.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/practice_labels.dart';
import 'package:dentalflow/features/staff/presentation/cubit/permissions_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Every permission of one role.
class PermissionList extends StatelessWidget {
  const PermissionList(this.role, {super.key});

  final PracticeRole role;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<PermissionsCubit>().state;
    final cubit = context.read<PermissionsCubit>();
    return DfCard(
      padding: const EdgeInsets.symmetric(horizontal: Space.lg, vertical: 2),
      child: Column(
        children: [
          for (final permission in Permission.values)
            Container(
              constraints: const BoxConstraints(minHeight: 58),
              alignment: Alignment.center,
              decoration: permission == Permission.values.last
                  ? null
                  : BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: context.colors.line),
                      ),
                    ),
              child: DfSwitch(
                label: l10n.permissionName(permission),
                trailing: true,
                value: state.allows(role, permission),
                onChanged: PermissionsCubit.editable.contains(role)
                    ? (value) => cubit.allow(role, permission, value: value)
                    : null,
              ),
            ),
        ],
      ),
    );
  }
}

/// Every permission of every role.
class PermissionTable extends StatelessWidget {
  const PermissionTable({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<PermissionsCubit>().state;
    final cubit = context.read<PermissionsCubit>();
    return DfTable<Permission>(
      columns: [
        DfColumn(
          label: l10n.staffPermission,
          flex: 7,
          cell: (_, permission) => Text(l10n.permissionName(permission)),
        ),
        for (final role in PracticeRole.values)
          DfColumn(
            label: l10n.roleName(role),
            flex: 3,
            cell: (context, permission) {
              final allowed = state.allows(role, permission);
              final label = l10n.staffAllowFor(
                l10n.permissionName(permission),
                l10n.roleName(role),
              );
              if (PermissionsCubit.editable.contains(role)) {
                return DfSwitch(
                  label: label,
                  labelShown: false,
                  value: allowed,
                  onChanged: (value) =>
                      cubit.allow(role, permission, value: value),
                );
              }
              return Semantics(
                label: label,
                checked: allowed,
                child: DfIcon(
                  allowed ? DfIcons.check : DfIcons.minus,
                  size: 18,
                  color: allowed
                      ? context.colors.link
                      : context.colors.secondary,
                ),
              );
            },
          ),
      ],
      rows: Permission.values,
    );
  }
}

class SavePermissionsButton extends StatelessWidget {
  const SavePermissionsButton({super.key, this.compact = false});

  /// Among the actions of the page of the team.
  final bool compact;

  Future<void> _save(BuildContext context) async {
    final l10n = context.l10n;
    final saved = await context.read<PermissionsCubit>().save();
    if (!context.mounted) return;
    showDfToast(
      context,
      saved ? l10n.staffPermissionsSaved : l10n.errorStorage,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<PermissionsCubit>().state;
    return DfButton(
      label: compact ? l10n.staffSavePermissions : l10n.save,
      kind: compact ? DfButtonKind.secondary : DfButtonKind.primary,
      size: compact ? DfButtonSize.medium : DfButtonSize.large,
      busy: state.isBusy,
      onPressed: state.changes.isEmpty ? null : () => _save(context),
    );
  }
}
