import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/database/tables/sync.dart';
import 'package:dentalflow/core/error/failure.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/session/account_workspace.dart';
import 'package:dentalflow/core/sync/sync_store.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/inventory/domain/inventory_repository.dart';
import 'package:dentalflow/features/inventory/domain/product.dart';
import 'package:drift/drift.dart';

class LocalInventoryRepository implements InventoryRepository {
  const LocalInventoryRepository(
    this._workspace, {
    required this._now,
    required this._newId,
  });

  final AccountWorkspace _workspace;
  final DateTime Function() _now;
  final String Function() _newId;

  AppDatabase get _db => _workspace.services.database;
  SyncStore get _store => _workspace.services.store;

  @override
  Stream<List<Product>> watchAll(String practiceId) {
    final db = _db;
    return db
        .customSelect(
          'SELECT 1',
          readsFrom: {
            db.inventoryItems,
            db.inventoryMovements,
            db.suppliers,
            db.practiceMembers,
            db.syncQueue,
          },
        )
        .watch()
        .asyncMap((_) => _read(practiceId));
  }

  Future<List<Product>> _read(String practiceId) async {
    final db = _db;
    final account = _workspace.services.accountId;
    final suppliers = {
      for (final row in await db.select(db.suppliers).get()) row.id: row.name,
    };
    final members = {
      for (final row in await (db.select(
        db.practiceMembers,
      )..where((m) => m.practiceId.equals(practiceId))).get())
        row.userId: row.displayName,
    };
    final refused = {
      for (final row
          in await (db.select(db.syncQueue)..where(
                (q) =>
                    q.entityTable.equals('inventory_movements') &
                    q.status.equalsValue(QueueStatus.rejected),
              ))
              .get())
        row.entityId,
    };
    final movements = <String, List<StockMovement>>{};
    for (final row
        in await (db.select(db.inventoryMovements)
              ..where((m) => m.practiceId.equals(practiceId))
              ..orderBy([(m) => OrderingTerm.desc(m.movedAt)]))
            .get()) {
      (movements[row.itemId] ??= []).add(
        StockMovement(
          id: row.id,
          delta: row.delta,
          reason: MovementReason.values.byName(row.reason),
          movedAt: row.movedAt,
          note: row.note ?? '',
          // The server writes the author. Until then it is this account.
          memberName: members[row.version == 0 ? account : row.createdBy],
          isRefused: refused.contains(row.id),
        ),
      );
    }
    final rows =
        await (db.select(db.inventoryItems)..where(
              (i) => i.practiceId.equals(practiceId) & i.deletedAt.isNull(),
            ))
            .get();
    return [
      for (final row in rows)
        Product(
          id: row.id,
          name: row.name,
          category: ProductCategory.values.byName(row.category),
          threshold: row.alertThreshold,
          supplier: suppliers[row.supplierId] ?? '',
          expiresOn: row.expiresOn,
          price: switch (row.purchasePriceMillimes) {
            null => null,
            final millimes => Money(millimes),
          },
          movements: movements[row.id] ?? const [],
        ),
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  @override
  Future<Result<void>> save(String practiceId, Product product) => _write(
    () async {
      final items = _db.inventoryItems;
      final values = InventoryItemsCompanion(
        name: Value(product.name.trim()),
        category: Value(product.category.name),
        alertThreshold: Value(product.threshold),
        supplierId: Value(await _supplier(practiceId, product.supplier)),
        expiresOn: Value(product.expiresOn),
        purchasePriceMillimes: Value(product.price?.millimes),
      );
      final known = await (_db.select(
        items,
      )..where((i) => i.id.equals(product.id))).getSingleOrNull();
      if (known == null) {
        await _store.insert(
          items,
          values.copyWith(id: Value(product.id), practiceId: Value(practiceId)),
        );
      } else {
        await _store.update(items, product.id, values);
      }
    },
  );

  /// The supplier of this name, whatever its capitals. Added when new.
  Future<String?> _supplier(String practiceId, String name) async {
    final wanted = name.trim();
    if (wanted.isEmpty) return null;
    final known =
        await (_db.select(_db.suppliers)..where(
              (s) => s.practiceId.equals(practiceId) & s.deletedAt.isNull(),
            ))
            .get();
    for (final row in known) {
      if (row.name.toLowerCase() == wanted.toLowerCase()) return row.id;
    }
    final id = _newId();
    await _store.insert(
      _db.suppliers,
      SuppliersCompanion.insert(id: id, practiceId: practiceId, name: wanted),
    );
    return id;
  }

  @override
  Future<Result<void>> delete(String productId) => _write(
    () => _store.update(
      _db.inventoryItems,
      productId,
      InventoryItemsCompanion(deletedAt: Value(_now())),
    ),
  );

  @override
  Future<Result<void>> move(
    String practiceId,
    String productId,
    StockMovement movement,
  ) async {
    if (!movement.reason.allows(movement.delta)) {
      return const Err(ValidationFailure('delta'));
    }
    final note = movement.note.trim();
    return _write(
      () => _store.insert(
        _db.inventoryMovements,
        InventoryMovementsCompanion.insert(
          id: movement.id,
          practiceId: practiceId,
          itemId: productId,
          delta: movement.delta,
          reason: movement.reason.name,
          movedAt: movement.movedAt,
          note: Value(note.isEmpty ? null : note),
        ),
      ),
    );
  }

  Future<Result<void>> _write(Future<void> Function() action) async {
    try {
      await _db.transaction(action);
      return const Ok(null);
    } on Exception catch (error) {
      return Err(StorageFailure('$error'));
    }
  }
}
