import 'package:dentalflow/app/localization/failure_text.dart';
import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_text_field.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/auth_form_cubit.dart';
import 'package:dentalflow/features/authentication/presentation/cubit/session_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Rebuilds a form with its request, and opens the session when it ends with a
/// signed-in person.
class AuthFormBuilder extends StatelessWidget {
  const AuthFormBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, AuthFormState state) builder;

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<AuthFormCubit, AuthFormState>(
        listenWhen: (_, state) => state.account != null,
        listener: (context, state) =>
            context.read<SessionCubit>().signedIn(state.account!),
        builder: builder,
      );
}

class FailureAlert extends StatelessWidget {
  const FailureAlert(this.failure, {super.key});

  final Failure failure;

  @override
  Widget build(BuildContext context) => DfAlert(
    icon: failure is NetworkFailure ? DfIcons.cloudOff : DfIcons.warning,
    tone: failure is NetworkFailure ? DfTone.attention : DfTone.alert,
    title: context.l10n.failure(failure),
  );
}

class EmailField extends StatelessWidget {
  const EmailField({
    super.key,
    required this.controller,
    this.error = false,
    this.label,
    this.isRequired = true,
    this.enabled = true,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final bool error;
  final String? label;
  final bool isRequired;
  final bool enabled;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) => DfTextField(
    label: label ?? context.l10n.email,
    controller: controller,
    isRequired: isRequired,
    enabled: enabled,
    hint: context.l10n.emailHint,
    error: error ? context.l10n.emailInvalid : null,
    keyboardType: TextInputType.emailAddress,
    textInputAction: onSubmitted == null
        ? TextInputAction.next
        : TextInputAction.done,
    autofillHints: const [AutofillHints.email],
    textDirection: TextDirection.ltr,
    onSubmitted: onSubmitted,
  );
}

class PasswordField extends StatelessWidget {
  const PasswordField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.error,
    this.isNew = false,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? error;
  final bool isNew;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) => DfTextField(
    label: label,
    controller: controller,
    isRequired: true,
    obscure: true,
    hint: hint,
    error: error,
    autofillHints: [isNew ? AutofillHints.newPassword : AutofillHints.password],
    textInputAction: onSubmitted == null
        ? TextInputAction.next
        : TextInputAction.done,
    textDirection: TextDirection.ltr,
    onSubmitted: onSubmitted,
  );
}

class TextLink extends StatelessWidget {
  const TextLink(this.label, {super.key, required this.onPressed, this.color});

  final String label;
  final VoidCallback onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      minimumSize: const Size(44, 44),
      padding: const EdgeInsets.symmetric(horizontal: Space.xs),
      foregroundColor: color ?? context.colors.link,
      textStyle: context.type.labelLarge,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Corner.badge),
      ),
    ),
    child: Text(label),
  );
}
