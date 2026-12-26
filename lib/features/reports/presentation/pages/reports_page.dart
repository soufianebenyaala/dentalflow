import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/documents/document_output.dart';
import 'package:dentalflow/core/widgets/df_button.dart';
import 'package:dentalflow/core/widgets/df_choice.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_page.dart';
import 'package:dentalflow/core/widgets/df_panel.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/practice/domain/practice.dart';
import 'package:dentalflow/features/practice/presentation/cubit/access_cubit.dart';
import 'package:dentalflow/features/reports/domain/practice_report.dart';
import 'package:dentalflow/features/reports/presentation/cubit/reports_cubit.dart';
import 'package:dentalflow/features/reports/presentation/report_labels.dart';
import 'package:dentalflow/features/reports/presentation/report_pdf.dart';
import 'package:dentalflow/features/reports/presentation/widgets/report_cards.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key, required this.output});

  static const _wide = 960.0;

  final DocumentOutput output;

  Future<void> _export(BuildContext context) async {
    final l10n = context.l10n;
    final bytes = await reportPdf(
      context.read<ReportsCubit>().state,
      l10n,
      bundle: DefaultAssetBundle.of(context),
    );
    final worked = await output.sharePdf(bytes, l10n.reportTitleOf);
    if (!worked && context.mounted) showDfToast(context, l10n.exportFailed);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final desktop = Breakpoint.isDesktop(context);
    final failed = context.select((ReportsCubit c) => c.state.failed);
    final period = context.select((ReportsCubit c) => c.state.period);
    final export = DfButton(
      label: l10n.reportExport,
      icon: DfIcons.download,
      kind: DfButtonKind.secondary,
      size: desktop ? DfButtonSize.medium : DfButtonSize.large,
      onPressed: () => _export(context),
    );
    final periods = DfSegments<ReportPeriod>(
      value: period,
      options: {for (final p in ReportPeriod.values) p: l10n.periodName(p)},
      onChanged: context.read<ReportsCubit>().show,
    );
    return DfPage(
      title: l10n.navReports,
      actions: [
        if (desktop) ...[SizedBox(width: 290, child: periods), export],
      ],
      child: LayoutBuilder(
        builder: (context, constraints) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.lg,
          children: [
            if (!desktop) periods,
            if (failed)
              DfAlert(
                title: l10n.dashLoadFailed,
                icon: DfIcons.warning,
                tone: DfTone.alert,
              ),
            ..._cards(
              context.watch<AccessCubit>(),
              desktop: desktop,
              wide: constraints.maxWidth >= _wide,
              l10n: l10n,
            ),
            if (!desktop) export,
          ],
        ),
      ),
    );
  }

  List<Widget> _cards(
    AccessCubit access, {
    required bool desktop,
    required bool wide,
    required AppLocalizations l10n,
  }) {
    Widget row(List<(int, Widget)> cards) => wide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Space.lg,
            children: [
              for (final (flex, card) in cards)
                Expanded(flex: flex, child: card),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.lg,
            children: [for (final (_, card) in cards) card],
          );
    final billing = access.can(Permission.billing);
    return [
      if (!billing)
        DfAlert(title: l10n.reportNoBilling, icon: DfIcons.lock)
      else if (desktop)
        row(const [(63, RevenueByMonth()), (37, RevenueByDay())])
      else
        const RevenueOfPeriod(),
      row([
        if (desktop && access.can(Permission.patients))
          (1, const PatientsOverTime()),
        (1, const TopCare()),
        if (access.can(Permission.agenda)) (1, const VisitOutcomes()),
      ]),
      row([
        if (billing) (1, const DebtsTable()),
        if (access.can(Permission.inventory)) (1, const StockValueTable()),
      ]),
    ];
  }
}
