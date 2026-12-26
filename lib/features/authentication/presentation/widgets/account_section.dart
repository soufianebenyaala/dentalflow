import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/session_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

class AccountCard extends StatelessWidget {
  const AccountCard({super.key});

  @override
  Widget build(BuildContext context) {
    final account = context.read<SessionCubit>().account;
    return DfCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Space.lg,
        children: [
          Text(context.l10n.account, style: context.type.titleMedium),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (account?.fullName case final name?)
                Text(name, style: context.type.titleSmall),
              Text(account?.email ?? '', style: context.type.bodySmall),
            ],
          ),
          DfButton(
            label: context.l10n.signOut,
            kind: DfButtonKind.secondary,
            onPressed: () => showSignOutDialog(context),
          ),
        ],
      ),
    );
  }
}

/// Says how many changes wait before anything can be lost.
Future<void> showSignOutDialog(BuildContext context) async {
  final session = context.read<SessionCubit>();
  final waiting = await session.waitingChanges();
  if (!context.mounted) return;
  final erase = await showDfPanel<bool>(
    context,
    title: context.l10n.signOutTitle,
    builder: (context) {
      final l10n = context.l10n;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          if (waiting > 0)
            DfAlert(
              icon: DfIcons.warning,
              tone: DfTone.attention,
              title: l10n.signOutWaiting(waiting),
              body: l10n.signOutWaitingBody,
            ),
          Text(l10n.signOutBody, style: context.type.bodyMedium),
          DfButton(
            label: l10n.signOut,
            onPressed: () => Navigator.pop(context, false),
          ),
          DfButton(
            label: l10n.signOutErase,
            kind: DfButtonKind.destructive,
            onPressed: () => Navigator.pop(context, true),
          ),
          DfButton(
            label: l10n.cancel,
            kind: DfButtonKind.secondary,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      );
    },
  );
  if (erase != null) await session.signOut(erase: erase);
}
