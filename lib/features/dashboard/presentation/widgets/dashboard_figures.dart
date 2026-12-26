import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/dashboard/presentation/cubit/dashboard_cubit.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/cubit/access_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

typedef _Figure = ({
  String label,
  String value,
  String detail,
  bool attention,
  String route,
});

/// The numbers of the day. Only those the role may see.
class DashboardFigures extends StatelessWidget {
  const DashboardFigures({super.key});

  @override
  Widget build(BuildContext context) {
    final desktop = Breakpoint.isDesktop(context);
    final figures = _figures(context, desktop: desktop);
    if (figures.isEmpty) return const SizedBox.shrink();
    final perRow = desktop ? figures.length : 2;
    final line = BorderSide(color: context.colors.line);
    return DfCard(
      padding: EdgeInsets.zero,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            for (var i = 0; i < figures.length; i += perRow)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = i; j < i + perRow; j++)
                      Expanded(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: BorderDirectional(
                              top: i == 0 ? BorderSide.none : line,
                              start: j == i ? BorderSide.none : line,
                            ),
                          ),
                          child: j < figures.length
                              ? _Cell(figures[j])
                              : const SizedBox.shrink(),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<_Figure> _figures(BuildContext context, {required bool desktop}) {
    final l10n = context.l10n;
    final state = context.watch<DashboardCubit>().state;
    final access = context.watch<AccessCubit>();
    final number = NumberFormat.decimalPattern(
      l10n.localeName.startsWith('ar') ? 'fr' : l10n.localeName,
    );
    final day = Dates.dayMonth(state.today, l10n.localeName);
    final inProgress = state.countToday(AppointmentStatus.inProgress);
    final done = l10n.dashDone(state.countToday(AppointmentStatus.done));
    return [
      if (access.can(Permission.agenda))
        (
          label: l10n.dashAppointments,
          value: state.week == null ? '-' : '${state.ofToday.length}',
          detail: inProgress > 0 && desktop
              ? '$done${l10n.listSeparator}${l10n.dashInProgress(inProgress)}'
              : done,
          attention: false,
          route: Routes.agenda,
        ),
      if (access.can(Permission.patients)) ...[
        (
          label: l10n.dashPatients,
          value: switch (state.patients) {
            null => '-',
            final patients => number.format(patients.length),
          },
          detail: desktop
              ? l10n.dashSeenThisMonth(state.seenPatients)
              : l10n.dashNewThisMonth(state.newPatients),
          attention: false,
          route: Routes.patients,
        ),
        if (desktop)
          (
            label: l10n.dashNewPatients,
            value: state.patients == null ? '-' : '${state.newPatients}',
            detail: l10n.dashSince(
              Dates.dayMonth(
                DateTime.utc(state.today.year, state.today.month),
                l10n.localeName,
              ),
            ),
            attention: false,
            route: Routes.patients,
          ),
      ],
      if (access.can(Permission.billing)) ...[
        if (desktop && access.can(Permission.financialReports))
          (
            label: l10n.dashRevenueMonth,
            value: state.revenue
                .inMonth(state.today)
                .format(l10n.localeName, compact: true),
            detail: l10n.dashUntil(day),
            attention: false,
            route: Routes.reports,
          )
        else if (state.revenue.on(state.today) case final today)
          (
            label: l10n.dashRevenueToday,
            value: today.amount.format(l10n.localeName, compact: true),
            detail: l10n.paymentCount(today.payments),
            attention: false,
            route: Routes.payments,
          ),
        (
          label: desktop ? l10n.dashOpenInvoices : l10n.toCollect,
          value: state.due.format(l10n.localeName, compact: true),
          detail: l10n.invoiceCount(state.open.length),
          attention: state.open.isNotEmpty,
          route: Routes.invoices,
        ),
      ],
    ];
  }
}

class _Cell extends StatelessWidget {
  const _Cell(this.figure);

  final _Figure figure;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => context.go(figure.route),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(figure.label, style: context.type.bodySmall),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(figure.value, style: context.type.headlineSmall),
          ),
          Text(
            figure.detail,
            style: context.type.labelSmall!.copyWith(
              color: figure.attention ? context.colors.onAttention : null,
            ),
          ),
        ],
      ),
    ),
  );
}
