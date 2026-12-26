import 'package:dentalflow/app/localization/l10n.dart';
import 'package:dentalflow/core/utils/dates.dart';
import 'package:dentalflow/core/widgets/df_icon.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:dentalflow/features/documents/domain/patient_document.dart';
import 'package:dentalflow/features/patients/presentation/patient_labels.dart';
import 'package:intl/intl.dart';

extension DocumentLabels on AppLocalizations {
  String kindLabel(DocumentKind kind) => switch (kind) {
    DocumentKind.xray => kindXray,
    DocumentKind.photo => kindPhoto,
    DocumentKind.pdf => kindPdf,
  };

  /// "2,4 Mo", then "1,2 Go". A small file still shows 0,1.
  String fileSize(int bytes) {
    final size = bytes / (1024 * 1024);
    final number = NumberFormat('0.0', localeName);
    return size < 1000
        ? megabytes(number.format(size < 0.1 ? 0.1 : size))
        : gigabytes(number.format(size / 1024));
  }

  /// "11 janvier 2027, 2,4 Mo".
  String documentSummary(PatientDocument document) => [
    if (document.day case final day?) Dates.long(day, localeName),
    if (document.kind == DocumentKind.pdf)
      kindPdf
    else
      fileSize(document.sizeBytes),
  ].join(listSeparator);

  ({String label, DfIcons icon, DfTone tone}) placeOf(FilePlace place) =>
      switch (place) {
        FilePlace.device => (
          label: onDevice,
          icon: DfIcons.check,
          tone: DfTone.positive,
        ),
        FilePlace.waiting => (
          label: waitingToSend,
          icon: DfIcons.clock,
          tone: DfTone.attention,
        ),
        FilePlace.online => (
          label: onlineOnly,
          icon: DfIcons.cloud,
          tone: DfTone.neutral,
        ),
        FilePlace.elsewhere => (
          label: onAnotherDevice,
          icon: DfIcons.cloudOff,
          tone: DfTone.neutral,
        ),
      };
}

DfIcons iconOfKind(DocumentKind? kind) => switch (kind) {
  null => DfIcons.panel,
  DocumentKind.xray => DfIcons.image,
  DocumentKind.photo => DfIcons.camera,
  DocumentKind.pdf => DfIcons.document,
};
