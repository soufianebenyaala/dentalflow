import 'package:dentalflow/core/database/converters.dart';
import 'package:dentalflow/core/database/tables/agenda.dart';
import 'package:dentalflow/core/database/tables/billing.dart';
import 'package:dentalflow/core/database/tables/clinical.dart';
import 'package:dentalflow/core/database/tables/inventory.dart';
import 'package:dentalflow/core/database/tables/patients.dart';
import 'package:dentalflow/core/database/tables/practice.dart';
import 'package:dentalflow/core/database/tables/sync.dart';
import 'package:drift/drift.dart';

part 'app_database.g.dart';

/// The local database of one account.
@DriftDatabase(
  tables: [
    Practices,
    PracticeMembers,
    RolePermissions,
    Patients,
    PatientAlerts,
    Documents,
    DocumentFiles,
    Services,
    Appointments,
    Consultations,
    ToothFindings,
    ToothNotes,
    TreatmentPlans,
    TreatmentItems,
    Medications,
    Prescriptions,
    PrescriptionItems,
    Suppliers,
    InventoryItems,
    InventoryMovements,
    Invoices,
    InvoiceItems,
    Payments,
    SyncQueue,
    SyncShadows,
    SyncCursors,
    SyncValues,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (migrator, from, to) async {
      if (from < 2) await migrator.createTable(documentFiles);
    },
  );
}
