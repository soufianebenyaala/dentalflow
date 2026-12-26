import 'package:dentalflow/core/database/converters.dart';
import 'package:dentalflow/core/database/tables/synced_table.dart';
import 'package:drift/drift.dart';

@TableIndex(
  name: 'patients_practice_full_name',
  columns: {#practiceId, #fullName},
)
@DataClassName('PatientRow')
class Patients extends Table with SyncedTable, PracticeTable {
  TextColumn get fileNumber => text().nullable()();
  TextColumn get fullName => text()();
  TextColumn get birthDate => text().map(const DayConverter()).nullable()();
  TextColumn get sex => text().nullable()();
  TextColumn get phone => text().nullable()();
  TextColumn get email => text().nullable()();
  TextColumn get address => text().nullable()();
  TextColumn get coverage => text().nullable()();
  TextColumn get coverageNumber => text().nullable()();
  TextColumn get notes => text().nullable()();

  /// The question was asked and the answer is none.
  BoolColumn get noKnownAllergies =>
      boolean().withDefault(const Constant(false))();
}

@TableIndex(name: 'patient_alerts_patient', columns: {#patientId})
@DataClassName('PatientAlertRow')
class PatientAlerts extends Table with SyncedTable, PracticeTable {
  TextColumn get patientId => text()();
  TextColumn get kind => text()();
  TextColumn get label => text()();
  TextColumn get code => text().nullable()();
  TextColumn get severity => text().withDefault(const Constant('attention'))();
  TextColumn get details => text().nullable()();
}

@TableIndex(name: 'documents_patient', columns: {#patientId})
@DataClassName('DocumentRow')
class Documents extends Table with SyncedTable, PracticeTable {
  TextColumn get patientId => text()();
  TextColumn get kind => text()();
  TextColumn get title => text()();
  TextColumn get mimeType => text()();
  IntColumn get sizeBytes => integer()();
  TextColumn get sha256 => text().nullable()();
  TextColumn get takenOn => text().map(const DayConverter()).nullable()();
  TextColumn get caption => text().nullable()();
  IntColumn get uploadedAt =>
      integer().map(const InstantConverter()).nullable()();
}

/// The content of a document on this device. Local only: files travel apart
/// from the records.
@DataClassName('DocumentFileRow')
class DocumentFiles extends Table {
  TextColumn get documentId => text()();
  BlobColumn get bytes => blob()();

  /// False until the server has the file. It is then the only copy.
  BoolColumn get isSent => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {documentId};
}
