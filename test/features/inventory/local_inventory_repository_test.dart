import 'package:dentalflow/core/database/app_database.dart';
import 'package:dentalflow/core/database/tables/sync.dart';
import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/inventory/data/local_inventory_repository.dart';
import 'package:dentalflow/features/inventory/domain/product.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

import '../../support/offline_account.dart';
import '../../support/sync_harness.dart';

void main() {
  late OfflineAccount account;
  late LocalInventoryRepository inventory;
  final now = DateTime.utc(2027, 1, 11, 9);

  setUp(() async {
    account = await OfflineAccount.open();
    inventory = LocalInventoryRepository(
      account.workspace,
      now: () => now,
      newId: const Uuid().v4,
    );
  });
  tearDown(() => account.close());

  Product product(String id, {String supplier = 'Dental Sud', int limit = 5}) =>
      Product(
        id: id,
        name: 'Composite $id',
        category: ProductCategory.restoration,
        threshold: limit,
        supplier: supplier,
        expiresOn: DateTime.utc(2028, 3, 31),
        price: const Money(68500),
      );
  Future<Result<void>> move(String id, int delta, MovementReason reason) =>
      inventory.move(
        practiceId,
        'a',
        StockMovement(id: id, delta: delta, reason: reason, movedAt: now),
      );
  Future<List<Product>> read() => inventory.watchAll(practiceId).first;

  test('a product is saved, changed and removed', () async {
    await inventory.save(practiceId, product('a'));
    expect((await read()).single, product('a'));

    await inventory.save(practiceId, product('a', supplier: '', limit: 8));
    expect((await read()).single, product('a', supplier: '', limit: 8));

    await inventory.delete('a');
    expect(await read(), isEmpty);
  });

  test('a supplier is added once, whatever its capitals', () async {
    await inventory.save(practiceId, product('a'));
    await inventory.save(practiceId, product('b', supplier: ' dental sud '));
    final suppliers = await account.db.select(account.db.suppliers).get();
    expect(suppliers.single.name, 'Dental Sud');
    expect((await read()).map((p) => p.supplier), ['Dental Sud', 'Dental Sud']);
  });

  test('the stock is the sum of the movements, waiting or not', () async {
    await inventory.save(practiceId, product('a'));
    expect((await read()).single.level, StockLevel.out);
    await account.db
        .into(account.db.inventoryMovements)
        .insert(
          InventoryMovementsCompanion.insert(
            id: 'server',
            practiceId: practiceId,
            itemId: 'a',
            delta: 4,
            reason: 'received',
            movedAt: now,
            version: const Value(1),
          ),
        );
    await move('m1', 2, MovementReason.received);
    await move('m2', -1, MovementReason.used);
    var read1 = (await read()).single;
    expect(read1.onHand, 5);
    expect(read1.level, StockLevel.inStock, reason: 'exactly the threshold');
    expect(read1.movements.map((m) => m.memberName), contains(isNotNull));

    await move('m3', -1, MovementReason.used);
    read1 = (await read()).single;
    expect(read1.level, StockLevel.low);
    expect(read1.suggestedOrder, 6);
  });

  test('the last box used twice leaves a stock below zero', () async {
    await inventory.save(practiceId, product('a'));
    await move('m1', 1, MovementReason.received);
    await move('m2', -1, MovementReason.used);
    await move('m3', -1, MovementReason.used);
    expect((await read()).single.onHand, -1);
    expect((await read()).single.level, StockLevel.out);
    await move('m4', 1, MovementReason.correction);
    expect((await read()).single.onHand, 0);
  });

  test('a reason must explain the direction', () async {
    await inventory.save(practiceId, product('a'));
    expect(await move('m1', -1, MovementReason.received), isA<Err<void>>());
    expect(await move('m2', 1, MovementReason.used), isA<Err<void>>());
    expect(await move('m3', 0, MovementReason.correction), isA<Err<void>>());
    expect((await read()).single.movements, isEmpty);
  });

  test('a refused movement is shown and does not count', () async {
    await inventory.save(practiceId, product('a'));
    await move('m1', 3, MovementReason.received);
    await (account.db.update(account.db.syncQueue)
          ..where((q) => q.entityId.equals('m1')))
        .write(const SyncQueueCompanion(status: Value(QueueStatus.rejected)));
    final item = (await read()).single;
    expect(item.movements.single.isRefused, isTrue);
    expect(item.onHand, 0);
  });
}
