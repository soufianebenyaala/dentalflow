import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/validators.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_select.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_text_field.dart';
import 'package:dentalflow/features/authentication/presentation/widgets/account_section.dart';
import 'package:dentalflow/features/authentication/presentation/widgets/auth_form.dart';
import 'package:dentalflow/features/authentication/presentation/widgets/auth_scaffold.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/cubit/setup_cubit.dart';
import 'package:dentalflow/features/practice/presentation/practice_labels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class SetupPage extends StatelessWidget {
  const SetupPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<SetupCubit>().state;
    final cubit = context.read<SetupCubit>();
    if (state.step == SetupStep.done) return const _Done();

    final (title, body, fields) = switch (state.step) {
      SetupStep.invited => (l10n.invitedTitle, l10n.invitedBody, _invited),
      SetupStep.practice => (
        l10n.setupPracticeTitle,
        l10n.setupPracticeBody,
        _practice,
      ),
      SetupStep.dentist => (
        l10n.setupDentistTitle,
        l10n.setupDentistBody,
        _dentist,
      ),
      SetupStep.information => (
        l10n.setupInfoTitle,
        l10n.setupInfoBody,
        _information,
      ),
      SetupStep.team ||
      SetupStep.done => (l10n.setupInviteTitle, l10n.setupInviteBody, _team),
    };
    final canGoBack = switch (state.step) {
      SetupStep.dentist || SetupStep.information => true,
      SetupStep.practice => state.invitations.isNotEmpty,
      _ => false,
    };
    return AuthScaffold(
      // Each step has its own fields.
      key: ValueKey(state.step),
      title: title,
      body: body,
      header: state.step == SetupStep.invited
          ? null
          : _Progress(step: state.step.index),
      onBack: canGoBack ? cubit.back : null,
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.xs,
        children: [
          DfButton(
            label: switch (state.step) {
              SetupStep.invited => l10n.createPractice,
              SetupStep.team when state.invited.isEmpty => l10n.later,
              _ => l10n.continueLabel,
            },
            size: DfButtonSize.large,
            kind: state.step == SetupStep.invited
                ? DfButtonKind.secondary
                : DfButtonKind.primary,
            busy: state.busy && state.step == SetupStep.information,
            onPressed: state.step == SetupStep.invited
                ? cubit.createOwn
                : cubit.next,
          ),
          if (state.step.index <= SetupStep.practice.index)
            DfButton(
              label: l10n.signOut,
              kind: DfButtonKind.ghost,
              onPressed: () => showSignOutDialog(context),
            ),
        ],
      ),
      children: [
        if (state.failure case final failure?) FailureAlert(failure),
        ...fields(context, state, cubit),
      ],
    );
  }

  static List<Widget> _invited(
    BuildContext context,
    SetupState state,
    SetupCubit cubit,
  ) => [
    for (final invitation in state.invitations)
      DfCard(
        child: Row(
          spacing: Space.md,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(invitation.practiceName, style: context.type.titleSmall),
                  Text(
                    context.l10n.roleName(invitation.role),
                    style: context.type.bodySmall,
                  ),
                ],
              ),
            ),
            DfButton(
              label: context.l10n.join,
              busy: state.busy,
              onPressed: () => cubit.join(invitation),
            ),
          ],
        ),
      ),
  ];

  static List<Widget> _practice(
    BuildContext context,
    SetupState state,
    SetupCubit cubit,
  ) {
    final draft = state.draft;
    return [
      _RequiredField(
        label: context.l10n.practiceName,
        value: draft.name,
        tried: state.tried,
        onChanged: (name) => cubit.edit(cubit.state.draft.copyWith(name: name)),
      ),
      DfSelect<PracticeType>(
        label: context.l10n.practiceType,
        value: draft.type,
        options: {
          for (final type in PracticeType.values)
            type: context.l10n.practiceTypeName(type),
        },
        onChanged: (type) => cubit.edit(draft.copyWith(type: type)),
      ),
      DfSelect<String>(
        label: context.l10n.region,
        value: draft.region,
        options: {for (final region in PracticeDraft.regions) region: region},
        onChanged: (region) => cubit.edit(draft.copyWith(region: region)),
      ),
    ];
  }

  static List<Widget> _dentist(
    BuildContext context,
    SetupState state,
    SetupCubit cubit,
  ) {
    final draft = state.draft;
    return [
      _RequiredField(
        label: context.l10n.displayName,
        value: draft.displayName,
        tried: state.tried,
        onChanged: (name) =>
            cubit.edit(cubit.state.draft.copyWith(displayName: name)),
      ),
      _RequiredField(
        label: context.l10n.licenseNumber,
        value: draft.licenseNumber,
        tried: state.tried,
        onChanged: (number) =>
            cubit.edit(cubit.state.draft.copyWith(licenseNumber: number)),
      ),
      DfChips<String>(
        label: context.l10n.specialty,
        value: draft.specialty,
        options: {
          for (final code in PracticeDraft.specialties)
            code: context.l10n.specialtyName(code),
        },
        onChanged: (code) => cubit.edit(draft.copyWith(specialty: code)),
      ),
    ];
  }

  static List<Widget> _information(
    BuildContext context,
    SetupState state,
    SetupCubit cubit,
  ) {
    final l10n = context.l10n;
    final draft = state.draft;
    return [
      _RequiredField(
        label: l10n.address,
        value: draft.address,
        tried: state.tried,
        onChanged: (address) =>
            cubit.edit(cubit.state.draft.copyWith(address: address)),
      ),
      _RequiredField(
        label: l10n.practicePhone,
        value: draft.phone,
        tried: state.tried,
        keyboardType: TextInputType.phone,
        textDirection: TextDirection.ltr,
        onChanged: (phone) =>
            cubit.edit(cubit.state.draft.copyWith(phone: phone)),
      ),
      DfTextField(
        label: l10n.taxId,
        initialValue: draft.taxId,
        hint: l10n.taxIdHint,
        onChanged: (taxId) =>
            cubit.edit(cubit.state.draft.copyWith(taxId: taxId)),
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Space.sm,
        children: [
          Text(l10n.usualHours, style: context.type.labelMedium),
          DfCard(
            padding: const EdgeInsets.symmetric(horizontal: Space.lg),
            child: Column(
              children: [
                for (final (day, hours, last) in [
                  (l10n.mondayToFriday, '08:30 – 17:30', false),
                  (l10n.saturday, '08:30 – 13:00', false),
                  (l10n.sunday, l10n.closed, true),
                ])
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: Space.md),
                    decoration: last
                        ? null
                        : BoxDecoration(
                            border: Border(
                              bottom: BorderSide(color: context.colors.line),
                            ),
                          ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(day, style: context.type.bodySmall),
                        ),
                        Text(
                          hours,
                          textDirection: hours == l10n.closed
                              ? null
                              : TextDirection.ltr,
                          style: context.type.labelMedium,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ];
  }

  static List<Widget> _team(
    BuildContext context,
    SetupState state,
    SetupCubit cubit,
  ) => [
    _InviteForm(busy: state.busy, onInvite: cubit.invite),
    if (state.invited.isNotEmpty) ...[
      DfCard(
        child: Column(
          spacing: Space.md,
          children: [
            for (final (email, role) in state.invited)
              Row(
                spacing: Space.sm,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(email, style: context.type.titleSmall),
                        Text(
                          context.l10n.roleName(role),
                          style: context.type.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  DfBadge(
                    label: context.l10n.inviteReady,
                    icon: DfIcons.mail,
                    tone: DfTone.attention,
                  ),
                ],
              ),
          ],
        ),
      ),
      DfAlert(icon: DfIcons.mail, title: context.l10n.inviteHelp),
    ],
  ];
}

class _RequiredField extends StatelessWidget {
  const _RequiredField({
    required this.label,
    required this.value,
    required this.tried,
    required this.onChanged,
    this.keyboardType,
    this.textDirection,
  });

  final String label;
  final String value;
  final bool tried;
  final ValueChanged<String> onChanged;
  final TextInputType? keyboardType;
  final TextDirection? textDirection;

  @override
  Widget build(BuildContext context) => DfTextField(
    label: label,
    initialValue: value,
    isRequired: true,
    keyboardType: keyboardType,
    textDirection: textDirection,
    textInputAction: TextInputAction.next,
    error: tried && !Validators.notBlank(value)
        ? context.l10n.fieldRequired
        : null,
    onChanged: onChanged,
  );
}

class _Progress extends StatelessWidget {
  const _Progress({required this.step});

  static const _total = 5;

  final int step;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: Space.sm,
    children: [
      Text(context.l10n.stepOf(step, _total), style: context.type.bodySmall),
      ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: LinearProgressIndicator(
          value: step / _total,
          minHeight: 5,
          color: context.colors.accent,
          backgroundColor: context.colors.quiet,
        ),
      ),
    ],
  );
}

class _InviteForm extends StatefulWidget {
  const _InviteForm({required this.busy, required this.onInvite});

  final bool busy;
  final void Function(String email, PracticeRole role) onInvite;

  @override
  State<_InviteForm> createState() => _InviteFormState();
}

class _InviteFormState extends State<_InviteForm> {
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

class _Done extends StatelessWidget {
  const _Done();

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.colors.sidebar,
    body: Stack(
      children: [
        const BrandWatermark(left: 45, top: 90, size: 300, mint: true),
        SafeArea(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 36),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 14,
                  children: [
                    Text(
                      context.l10n.setupDoneTitle,
                      style: context.type.displaySmall!.copyWith(
                        color: OnNavy.text,
                      ),
                    ),
                    Text(
                      context.l10n.setupDoneBody,
                      style: context.type.bodyLarge!.copyWith(
                        color: OnNavy.idle,
                      ),
                    ),
                    DfButton(
                      label: context.l10n.openDashboard,
                      size: DfButtonSize.large,
                      kind: DfButtonKind.consultation,
                      onPressed: () => context.go(Routes.home),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
