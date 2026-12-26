import 'package:dentalflow/core/database/converters.dart';
import 'package:dentalflow/core/database/tables/synced_table.dart';
import 'package:drift/drift.dart';

@TableIndex(name: 'consultations_patient', columns: {#patientId})
@DataClassName('ConsultationRow')
class Consultations extends Table with SyncedTable, PracticeTable {
  TextColumn get patientId => text()();
  TextColumn get dentistId => text()();
  TextColumn get appointmentId => text().nullable()();
  IntColumn get consultedAt => integer().map(const InstantConverter())();
  TextColumn get symptoms => text().nullable()();
  TextColumn get examination => text().nullable()();
  TextColumn get diagnosis => text().nullable()();
  TextColumn get procedures => text().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get nextVisit => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('draft'))();
  IntColumn get finalizedAt =>
      integer().map(const InstantConverter()).nullable()();
  TextColumn get amendsId => text().nullable()();
}

@TableIndex(name: 'tooth_findings_patient', columns: {#patientId})
@DataClassName('ToothFindingRow')
class ToothFindings extends Table with SyncedTable, PracticeTable {
  TextColumn get patientId => text()();
  IntColumn get tooth => integer()();
  TextColumn get condition => text()();
  TextColumn get surfaces =>
      text().map(const TextListConverter()).withDefault(const Constant('[]'))();
  TextColumn get notedAt => text().map(const DayConverter())();
  TextColumn get resolvedAt => text().map(const DayConverter()).nullable()();
  TextColumn get consultationId => text().nullable()();
}

@TableIndex(name: 'tooth_notes_patient', columns: {#patientId})
@DataClassName('ToothNoteRow')
class ToothNotes extends Table with SyncedTable, PracticeTable {
  TextColumn get patientId => text()();
  IntColumn get tooth => integer()();
  TextColumn get body => text()();
}

@TableIndex(name: 'treatment_plans_patient', columns: {#patientId})
@DataClassName('TreatmentPlanRow')
class TreatmentPlans extends Table with SyncedTable, PracticeTable {
  TextColumn get patientId => text()();
  TextColumn get title => text()();
  TextColumn get status => text().withDefault(const Constant('proposed'))();
  IntColumn get acceptedAt =>
      integer().map(const InstantConverter()).nullable()();
}

@TableIndex(name: 'treatment_items_plan', columns: {#planId})
@DataClassName('TreatmentItemRow')
class TreatmentItems extends Table with SyncedTable, PracticeTable {
  TextColumn get planId => text()();
  TextColumn get serviceId => text().nullable()();
  TextColumn get dentistId => text().nullable()();
  TextColumn get appointmentId => text().nullable()();
  TextColumn get label => text()();
  IntColumn get tooth => integer().nullable()();
  TextColumn get surfaces =>
      text().map(const TextListConverter()).withDefault(const Constant('[]'))();
  IntColumn get priceMillimes => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('planned'))();
  IntColumn get completedAt =>
      integer().map(const InstantConverter()).nullable()();
  IntColumn get position => integer().withDefault(const Constant(0))();
}

@DataClassName('MedicationRow')
class Medications extends Table with SyncedTable, PracticeTable {
  TextColumn get name => text()();
  TextColumn get drugClass => text().nullable()();
  TextColumn get contraindicatedFor =>
      text().map(const TextListConverter()).withDefault(const Constant('[]'))();
  TextColumn get defaultDose => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
}

@TableIndex(name: 'prescriptions_patient', columns: {#patientId})
@DataClassName('PrescriptionRow')
class Prescriptions extends Table with SyncedTable, PracticeTable {
  TextColumn get patientId => text()();
  TextColumn get dentistId => text()();
  TextColumn get consultationId => text().nullable()();
  TextColumn get prescribedOn => text().map(const DayConverter())();
  TextColumn get language => text().withDefault(const Constant('fr'))();
  TextColumn get instructions => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('draft'))();
  IntColumn get finalizedAt =>
      integer().map(const InstantConverter()).nullable()();
}

@TableIndex(name: 'prescription_items_prescription', columns: {#prescriptionId})
@DataClassName('PrescriptionItemRow')
class PrescriptionItems extends Table with SyncedTable, PracticeTable {
  TextColumn get prescriptionId => text()();
  TextColumn get medicationId => text().nullable()();
  TextColumn get name => text()();
  TextColumn get dose => text().nullable()();
  TextColumn get frequency => text().nullable()();
  IntColumn get durationDays => integer().nullable()();
  TextColumn get instructions => text().nullable()();
  IntColumn get position => integer().withDefault(const Constant(0))();
}
