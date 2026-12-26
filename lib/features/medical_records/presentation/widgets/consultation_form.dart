import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_select.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_text_field.dart';
import 'package:dentalflow/features/medical_records/domain/consultation.dart';
import 'package:dentalflow/features/medical_records/presentation/consultation_labels.dart';
import 'package:dentalflow/features/medical_records/presentation/cubit/consultation_editor_cubit.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/cubit/access_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// What remains to do for a patient, given by the application. Choosing one
/// gives its name back.
typedef CareToDoOf = Widget Function(
  String patientId,
  ValueChanged<String> onDone,
);

/// Writes the prescription of a consultation, or opens the one already begun.
class PrescribeButton extends StatelessWidget {
  const PrescribeButton({super.key});

  @override
  Widget build(BuildContext context) {
    if (!context.watch<AccessCubit>().can(Permission.prescriptions)) {
      return const SizedBox.shrink();
    }
    return DfButton(
      label: context.l10n.prescription,
      icon: DfIcons.prescription,
      kind: DfButtonKind.secondary,
      size: DfButtonSize.narrow,
      onPressed: () async {
        final cubit = context.read<ConsultationEditorCubit>();
        await cubit.save();
        if (!context.mounted) return;
        final consultation = cubit.state.consultation!;
        context.go(
          Routes.newPrescription(
            patientId: consultation.patientId,
            // One that was never saved cannot be referred to.
            consultationId: cubit.isStored ? consultation.id : null,
          ),
        );
      },
    );
  }
}

/// The fields of a draft. [wide] adds the date and the dentist.
class ConsultationForm extends StatelessWidget {
  const ConsultationForm({
    super.key,
    required this.careToDo,
    this.wide = false,
  });

  final CareToDoOf careToDo;

  final bool wide;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<ConsultationEditorCubit>().state;
    final cubit = context.read<ConsultationEditorCubit>();
    final consultation = state.consultation!;

    Widget field(
      ConsultationField field, {
      int lines = 3,
      String? hint,
      bool isRequired = false,
      String? error,
    }) => DfTextField(
      key: ValueKey((field, state.revision)),
      label: l10n.fieldName(field),
      hint: hint,
      lines: lines,
      isRequired: isRequired,
      error: error,
      initialValue: consultation.text(field),
      onChanged: (text) =>
          cubit.edit(cubit.state.consultation!.withText(field, text)),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 18,
      children: [
        if (state.saveFailed)
          DfAlert(
            title: l10n.errorStorage,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          ),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Space.md,
            children: [
              Expanded(child: _DateField(consultation)),
              Expanded(
                child: DfSelect<String>(
                  key: ValueKey(state.revision),
                  label: l10n.dentist,
                  value:
                      state.dentists.any((d) => d.id == consultation.dentistId)
                      ? consultation.dentistId
                      : null,
                  hint: consultation.dentistName,
                  options: {
                    for (final dentist in state.dentists)
                      dentist.id: dentist.name,
                  },
                  onChanged: (id) => cubit.edit(
                    cubit.state.consultation!.copyWith(dentistId: id),
                  ),
                ),
              ),
            ],
          ),
        field(ConsultationField.symptoms),
        field(ConsultationField.examination, lines: 4),
        Row(
          spacing: Space.sm,
          children: [
            Expanded(
              child: DfButton(
                label: l10n.quickPhrases,
                icon: DfIcons.plus,
                kind: DfButtonKind.secondary,
                size: DfButtonSize.narrow,
                expand: true,
                onPressed: () => _choosePhrase(context),
              ),
            ),
            if (context.watch<AccessCubit>().can(Permission.odontogram))
              Expanded(
                child: DfButton(
                  label: l10n.navOdontogram,
                  icon: DfIcons.tooth,
                  kind: DfButtonKind.secondary,
                  size: DfButtonSize.narrow,
                  expand: true,
                  onPressed: () => _openChart(context),
                ),
              ),
          ],
        ),
        field(
          ConsultationField.diagnosis,
          lines: 2,
          isRequired: true,
          error: state.tried && !consultation.canFinalize
              ? l10n.fieldRequired
              : null,
        ),
        field(
          ConsultationField.procedures,
          lines: 2,
          hint: l10n.proceduresHint,
        ),
        if (context.watch<AccessCubit>().can(Permission.odontogram))
          DfButton(
            label: l10n.fromPlan,
            icon: DfIcons.star,
            kind: DfButtonKind.secondary,
            size: DfButtonSize.narrow,
            onPressed: () => _chooseCare(context),
          ),
        const PrescribeButton(),
        field(ConsultationField.notes, hint: l10n.writeFreely),
        DfChips<NextVisit?>(
          label: l10n.nextCheck,
          value: consultation.nextVisit,
          options: {
            for (final visit in NextVisit.values)
              visit: l10n.nextVisitName(visit),
          },
          onChanged: (visit) =>
              cubit.edit(cubit.state.consultation!.copyWith(nextVisit: visit)),
        ),
      ],
    );
  }

  /// The way back leads to this consultation, so it is saved first.
  Future<void> _openChart(BuildContext context) async {
    final cubit = context.read<ConsultationEditorCubit>();
    final here = GoRouterState.of(context).uri.toString();
    await cubit.save();
    if (!context.mounted) return;
    final consultation = cubit.state.consultation!;
    context.go(
      Routes.odontogramOf(
        consultation.patientId,
        from: consultation.savedAt == null
            ? here
            : Routes.consultation(consultation.id),
      ),
    );
  }

  Future<void> _chooseCare(BuildContext context) {
    final cubit = context.read<ConsultationEditorCubit>();
    return showDfPanel<void>(
      context,
      title: context.l10n.fromPlan,
      builder: (panel) => careToDo(cubit.state.consultation!.patientId, (name) {
        cubit.addPhrase(ConsultationField.procedures, '$name.');
        if (panel.mounted) Navigator.pop(panel);
      }),
    );
  }

  Future<void> _choosePhrase(BuildContext context) => showDfPanel<void>(
    context,
    title: context.l10n.quickPhrases,
    builder: (panel) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.sm,
      children: [
        for (final phrase in context.l10n.examinationPhrases)
          DfButton(
            label: phrase,
            kind: DfButtonKind.secondary,
            onPressed: () {
              Navigator.pop(panel);
              context.read<ConsultationEditorCubit>().addPhrase(
                ConsultationField.examination,
                phrase,
              );
            },
          ),
      ],
    ),
  );
}

class _DateField extends StatelessWidget {
  const _DateField(this.consultation);

  final Consultation consultation;

  Future<void> _choose(BuildContext context) async {
    final cubit = context.read<ConsultationEditorCubit>();
    final at = consultation.consultedAt;
    final chosen = await showDatePicker(
      context: context,
      initialDate: DateTime(at.year, at.month, at.day),
      firstDate: DateTime(at.year - 5),
      // Something that did not happen yet cannot be documented.
      lastDate: cubit.today,
    );
    if (chosen == null || cubit.isClosed) return;
    cubit.edit(
      cubit.state.consultation!.copyWith(
        consultedAt: DateTime.utc(
          chosen.year,
          chosen.month,
          chosen.day,
          at.hour,
          at.minute,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: [
      Text(context.l10n.consultationDate, style: context.type.labelMedium),
      InkWell(
        borderRadius: BorderRadius.circular(Corner.control),
        onTap: () => _choose(context),
        child: InputDecorator(
          decoration: const InputDecoration(),
          child: Text(
            Dates.long(consultation.consultedAt, context.l10n.localeName),
            style: context.type.bodyMedium,
          ),
        ),
      ),
    ],
  );
}
