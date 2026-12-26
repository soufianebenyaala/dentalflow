import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/validators.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_text_field.dart';
import 'package:dentalflow/features/authentication/domain/auth_repository.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/auth_form_cubit.dart';
import 'package:dentalflow/features/authentication/presentation/widgets/auth_form.dart';
import 'package:dentalflow/features/authentication/presentation/widgets/auth_scaffold.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    this.knownEmail,
    this.sessionExpired = false,
    this.onBack,
  });

  /// Set when an account is already open: another one cannot be used then.
  final String? knownEmail;
  final bool sessionExpired;
  final VoidCallback? onBack;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  late final _email = TextEditingController(text: widget.knownEmail);
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    final cubit = context.read<AuthFormCubit>();
    if (!Validators.email(_email.text) || _password.text.isEmpty) {
      return cubit.refuse();
    }
    cubit.signIn(_email.text, _password.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final desktop = Breakpoint.isDesktop(context);
    final known = widget.knownEmail != null;
    return AuthFormBuilder(
      builder: (context, form) => AuthScaffold(
        title: widget.sessionExpired
            ? l10n.sessionExpiredTitle
            : l10n.loginTitle,
        body: widget.sessionExpired ? l10n.sessionExpiredBody : l10n.loginBody,
        onBack:
            widget.onBack ??
            (desktop ? null : () => context.go(Routes.welcome)),
        children: [
          if (form.failure case final failure?) FailureAlert(failure),
          EmailField(
            controller: _email,
            enabled: !known,
            error: form.tried && !Validators.email(_email.text),
          ),
          PasswordField(
            label: l10n.password,
            controller: _password,
            hint: l10n.passwordHint,
            error: form.tried && _password.text.isEmpty
                ? l10n.passwordMissing
                : null,
            onSubmitted: _submit,
          ),
          if (!known)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextLink(
                l10n.forgotPassword,
                onPressed: () => context.go(Routes.forgotPassword),
              ),
            ),
          DfButton(
            label: l10n.signIn,
            size: DfButtonSize.large,
            busy: form.isSending,
            onPressed: _submit,
          ),
          if (desktop && !known)
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: Space.xs,
              children: [
                Text(l10n.noAccount, style: context.type.bodySmall),
                TextLink(
                  l10n.createPractice,
                  onPressed: () => context.go(Routes.register),
                ),
              ],
            )
          else if (!known)
            DfAlert(
              icon: DfIcons.cloudOff,
              title: l10n.offlineHelpTitle,
              body: l10n.offlineHelpBody,
            ),
        ],
      ),
    );
  }
}

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    for (final controller in [_name, _email, _phone, _password]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _submit() {
    final cubit = context.read<AuthFormCubit>();
    if (!Validators.notBlank(_name.text) ||
        !Validators.email(_email.text) ||
        !Validators.password(_password.text)) {
      return cubit.refuse();
    }
    cubit.register(
      Registration(
        fullName: _name.text,
        email: _email.text,
        phone: _phone.text,
        password: _password.text,
        languageCode: Localizations.localeOf(context).languageCode,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AuthFormBuilder(
      builder: (context, form) {
        if (form.step == AuthFormStep.done && form.account == null) {
          return _LinkSent(
            title: l10n.confirmEmailTitle,
            body: l10n.confirmEmailBody(_email.text.trim()),
          );
        }
        return AuthScaffold(
          title: l10n.registerTitle,
          body: l10n.registerBody,
          onBack: () => context.go(
            Breakpoint.isDesktop(context) ? Routes.login : Routes.welcome,
          ),
          children: [
            if (form.failure case final failure?) FailureAlert(failure),
            DfTextField(
              label: l10n.fullName,
              controller: _name,
              isRequired: true,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              error: form.tried && !Validators.notBlank(_name.text)
                  ? l10n.fieldRequired
                  : null,
            ),
            EmailField(
              controller: _email,
              error: form.tried && !Validators.email(_email.text),
            ),
            DfTextField(
              label: l10n.phone,
              controller: _phone,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.telephoneNumber],
              textDirection: TextDirection.ltr,
            ),
            PasswordField(
              label: l10n.password,
              controller: _password,
              hint: l10n.passwordRule,
              isNew: true,
              error: form.tried && !Validators.password(_password.text)
                  ? l10n.passwordRule
                  : null,
              onSubmitted: _submit,
            ),
            DfButton(
              label: l10n.register,
              size: DfButtonSize.large,
              busy: form.isSending,
              onPressed: _submit,
            ),
          ],
        );
      },
    );
  }
}

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _submit() {
    final cubit = context.read<AuthFormCubit>();
    if (!Validators.email(_email.text)) return cubit.refuse();
    cubit.sendPasswordReset(_email.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AuthFormBuilder(
      builder: (context, form) {
        if (form.step == AuthFormStep.done) {
          // The same message whether the account exists or not.
          return _LinkSent(
            title: l10n.linkSentTitle,
            body: l10n.linkSentBody(_email.text.trim()),
          );
        }
        return AuthScaffold(
          title: l10n.forgotTitle,
          body: l10n.forgotBody,
          onBack: () => context.go(Routes.login),
          children: [
            if (form.failure case final failure?) FailureAlert(failure),
            EmailField(
              controller: _email,
              error: form.tried && !Validators.email(_email.text),
              onSubmitted: _submit,
            ),
            DfButton(
              label: l10n.sendLink,
              size: DfButtonSize.large,
              busy: form.isSending,
              onPressed: _submit,
            ),
            DfButton(
              label: l10n.backToLogin,
              kind: DfButtonKind.ghost,
              onPressed: () => context.go(Routes.login),
            ),
          ],
        );
      },
    );
  }
}

class _LinkSent extends StatelessWidget {
  const _LinkSent({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => AuthScaffold(
    title: title,
    body: body,
    header: Align(
      alignment: AlignmentDirectional.centerStart,
      child: DfIcon(DfIcons.mail, size: 40, color: context.colors.accent),
    ),
    children: [
      DfButton(
        label: context.l10n.backToLogin,
        size: DfButtonSize.large,
        kind: DfButtonKind.secondary,
        onPressed: () => context.go(Routes.login),
      ),
    ],
  );
}

class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({super.key});

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final _password = TextEditingController();
  final _again = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  void _submit() {
    final cubit = context.read<AuthFormCubit>();
    if (!Validators.password(_password.text) || _password.text != _again.text) {
      return cubit.refuse();
    }
    cubit.saveNewPassword(_password.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AuthFormBuilder(
      builder: (context, form) => AuthScaffold(
        title: l10n.resetTitle,
        body: l10n.resetBody,
        children: [
          if (form.failure case final failure?) FailureAlert(failure),
          PasswordField(
            label: l10n.resetTitle,
            controller: _password,
            hint: l10n.passwordRule,
            isNew: true,
            error: form.tried && !Validators.password(_password.text)
                ? l10n.passwordRule
                : null,
          ),
          PasswordField(
            label: l10n.confirmPassword,
            controller: _again,
            isNew: true,
            error: form.tried && _password.text != _again.text
                ? l10n.passwordsDiffer
                : null,
            onSubmitted: _submit,
          ),
          DfButton(
            label: l10n.saveAndSignIn,
            size: DfButtonSize.large,
            busy: form.isSending,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
