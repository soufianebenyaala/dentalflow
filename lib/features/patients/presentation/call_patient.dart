import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/core/utils/phone_call.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:material_ui/material_ui.dart';

/// Calls the number, or shows it where nothing can call.
Future<void> callPatient(BuildContext context, String number) async {
  final opened = await callPhone(number);
  if (opened || !context.mounted) return;
  showDfToast(context, context.l10n.callUnavailable(isolateLtr(number)));
}
