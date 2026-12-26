import 'package:dentalflow/app/localization/failure_text.dart';
import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_select.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/practice_labels.dart';
import 'package:dentalflow/features/practice/presentation/widgets/invite_form.dart';
import 'package:dentalflow/features/staff/domain/staff.dart';
import 'package:dentalflow/features/staff/presentation/cubit/staff_cubit.dart';
import 'package:dentalflow/features/staff/presentation/staff_labels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Shows [child] over the page of the team, with its cubit.
Future<void> _show(BuildContext context, String title, Widget child) {
  final cubit = context.read<StaffCubit>();
  return showDfPanel<void>(
    context,
    title: title,
    builder: (_) => BlocProvider.value(value: cubit, child: child),
  );
}

Future<void> showInvite(BuildContext context) =>
    _show(context, context.l10n.staffInvite, const _Invite());

Future<void> showMember(BuildContext context, Member member) =>
    _show(context, member.name, _MemberAccess(member));

Future<void> showInvitation(BuildContext context, SentInvitation invitation) =>
    _show(
      context,
      invitation.isExpired
          ? context.l10n.staffInvitationExpired
          : context.l10n.staffInvited,
      _Invitation(invitation),
    );

/// Runs [action], then closes the panel, or says inside it what went wrong.
mixin _PanelAction<T extends StatefulWidget> on State<T> {
  Failure? _failure;

  Future<void> run(
    Future<Failure?> Function(StaffCubit cubit) action,
    String done,
  ) async {
    final messenger = Navigator.of(context).context;
    final failure = await action(context.read<StaffCubit>());
    if (!mounted) return;
    if (failure != null) return setState(() => _failure = failure);
    Navigator.pop(context);
    if (messenger.mounted) showDfToast(messenger, done);
  }

  Widget? get alert => switch (_failure) {
    null => null,
    final failure => DfAlert(
      title: context.l10n.failure(failure),
      icon: DfIcons.warning,
      tone: DfTone.alert,
    ),
  };
}

class _Invite extends StatefulWidget {
  const _Invite();

  @override
  State<_Invite> createState() => _InviteState();
}

class _InviteState extends State<_Invite> with _PanelAction {
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        ?alert,
        InviteForm(
          busy: context.select((StaffCubit c) => c.state.isBusy),
          onInvite: (email, role) =>
              run((cubit) => cubit.invite(email, role), l10n.inviteReady),
        ),
        Text(l10n.inviteHelp, style: context.type.bodySmall),
      ],
    );
  }
}

class _MemberAccess extends StatefulWidget {
  const _MemberAccess(this.member);

  final Member member;

  @override
  State<_MemberAccess> createState() => _MemberAccessState();
}

class _MemberAccessState extends State<_MemberAccess> with _PanelAction {
  late PracticeRole _role = widget.member.role;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final member = widget.member;
    if (!member.canChange) {
      return DfAlert(
        title: l10n.memberRole(member),
        body: member.isOwner ? l10n.staffOwnerFixed : l10n.staffSelfFixed,
        icon: DfIcons.lock,
      );
    }
    final busy = context.select((StaffCubit c) => c.state.isBusy);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        ?alert,
        DfChips<PracticeRole>(
          label: l10n.role,
          value: _role,
          options: {
            for (final role in PracticeRole.values) role: l10n.roleName(role),
          },
          onChanged: (role) => setState(() => _role = role),
        ),
        Text(l10n.roleHelp(_role), style: context.type.bodySmall),
        DfButton(
          label: l10n.staffChangeRole,
          size: DfButtonSize.large,
          busy: busy,
          onPressed: _role == member.role
              ? null
              : () => run(
                  (cubit) => cubit.changeAccess(member, role: _role),
                  l10n.staffChanged,
                ),
        ),
        if (member.isActive)
          Text(l10n.staffSuspendHelp, style: context.type.bodySmall),
        DfButton(
          label: member.isActive ? l10n.staffSuspend : l10n.staffRestore,
          kind: member.isActive
              ? DfButtonKind.destructive
              : DfButtonKind.secondary,
          size: DfButtonSize.large,
          onPressed: busy
              ? null
              : () => run(
                  (cubit) =>
                      cubit.changeAccess(member, isActive: !member.isActive),
                  l10n.staffChanged,
                ),
        ),
      ],
    );
  }
}

class _Invitation extends StatefulWidget {
  const _Invitation(this.invitation);

  final SentInvitation invitation;

  @override
  State<_Invitation> createState() => _InvitationState();
}

class _InvitationState extends State<_Invitation> with _PanelAction {
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final SentInvitation(:email, :role, :expiresAt, :isExpired) =
        widget.invitation;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        ?alert,
        Text(
          email,
          textDirection: TextDirection.ltr,
          textAlign: Directionality.of(context) == TextDirection.rtl
              ? TextAlign.right
              : TextAlign.left,
          style: context.type.titleSmall,
        ),
        Text(l10n.roleName(role), style: context.type.bodyMedium),
        Text(
          isExpired
              ? l10n.staffExpiredHelp
              : '${l10n.staffValidUntil(Dates.dayMonth(expiresAt, l10n.localeName))} '
                    '${l10n.inviteHelp}',
          style: context.type.bodySmall,
        ),
        DfButton(
          label: l10n.staffRevoke,
          kind: DfButtonKind.destructive,
          size: DfButtonSize.large,
          busy: context.select((StaffCubit c) => c.state.isBusy),
          onPressed: () => run(
            (cubit) => cubit.revoke(widget.invitation),
            l10n.staffRevoked,
          ),
        ),
      ],
    );
  }
}
