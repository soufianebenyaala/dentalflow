import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/validators.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_select.dart';
import 'package:dentalflow/features/authentication/presentation/widgets/auth_form.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/practice_labels.dart';
import 'package:material_ui/material_ui.dart';

/// The e-mail and the role of a future colleague.
class InviteForm extends StatefulWidget {
  const InviteForm({super.key, required this.busy, required this.onInvite});

  final bool busy;
  final void Function(String email, PracticeRole role) onInvite;

  @override
  State<InviteForm> createState() => _InviteFormState();
}

class _InviteFormState extends State<InviteForm> {
  final _email = TextEditingController();
  PracticeRole _role = PracticeRole.secretary;
  bool _tried = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _submit() {
    final email = _email.text.trim().toLowerCase();
    final valid = Validators.email(email);
    setState(() => _tried = !valid);
    if (!valid) return;
    widget.onInvite(email, _role);
    _email.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        EmailField(
          controller: _email,
          label: l10n.colleagueEmail,
          isRequired: false,
          error: _tried,
          onSubmitted: _submit,
        ),
        DfChips<PracticeRole>(
          label: l10n.role,
          value: _role,
          options: {
            for (final role in const [
              PracticeRole.secretary,
              PracticeRole.assistant,
              PracticeRole.dentist,
            ])
              role: l10n.roleName(role),
          },
          onChanged: (role) => setState(() => _role = role),
        ),
        Text(l10n.roleHelp(_role), style: context.type.bodySmall),
        DfButton(
          label: l10n.invite,
          icon: DfIcons.plus,
          kind: DfButtonKind.secondary,
          busy: widget.busy,
          onPressed: _submit,
        ),
      ],
    );
  }
}
