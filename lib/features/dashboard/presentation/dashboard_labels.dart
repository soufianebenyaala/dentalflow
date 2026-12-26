import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/router/routes.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/core/widgets/df_chart.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/features/dashboard/domain/activity.dart';
import 'package:dentalflow/features/documents/domain/patient_document.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:intl/intl.dart';

/// "Dr Mansouri" for "Dr Leïla Mansouri", "Ines" for "Ines Gharbi".
String shortName(String name) {
  final words = name.trim().split(RegExp(r'\s+'));
  final hasTitle = RegExp(
    r'^(dr\.?|د\.?)$',
    caseSensitive: false,
  ).hasMatch(words.first);
  if (!hasTitle) return words.first;
  return words.length < 3
      ? name.trim()
      : [words.first, ...words.skip(2)].join(' ');
}

/// "6,8" for 6 840 dinars.
String thousands(Money amount, String locale) => NumberFormat(
  '0.0',
  locale.startsWith('ar') ? 'fr' : locale,
).format(amount.millimes / 1000000);

extension DashboardLabels on AppLocalizations {
  List<DfBar> monthBars(List<(DateTime, Money)> months) => [
    for (final (month, amount) in months)
      (
        label: Dates.monthShort(month, localeName),
        text: thousands(amount, localeName),
        value: amount.millimes.toDouble(),
      ),
  ];

  String activityTitle(Activity activity) => switch (activity.kind) {
    ActivityKind.payment => dashPaymentReceived,
    ActivityKind.prescription => dashPrescriptionFinal,
    ActivityKind.document => switch (activity.document) {
      DocumentKind.xray => dashXrayAdded,
      DocumentKind.photo => dashPhotoAdded,
      _ => dashDocumentAdded,
    },
  };

  /// The patient, then the amount or the moment.
  String activityDetail(Activity activity, DateTime at, DateTime today) => [
    isolate(activity.patientName),
    isolate(switch (activity.amount) {
      final amount? => amount.format(localeName),
      null when Dates.isSameDay(at, today) => DateFormat('HH:mm').format(at),
      null => Dates.dayMonth(at, localeName),
    }),
  ].join(listSeparator);
}

extension ActivityLook on Activity {
  DfIcons get icon => switch (kind) {
    ActivityKind.payment => DfIcons.card,
    ActivityKind.prescription => DfIcons.prescription,
    ActivityKind.document => DfIcons.image,
  };

  String get location => switch (kind) {
    ActivityKind.payment => Routes.payment(id),
    ActivityKind.prescription => Routes.prescription(id),
    ActivityKind.document => Routes.document(patientId, id),
  };
}
