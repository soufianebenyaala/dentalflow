import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_chart.dart';
import 'package:dentalflow/core/widgets/df_choice.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/features/billing/presentation/billing_labels.dart';
import 'package:dentalflow/features/dashboard/presentation/dashboard_labels.dart';
import 'package:dentalflow/features/inventory/presentation/inventory_labels.dart';
import 'package:dentalflow/features/reports/presentation/cubit/reports_cubit.dart';
import 'package:dentalflow/features/reports/presentation/report_labels.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.children, this.trailing});

  final String title;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DfCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        Row(
          spacing: Space.md,
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(title, style: context.type.titleMedium),
              ),
            ),
            ?trailing,
          ],
        ),
        ...children,
      ],
    ),
  );
}

/// On mobile: the takings of the period, then six months.
class RevenueOfPeriod extends StatelessWidget {
  const RevenueOfPeriod({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<ReportsCubit>().state;
    return DfCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.xs,
        children: [
          Text(l10n.dashRevenue, style: context.type.bodySmall),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              l10n.money(state.report.revenueOf(state.period)),
              style: context.type.headlineLarge,
            ),
          ),
          Text(
            l10n.periodText(state.period, state.report.today),
            style: context.type.bodySmall,
          ),
          const SizedBox(height: Space.sm),
          Text(l10n.dashSixMonths, style: context.type.bodySmall),
          const _Months(count: 6, height: 130),
          const _TableSwitch(),
        ],
      ),
    );
  }
}

class RevenueByMonth extends StatelessWidget {
  const RevenueByMonth({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<ReportsCubit>().state;
    return _Card(
      title: l10n.reportRevenueByMonth,
      trailing: SizedBox(
        width: 190,
        child: DfSegments<int>(
          value: state.months,
          options: {6: l10n.reportSixMonths, 12: l10n.reportYear},
          onChanged: context.read<ReportsCubit>().showMonths,
        ),
      ),
      children: [
        Text(
          '${l10n.reportThousands}. '
          '${l10n.reportMonthUntil(Dates.month(state.report.today, l10n.localeName), '${state.report.today.day}')}.',
          style: context.type.bodySmall,
        ),
        _Months(count: state.months, height: 190),
        const _TableSwitch(),
      ],
    );
  }
}

class _TableSwitch extends StatelessWidget {
  const _TableSwitch();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final asTable = context.select((ReportsCubit c) => c.state.asTable);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: DfButton(
        label: asTable ? l10n.reportShowChart : l10n.reportShowTable,
        kind: DfButtonKind.ghost,
        size: DfButtonSize.compact,
        onPressed: context.read<ReportsCubit>().toggleTable,
      ),
    );
  }
}

class _Months extends StatelessWidget {
  const _Months({required this.count, required this.height});

  final int count;
  final double height;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<ReportsCubit>().state;
    final months = state.report.revenue.months(state.report.today, count);
    if (!state.asTable) {
      return DfBarChart(l10n.monthBars(months), height: height);
    }
    return _Figures([
      for (final (month, amount) in months)
        [Dates.month(month, l10n.localeName), l10n.money(amount)],
    ]);
  }
}

class RevenueByDay extends StatelessWidget {
  const RevenueByDay({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final report = context.watch<ReportsCubit>().state.report;
    final days = report.lastDays();
    final highest = days.fold(1, (max, day) {
      final amount = day.$2.millimes;
      return amount > max ? amount : max;
    });
    return _Card(
      title: l10n.reportRevenueByDay,
      children: [
        for (final (day, amount) in days)
          Row(
            spacing: Space.md,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 52),
                child: Text(
                  '${Dates.weekdayShort(day, l10n.localeName)} ${day.day}',
                  style: context.type.bodySmall,
                ),
              ),
              Expanded(child: DfMeter(amount.millimes / highest)),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 72),
                child: Text(
                  amount.format(l10n.localeName, compact: true),
                  textAlign: TextAlign.end,
                  style: context.type.labelMedium,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class PatientsOverTime extends StatelessWidget {
  const PatientsOverTime({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final report = context.watch<ReportsCubit>().state.report;
    final number = NumberFormat.decimalPattern(
      l10n.localeName.startsWith('ar') ? 'fr' : l10n.localeName,
    );
    return _Card(
      title: l10n.dashPatients,
      children: [
        Text(l10n.reportPatientRecords, style: context.type.bodySmall),
        DfLineChart([
          for (final (month, count) in report.patientsByMonth())
            (
              label: Dates.monthShort(month, l10n.localeName),
              text: number.format(count),
              value: count.toDouble(),
            ),
        ]),
      ],
    );
  }
}

class TopCare extends StatelessWidget {
  const TopCare({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<ReportsCubit>().state;
    final care = state.report.topCare(state.period);
    return _Card(
      title: l10n.reportTopCare,
      children: [
        if (care.isEmpty)
          Text(l10n.reportNoCare, style: context.type.bodySmall),
        for (final (label, count) in care)
          Column(
            spacing: 6,
            children: [
              Row(
                spacing: Space.md,
                children: [
                  Expanded(child: Text(label, style: context.type.bodyMedium)),
                  Text('$count', style: context.type.titleSmall),
                ],
              ),
              DfMeter(count / care.first.$2),
            ],
          ),
      ],
    );
  }
}

class VisitOutcomes extends StatelessWidget {
  const VisitOutcomes({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final state = context.watch<ReportsCubit>().state;
    final visits = state.report.visits(state.period);
    final parts = [
      (l10n.reportHonoured, visits.honoured, colors.accent),
      (l10n.reportCancelled, visits.cancelled, colors.control),
      (l10n.reportAbsent, visits.absent, colors.onAlert),
    ];
    final total = visits.honoured + visits.cancelled + visits.absent;
    return _Card(
      title: l10n.reportVisits,
      children: [
        Text(
          l10n.reportVisitsSince(
            total,
            Dates.long(state.period.from(state.report.today), l10n.localeName),
          ),
          style: context.type.bodySmall,
        ),
        ExcludeSemantics(
          child: SizedBox(
            height: 24,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 3,
              children: [
                if (total == 0)
                  Expanded(child: _Part(colors.quiet))
                else
                  for (final (_, count, color) in parts)
                    if (count > 0) Expanded(flex: count, child: _Part(color)),
              ],
            ),
          ),
        ),
        Wrap(
          spacing: Space.lg,
          runSpacing: Space.xs,
          children: [
            for (final (label, count, color) in parts)
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  SizedBox.square(dimension: 11, child: _Part(color)),
                  Text(label, style: context.type.bodyMedium),
                  Text('$count', style: context.type.titleSmall),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class _Part extends StatelessWidget {
  const _Part(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(3),
    ),
  );
}

class DebtsTable extends StatelessWidget {
  const DebtsTable({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final debts = context.watch<ReportsCubit>().state.report.debts;
    return _Card(
      title: l10n.reportDebts,
      children: [
        _Figures(
          header: [l10n.reportAge, l10n.navInvoices, l10n.invoiceColumnAmount],
          [
            for (final MapEntry(key: age, :value) in debts.entries)
              [l10n.ageName(age), '${value.count}', l10n.money(value.amount)],
          ],
          total: [
            l10n.total,
            '${debts.values.fold(0, (sum, debt) => sum + debt.count)}',
            l10n.money(
              debts.values.fold(Money.zero, (sum, debt) => sum + debt.amount),
            ),
          ],
        ),
      ],
    );
  }
}

class StockValueTable extends StatelessWidget {
  const StockValueTable({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final report = context.watch<ReportsCubit>().state.report;
    final values = report.stockValue;
    return _Card(
      title: l10n.reportStockValue,
      children: [
        if (values.isEmpty)
          Text(l10n.stockEmpty, style: context.type.bodySmall)
        else
          _Figures(
            header: [
              l10n.productCategory,
              l10n.reportProducts,
              l10n.reportValue,
            ],
            [
              for (final MapEntry(key: category, :value) in values.entries)
                [
                  l10n.categoryName(category),
                  '${value.count}',
                  l10n.money(value.value),
                ],
            ],
            total: [
              l10n.total,
              '${values.values.fold(0, (sum, value) => sum + value.count)}',
              l10n.money(
                values.values.fold(Money.zero, (sum, v) => sum + v.value),
              ),
            ],
          ),
        if (report.unpricedProducts > 0)
          Text(
            l10n.reportUnpriced(report.unpricedProducts),
            style: context.type.bodySmall,
          ),
      ],
    );
  }
}

/// Rows of a name and numbers. The numbers are aligned at the end.
class _Figures extends StatelessWidget {
  const _Figures(this.rows, {this.header, this.total});

  final List<List<String>> rows;
  final List<String>? header;
  final List<String>? total;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    Widget row(List<String> cells, {TextStyle? name, TextStyle? number}) =>
        Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: context.colors.line)),
          ),
          child: Row(
            spacing: Space.md,
            children: [
              for (final (index, cell) in cells.indexed)
                Expanded(
                  flex: index == 0 || index == cells.length - 1 ? 3 : 2,
                  child: Text(
                    cell,
                    textAlign: index == 0 ? null : TextAlign.end,
                    style: index == 0
                        ? name ?? type.titleSmall
                        : number ?? type.bodyMedium,
                  ),
                ),
            ],
          ),
        );
    return Column(
      children: [
        if (header case final header?)
          row(header, name: type.bodySmall, number: type.bodySmall),
        for (final cells in rows) row(cells),
        if (total case final total?)
          row(total, name: type.titleSmall, number: type.titleSmall),
      ],
    );
  }
}
