import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/dashboard/presentation/cubit/dashboard_cubit.dart';
import 'package:dentalflow/features/dashboard/presentation/dashboard_labels.dart';
import 'package:dentalflow/features/dashboard/presentation/widgets/dashboard_figures.dart';
import 'package:dentalflow/features/dashboard/presentation/widgets/dashboard_sections.dart';
import 'package:dentalflow/features/dashboard/presentation/widgets/next_patient_card.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/cubit/access_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The day of the practice at a glance. Each part only appears for the roles
/// that have access to it.
class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key, required this.memberName});

  static const _wide = 960.0;

  final String memberName;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (today, failed) = context.select(
      (DashboardCubit c) => (c.state.today, c.state.failed),
    );
    final desktop = Breakpoint.isDesktop(context);
    final date = Dates.weekdayLong(today, l10n.localeName);
    return DfPage(
      title: l10n.helloName(shortName(memberName)),
      subtitle: '$date ${today.year}',
      leading: desktop
          ? null
          : Tooltip(
              message: l10n.navSettings,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => context.go(Routes.settings),
                child: DfInitials(memberName, size: 44),
              ),
            ),
      actions: [if (desktop) const QuickActions()],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.xl,
        children: [
          if (failed)
            DfAlert(
              title: l10n.dashLoadFailed,
              icon: DfIcons.warning,
              tone: DfTone.alert,
            ),
          if (desktop) const _Desktop(wide: _wide) else const _Mobile(),
        ],
      ),
    );
  }
}

class _Mobile extends StatelessWidget {
  const _Mobile();

  @override
  Widget build(BuildContext context) {
    final access = context.watch<AccessCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.xl,
      children: [
        if (access.can(Permission.agenda)) const NextPatientCard(),
        const QuickActions(),
        const DashboardFigures(),
        const StockWarning(),
        if (access.can(Permission.agenda)) const UpcomingAppointments(),
        const ActivityList(),
      ],
    );
  }
}

class _Desktop extends StatelessWidget {
  const _Desktop({required this.wide});

  final double wide;

  @override
  Widget build(BuildContext context) {
    final access = context.watch<AccessCubit>();
    final agenda = access.can(Permission.agenda);
    final billing = access.can(Permission.billing);
    final day = const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.xl,
      children: [DayTable(), WeekCard()],
    );
    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.xl,
      children: [
        if (agenda) const NextPatientCard(),
        if (billing && access.can(Permission.financialReports))
          const RevenueCard(),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= wide;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.xl,
          children: [
            const DashboardFigures(),
            const StockWarning(),
            if (agenda && columns)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: Space.lg,
                children: [
                  Expanded(flex: 65, child: day),
                  Expanded(flex: 35, child: side),
                ],
              )
            else ...[
              side,
              if (agenda) day,
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.lg,
              children: [
                const Expanded(child: ActivityList()),
                if (billing) const Expanded(child: PendingPayments()),
              ],
            ),
          ],
        );
      },
    );
  }
}
