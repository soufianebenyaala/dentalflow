import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/features/appointments/presentation/cubit/appointment_form_cubit.dart';
import 'package:dentalflow/features/appointments/presentation/widgets/appointment_details.dart';
import 'package:dentalflow/features/appointments/presentation/widgets/appointment_form.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class AppointmentPage extends StatelessWidget {
  const AppointmentPage({
    super.key,
    required this.createForm,
    required this.now,
  });

  final CreateAppointmentForm createForm;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) => DfPage(
    title: context.l10n.appointment,
    parent: (
      label: context.l10n.navAgenda,
      current: context.l10n.appointment,
      onOpen: () => context.go(Routes.agenda),
    ),
    child: Align(
      alignment: AlignmentDirectional.topStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: AppointmentDetails(createForm: createForm, now: now),
      ),
    ),
  );
}

/// The form over the whole screen.
class AppointmentFormPage extends StatelessWidget {
  const AppointmentFormPage({super.key});

  @override
  Widget build(BuildContext context) {
    final AppointmentFormState(:isNew, :draft) = context
        .watch<AppointmentFormCubit>()
        .state;
    final l10n = context.l10n;
    final title = isNew ? l10n.newAppointment : l10n.editAppointment;
    return Scaffold(
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: BlocListener<AppointmentFormCubit, AppointmentFormState>(
              listenWhen: (_, state) =>
                  state.status == AppointmentFormStatus.saved,
              listener: (context, state) {
                showDfToast(context, l10n.appointmentSaved);
                context.go(Routes.appointment(state.draft.id));
              },
              child: DfPage(
                title: title,
                scrollable: false,
                parent: (
                  label: l10n.navAgenda,
                  current: title,
                  onOpen: () => context.go(
                    isNew ? Routes.agenda : Routes.appointment(draft.id),
                  ),
                ),
                child: const AppointmentForm(fillsHeight: true),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
