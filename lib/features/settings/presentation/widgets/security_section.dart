import 'package:dentalflow/app/localization/failure_text.dart';
import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/utils/validators.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_choice.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_switch.dart';
import 'package:dentalflow/features/authentication/domain/local_code.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/local_code_cubit.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/session_cubit.dart';
import 'package:dentalflow/features/authentication/presentation/widgets/auth_form.dart';
import 'package:dentalflow/features/authentication/presentation/widgets/code_field.dart';
import 'package:dentalflow/features/settings/presentation/cubit/account_security_cubit.dart';
import 'package:dentalflow/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The local code, what replaces it, and the password of the account.
class SecuritySection extends StatelessWidget {
  const SecuritySection({super.key});

  Future<void> _chooseCode(BuildContext context) {
    final cubit = context.read<LocalCodeCubit>();
    return showDfPanel<void>(
      context,
      title: context.l10n.securitySetCode,
      builder: (_) =>
          BlocProvider.value(value: cubit, child: const _CodeForm()),
    );
  }

  Future<void> _changePassword(BuildContext context) async {
    final cubit = context.read<AccountSecurityCubit>();
    final email = context.read<SessionCubit>().account?.email ?? '';
    final changed = await showDfPanel<bool>(
      context,
      title: context.l10n.securityChangePassword,
      builder: (_) =>
          BlocProvider.value(value: cubit, child: _PasswordForm(email)),
    );
    if (changed != null && context.mounted) {
      showDfToast(context, context.l10n.securityPasswordChanged);
    }
  }

  Future<void> _signOutElsewhere(BuildContext context) async {
    final l10n = context.l10n;
    final failure = await context
        .read<AccountSecurityCubit>()
        .signOutElsewhere();
    if (!context.mounted) return;
    showDfToast(
      context,
      failure == null ? l10n.securityElsewhereDone : l10n.failure(failure),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final code = context.watch<LocalCodeCubit>().state;
    final minutes = context.select((SettingsCubit c) => c.state.lockMinutes);
    final busy = context.watch<AccountSecurityCubit>().state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        DfSwitch(
          label: l10n.securityCode,
          help: l10n.securityCodeHelp,
          trailing: true,
          value: code.isSet,
          onChanged: (value) => value
              ? _chooseCode(context)
              : context.read<LocalCodeCubit>().remove(),
        ),
        if (code.isSet) ...[
          DfSwitch(
            label: l10n.securityBiometrics,
            help: code.hasBiometrics
                ? l10n.securityBiometricsHelp
                : l10n.securityNoBiometrics,
            trailing: true,
            value: code.usesBiometrics,
            onChanged: code.hasBiometrics
                ? (value) => context.read<LocalCodeCubit>().useBiometrics(
                    value: value,
                    reason: l10n.biometricReason,
                  )
                : null,
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.sm,
            children: [
              Text(l10n.securityLockAfter, style: context.type.labelMedium),
              DfSegments<int>(
                value: minutes,
                options: {
                  for (final choice in LocalCodeRules.lockChoices)
                    choice: l10n.settingsMinutes(choice),
                },
                onChanged: context.read<SettingsCubit>().setLockMinutes,
              ),
            ],
          ),
        ],
        Divider(color: context.colors.line, height: 1),
        DfButton(
          label: l10n.securityChangePassword,
          kind: DfButtonKind.secondary,
          size: DfButtonSize.large,
          onPressed: () => _changePassword(context),
        ),
        DfButton(
          label: l10n.securityElsewhere,
          kind: DfButtonKind.secondary,
          size: DfButtonSize.large,
          busy: busy,
          onPressed: () => _signOutElsewhere(context),
        ),
        Text(l10n.securityElsewhereHelp, style: context.type.bodySmall),
      ],
    );
  }
}

class _CodeForm extends StatefulWidget {
  const _CodeForm();

  @override
  State<_CodeForm> createState() => _CodeFormState();
}

class _CodeFormState extends State<_CodeForm> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final cubit = context.read<LocalCodeCubit>();
    await cubit.save(_code.text);
    if (mounted && cubit.state.isSet) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<LocalCodeCubit>().state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        Text(l10n.codeHelp, style: context.type.bodySmall),
        CodeField(
          controller: _code,
          autofocus: true,
          error: state.refused ? l10n.codeRule : null,
          onSubmitted: _save,
        ),
        DfButton(
          label: l10n.save,
          size: DfButtonSize.large,
          busy: state.saving,
          onPressed: _save,
        ),
      ],
    );
  }
}

class _PasswordForm extends StatefulWidget {
  const _PasswordForm(this.email);

  final String email;

  @override
  State<_PasswordForm> createState() => _PasswordFormState();
}

class _PasswordFormState extends State<_PasswordForm> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();
  bool _tried = false;
  Failure? _failure;

  @override
  void dispose() {
    for (final field in [_current, _next, _again]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_current.text.isEmpty ||
        !Validators.password(_next.text) ||
        _next.text != _again.text) {
      return setState(() => _tried = true);
    }
    final failure = await context.read<AccountSecurityCubit>().changePassword(
      email: widget.email,
      current: _current.text,
      next: _next.text,
    );
    if (!mounted) return;
    if (failure == null) return Navigator.pop(context, true);
    setState(() => _failure = failure);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        if (_failure case final failure?) FailureAlert(failure),
        PasswordField(
          label: l10n.securityCurrentPassword,
          controller: _current,
          error: _tried && _current.text.isEmpty ? l10n.required : null,
        ),
        PasswordField(
          label: l10n.resetTitle,
          controller: _next,
          hint: l10n.passwordRule,
          isNew: true,
          error: _tried && !Validators.password(_next.text)
              ? l10n.passwordRule
              : null,
        ),
        PasswordField(
          label: l10n.confirmPassword,
          controller: _again,
          isNew: true,
          error: _tried && _next.text != _again.text
              ? l10n.passwordsDiffer
              : null,
          onSubmitted: _save,
        ),
        DfButton(
          label: l10n.securityChangePassword,
          size: DfButtonSize.large,
          busy: context.watch<AccountSecurityCubit>().state,
          onPressed: _save,
        ),
      ],
    );
  }
}
