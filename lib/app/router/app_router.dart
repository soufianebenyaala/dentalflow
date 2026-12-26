import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/shell/app_shell.dart';
import 'package:dentalflow/app/shell/section.dart';
import 'package:dentalflow/app/shell/section_pages.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/settings/presentation/settings_page.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

GoRouter createRouter({String initialLocation = Routes.home}) => GoRouter(
  initialLocation: initialLocation,
  routes: [
    GoRoute(path: '/', redirect: (_, _) => Routes.home),
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => AppShell(shell: shell),
      branches: [
        for (final section in AppSection.values)
          StatefulShellBranch(
            routes: [
              GoRoute(path: section.path, builder: (_, _) => _page(section)),
            ],
          ),
      ],
    ),
  ],
  errorBuilder: (context, _) => Scaffold(
    body: DfMessageState(
      icon: DfIcons.search,
      title: context.l10n.notFoundTitle,
      body: context.l10n.notFoundBody,
      action: DfButton(
        label: context.l10n.backHome,
        kind: DfButtonKind.secondary,
        onPressed: () => context.go(Routes.home),
      ),
    ),
  ),
);

Widget _page(AppSection section) => switch (section) {
  AppSection.settings => const SettingsPage(),
  AppSection.more => const MorePage(),
  _ => PendingSectionPage(section),
};
