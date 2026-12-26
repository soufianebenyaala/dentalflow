import 'package:dentalflow/core/database/converters.dart';
import 'package:dentalflow/core/database/tables/synced_table.dart';
import 'package:drift/drift.dart';

@DataClassName('ServiceRow')
class Services extends Table with SyncedTable, PracticeTable {
  TextColumn get name => text()();
  TextColumn get category => text().withDefault(const Constant('care'))();
  IntColumn get durationMinutes => integer().withDefault(const Constant(30))();
  IntColumn get sessions => integer().withDefault(const Constant(1))();
  IntColumn get priceMillimes => integer().withDefault(const Constant(0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
}

@TableIndex(
  name: 'appointments_practice_starts_at',
  columns: {#practiceId, #startsAt},
)
@TableIndex(name: 'appointments_patient', columns: {#patientId})
@DataClassName('AppointmentRow')
class Appointments extends Table with SyncedTable, PracticeTable {
  TextColumn get patientId => text()();
  TextColumn get dentistId => text()();
  TextColumn get serviceId => text().nullable()();
  IntColumn get startsAt => integer().map(const InstantConverter())();
  IntColumn get durationMinutes => integer()();
  TextColumn get reason => text().nullable()();
  IntColumn get tooth => integer().nullable()();
  TextColumn get room => text().nullable()();
  TextColumn get note => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('planned'))();
  IntColumn get arrivedAt =>
      integer().map(const InstantConverter()).nullable()();
  TextColumn get cancelReason => text().nullable()();
}
