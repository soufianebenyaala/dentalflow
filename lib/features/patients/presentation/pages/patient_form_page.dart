import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/features/patients/presentation/cubit/patient_form_cubit.dart';
import 'package:dentalflow/features/patients/presentation/widgets/patient_form.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

typedef CreatePatientForm = PatientFormCubit Function(String? patientId);

/// The form over the whole screen, for mobile.
class PatientFormPage extends StatelessWidget {
  const PatientFormPage({super.key});

  @override
  Widget build(BuildContext context) {
    final PatientFormState(:isNew, :draft) = context
        .watch<PatientFormCubit>()
        .state;
    final title = isNew ? context.l10n.newPatient : context.l10n.editPatient;
    void close() =>
        context.go(isNew ? Routes.patients : Routes.patient(draft.id));
    return Scaffold(
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: BlocListener<PatientFormCubit, PatientFormState>(
              listenWhen: (_, state) => state.status == PatientFormStatus.saved,
              listener: (context, state) {
                showDfToast(context, context.l10n.patientSaved);
                context.go(Routes.patient(state.draft.id));
              },
              child: DfPage(
                title: title,
                scrollable: false,
                parent: (
                  label: context.l10n.navPatients,
                  current: title,
                  onOpen: close,
                ),
                child: PatientForm(
                  fillsHeight: true,
                  onClose: close,
                  onOpenPatient: (id) => context.go(Routes.patient(id)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The form for the layout: a panel on desktop, a page on mobile. Without
/// [patientId], a new patient.
Future<void> openPatientForm(
  BuildContext context,
  CreatePatientForm createForm, {
  required bool desktop,
  String? patientId,
}) async {
  if (!desktop) {
    return context.go(
      patientId == null ? Routes.newPatient : Routes.editPatient(patientId),
    );
  }
  final (router, l10n) = (GoRouter.of(context), context.l10n);
  await showDfPanel<void>(
    context,
    title: patientId == null ? l10n.newPatient : l10n.editPatient,
    width: 520,
    dismissible: false,
    builder: (panel) => BlocProvider(
      create: (_) => createForm(patientId),
      child: BlocListener<PatientFormCubit, PatientFormState>(
        listenWhen: (_, state) => state.status == PatientFormStatus.saved,
        listener: (_, state) {
          Navigator.pop(panel);
          router.go(Routes.patient(state.draft.id));
          if (context.mounted) showDfToast(context, l10n.patientSaved);
        },
        child: PatientForm(
          onClose: () => Navigator.pop(panel),
          onOpenPatient: (id) {
            Navigator.pop(panel);
            router.go(Routes.patient(id));
          },
        ),
      ),
    ),
  );
}
