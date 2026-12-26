import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/session_cubit.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/practice_labels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

SessionReady? _ready(BuildContext context) =>
    context.select((SessionCubit cubit) {
      final state = cubit.state;
      return state is SessionReady ? state : null;
    });

/// Current practice, with a menu when the person has several.
class PracticeSwitcher extends StatelessWidget {
  const PracticeSwitcher({super.key});

  @override
  Widget build(BuildContext context) {
    final session = _ready(context);
    if (session == null) return const SizedBox.shrink();
    final current = session.current;
    final several = session.memberships.length > 1;
    final content = Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        border: Border.all(color: OnNavy.line),
        borderRadius: BorderRadius.circular(Corner.control),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  current.practiceName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.labelMedium!.copyWith(color: OnNavy.text),
                ),
                if (current.region case final region?)
                  Text(
                    region,
                    style: context.type.bodySmall!.copyWith(
                      fontSize: 12.5,
                      color: OnNavy.secondary,
                    ),
                  ),
              ],
            ),
          ),
          if (several)
            const DfIcon(
              DfIcons.chevronDown,
              size: 15,
              color: OnNavy.secondary,
            ),
        ],
      ),
    );
    if (!several) return content;
    return PopupMenuButton<Membership>(
      tooltip: context.l10n.switchPractice,
      onSelected: context.read<SessionCubit>().selectPractice,
      itemBuilder: (_) => [
        for (final membership in session.memberships)
          CheckedPopupMenuItem(
            value: membership,
            checked: membership.practiceId == current.practiceId,
            child: Text(membership.practiceName),
          ),
      ],
      child: content,
    );
  }
}

/// The person at the bottom of the sidebar. Opens the settings.
class SidebarPerson extends StatelessWidget {
  const SidebarPerson({super.key, required this.folded});

  final bool folded;

  static String initials(String name) {
    final words = name
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty && word.toLowerCase() != 'dr')
        .toList();
    return [
      if (words.isNotEmpty) words.first.characters.first,
      if (words.length > 1) words.last.characters.first,
    ].join().toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final member = _ready(context)?.current;
    if (member == null) return const SizedBox.shrink();
    return InkWell(
      onTap: () => context.go(Routes.settings),
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 12, 6, 0),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: OnNavy.line)),
        ),
        child: Row(
          spacing: 11,
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: context.colors.quiet,
              child: Text(
                initials(member.displayName),
                textScaler: TextScaler.noScaling,
                style: context.type.labelSmall!.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: context.colors.heading,
                ),
              ),
            ),
            if (!folded)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      member.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.labelMedium!.copyWith(
                        color: OnNavy.text,
                      ),
                    ),
                    Text(
                      context.l10n.roleName(member.role),
                      style: context.type.bodySmall!.copyWith(
                        fontSize: 12.5,
                        color: OnNavy.secondary,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
