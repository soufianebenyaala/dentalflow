import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/core/widgets/df_text_field.dart';
import 'package:dentalflow/features/authentication/domain/local_code.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class CodeField extends StatelessWidget {
  const CodeField({
    super.key,
    required this.controller,
    this.autofocus = false,
    this.help,
    this.error,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final bool autofocus;
  final String? help;
  final String? error;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) => DfTextField(
    label: context.l10n.localCode,
    controller: controller,
    autofocus: autofocus,
    obscure: true,
    help: help,
    error: error,
    keyboardType: TextInputType.number,
    textDirection: TextDirection.ltr,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(LocalCodeRules.length),
    ],
    onSubmitted: onSubmitted,
  );
}
