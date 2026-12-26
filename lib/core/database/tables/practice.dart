import 'package:dentalflow/core/database/converters.dart';
import 'package:dentalflow/core/database/tables/synced_table.dart';
import 'package:drift/drift.dart';

@DataClassName('PracticeRow')
class Practices extends Table with SyncedTable {
  TextColumn get name => text()();
  TextColumn get practiceType =>
      text().withDefault(const Constant('individual'))();
  TextColumn get phone => text().nullable()();
  TextColumn get address => text().nullable()();
  TextColumn get region => text().nullable()();
  TextColumn get taxId => text().nullable()();
  TextColumn get countryCode => text().withDefault(const Constant('TN'))();
  TextColumn get currency => text().withDefault(const Constant('TND'))();
  TextColumn get timezone =>
      text().withDefault(const Constant('Africa/Tunis'))();
  IntColumn get vatRateBp => integer().withDefault(const Constant(700))();
  TextColumn get invoicePrefix => text().withDefault(const Constant('FAC'))();
  TextColumn get receiptPrefix => text().withDefault(const Constant('REC'))();
  TextColumn get invoiceFooter => text().nullable()();
  IntColumn get defaultAppointmentMinutes =>
      integer().withDefault(const Constant(45))();
  IntColumn get calendarStepMinutes =>
      integer().withDefault(const Constant(15))();
  TextColumn get openingHours =>
      text().map(const JsonMapConverter()).withDefault(const Constant('{}'))();
  BoolColumn get smsRemindersEnabled =>
      boolean().withDefault(const Constant(false))();
}

@TableIndex(name: 'practice_members_user', columns: {#userId})
@DataClassName('PracticeMemberRow')
class PracticeMembers extends Table with SyncedTable, PracticeTable {
  TextColumn get userId => text()();
  TextColumn get role => text()();
  BoolColumn get isOwner => boolean().withDefault(const Constant(false))();
  TextColumn get status => text().withDefault(const Constant('active'))();
  TextColumn get displayName => text()();
  TextColumn get licenseNumber => text().nullable()();
  TextColumn get specialty => text().nullable()();
}

@DataClassName('RolePermissionRow')
class RolePermissions extends Table with SyncedTable, PracticeTable {
  TextColumn get role => text()();
  TextColumn get permission => text()();
  BoolColumn get allowed => boolean()();
}
