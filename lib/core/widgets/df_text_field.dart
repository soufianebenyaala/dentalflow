import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Label above, control, then help or error below, as in the "Fields and
/// validation" artboard.
class DfTextField extends StatelessWidget {
  const DfTextField({
    super.key,
    required this.label,
    this.controller,
    this.initialValue,
    this.onChanged,
    this.onSubmitted,
    this.hint,
    this.help,
    this.error,
    this.isRequired = false,
    this.obscure = false,
    this.enabled = true,
    this.autofocus = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.inputFormatters,
    this.textDirection,
    this.lines = 1,
  });

  final String label;
  final TextEditingController? controller;
  final String? initialValue;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onSubmitted;
  final String? hint;
  final String? help;
  final String? error;
  final bool isRequired;
  final bool obscure;
  final bool enabled;
  final bool autofocus;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;

  /// E-mails, phones and numbers stay left to right in Arabic.
  final TextDirection? textDirection;

  /// More than one for a text area.
  final int lines;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        ExcludeSemantics(
          child: Text.rich(
            TextSpan(
              text: label,
              children: [
                if (isRequired)
                  TextSpan(
                    text: ' *',
                    style: TextStyle(color: c.onAlert),
                  ),
              ],
            ),
            style: context.type.labelMedium,
          ),
        ),
        Semantics(
          label: isRequired ? '$label, ${context.l10n.required}' : label,
          child: TextFormField(
            controller: controller,
            initialValue: initialValue,
            onChanged: onChanged,
            onFieldSubmitted: (_) => onSubmitted?.call(),
            obscureText: obscure,
            minLines: lines,
            maxLines: lines == 1 ? 1 : lines + 4,
            enabled: enabled,
            autofocus: autofocus,
            autocorrect: !obscure && keyboardType != TextInputType.emailAddress,
            enableSuggestions: !obscure,
            keyboardType: keyboardType,
            textInputAction: textInputAction,
            autofillHints: enabled ? autofillHints : null,
            inputFormatters: inputFormatters,
            textDirection: textDirection,
            style: context.type.bodyMedium,
            decoration: InputDecoration(
              hintText: hint,
              helperText: help,
              error: error == null ? null : _FieldError(error!),
            ),
          ),
        ),
      ],
    );
  }
}

class _FieldError extends StatelessWidget {
  const _FieldError(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final color = context.colors.onAlert;
    return Semantics(
      liveRegion: true,
      child: Row(
        spacing: 6,
        children: [
          DfIcon(DfIcons.warning, size: 15, color: color),
          Flexible(
            child: Text(
              message,
              style: context.type.labelMedium!.copyWith(
                fontSize: 13,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
