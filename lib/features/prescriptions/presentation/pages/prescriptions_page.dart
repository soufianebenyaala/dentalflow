import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/features/prescriptions/presentation/widgets/prescription_list.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Every prescription of the practice.
class PrescriptionsPage extends StatelessWidget {
  const PrescriptionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    void create() => context.go(Routes.newPrescription());
    return DfPage(
      title: l10n.navPrescriptions,
      actions: [
        if (Breakpoint.isDesktop(context))
          DfButton(
            label: l10n.newPrescription,
            icon: DfIcons.plus,
            onPressed: create,
          )
        else
          DfIconButton(
            icon: DfIcons.plus,
            label: l10n.newPrescription,
            outlined: true,
            onPressed: create,
          ),
      ],
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: const PrescriptionList(),
        ),
      ),
    );
  }
}
