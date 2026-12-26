import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/shell/section.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Stands in for a section whose task is not done. It says so plainly and is
/// removed from the router when the real page arrives.
class PendingSectionPage extends StatelessWidget {
  const PendingSectionPage(this.section, {super.key});

  final AppSection section;

  @override
  Widget build(BuildContext context) => DfPage(
    title: section.label(context.l10n),
    scrollable: false,
    child: DfMessageState(
      icon: section.icon,
      title: context.l10n.sectionPendingTitle,
      body: context.l10n.sectionPendingBody,
    ),
  );
}

/// Mobile entry to the sections that are not in the bottom bar.
class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) => DfPage(
    title: context.l10n.navMore,
    child: DfCard(
      padding: const EdgeInsets.symmetric(vertical: Space.sm),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            for (final section in AppSection.behindMore)
              ListTile(
                minTileHeight: 52,
                leading: DfIcon(section.icon, color: context.colors.heading),
                title: Text(
                  section.label(context.l10n),
                  style: context.type.titleSmall,
                ),
                trailing: DfIcon(
                  DfIcons.chevronRight,
                  size: 18,
                  color: context.colors.secondary,
                ),
                onTap: () => context.go(section.path),
              ),
          ],
        ),
      ),
    ),
  );
}
