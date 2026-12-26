import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/shell/section.dart';
import 'package:dentalflow/app/shell/sidebar_identity.dart';
import 'package:dentalflow/app/shell/sync_badge.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_logo.dart';
import 'package:dentalflow/core/widgets/df_page_accessory.dart';
import 'package:dentalflow/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Frame around every section: sidebar and top bar on desktop, bottom bar on
/// mobile. The same route tree serves both.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell, this.hidesBar = false});

  final StatefulNavigationShell shell;

  /// On mobile, for a page with its own actions at the bottom.
  final bool hidesBar;

  /// Tapping the current section again goes back to its first page.
  void _open(AppSection section) => shell.goBranch(
    section.index,
    initialLocation: section.index == shell.currentIndex,
  );

  @override
  Widget build(BuildContext context) {
    final current = AppSection.values[shell.currentIndex];
    if (!Breakpoint.isDesktop(context)) {
      return Scaffold(
        // Each page keeps clear of the status bar, or colors it.
        body: PageAccessory(accessory: const SyncBadge(), child: shell),
        bottomNavigationBar: hidesBar
            ? null
            : _BottomBar(current: current, onOpen: _open),
      );
    }
    final folded =
        MediaQuery.sizeOf(context).width < Breakpoint.fullSidebar ||
        context.select((SettingsCubit cubit) => cubit.state.sidebarFolded);
    return Scaffold(
      body: Row(
        children: [
          _Sidebar(current: current, folded: folded, onOpen: _open),
          Expanded(
            child: Column(
              children: [
                const _TopBar(),
                Expanded(child: shell),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.current,
    required this.folded,
    required this.onOpen,
  });

  final AppSection current;
  final bool folded;
  final ValueChanged<AppSection> onOpen;

  @override
  Widget build(BuildContext context) {
    Widget item(AppSection section) => _SidebarItem(
      section: section,
      selected: section == current,
      folded: folded,
      onOpen: onOpen,
    );
    return AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 200),
      width: folded ? 72 : 236,
      color: context.colors.sidebar,
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 16),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              alignment: AlignmentDirectional.centerStart,
              child: folded
                  ? const DfSymbol(size: 30, onNavy: true)
                  : const DfLogo(width: 146, onNavy: true),
            ),
            const SizedBox(height: 14),
            if (!folded) ...[
              const PracticeSwitcher(),
              const SizedBox(height: 14),
            ],
            // On a low window the list scrolls and the last sections stay
            // reachable at its end.
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          children: AppSection.sidebarTop.map(item).toList(),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 14),
                          child: Column(
                            children: AppSection.sidebarBottom
                                .map(item)
                                .toList(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            SidebarPerson(folded: folded),
          ],
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.section,
    required this.selected,
    required this.folded,
    required this.onOpen,
  });

  final AppSection section;
  final bool selected;
  final bool folded;
  final ValueChanged<AppSection> onOpen;

  @override
  Widget build(BuildContext context) {
    final label = section.label(context.l10n);
    final color = selected ? OnNavy.text : OnNavy.idle;
    final content = Ink(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: selected ? OnNavy.selected : null,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        children: [
          DfIcon(section.icon, size: 19, color: color),
          if (!folded) ...[
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.clip,
                softWrap: false,
                style: context.type.labelMedium!.copyWith(
                  fontSize: 14.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: color,
                ),
              ),
            ),
            if (selected) NowMarker(color: AppColors.dark.accent),
          ],
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Semantics(
        selected: selected,
        button: true,
        label: folded ? label : null,
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: () => onOpen(section),
          child: folded ? Tooltip(message: label, child: content) : content,
        ),
      ),
    );
  }
}

/// Search, notifications and creation join this bar with the
/// features they open.
class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) => Container(
    height: 62,
    padding: const EdgeInsets.symmetric(horizontal: Space.xxl),
    decoration: BoxDecoration(
      color: context.colors.surface,
      border: Border(bottom: BorderSide(color: context.colors.line)),
    ),
    child: Row(
      children: [
        if (MediaQuery.sizeOf(context).width >= Breakpoint.fullSidebar)
          DfIconButton(
            icon: DfIcons.panel,
            label: context.l10n.toggleSidebar,
            size: 40,
            onPressed: context.read<SettingsCubit>().toggleSidebar,
          ),
        const Spacer(),
        const SyncBadge(),
      ],
    ),
  );
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.current, required this.onOpen});

  final AppSection current;
  final ValueChanged<AppSection> onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final selected = AppSection.bottomBar.contains(current)
        ? current
        : AppSection.more;
    return Material(
      color: c.surface,
      shape: Border(top: BorderSide(color: c.line)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Row(
            children: [
              for (final section in AppSection.bottomBar)
                Expanded(
                  child: Semantics(
                    selected: section == selected,
                    button: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(Corner.control),
                      onTap: () => onOpen(section),
                      child: _BottomBarItem(
                        section: section,
                        selected: section == selected,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomBarItem extends StatelessWidget {
  const _BottomBarItem({required this.section, required this.selected});

  final AppSection section;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = selected ? c.heading : c.secondary;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 4,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              DfIcon(section.mobileIcon, size: 23, color: color),
              if (selected)
                PositionedDirectional(
                  top: -4,
                  end: -8,
                  child: NowMarker(color: c.accent),
                ),
            ],
          ),
          Text(
            section.shortLabel(context.l10n),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.type.labelSmall!.copyWith(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
