import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:dentalflow/features/treatments/domain/care_service.dart';
import 'package:dentalflow/features/treatments/domain/treatment_plan.dart';

extension TreatmentLabels on AppLocalizations {
  String categoryName(ServiceCategory category) => switch (category) {
    ServiceCategory.prevention => categoryPrevention,
    ServiceCategory.care => categoryCare,
    ServiceCategory.surgery => categorySurgery,
    ServiceCategory.prosthesis => categoryProsthesis,
    ServiceCategory.orthodontics => categoryOrthodontics,
    ServiceCategory.imaging => categoryImaging,
    ServiceCategory.other => categoryOther,
  };

  String itemStatusName(ItemStatus status) => switch (status) {
    ItemStatus.planned => statusPlanned,
    ItemStatus.inProgress => statusInProgress,
    ItemStatus.done => statusDone,
    ItemStatus.cancelled => statusCancelled,
  };

  String stageName(PlanStage stage) => switch (stage) {
    PlanStage.waiting => planWaiting,
    PlanStage.accepted => planAccepted,
    PlanStage.completed => planCompleted,
    PlanStage.cancelled => statusCancelled,
  };

  /// "Obturation composite, dent 16"
  String itemTitle(TreatmentItem item) => item.tooth == null
      ? item.label
      : careOnTooth(item.label, '${item.tooth!.number}');

  /// "2 séances", or the time when there is only one.
  String serviceLength(CareService service) => service.sessions > 1
      ? sessionsCount(service.sessions)
      : durationMinutes(service.durationMinutes);

  String serviceHint(CareService service) => [
    categoryName(service.category),
    serviceLength(service),
  ].join(listSeparator);

  /// "2 / 5", in this order in Arabic too.
  String progressOf(TreatmentPlan plan) =>
      isolateLtr('${plan.doneCount} / ${plan.items.length}');

  /// A price left at zero is one that was never set.
  String priceOf(Money price) =>
      price.isZero ? priceToSet : price.format(localeName);

  /// Offered to a practice whose catalogue is empty. The prices are its own.
  List<(String, ServiceCategory, int, int)> get commonCare => [
    (commonCheckup, ServiceCategory.prevention, 30, 1),
    (commonScaling, ServiceCategory.prevention, 45, 1),
    (commonFilling, ServiceCategory.care, 45, 1),
    (rootCanal, ServiceCategory.care, 60, 1),
    (commonExtraction, ServiceCategory.surgery, 30, 1),
    (commonImplant, ServiceCategory.surgery, 60, 3),
    (commonCrown, ServiceCategory.prosthesis, 60, 2),
    (commonPanoramic, ServiceCategory.imaging, 15, 1),
  ];
}

extension ItemStatusLook on ItemStatus {
  DfIcons get icon => switch (this) {
    ItemStatus.planned => DfIcons.calendar,
    ItemStatus.inProgress => DfIcons.play,
    ItemStatus.done => DfIcons.check,
    ItemStatus.cancelled => DfIcons.close,
  };

  DfTone get tone => switch (this) {
    ItemStatus.inProgress => DfTone.active,
    _ => DfTone.neutral,
  };
}
