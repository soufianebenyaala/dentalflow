import 'dart:async';

import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/medical_records/domain/consultation.dart';
import 'package:dentalflow/features/medical_records/presentation/consultation_labels.dart';
import 'package:dentalflow/features/medical_records/presentation/cubit/consultation_changes_cubit.dart';
import 'package:dentalflow/features/medical_records/presentation/cubit/consultation_editor_cubit.dart';
import 'package:dentalflow/features/medical_records/presentation/cubit/patient_consultations_cubit.dart';
import 'package:dentalflow/features/medical_records/presentation/widgets/consultation_changes.dart';
import 'package:dentalflow/features/medical_records/presentation/widgets/consultation_form.dart';
import 'package:dentalflow/features/medical_records/presentation/widgets/consultation_list.dart';
import 'package:dentalflow/features/medical_records/presentation/widgets/consultation_text.dart';
import 'package:dentalflow/features/patients/domain/patient.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:dentalflow/features/patients/presentation/widgets/patient_facts.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// One consultation: the form of a draft, or the text of a finalized one.
class ConsultationPage extends StatefulWidget {
  const ConsultationPage({
    super.key,
    required this.createList,
    required this.createChanges,
    required this.careToDo,
    required this.now,
  });

  final PatientConsultationsCubit Function(String patientId) createList;
  final ConsultationChangesCubit Function(String consultationId) createChanges;
  final CareToDoOf careToDo;
  final DateTime Function() now;

  @override
  State<ConsultationPage> createState() => _ConsultationPageState();
}

class _ConsultationPageState extends State<ConsultationPage> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // The system may stop the application any time after this.
    _lifecycle = AppLifecycleListener(
      onHide: () => context.read<ConsultationEditorCubit>().save(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final editor = context.watch<ConsultationEditorCubit>().state;
    final consultation = editor.consultation;
    if (consultation == null) {
      return DfPage(
        title: l10n.timelineConsultation,
        scrollable: false,
        parent: (
          label: l10n.navClinicalRecords,
          current: l10n.timelineConsultation,
          onOpen: () => context.go(Routes.clinical),
        ),
        child: editor.status == ConsultationEditorStatus.loading
            ? Align(
                alignment: Alignment.topCenter,
                child: DfListSkeleton(label: l10n.openingData),
              )
            : DfMessageState(
                icon: DfIcons.stethoscope,
                title: l10n.consultationMissingTitle,
                body: l10n.consultationMissingBody,
              ),
      );
    }
    final desktop = Breakpoint.isDesktop(context);
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => widget.createList(consultation.patientId)),
        BlocProvider(
          // Asked when they are shown: at once on desktop.
          create: (_) {
            final changes = widget.createChanges(consultation.id);
            if (desktop) unawaited(changes.load());
            return changes;
          },
        ),
      ],
      child: BlocListener<ConsultationEditorCubit, ConsultationEditorState>(
        listenWhen: (before, state) => before.status != state.status,
        listener: (context, state) {
          final message = switch (state.status) {
            ConsultationEditorStatus.finalized => l10n.consultationFinalized,
            ConsultationEditorStatus.deleted => l10n.draftDeleted,
            _ => null,
          };
          if (message == null) return;
          showDfToast(context, message);
          context.go(Routes.clinicalHistory(consultation.patientId));
        },
        child: LayoutBuilder(
          builder: (context, box) => desktop
              ? _Desktop(
                  now: widget.now,
                  careToDo: widget.careToDo,
                  wide: box.maxWidth >= 1100,
                )
              : _Mobile(widget.careToDo),
        ),
      ),
    );
  }
}

DfPageParent _parent(BuildContext context, String patientId, String? name) => (
  label: name ?? context.l10n.navClinicalRecords,
  current: context.l10n.timelineConsultation,
  onOpen: () => context.go(Routes.clinicalHistory(patientId)),
);

/// "enregistré à 10:41"
String _savedText(AppLocalizations l10n, ConsultationEditorState state) {
  if (state.saving) return l10n.saving;
  return switch (state.consultation!.savedAt) {
    final at? => l10n.savedAtTime(l10n.timeOf(at)),
    null => l10n.notSavedYet,
  };
}

class _Mobile extends StatelessWidget {
  const _Mobile(this.careToDo);

  final CareToDoOf careToDo;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<ConsultationEditorCubit>().state;
    final consultation = state.consultation!;
    final patient = context.watch<PatientConsultationsCubit>().state.patient;
    final name = patient?.fullName ?? consultation.patientName;
    return DfPage(
      title: l10n.timelineConsultation,
      subtitle: [
        if (name.isNotEmpty) name,
        if (!consultation.isFinalized) _savedText(l10n, state),
      ].join(l10n.listSeparator),
      scrollable: false,
      parent: _parent(context, consultation.patientId, name),
      actions: [
        if (consultation.savedAt != null)
          DfIconButton(
            icon: DfIcons.clock,
            label: l10n.changesTitle,
            onPressed: () => _showChanges(context),
          ),
        if (!consultation.isFinalized) const _DeleteButton(),
      ],
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: Space.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 18,
                children: [
                  if (patient != null) _Allergies(patient),
                  if (consultation.isFinalized)
                    _Reading(consultation)
                  else
                    ConsultationForm(careToDo: careToDo),
                ],
              ),
            ),
          ),
          Row(
            spacing: 10,
            children: consultation.isFinalized
                ? [Expanded(child: _CorrectButton(consultation, large: true))]
                : const [
                    _KeepButton(large: true),
                    Expanded(child: _FinalizeButton(large: true)),
                  ],
          ),
        ],
      ),
    );
  }

  Future<void> _showChanges(BuildContext context) {
    final cubit = context.read<ConsultationChangesCubit>()..load();
    return showDfPanel<void>(
      context,
      title: context.l10n.changesTitle,
      builder: (_) =>
          BlocProvider.value(value: cubit, child: const ConsultationChanges()),
    );
  }
}

class _Desktop extends StatelessWidget {
  const _Desktop({
    required this.now,
    required this.careToDo,
    required this.wide,
  });

  final CareToDoOf careToDo;

  final DateTime Function() now;

  /// Room for the changes on the side.
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<ConsultationEditorCubit>().state;
    final consultation = state.consultation!;
    final patient = context.watch<PatientConsultationsCubit>().state.patient;
    final changes = DfCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          Text(l10n.changesTitle, style: context.type.titleMedium),
          if (consultation.savedAt == null)
            Text(l10n.changesNone, style: context.type.bodySmall)
          else
            const ConsultationChanges(),
        ],
      ),
    );
    return DfPage(
      title: l10n.navClinicalRecords,
      parent: _parent(context, consultation.patientId, patient?.fullName),
      actions: consultation.isFinalized
          ? [_CorrectButton(consultation)]
          : const [_DeleteButton(), _KeepButton(), _FinalizeButton()],
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 18,
        children: [
          SizedBox(
            width: 254,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.md,
              children: [
                if (patient != null)
                  DfCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: Space.md,
                      children: [
                        _Person(patient, today: now()),
                        _Allergies(patient),
                      ],
                    ),
                  ),
                Text(l10n.consultations, style: context.type.titleSmall),
                ConsultationList(
                  patientId: consultation.patientId,
                  selectedId: consultation.id,
                  brief: true,
                ),
              ],
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 18,
              children: [
                DfCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 18,
                    children: [
                      Row(
                        spacing: Space.md,
                        children: [
                          Expanded(
                            child: Text(
                              l10n.consultationOf(
                                Dates.dayMonth(
                                  consultation.consultedAt,
                                  l10n.localeName,
                                ),
                              ),
                              style: context.type.titleMedium,
                            ),
                          ),
                          if (!consultation.isFinalized)
                            Text(
                              _savedText(l10n, state),
                              style: context.type.bodySmall,
                            ),
                          ConsultationBadge(consultation),
                        ],
                      ),
                      if (consultation.isFinalized)
                        _Reading(consultation)
                      else
                        ConsultationForm(careToDo: careToDo, wide: true),
                    ],
                  ),
                ),
                if (!wide) changes,
              ],
            ),
          ),
          if (wide) SizedBox(width: 268, child: changes),
        ],
      ),
    );
  }
}

class _Person extends StatelessWidget {
  const _Person(this.patient, {required this.today});

  final Patient patient;
  final DateTime today;

  @override
  Widget build(BuildContext context) => Row(
    spacing: Space.md,
    children: [
      DfInitials(patient.fullName, size: 42),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              patient.fullName,
              style: context.type.titleSmall!.copyWith(
                color: context.colors.text,
              ),
            ),
            if (patient.ageOn(today) case final age?)
              Text(context.l10n.ageYears(age), style: context.type.bodySmall),
          ],
        ),
      ),
    ],
  );
}

class _Allergies extends StatelessWidget {
  const _Allergies(this.patient);

  final Patient patient;

  @override
  Widget build(BuildContext context) => PatientAlerts(patient);
}

class _Reading extends StatelessWidget {
  const _Reading(this.consultation);

  final Consultation consultation;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        Text(
          [
            Dates.long(consultation.consultedAt, l10n.localeName),
            consultation.dentistName,
          ].join(l10n.listSeparator),
          style: context.type.bodySmall,
        ),
        ConsultationText(consultation),
        const PrescribeButton(),
        DfAlert(
          title: l10n.finalized,
          body: l10n.consultationLocked,
          icon: DfIcons.lock,
          tone: DfTone.positive,
        ),
      ],
    );
  }
}

DfButtonSize _size({required bool large}) =>
    large ? DfButtonSize.large : DfButtonSize.medium;

class _CorrectButton extends StatelessWidget {
  const _CorrectButton(this.consultation, {this.large = false});

  final Consultation consultation;
  final bool large;

  @override
  Widget build(BuildContext context) => DfButton(
    label: context.l10n.correct,
    icon: DfIcons.edit,
    size: _size(large: large),
    onPressed: () =>
        context.go(Routes.newConsultation(amendsId: consultation.id)),
  );
}

class _KeepButton extends StatelessWidget {
  const _KeepButton({this.large = false});

  final bool large;

  @override
  Widget build(BuildContext context) => DfButton(
    label: large ? context.l10n.draft : context.l10n.keepDraft,
    kind: DfButtonKind.secondary,
    size: _size(large: large),
    onPressed: () async {
      final cubit = context.read<ConsultationEditorCubit>();
      await cubit.save();
      if (!context.mounted || cubit.state.saveFailed) return;
      showDfToast(context, context.l10n.draftKept);
      context.go(Routes.clinicalHistory(cubit.state.consultation!.patientId));
    },
  );
}

class _FinalizeButton extends StatelessWidget {
  const _FinalizeButton({this.large = false});

  final bool large;

  @override
  Widget build(BuildContext context) => DfButton(
    label: context.l10n.finalize,
    icon: DfIcons.lock,
    expand: large,
    size: _size(large: large),
    onPressed: () {
      final cubit = context.read<ConsultationEditorCubit>();
      // Shows the missing diagnosis instead of asking.
      if (!cubit.state.consultation!.canFinalize) {
        cubit.finalize();
        return;
      }
      _confirm(
        context,
        title: context.l10n.finalizeTitle,
        body: context.l10n.finalizeBody,
        action: context.l10n.finalize,
        kind: DfButtonKind.primary,
        onConfirmed: cubit.finalize,
      );
    },
  );
}

class _DeleteButton extends StatelessWidget {
  const _DeleteButton();

  @override
  Widget build(BuildContext context) => DfIconButton(
    icon: DfIcons.trash,
    label: context.l10n.deleteDraft,
    onPressed: () => _confirm(
      context,
      title: context.l10n.deleteDraftTitle,
      body: context.l10n.deleteDraftBody,
      action: context.l10n.deleteDraft,
      kind: DfButtonKind.destructive,
      onConfirmed: context.read<ConsultationEditorCubit>().deleteDraft,
    ),
  );
}

void _confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
  required DfButtonKind kind,
  required VoidCallback onConfirmed,
}) => showDfPanel<void>(
  context,
  title: title,
  builder: (panel) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Space.md,
    children: [
      Text(body, style: context.type.bodyMedium),
      const SizedBox(height: Space.sm),
      DfButton(
        label: action,
        kind: kind,
        size: DfButtonSize.large,
        onPressed: () {
          Navigator.pop(panel);
          onConfirmed();
        },
      ),
      DfButton(
        label: context.l10n.keepWriting,
        kind: DfButtonKind.secondary,
        size: DfButtonSize.large,
        onPressed: () => Navigator.pop(panel),
      ),
    ],
  ),
);
