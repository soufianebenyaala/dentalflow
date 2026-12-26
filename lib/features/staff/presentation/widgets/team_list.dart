import 'package:dentalflow/app/localization/failure_text.dart';
import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_table.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:dentalflow/features/practice/presentation/practice_labels.dart';
import 'package:dentalflow/features/staff/domain/staff.dart';
import 'package:dentalflow/features/staff/presentation/cubit/staff_cubit.dart';
import 'package:dentalflow/features/staff/presentation/staff_labels.dart';
import 'package:dentalflow/features/staff/presentation/widgets/staff_panels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// A line of the team: a member, or someone who is invited.
class _Person {
  _Person.member(Member this.member, AppLocalizations l10n, TeamOnline? online)
    : invitation = null,
      name = member.name,
      role = l10n.memberRole(member),
      lastActivity = online == null
          ? '–'
          : switch (online.lastSeen[member.userId]) {
              null => l10n.staffNever,
              final at => l10n.staffDay(at, online.today),
            },
      badge = member.isActive
          ? DfBadge(
              label: l10n.staffActive,
              icon: DfIcons.check,
              tone: DfTone.positive,
            )
          : DfBadge(label: l10n.staffSuspended, icon: DfIcons.lock);

  _Person.invited(SentInvitation this.invitation, AppLocalizations l10n)
    : member = null,
      name = invitation.email,
      role = l10n.roleName(invitation.role),
      lastActivity = l10n.staffNotYet,
      badge = invitation.isExpired
          ? DfBadge(label: l10n.staffExpired, icon: DfIcons.clock)
          : DfBadge(
              label: l10n.staffPending,
              icon: DfIcons.mail,
              tone: DfTone.attention,
            );

  final Member? member;
  final SentInvitation? invitation;
  final String name;
  final String role;
  final String lastActivity;
  final Widget badge;

  void open(BuildContext context) => member == null
      ? showInvitation(context, invitation!)
      : showMember(context, member!);
}

class TeamList extends StatelessWidget {
  const TeamList({super.key, required this.table});

  final bool table;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final StaffState(:members, :online) = context.watch<StaffCubit>().state;
    if (members == null) return DfListSkeleton(label: l10n.openingData);
    final people = [
      for (final member in members) _Person.member(member, l10n, online),
      for (final invitation in online?.invitations ?? const <SentInvitation>[])
        _Person.invited(invitation, l10n),
    ];
    if (table) {
      return DfTable<_Person>(
        rows: people,
        onOpen: (person) => person.open(context),
        columns: [
          DfColumn(
            label: l10n.staffName,
            flex: 5,
            cell: (context, person) => Row(
              spacing: Space.md,
              children: [
                DfInitials(person.name, size: 30),
                Expanded(
                  child: Text(
                    person.name,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.titleSmall!.copyWith(
                      fontSize: 14.5,
                      color: context.colors.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
          DfColumn(
            label: l10n.role,
            flex: 4,
            cell: (_, person) => Text(person.role),
          ),
          DfColumn(
            label: l10n.staffLastActivity,
            flex: 3,
            cell: (_, person) => Text(person.lastActivity),
          ),
          DfColumn(
            label: l10n.staffState,
            flex: 4,
            cell: (_, person) => person.badge,
          ),
        ],
      );
    }
    return DfCard(
      padding: const EdgeInsets.symmetric(horizontal: Space.lg, vertical: 2),
      child: Column(
        children: [
          for (final (index, person) in people.indexed)
            DfListRow(
              leading: DfInitials(person.name, size: 40),
              title: person.name,
              subtitle: person.role,
              trailing: person.badge,
              last: index == people.length - 1,
              onTap: () => person.open(context),
            ),
        ],
      ),
    );
  }
}

/// Members can be read offline. The rest waits for the network.
class TeamOffline extends StatelessWidget {
  const TeamOffline({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final StaffState(:failure, :isReading) = context.watch<StaffCubit>().state;
    if (failure == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.sm,
      children: [
        DfAlert(
          title: l10n.staffOffline,
          body: l10n.failure(failure),
          icon: DfIcons.cloudOff,
          tone: DfTone.attention,
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: DfButton(
            label: l10n.retry,
            icon: DfIcons.sync,
            kind: DfButtonKind.secondary,
            busy: isReading,
            onPressed: context.read<StaffCubit>().refresh,
          ),
        ),
      ],
    );
  }
}

/// What the team did last. [timeline] is the narrow column of a desktop.
class TeamActivityList extends StatelessWidget {
  const TeamActivityList({super.key, required this.timeline});

  final bool timeline;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<StaffCubit>().state;
    final online = state.online;
    if (online == null) return const SizedBox.shrink();
    final activity = online.activity;
    if (activity.isEmpty) {
      return Text(l10n.staffNoActivity, style: context.type.bodySmall);
    }
    String who(TeamActivity entry) =>
        state.nameOf(entry.memberId) ?? l10n.staffServer;
    String when(TeamActivity entry) => l10n.staffMoment(entry.at, online.today);
    if (!timeline) {
      return DfCard(
        padding: const EdgeInsets.symmetric(horizontal: Space.lg, vertical: 2),
        child: Column(
          children: [
            for (final (index, entry) in activity.indexed)
              DfListRow(
                icon: entry.subject.icon,
                title: l10n.teamActivity(entry),
                subtitle:
                    '${isolate(who(entry))}${l10n.listSeparator}'
                    '${isolate(when(entry))}',
                trailing: const SizedBox.shrink(),
                last: index == activity.length - 1,
              ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, entry) in activity.indexed)
          _Step(
            icon: entry.subject.icon,
            when: when(entry),
            what: l10n.teamActivity(entry),
            who: who(entry),
            last: index == activity.length - 1,
          ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.icon,
    required this.when,
    required this.what,
    required this.who,
    required this.last,
  });

  final DfIcons icon;
  final String when;
  final String what;
  final String who;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          Column(
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: c.quiet,
                child: DfIcon(icon, size: 15, color: c.heading),
              ),
              if (!last) Expanded(child: Container(width: 1.5, color: c.line)),
            ],
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : Space.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 1,
                children: [
                  Text(when, style: context.type.bodySmall),
                  Text(
                    what,
                    style: context.type.titleSmall!.copyWith(
                      fontSize: 14.5,
                      color: c.text,
                    ),
                  ),
                  Text(who, style: context.type.bodySmall),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
