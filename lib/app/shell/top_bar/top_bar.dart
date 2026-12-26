import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/shell/sync_badge.dart';
import 'package:dentalflow/app/shell/top_bar/top_bar_cubits.dart';
import 'package:dentalflow/app/shell/top_bar/top_bar_panels.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/cubit/access_cubit.dart';
import 'package:dentalflow/features/practice/presentation/widgets/practice_scope.dart';
import 'package:dentalflow/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Above every page of the desktop: search, synchronization, notifications and
/// creation.
class TopBar extends StatelessWidget {
  const TopBar({super.key, required this.sources, required this.practices});

  final TopBarSources sources;
  final PracticeRepository practices;

  @override
  Widget build(BuildContext context) => Container(
    height: 62,
    padding: const EdgeInsets.symmetric(horizontal: Space.xxl),
    decoration: BoxDecoration(
      color: context.colors.surface,
      border: Border(bottom: BorderSide(color: context.colors.line)),
    ),
    child: Row(
      spacing: Space.md,
      children: [
        if (MediaQuery.sizeOf(context).width >= Breakpoint.fullSidebar)
          DfIconButton(
            icon: DfIcons.panel,
            label: context.l10n.toggleSidebar,
            size: 40,
            onPressed: context.read<SettingsCubit>().toggleSidebar,
          ),
        Expanded(
          child: PracticeScope(
            practices: practices,
            builder: (context, practiceId) => _Actions(
              sources: sources,
              practiceId: practiceId,
              access: context.watch<AccessCubit>().state ?? const {},
            ),
          ),
        ),
      ],
    ),
  );
}

class _Actions extends StatefulWidget {
  const _Actions({
    required this.sources,
    required this.practiceId,
    required this.access,
  });

  final TopBarSources sources;
  final String practiceId;
  final Set<Permission> access;

  @override
  State<_Actions> createState() => _ActionsState();
}

class _ActionsState extends State<_Actions> {
  static bool get _isApple => defaultTargetPlatform == TargetPlatform.macOS;

  /// "Ctrl K", or "⌘ K" on a Mac.
  static String _keys(String letter) => '${_isApple ? '⌘' : 'Ctrl'} $letter';

  bool get _searches =>
      widget.access.contains(Permission.patients) ||
      widget.access.contains(Permission.billing);

  // Not a `Shortcuts` widget: it needs the focus to be inside, and most pages
  // have none.
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (event is! KeyDownEvent ||
        !(_isApple ? keyboard.isMetaPressed : keyboard.isControlPressed) ||
        keyboard.isShiftPressed ||
        keyboard.isAltPressed ||
        // A panel or a dialog is open over the page.
        !(ModalRoute.of(context)?.isCurrent ?? true)) {
      return false;
    }
    if (event.logicalKey == LogicalKeyboardKey.keyK && _searches) {
      _search();
      return true;
    }
    if (event.logicalKey == LogicalKeyboardKey.keyN &&
        widget.access.contains(Permission.patients)) {
      context.go(Routes.newPatient);
      return true;
    }
    return false;
  }

  void _search() => showDfPanel<void>(
    context,
    title: context.l10n.topSearchTitle,
    width: 560,
    builder: (_) => BlocProvider(
      create: (_) =>
          SearchCubit(widget.sources, widget.practiceId, widget.access),
      child: SearchPanel(today: widget.sources.now()),
    ),
  );

  void _create() => showDfPanel<void>(
    context,
    title: context.l10n.topCreate,
    width: 420,
    builder: (_) => CreatePanel(access: widget.access, shortcut: _keys('N')),
  );

  void _notifications() => showDfPanel<void>(
    context,
    title: context.l10n.topNotifications,
    builder: (_) => BlocProvider(
      create: (_) =>
          NotificationsCubit(widget.sources, widget.practiceId, widget.access),
      child: const NotificationsPanel(),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      spacing: Space.md,
      children: [
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: _searches
                ? _SearchField(shortcut: _keys('K'), onOpen: _search)
                : null,
          ),
        ),
        const SyncBadge(),
        DfIconButton(
          icon: DfIcons.bell,
          label: l10n.topNotifications,
          size: 40,
          onPressed: _notifications,
        ),
        if (creationsOf(l10n, widget.access).isNotEmpty)
          DfButton(
            label: l10n.topNew,
            icon: DfIcons.plus,
            size: DfButtonSize.compact,
            onPressed: _create,
          ),
      ],
    );
  }
}

/// Looks like a field and opens the search.
class _SearchField extends StatelessWidget {
  const _SearchField({required this.shortcut, required this.onOpen});

  final String shortcut;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shape = BorderRadius.circular(Corner.control);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 380),
      child: Semantics(
        button: true,
        child: Material(
          color: c.page,
          shape: RoundedRectangleBorder(
            borderRadius: shape,
            side: BorderSide(color: c.line),
          ),
          child: InkWell(
            borderRadius: shape,
            onTap: onOpen,
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: Space.md),
              child: Row(
                spacing: 10,
                children: [
                  DfIcon(DfIcons.search, size: 17, color: c.secondary),
                  Expanded(
                    child: Text(
                      context.l10n.topSearch,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.bodyMedium!.copyWith(
                        fontSize: 14.5,
                        color: c.secondary,
                      ),
                    ),
                  ),
                  ShortcutLabel(shortcut),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
