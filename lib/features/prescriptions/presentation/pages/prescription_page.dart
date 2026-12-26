import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/documents/document_output.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_choice.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:dentalflow/features/prescriptions/domain/prescription.dart';
import 'package:dentalflow/features/prescriptions/presentation/cubit/prescription_editor_cubit.dart';
import 'package:dentalflow/features/prescriptions/presentation/prescription_pdf.dart';
import 'package:dentalflow/features/prescriptions/presentation/prescription_text.dart';
import 'package:dentalflow/features/prescriptions/presentation/widgets/prescription_form.dart';
import 'package:dentalflow/features/prescriptions/presentation/widgets/prescription_list.dart';
import 'package:dentalflow/features/prescriptions/presentation/widgets/prescription_paper.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Writes a prescription, shows the paper, then prints it. On desktop the paper
/// is always next to the form; on mobile it is the second step.
class PrescriptionPage extends StatefulWidget {
  const PrescriptionPage({super.key, required this.output});

  final DocumentOutput output;

  @override
  State<PrescriptionPage> createState() => _PrescriptionPageState();
}

class _PrescriptionPageState extends State<PrescriptionPage> {
  late final AppLifecycleListener _lifecycle;
  PaperSize _paper = PaperSize.a5;
  bool _previewing = false;
  bool _outputFailed = false;

  PrescriptionEditorCubit get _cubit => context.read<PrescriptionEditorCubit>();

  @override
  void initState() {
    super.initState();
    // The system may stop the application any time after this.
    _lifecycle = AppLifecycleListener(onHide: () => _cubit.save());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _send({required bool print}) async {
    final PrescriptionEditorState(:prescription, :prescriber, :patient) =
        _cubit.state;
    if (prescription == null || prescriber == null || patient == null) return;
    final text = PrescriptionText(prescription, prescriber, patient);
    final name = '${text.title} ${patient.fullName}';
    var sent = false;
    try {
      final bytes = await prescriptionPdf(text, _paper);
      sent = print
          ? await widget.output.printPdf(bytes, name)
          : await widget.output.sharePdf(bytes, name);
    } on Exception {
      sent = false;
    }
    if (mounted) setState(() => _outputFailed = !sent);
  }

  Future<void> _finalize() async {
    final l10n = context.l10n;
    final state = _cubit.state;
    // Shows what is missing.
    if (!state.prescription!.canFinalize) {
      setState(() => _previewing = false);
      await _cubit.finalize();
      return;
    }
    final conflicts = [
      for (final item in state.prescription!.written)
        if (state.conflictOf(item) case final alert?)
          (item.name, l10n.alertLabel(alert)),
    ];
    await showDfPanel<void>(
      context,
      title: l10n.finalizePrescriptionTitle,
      builder: (panel) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          for (final (name, allergy) in conflicts)
            DfAlert(
              title: l10n.contraindicatedTitle(name),
              body: l10n.contraindicatedBody(allergy),
              icon: DfIcons.warning,
              tone: DfTone.alert,
            ),
          Text(l10n.finalizePrescriptionBody, style: context.type.bodyMedium),
          DfButton(
            label: conflicts.isEmpty ? l10n.finalize : l10n.prescribeAnyway,
            icon: DfIcons.lock,
            kind: conflicts.isEmpty
                ? DfButtonKind.primary
                : DfButtonKind.destructive,
            size: DfButtonSize.large,
            onPressed: () async {
              Navigator.pop(panel);
              if (await _cubit.finalize() && mounted) {
                showDfToast(context, l10n.prescriptionFinalized);
              }
            },
          ),
          DfButton(
            label: l10n.keepWriting,
            kind: DfButtonKind.secondary,
            size: DfButtonSize.large,
            onPressed: () => Navigator.pop(panel),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<PrescriptionEditorCubit>().state;
    final prescription = state.prescription;
    final parent = (
      label: l10n.navPrescriptions,
      current: state.patient?.fullName ?? l10n.prescription,
      onOpen: () => context.go(Routes.prescriptions),
    );
    if (prescription == null ||
        state.status == PrescriptionEditorStatus.missing) {
      return DfPage(
        title: l10n.prescription,
        parent: parent,
        child: state.status == PrescriptionEditorStatus.loading
            ? DfListSkeleton(label: l10n.openingData)
            : DfMessageState(
                icon: DfIcons.search,
                title: l10n.prescriptionMissing,
                body: l10n.prescriptionMissingBody,
              ),
      );
    }
    return BlocListener<PrescriptionEditorCubit, PrescriptionEditorState>(
      listenWhen: (before, state) =>
          before.status != state.status &&
          state.status == PrescriptionEditorStatus.deleted,
      listener: (context, _) {
        showDfToast(context, l10n.draftDeleted);
        context.go(Routes.prescriptions);
      },
      child: Breakpoint.isDesktop(context)
          ? _desktop(state, prescription, parent)
          : _mobile(state, prescription, parent),
    );
  }

  Widget _paperView(PrescriptionEditorState state, Prescription prescription) {
    final l10n = context.l10n;
    final (prescriber, patient) = (state.prescriber, state.patient);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        if (_outputFailed)
          DfAlert(
            title: l10n.printFailed,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          ),
        if (state.saveFailed && prescription.isFinalized)
          DfAlert(
            title: l10n.errorStorage,
            icon: DfIcons.warning,
            tone: DfTone.alert,
          ),
        if (!prescription.isFinalized)
          DfSegments<PrescriptionLanguage>(
            value: prescription.language,
            options: const {
              PrescriptionLanguage.french: 'Français',
              PrescriptionLanguage.arabic: 'العربية',
            },
            onChanged: _cubit.changeLanguage,
          ),
        if (prescriber != null && patient != null)
          PrescriptionPaper(PrescriptionText(prescription, prescriber, patient))
        else
          DfListSkeleton(label: l10n.openingData),
        Row(
          spacing: Space.md,
          children: [
            Expanded(
              child: Text(l10n.readyToPrint, style: context.type.bodySmall),
            ),
            SizedBox(
              width: 140,
              child: DfSegments<PaperSize>(
                value: _paper,
                options: {
                  for (final paper in PaperSize.values) paper: paper.label,
                },
                onChanged: (paper) => setState(() => _paper = paper),
              ),
            ),
          ],
        ),
        if (prescription.isFinalized)
          DfAlert(
            title: l10n.finalized,
            body: l10n.prescriptionLocked,
            icon: DfIcons.lock,
            tone: DfTone.positive,
          ),
      ],
    );
  }

  Widget _delete() => DfIconButton(
    icon: DfIcons.trash,
    label: context.l10n.deleteDraft,
    color: context.colors.secondary,
    onPressed: () => showDfPanel<void>(
      context,
      title: context.l10n.deleteDraftTitle,
      builder: (panel) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          DfButton(
            label: panel.l10n.deleteDraft,
            kind: DfButtonKind.destructive,
            size: DfButtonSize.large,
            onPressed: () {
              Navigator.pop(panel);
              _cubit.deleteDraft();
            },
          ),
          DfButton(
            label: panel.l10n.keepWriting,
            kind: DfButtonKind.secondary,
            size: DfButtonSize.large,
            onPressed: () => Navigator.pop(panel),
          ),
        ],
      ),
    ),
  );

  void _duplicate() =>
      context.go(Routes.newPrescription(copyOf: _cubit.state.prescription!.id));

  Widget _mobile(
    PrescriptionEditorState state,
    Prescription prescription,
    DfPageParent parent,
  ) {
    final l10n = context.l10n;
    final paper = _previewing || prescription.isFinalized;
    return DfPage(
      title: paper ? l10n.prescription : l10n.newPrescription,
      subtitle: state.patient?.fullName,
      scrollable: false,
      parent: paper && !prescription.isFinalized
          ? (
              label: parent.label,
              current: parent.current,
              onOpen: () => setState(() => _previewing = false),
            )
          : parent,
      actions: [
        if (paper)
          DfIconButton(
            icon: DfIcons.printer,
            label: l10n.print,
            outlined: true,
            onPressed: () => _send(print: true),
          )
        else
          _delete(),
      ],
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              key: ValueKey(paper),
              padding: const EdgeInsets.only(bottom: Space.xl),
              child: paper
                  ? _paperView(state, prescription)
                  : const PrescriptionForm(),
            ),
          ),
          Row(
            spacing: 10,
            children: [
              if (paper)
                DfButton(
                  label: l10n.pdf,
                  icon: DfIcons.download,
                  kind: DfButtonKind.secondary,
                  size: DfButtonSize.large,
                  onPressed: () => _send(print: false),
                ),
              Expanded(
                child: DfButton(
                  label: !paper
                      ? l10n.preview
                      : prescription.isFinalized
                      ? l10n.duplicate
                      : l10n.finalize,
                  icon: !paper
                      ? DfIcons.eye
                      : prescription.isFinalized
                      ? DfIcons.plus
                      : DfIcons.lock,
                  size: DfButtonSize.large,
                  expand: true,
                  onPressed: !paper
                      ? () => setState(() => _previewing = true)
                      : prescription.isFinalized
                      ? _duplicate
                      : _finalize,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _desktop(
    PrescriptionEditorState state,
    Prescription prescription,
    DfPageParent parent,
  ) {
    final l10n = context.l10n;
    return DfPage(
      title: l10n.navPrescriptions,
      parent: parent,
      actions: [
        if (!prescription.isFinalized) _delete(),
        DfButton(
          label: l10n.pdf,
          icon: DfIcons.download,
          kind: DfButtonKind.secondary,
          onPressed: () => _send(print: false),
        ),
        DfButton(
          label: l10n.print,
          icon: DfIcons.printer,
          kind: DfButtonKind.secondary,
          onPressed: () => _send(print: true),
        ),
        if (prescription.isFinalized)
          DfButton(
            label: l10n.duplicate,
            icon: DfIcons.plus,
            onPressed: _duplicate,
          )
        else
          DfButton(
            label: l10n.finalize,
            icon: DfIcons.lock,
            onPressed: _finalize,
          ),
      ],
      child: LayoutBuilder(
        builder: (context, box) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Space.xl,
          children: [
            if (box.maxWidth >= 1080)
              SizedBox(
                width: 280,
                child: PrescriptionList(selectedId: prescription.id),
              ),
            if (!prescription.isFinalized)
              const Expanded(flex: 5, child: PrescriptionForm()),
            Expanded(
              flex: 4,
              child: Align(
                alignment: AlignmentDirectional.topStart,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: _paperView(state, prescription),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
