import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/features/settings/presentation/cubit/practice_settings_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The fields of a section and the button that saves them together.
class SettingsForm extends StatelessWidget {
  const SettingsForm({super.key, required this.children, required this.onSave});

  final List<Widget> children;

  /// True once saved, false when the device could not write, and null when a
  /// field must be corrected first.
  final Future<bool?> Function() onSave;

  Future<void> _save(BuildContext context) async {
    final l10n = context.l10n;
    final saved = await onSave();
    if (saved == null || !context.mounted) return;
    showDfToast(context, saved ? l10n.settingsSaved : l10n.errorStorage);
  }

  @override
  Widget build(BuildContext context) {
    final button = DfButton(
      label: context.l10n.save,
      busy: context.select((PracticeSettingsCubit c) => c.state.isSaving),
      size: Breakpoint.isDesktop(context)
          ? DfButtonSize.medium
          : DfButtonSize.large,
      onPressed: () => _save(context),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        ...children,
        if (Breakpoint.isDesktop(context))
          Align(alignment: AlignmentDirectional.centerEnd, child: button)
        else
          button,
      ],
    );
  }
}

/// Two fields side by side where there is room.
class FieldPair extends StatelessWidget {
  const FieldPair(this.first, this.second, {super.key});

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => constraints.maxWidth < 480
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.lg,
            children: [first, second],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Space.md,
            children: [
              Expanded(child: first),
              Expanded(child: second),
            ],
          ),
  );
}
