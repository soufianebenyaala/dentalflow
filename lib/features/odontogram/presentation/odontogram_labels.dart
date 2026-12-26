import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/app/theme/dental_colors.dart';
import 'package:dentalflow/features/odontogram/domain/dental_chart.dart';
import 'package:dentalflow/features/odontogram/domain/tooth.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:material_ui/material_ui.dart';

extension OdontogramLabels on AppLocalizations {
  String conditionName(ToothCondition condition) => switch (condition) {
    ToothCondition.caries => caries,
    ToothCondition.filling => filling,
    ToothCondition.crown => crown,
    ToothCondition.rootCanal => rootCanal,
    ToothCondition.toExtract => toExtract,
    ToothCondition.missing => missingTooth,
    ToothCondition.implant => implant,
    ToothCondition.sealant => sealant,
  };

  /// Front teeth have an edge, and the upper jaw faces the palate.
  String surfaceName(Tooth tooth, ToothSurface surface) => switch (surface) {
    ToothSurface.vestibular => surfaceVestibular,
    ToothSurface.occlusal => tooth.isFront ? surfaceIncisal : surfaceOcclusal,
    ToothSurface.lingual => tooth.isUpper ? surfacePalatal : surfaceLingual,
    ToothSurface.mesial => surfaceMesial,
    ToothSurface.distal => surfaceDistal,
  };

  String toothFullName(Tooth tooth) => toothName(
    switch (tooth.kind) {
      ToothKind.centralIncisor => centralIncisor,
      ToothKind.lateralIncisor => lateralIncisor,
      ToothKind.canine => canine,
      ToothKind.firstPremolar => firstPremolar,
      ToothKind.secondPremolar => secondPremolar,
      ToothKind.firstMolar => firstMolar,
      ToothKind.secondMolar => secondMolar,
      ToothKind.thirdMolar => thirdMolar,
    },
    tooth.isUpper ? jawUpper : jawLower,
    tooth.isLeft ? sideLeft : sideRight,
  );

  String surfacesText(Tooth tooth, Set<ToothSurface> surfaces) => [
    for (final surface in ToothSurface.values)
      if (surfaces.contains(surface)) surfaceName(tooth, surface),
  ].join(listSeparator);

  /// "Dent 16, Première molaire supérieure droite, Carie"
  String toothSemantics(Tooth tooth, DentalChart chart) => [
    toothNumber('${tooth.number}'),
    toothFullName(tooth),
    for (final finding in chart.activeOf(tooth))
      [
        conditionName(finding.condition),
        surfacesText(tooth, finding.surfaces),
      ].where((part) => part.isNotEmpty).join(' '),
  ].join(listSeparator);
}

extension ConditionColor on DentalColors {
  Color of(ToothCondition condition) => switch (condition) {
    ToothCondition.caries => caries,
    ToothCondition.filling => filling,
    ToothCondition.crown => crown,
    ToothCondition.sealant => sealant,
    ToothCondition.rootCanal || ToothCondition.implant => ink,
    ToothCondition.toExtract => extraction,
    ToothCondition.missing => outline,
  };
}
