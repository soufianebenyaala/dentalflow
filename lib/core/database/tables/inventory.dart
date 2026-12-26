import 'package:dentalflow/core/database/converters.dart';
import 'package:dentalflow/core/database/tables/synced_table.dart';
import 'package:drift/drift.dart';

@DataClassName('SupplierRow')
class Suppliers extends Table with SyncedTable, PracticeTable {
  TextColumn get name => text()();
  TextColumn get phone => text().nullable()();
  TextColumn get email => text().nullable()();
}

@DataClassName('InventoryItemRow')
class InventoryItems extends Table with SyncedTable, PracticeTable {
  TextColumn get supplierId => text().nullable()();
  TextColumn get name => text()();
  TextColumn get category => text().withDefault(const Constant('other'))();
  IntColumn get alertThreshold => integer().withDefault(const Constant(0))();
  IntColumn get purchasePriceMillimes => integer().nullable()();
  TextColumn get expiresOn => text().map(const DayConverter()).nullable()();
  IntColumn get onHand => integer().withDefault(const Constant(0))();
}

@TableIndex(name: 'inventory_movements_item', columns: {#itemId})
@DataClassName('InventoryMovementRow')
class InventoryMovements extends Table with SyncedTable, PracticeTable {
  TextColumn get itemId => text()();
  IntColumn get delta => integer()();
  TextColumn get reason => text()();
  TextColumn get note => text().nullable()();
  IntColumn get movedAt => integer().map(const InstantConverter())();
}
