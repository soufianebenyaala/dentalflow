import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_choice.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_switch.dart';
import 'package:dentalflow/features/documents/presentation/document_labels.dart';
import 'package:dentalflow/features/settings/domain/device_settings.dart';
import 'package:dentalflow/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:dentalflow/features/settings/presentation/cubit/storage_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

class AppearanceSection extends StatelessWidget {
  const AppearanceSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final settings = context.watch<SettingsCubit>().state;
    final cubit = context.read<SettingsCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.language, style: context.type.labelMedium),
        const SizedBox(height: Space.sm),
        DfSegments<AppLanguage>(
          value: AppLanguage.values.firstWhere(
            (l) => l.code == Localizations.localeOf(context).languageCode,
          ),
          onChanged: cubit.setLanguage,
          // Each language is written in itself, whatever the current one.
          options: const {
            AppLanguage.french: 'Français',
            AppLanguage.arabic: 'العربية',
            AppLanguage.english: 'English',
          },
        ),
        const SizedBox(height: Space.xl),
        Text(l10n.theme, style: context.type.labelMedium),
        const SizedBox(height: Space.sm),
        DfSegments<AppThemeChoice>(
          value: settings.theme,
          onChanged: cubit.setTheme,
          options: {
            AppThemeChoice.system: l10n.themeSystem,
            AppThemeChoice.light: l10n.themeLight,
            AppThemeChoice.dark: l10n.themeDark,
          },
        ),
      ],
    );
  }
}

/// What this device keeps, and how to make room.
class StorageSection extends StatelessWidget {
  const StorageSection({super.key});

  Future<void> _free(BuildContext context) async {
    final l10n = context.l10n;
    final done = await context.read<StorageCubit>().free();
    if (context.mounted) {
      showDfToast(context, done ? l10n.storageFreed : l10n.errorStorage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final StorageState(:storage, :isFreeing, :failed) = context
        .watch<StorageCubit>()
        .state;
    if (storage == null) {
      return failed
          ? DfAlert(
              title: l10n.errorStorage,
              icon: DfIcons.warning,
              tone: DfTone.alert,
            )
          : DfListSkeleton(label: l10n.openingData);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.lg,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.storageUsed, style: context.type.bodySmall),
            Text(
              l10n.fileSize(storage.total),
              style: context.type.headlineMedium,
            ),
          ],
        ),
        Column(
          children: [
            for (final (label, size) in [
              (l10n.storageRecords, storage.records),
              (l10n.storageXrays, storage.xrays),
              (l10n.storagePhotos, storage.photos),
              (l10n.storagePdfs, storage.pdfs),
            ])
              Container(
                padding: const EdgeInsets.symmetric(vertical: Space.md),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: context.colors.line)),
                ),
                child: Row(
                  spacing: Space.md,
                  children: [
                    Expanded(child: Text(label, style: context.type.bodySmall)),
                    Text(
                      size == 0 ? '–' : l10n.fileSize(size),
                      style: context.type.labelMedium,
                    ),
                  ],
                ),
              ),
          ],
        ),
        DfSwitch(
          label: l10n.keepFiles,
          help: l10n.keepFilesHelp,
          value: context.select((SettingsCubit c) => c.state.keepsFiles),
          onChanged: context.read<SettingsCubit>().setKeepsFiles,
        ),
        Text(
          storage.free == 0
              ? l10n.storageNothing
              : l10n.storageFreeHelp(l10n.fileSize(storage.free)),
          style: context.type.bodySmall,
        ),
        DfButton(
          label: l10n.storageFree,
          kind: DfButtonKind.secondary,
          size: DfButtonSize.large,
          busy: isFreeing,
          onPressed: storage.free == 0 ? null : () => _free(context),
        ),
      ],
    );
  }
}
