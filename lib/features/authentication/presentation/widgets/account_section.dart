import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/authentication/domain/local_code.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/local_code_cubit.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/session_cubit.dart';
import 'package:dentalflow/features/authentication/presentation/widgets/code_field.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Local code, in the settings.
class LocalCodeCard extends StatefulWidget {
  const LocalCodeCard({super.key});

  @override
  State<LocalCodeCard> createState() => _LocalCodeCardState();
}

class _LocalCodeCardState extends State<LocalCodeCard> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<LocalCodeCubit>().state;
    final cubit = context.read<LocalCodeCubit>();
    return DfCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Space.lg,
        children: [
          Text(l10n.security, style: context.type.titleMedium),
          if (state.isSet) ...[
            DfAlert(
              icon: DfIcons.lock,
              tone: DfTone.positive,
              title: l10n.codeActive,
            ),
            DfButton(
              label: l10n.remove,
              kind: DfButtonKind.secondary,
              onPressed: cubit.remove,
            ),
          ] else ...[
            Text(l10n.codeHelp, style: context.type.bodySmall),
            CodeField(
              controller: _code,
              error: state.refused ? l10n.codeRule : null,
            ),
            DfButton(
              label: l10n.save,
              busy: state.saving,
              onPressed: () async {
                final code = _code.text;
                if (LocalCodeRules.isValid(code)) _code.clear();
                await cubit.save(code);
              },
            ),
          ],
        ],
      ),
    );
  }
}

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
  final erase = await showDialog<bool>(
    context: context,
    builder: (context) {
      final l10n = context.l10n;
      return Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Space.xxl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.md,
              children: [
                Text(l10n.signOutTitle, style: context.type.titleLarge),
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
            ),
          ),
        ),
      );
    },
  );
  if (erase != null) await session.signOut(erase: erase);
}
