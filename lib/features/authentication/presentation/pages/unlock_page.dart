import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/authentication/domain/local_code.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/session_cubit.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/unlock_cubit.dart';
import 'package:dentalflow/features/authentication/presentation/pages/auth_pages.dart';
import 'package:dentalflow/features/authentication/presentation/widgets/auth_scaffold.dart';
import 'package:dentalflow/features/authentication/presentation/widgets/code_field.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Not in the design: it follows the sign-in page.
class UnlockPage extends StatefulWidget {
  const UnlockPage({super.key});

  @override
  State<UnlockPage> createState() => _UnlockPageState();
}

class _UnlockPageState extends State<UnlockPage> {
  final _code = TextEditingController();

  @override
  void initState() {
    super.initState();
    // The texts are not readable before the first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<UnlockCubit>().startBiometrics(
          context.l10n.biometricReason,
        );
      }
    });
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_code.text.length < LocalCodeRules.length) return;
    await context.read<UnlockCubit>().submit(_code.text);
    if (mounted) _code.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<UnlockCubit>().state;
    final account = context.read<SessionCubit>().account;
    if (state.usePassword) {
      return LoginPage(
        knownEmail: account?.email,
        onBack: context.read<UnlockCubit>().backToCode,
      );
    }
    final revoked = state.result is CodeRevoked;
    final problem = switch (state.result) {
      null || Unlocked() => null,
      WrongCode(:final attemptsLeft) => l10n.codeWrong(attemptsLeft),
      UnlockDelayed(:final until) => l10n.codeDelayed(
        DateFormat.Hms('fr').format(until.toLocal()),
      ),
      CodeRevoked() => l10n.codeRevoked,
    };
    return AuthScaffold(
      title: l10n.unlockTitle,
      body: l10n.unlockBody(account?.fullName ?? account?.email ?? ''),
      children: [
        if (problem != null)
          DfAlert(icon: DfIcons.warning, tone: DfTone.alert, title: problem),
        if (!revoked) ...[
          CodeField(
            controller: _code,
            autofocus: !state.hasBiometrics,
            onSubmitted: _submit,
          ),
          DfButton(
            label: l10n.unlock,
            size: DfButtonSize.large,
            busy: state.checking,
            onPressed: _submit,
          ),
          if (state.hasBiometrics)
            DfButton(
              label: l10n.biometricUnlock,
              icon: DfIcons.eye,
              size: DfButtonSize.large,
              kind: DfButtonKind.secondary,
              onPressed: state.checking
                  ? null
                  : () => context.read<UnlockCubit>().recognize(
                      l10n.biometricReason,
                    ),
            ),
        ],
        DfButton(
          label: l10n.usePassword,
          size: DfButtonSize.large,
          kind: revoked ? DfButtonKind.primary : DfButtonKind.secondary,
          onPressed: context.read<UnlockCubit>().showPassword,
        ),
      ],
    );
  }
}
