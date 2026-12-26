import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_choice.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_select.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_text_field.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/presentation/cubit/patient_form_cubit.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:dentalflow/features/patients/presentation/widgets/birth_date_formatter.dart';
import 'package:dentalflow/features/patients/presentation/widgets/patient_facts.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Steps, fields and actions of a patient, in a page or in a panel.
class PatientForm extends StatelessWidget {
  const PatientForm({
    super.key,
    required this.onClose,
    required this.onOpenPatient,
    this.fillsHeight = false,
  });

  final VoidCallback onClose;

  /// Opens the patient who may be the same person.
  final ValueChanged<String> onOpenPatient;

  /// In a page, the fields scroll between the steps and the actions.
  final bool fillsHeight;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<PatientFormCubit>().state;
    final l10n = context.l10n;
    if (state.status == PatientFormStatus.loading) {
      return Center(
        child: CircularProgressIndicator(semanticsLabel: l10n.openingData),
      );
    }
    if (state.status == PatientFormStatus.missing) {
      return DfMessageState(
        icon: DfIcons.patients,
        title: l10n.patientMissingTitle,
        body: l10n.patientMissingBody,
      );
    }
    final steps = DfSegments<PatientFormStep>(
      value: state.step,
      options: {
        PatientFormStep.identity: l10n.stepIdentity,
        PatientFormStep.medical: l10n.stepMedical,
        if (state.isNew) PatientFormStep.summary: l10n.stepSummary,
      },
      onChanged: context.read<PatientFormCubit>().openStep,
    );
    final fields = Column(
      // Each step has its own fields.
      key: ValueKey(state.step),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        if (state.failure != null)
          DfAlert(
            title: l10n.errorStorage,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          ),
        if (state.duplicate case final duplicate?
            when state.step != PatientFormStep.medical)
          _Duplicate(duplicate, onOpen: () => onOpenPatient(duplicate.id)),
        ...switch (state.step) {
          PatientFormStep.identity => _identity(context, state),
          PatientFormStep.medical => _medical(context, state),
          PatientFormStep.summary => _summary(context, state),
        },
      ],
    );
    final actions = _Actions(state: state, onClose: onClose);
    if (!fillsHeight) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.xl,
        children: [steps, fields, actions],
      );
    }
    return Column(
      children: [
        steps,
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: Space.xl),
            child: fields,
          ),
        ),
        actions,
      ],
    );
  }

  List<Widget> _identity(BuildContext context, PatientFormState state) {
    final l10n = context.l10n;
    final cubit = context.read<PatientFormCubit>();
    final draft = state.draft;
    String? error(String value, {required bool valid, String? invalid}) =>
        !state.tried || valid
        ? null
        : value.trim().isEmpty
        ? l10n.fieldRequired
        : invalid;
    return [
      DfTextField(
        label: l10n.patientName,
        hint: l10n.patientNameHint,
        isRequired: true,
        initialValue: draft.fullName,
        textInputAction: TextInputAction.next,
        error: error(draft.fullName, valid: draft.hasName),
        onChanged: (text) =>
            cubit.edit(cubit.state.draft.copyWith(fullName: text)),
      ),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Space.md,
        children: [
          Expanded(
            flex: 3,
            child: DfTextField(
              label: l10n.birthDate,
              hint: l10n.birthDateHint,
              isRequired: true,
              initialValue: draft.birthDate,
              keyboardType: TextInputType.datetime,
              textInputAction: TextInputAction.next,
              inputFormatters: const [BirthDateFormatter()],
              error: error(
                draft.birthDate,
                valid: cubit.hasBirthDate,
                invalid: l10n.birthDateInvalid,
              ),
              onChanged: (text) =>
                  cubit.edit(cubit.state.draft.copyWith(birthDate: text)),
            ),
          ),
          Expanded(
            flex: 2,
            child: DfSelect<Sex>(
              label: l10n.sex,
              value: draft.sex,
              hint: l10n.choose,
              options: {for (final sex in Sex.values) sex: l10n.sexName(sex)},
              onChanged: (sex) =>
                  cubit.edit(cubit.state.draft.copyWith(sex: sex)),
            ),
          ),
        ],
      ),
      DfTextField(
        label: l10n.phone,
        hint: '+216',
        isRequired: true,
        initialValue: draft.phone,
        keyboardType: TextInputType.phone,
        textInputAction: TextInputAction.next,
        textDirection: TextDirection.ltr,
        error: error(
          draft.phone,
          valid: draft.hasPhone,
          invalid: l10n.phoneInvalid,
        ),
        onChanged: (text) =>
            cubit.edit(cubit.state.draft.copyWith(phone: text)),
      ),
      DfTextField(
        label: l10n.patientEmail,
        hint: l10n.optional,
        initialValue: draft.email,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.next,
        error: error(
          draft.email,
          valid: draft.hasEmail,
          invalid: l10n.emailInvalid,
        ),
        onChanged: (text) =>
            cubit.edit(cubit.state.draft.copyWith(email: text)),
      ),
      DfTextField(
        label: l10n.address,
        hint: l10n.addressHint,
        initialValue: draft.address,
        onChanged: (text) =>
            cubit.edit(cubit.state.draft.copyWith(address: text)),
      ),
      DfSelect<Coverage>(
        label: l10n.coverage,
        value: draft.coverage,
        hint: l10n.choose,
        options: {
          for (final coverage in Coverage.values)
            coverage: l10n.coverageName(coverage),
        },
        onChanged: (coverage) =>
            cubit.edit(cubit.state.draft.copyWith(coverage: coverage)),
      ),
    ];
  }

  List<Widget> _medical(BuildContext context, PatientFormState state) {
    final l10n = context.l10n;
    final cubit = context.read<PatientFormCubit>();
    final draft = state.draft;
    return [
      DfAlert(
        title: l10n.askAllergiesTitle,
        body: l10n.askAllergiesBody,
        icon: DfIcons.warning,
        tone: DfTone.attention,
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Space.sm,
        children: [
          Text(l10n.allergies, style: context.type.labelMedium),
          Wrap(
            spacing: Space.sm,
            runSpacing: Space.sm,
            children: [
              for (final allergy in KnownAllergy.values)
                DfChip(
                  label: l10n.allergyName(allergy),
                  selected: draft.knownAllergies.contains(allergy),
                  onTap: () => cubit.edit(draft.toggleAllergy(allergy)),
                ),
              DfChip(
                label: l10n.noKnownAllergy,
                selected: draft.noKnownAllergies,
                onTap: () => cubit.edit(draft.toggleNoKnownAllergies()),
              ),
            ],
          ),
        ],
      ),
      if (!draft.noKnownAllergies)
        DfTextField(
          label: l10n.otherAllergies,
          hint: l10n.onePerLine,
          lines: 2,
          initialValue: draft.otherAllergies,
          onChanged: (text) =>
              cubit.edit(cubit.state.draft.copyWith(otherAllergies: text)),
        ),
      DfTextField(
        label: l10n.currentMedication,
        hint: l10n.onePerLine,
        lines: 3,
        initialValue: draft.medication,
        onChanged: (text) =>
            cubit.edit(cubit.state.draft.copyWith(medication: text)),
      ),
      DfTextField(
        label: l10n.medicalHistory,
        hint: l10n.onePerLine,
        lines: 3,
        initialValue: draft.conditions,
        onChanged: (text) =>
            cubit.edit(cubit.state.draft.copyWith(conditions: text)),
      ),
    ];
  }

  List<Widget> _summary(BuildContext context, PatientFormState state) {
    final l10n = context.l10n;
    final answered = state.draft.allergiesAnswered;
    return [
      DfCard(
        padding: const EdgeInsets.symmetric(horizontal: Space.lg),
        child: PatientFacts([
          (l10n.stepIdentity, l10n.summaryComplete),
          (l10n.summaryContact, l10n.summaryCompleteContact),
          (
            l10n.allergies,
            answered ? l10n.summaryFilled : l10n.summaryNotFilled,
          ),
          (l10n.summarySync, l10n.summarySyncAuto),
        ]),
      ),
      if (!answered)
        DfAlert(
          title: l10n.allergiesUnknownTitle,
          body: l10n.allergiesUnknownBody,
          icon: DfIcons.warning,
          tone: DfTone.attention,
        ),
      DfAlert(
        title: l10n.readyToSave,
        body: l10n.readyToSaveBody,
        icon: DfIcons.check,
        tone: DfTone.positive,
      ),
    ];
  }
}

class _Duplicate extends StatelessWidget {
  const _Duplicate(this.patient, {required this.onOpen});

  final Patient patient;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      DfAlert(
        title: context.l10n.duplicateTitle,
        body: context.l10n.duplicateBody(
          patient.fullName,
          isolateLtr(patient.phone ?? ''),
        ),
        icon: DfIcons.patients,
        tone: DfTone.attention,
      ),
      DfButton(
        label: context.l10n.openRecord,
        kind: DfButtonKind.ghost,
        onPressed: onOpen,
      ),
    ],
  );
}

class _Actions extends StatelessWidget {
  const _Actions({required this.state, required this.onClose});

  final PatientFormState state;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<PatientFormCubit>();
    final PatientFormState(:step, :isNew) = state;
    void save() => cubit.save(l10n.allergyNames);
    final goesBack = isNew && step != PatientFormStep.identity;
    return Row(
      spacing: Space.md,
      children: [
        Expanded(
          child: DfButton(
            label: goesBack ? l10n.back : l10n.cancel,
            kind: DfButtonKind.secondary,
            size: DfButtonSize.large,
            onPressed: goesBack
                ? () => cubit.openStep(PatientFormStep.values[step.index - 1])
                : onClose,
          ),
        ),
        Expanded(
          flex: 2,
          child: DfButton(
            label: !isNew
                ? l10n.save
                : step == PatientFormStep.summary
                ? l10n.createRecord
                : l10n.continueLabel,
            size: DfButtonSize.large,
            busy: state.status == PatientFormStatus.saving,
            onPressed: !isNew || step == PatientFormStep.summary
                ? save
                : () => cubit.openStep(PatientFormStep.values[step.index + 1]),
          ),
        ),
      ],
    );
  }
}
