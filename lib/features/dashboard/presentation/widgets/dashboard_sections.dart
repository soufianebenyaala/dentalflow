import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_chart.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_list.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/core/widgets/df_table.dart';
import 'package:dentalflow/features/appointments/domain/appointment.dart';
import 'package:dentalflow/features/appointments/presentation/appointment_labels.dart';
import 'package:dentalflow/features/appointments/presentation/widgets/appointment_card.dart';
import 'package:dentalflow/features/billing/domain/invoice.dart';
import 'package:dentalflow/features/billing/presentation/billing_labels.dart';
import 'package:dentalflow/features/dashboard/presentation/cubit/dashboard_cubit.dart';
import 'package:dentalflow/features/dashboard/presentation/dashboard_labels.dart';
import 'package:dentalflow/features/inventory/presentation/inventory_labels.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/cubit/access_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// A title with the way to the whole section.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.link, this.route});

  final String title;
  final String? link;
  final String? route;

  @override
  Widget build(BuildContext context) => Row(
    spacing: Space.md,
    children: [
      Expanded(
        child: Semantics(
          header: true,
          child: Text(title, style: context.type.titleMedium),
        ),
      ),
      if (link case final link?)
        InkWell(
          onTap: () => context.go(route!),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              link,
              style: context.type.labelMedium!.copyWith(
                color: context.colors.link,
              ),
            ),
          ),
        ),
    ],
  );
}

/// The ways to begin something, as far as the role allows it.
class QuickActions extends StatelessWidget {
  const QuickActions({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final access = context.watch<AccessCubit>();
    final desktop = Breakpoint.isDesktop(context);
    final actions = [
      if (access.can(Permission.patients))
        (
          DfIcons.patients,
          desktop ? l10n.dashQuickPatient : l10n.newPatient,
          Routes.newPatient,
        ),
      if (access.can(Permission.agenda))
        (
          DfIcons.calendar,
          desktop ? l10n.dashQuickAppointment : l10n.newAppointment,
          Routes.newAppointment(),
        ),
      if (access.can(Permission.clinicalNotes))
        (
          DfIcons.stethoscope,
          l10n.dashQuickConsultation,
          Routes.newConsultation(),
        ),
      if (access.can(Permission.billing))
        (
          DfIcons.document,
          desktop ? l10n.dashQuickInvoice : l10n.createAnInvoice,
          Routes.newInvoice(),
        ),
    ];
    if (desktop) {
      return Wrap(
        spacing: Space.sm,
        runSpacing: Space.sm,
        children: [
          for (final (icon, label, route) in actions)
            DfButton(
              label: label,
              icon: icon,
              kind: DfButtonKind.secondary,
              onPressed: () => context.go(route),
            ),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (icon, label, route) in actions)
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(Corner.control),
              onTap: () => context.go(route),
              child: Column(
                spacing: 6,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: context.colors.surface,
                      border: Border.all(color: context.colors.line),
                      borderRadius: BorderRadius.circular(Corner.card),
                    ),
                    child: Center(
                      child: DfIcon(
                        icon,
                        size: 20,
                        color: context.colors.heading,
                      ),
                    ),
                  ),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: context.type.labelSmall!.copyWith(
                      color: context.colors.text,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// On mobile: those after the next one.
class UpcomingAppointments extends StatelessWidget {
  const UpcomingAppointments({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final upcoming = context.select(
      (DashboardCubit c) => c.state.upcoming.skip(1).take(3).toList(),
    );
    if (upcoming.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        SectionTitle(
          l10n.dashUpcoming,
          link: l10n.seeAll,
          route: Routes.agenda,
        ),
        for (final appointment in upcoming)
          AppointmentCard(
            appointment,
            onTap: () => context.go(Routes.appointment(appointment.id)),
          ),
      ],
    );
  }
}

/// On desktop: the whole day.
class DayTable extends StatelessWidget {
  const DayTable({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<DashboardCubit>().state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        SectionTitle(
          l10n.dashAppointments,
          link: l10n.dashOpenAgenda,
          route: Routes.agenda,
        ),
        if (state.week == null)
          DfListSkeleton(label: l10n.openingData)
        else if (state.ofToday.isEmpty)
          DfCard(
            child: DfMessageState(
              icon: DfIcons.calendar,
              title: l10n.noAppointmentTitle,
              body: l10n.noAppointmentBody,
            ),
          )
        else
          DfTable<Appointment>(
            rows: state.ofToday,
            onOpen: (row) => context.go(Routes.appointment(row.id)),
            columns: [
              DfColumn(
                label: l10n.dashTime,
                flex: 13,
                cell: (context, row) => Text(
                  l10n.minuteText(row.startMinute),
                  style: context.type.titleSmall,
                ),
              ),
              DfColumn(
                label: l10n.documentPatient,
                flex: 28,
                cell: (_, row) => Row(
                  spacing: 10,
                  children: [
                    DfInitials(row.patientName),
                    Flexible(child: Text(row.patientName)),
                  ],
                ),
              ),
              DfColumn(
                label: l10n.reason,
                flex: 25,
                cell: (_, row) => Text(row.reason ?? '-'),
              ),
              DfColumn(
                label: l10n.duration,
                flex: 14,
                cell: (_, row) => Text(l10n.durationText(row.durationMinutes)),
              ),
              DfColumn(
                label: l10n.dashStatus,
                flex: 24,
                cell: (_, row) => AppointmentBadge(row.status),
              ),
            ],
          ),
      ],
    );
  }
}

/// How busy each day of the week is.
class WeekCard extends StatelessWidget {
  const WeekCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<DashboardCubit>().state;
    final days = state.weekDays;
    if (days.isEmpty) return const SizedBox.shrink();
    final counts = [for (final day in days) state.on(day).length];
    final busiest = counts.fold(1, (max, count) => count > max ? count : max);
    return DfCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.md,
        children: [
          SectionTitle(
            l10n.dashWeek(
              Dates.range(
                days.first,
                days.last,
                l10n.localeName,
                l10n.dayRange,
              ),
            ),
            link: l10n.dashOpenAgenda,
            route: Routes.agenda,
          ),
          Row(
            spacing: Space.sm,
            children: [
              for (final (index, day) in days.indexed)
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(Corner.control),
                      border: Border.all(
                        color: day == state.today
                            ? context.colors.accent
                            : context.colors.line,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: Space.xs,
                      children: [
                        Text(
                          '${Dates.weekdayShort(day, l10n.localeName)} '
                          '${day.day}',
                          style: context.type.bodySmall,
                        ),
                        Text(
                          '${counts[index]}',
                          style: context.type.titleLarge,
                        ),
                        DfMeter(counts[index] / busiest, height: 5),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class RevenueCard extends StatelessWidget {
  const RevenueCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<DashboardCubit>().state;
    return DfCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.sm,
        children: [
          SectionTitle(
            l10n.dashRevenue,
            link: l10n.navReports,
            route: Routes.reports,
          ),
          Text(l10n.dashSixMonths, style: context.type.bodySmall),
          DfBarChart(
            l10n.monthBars(state.revenue.months(state.today, 6)),
            height: 210,
          ),
        ],
      ),
    );
  }
}

class ActivityList extends StatelessWidget {
  const ActivityList({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<DashboardCubit>().state;
    final latest = state.activity ?? const [];
    final rows = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final activity in latest)
          DfListRow(
            title: l10n.activityTitle(activity),
            subtitle: l10n.activityDetail(
              activity,
              state.setup?.time.toWall(activity.at) ?? activity.at,
              state.today,
            ),
            icon: activity.icon,
            last: activity == latest.last,
            onTap: () => context.go(activity.location),
          ),
        if (latest.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.md),
            child: Text(l10n.dashNoActivity, style: context.type.bodySmall),
          ),
      ],
    );
    return _Titled(title: SectionTitle(l10n.dashActivity), child: rows);
  }
}

class PendingPayments extends StatelessWidget {
  const PendingPayments({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final open = context.select(
      (DashboardCubit c) => c.state.open.take(3).toList(),
    );
    return _Titled(
      title: SectionTitle(
        l10n.dashPendingPayments,
        link: l10n.seeAll,
        route: Routes.invoices,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final invoice in open)
            DfListRow(
              title: invoice.patientName,
              subtitle: invoice.state == InvoiceState.partial
                  ? l10n.dashPartialBalance
                  : l10n.dashSince(
                      Dates.dayMonth(invoice.day, l10n.localeName),
                    ),
              leading: DfInitials(invoice.patientName),
              last: invoice == open.last,
              trailing: Text(
                l10n.money(invoice.due),
                style: context.type.titleSmall,
              ),
              onTap: () => context.go(Routes.invoice(invoice.id)),
            ),
          if (open.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.md),
              child: Text(l10n.dashNoPending, style: context.type.bodySmall),
            ),
        ],
      ),
    );
  }
}

/// The title is in the card on desktop, and above it on mobile.
class _Titled extends StatelessWidget {
  const _Titled({required this.title, required this.child});

  final Widget title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final desktop = Breakpoint.isDesktop(context);
    final card = DfCard(
      padding: desktop
          ? const EdgeInsets.all(Space.xl)
          : const EdgeInsets.symmetric(horizontal: Space.lg),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [if (desktop) title, child],
        ),
      ),
    );
    return desktop
        ? card
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [title, card],
          );
  }
}

/// Shown only when something has to be ordered.
class StockWarning extends StatelessWidget {
  const StockWarning({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final products = context.select((DashboardCubit c) => c.state.toOrder);
    if (products.isEmpty) return const SizedBox.shrink();
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(Corner.card),
        onTap: () => context.go(Routes.inventory),
        child: DfAlert(
          title: l10n.stockAlertTitle(products.length),
          body: l10n.orderSummary(products),
          icon: DfIcons.box,
          tone: DfTone.attention,
        ),
      ),
    );
  }
}
