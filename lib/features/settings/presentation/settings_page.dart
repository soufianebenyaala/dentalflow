import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/features/authentication/presentation/widgets/account_section.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/cubit/access_cubit.dart';
import 'package:dentalflow/features/settings/presentation/cubit/practice_settings_cubit.dart';
import 'package:dentalflow/features/settings/presentation/settings_section.dart';
import 'package:dentalflow/features/settings/presentation/widgets/device_sections.dart';
import 'package:dentalflow/features/settings/presentation/widgets/hours_form.dart';
import 'package:dentalflow/features/settings/presentation/widgets/practice_forms.dart';
import 'package:dentalflow/features/settings/presentation/widgets/security_section.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The list of the sections, or one of them. A desktop shows both.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, this.section});

  final SettingsSection? section;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final manages = context.watch<AccessCubit>().can(Permission.teamSettings);
    final sections = [
      for (final section in SettingsSection.values)
        if (manages || !section.ofPractice) section,
    ];
    final wanted = sections.contains(section) ? section : null;
    if (Breakpoint.isDesktop(context)) {
      final shown = wanted ?? sections.first;
      return DfPage(
        title: l10n.navSettings,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Space.xl,
          children: [
            SizedBox(
              width: 230,
              child: _SideList(sections, shown, manages: manages),
            ),
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.topStart,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860),
                  child: _Section(shown),
                ),
              ),
            ),
          ],
        ),
      );
    }
    if (wanted == null) return _list(context, sections, manages: manages);
    return BackTo(
      () => context.go(Routes.settings),
      child: DfPage(
        title: _titleOf(context, wanted),
        parent: (
          label: l10n.navSettings,
          current: _titleOf(context, wanted),
          onOpen: () => context.go(Routes.settings),
        ),
        child: _Section(wanted),
      ),
    );
  }

  Widget _list(
    BuildContext context,
    List<SettingsSection> sections, {
    required bool manages,
  }) {
    final l10n = context.l10n;
    Widget group(String title, List<(DfIcons, String, String)> rows) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.sm,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: context.type.titleMedium),
        ),
        DfCard(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.lg,
            vertical: 2,
          ),
          child: Column(
            children: [
              for (final (index, (icon, label, route)) in rows.indexed)
                DfListRow(
                  icon: icon,
                  title: label,
                  last: index == rows.length - 1,
                  onTap: () => context.go(route),
                ),
            ],
          ),
        ),
      ],
    );
    List<(DfIcons, String, String)> rowsOf({required bool ofPractice}) => [
      for (final section in sections)
        if (section.ofPractice == ofPractice)
          (
            section.icon,
            _titleOf(context, section),
            Routes.settingsOf(section.name),
          ),
    ];
    return DfPage(
      title: l10n.navSettings,
      parent: (
        label: l10n.navMore,
        current: l10n.navSettings,
        onOpen: () => context.go(Routes.more),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.xl,
        children: [
          if (manages)
            group(l10n.settingsGroupPractice, [
              ...rowsOf(ofPractice: true),
              for (final (icon, label, route) in _links(l10n))
                (icon, label, route),
            ]),
          group(l10n.settingsGroupDevice, [
            ...rowsOf(ofPractice: false),
            (DfIcons.sync, l10n.syncTitle, Routes.sync),
          ]),
          const AccountCard(),
        ],
      ),
    );
  }
}

/// Settings of the practice that have their own page.
List<(DfIcons, String, String)> _links(AppLocalizations l10n) => [
  (DfIcons.star, l10n.settingsCatalog, Routes.catalog),
  (DfIcons.patients, l10n.staffPermissions, Routes.permissions),
];

String _titleOf(BuildContext context, SettingsSection section) =>
    context.l10n.settingsSection(
      section,
      isDentist: context.select(
        (PracticeSettingsCubit c) => c.state.profile?.isDentist ?? false,
      ),
    );

class _SideList extends StatelessWidget {
  const _SideList(this.sections, this.shown, {required this.manages});

  final List<SettingsSection> sections;
  final SettingsSection shown;
  final bool manages;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    Widget item(
      DfIcons icon,
      String label,
      String route, {
      bool selected = false,
    }) => Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? c.surface : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Corner.control),
          side: selected ? BorderSide(color: c.line) : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(Corner.control),
          onTap: () => context.go(route),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(
              horizontal: Space.md,
              vertical: Space.sm,
            ),
            child: Row(
              spacing: Space.md,
              children: [
                DfIcon(
                  icon,
                  size: 18,
                  color: selected ? c.heading : c.secondary,
                ),
                Expanded(
                  child: Text(
                    label,
                    style: context.type.labelMedium!.copyWith(
                      color: selected ? c.heading : c.secondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final section in sections)
          item(
            section.icon,
            _titleOf(context, section),
            Routes.settingsOf(section.name),
            selected: section == shown,
          ),
        if (manages)
          for (final (icon, label, route) in _links(l10n))
            item(icon, label, _desktopRoute(route)),
        item(DfIcons.sync, l10n.syncTitle, Routes.sync),
        const SizedBox(height: Space.lg),
        DfButton(
          label: l10n.signOut,
          kind: DfButtonKind.secondary,
          onPressed: () => showSignOutDialog(context),
        ),
      ],
    );
  }

  /// On a desktop, the permissions are on the page of the team.
  static String _desktopRoute(String route) =>
      route == Routes.permissions ? Routes.staff : route;
}

class _Section extends StatelessWidget {
  const _Section(this.section);

  final SettingsSection section;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final desktop = Breakpoint.isDesktop(context);
    final PracticeSettingsState(:practice, :profile) = context
        .watch<PracticeSettingsCubit>()
        .state;
    final waiting = DfListSkeleton(label: l10n.openingData);
    final help = Text(
      l10n.settingsSectionHelp(section, isDentist: profile?.isDentist ?? false),
      style: context.type.bodySmall,
    );
    return DfCard(
      padding: EdgeInsets.all(desktop ? Space.xxl : Space.lg),
      child: Column(
        key: ValueKey(section),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (desktop)
            Semantics(
              header: true,
              child: Text(
                _titleOf(context, section),
                style: context.type.titleLarge,
              ),
            ),
          help,
          const SizedBox(height: Space.lg),
          switch (section) {
            SettingsSection.appearance => const AppearanceSection(),
            SettingsSection.storage => const StorageSection(),
            SettingsSection.security => const SecuritySection(),
            SettingsSection.profile =>
              profile == null ? waiting : ProfileForm(profile),
            _ when practice == null => waiting,
            SettingsSection.practice => PracticeForm(practice),
            SettingsSection.hours => HoursForm(practice.hours),
            SettingsSection.appointments => AppointmentsForm(practice),
            SettingsSection.billing => BillingForm(practice),
          },
        ],
      ),
    );
  }
}
