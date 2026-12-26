import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/features/reports/domain/practice_report.dart';

extension ReportLabels on AppLocalizations {
  String periodName(ReportPeriod period) => switch (period) {
    ReportPeriod.month => reportMonth,
    ReportPeriod.quarter => reportQuarter,
    ReportPeriod.year => reportYear,
  };

  /// "Janvier 2027, au 11" or "Novembre 2026 à Janvier 2027".
  String periodText(ReportPeriod period, DateTime today) {
    final month = Dates.month(today, localeName);
    return period == ReportPeriod.month
        ? reportMonthUntil(month, '${today.day}')
        : reportPeriodTo(Dates.month(period.from(today), localeName), month);
  }

  String ageName(DebtAge age) => switch (age) {
    DebtAge.week => reportAgeWeek,
    DebtAge.month => reportAgeMonth,
    DebtAge.older => reportAgeOlder,
  };
}
