import 'dart:async';

import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/core/utils/money.dart';
import 'package:dentalflow/features/inventory/domain/inventory_repository.dart';
import 'package:dentalflow/features/inventory/domain/product.dart';

Product _product(
  String id,
  String name,
  ProductCategory category,
  int onHand,
  int threshold,
  String supplier, {
  DateTime? expiresOn,
  Money? price,
  List<StockMovement>? movements,
}) => Product(
  id: id,
  name: name,
  category: category,
  threshold: threshold,
  supplier: supplier,
  expiresOn: expiresOn,
  price: price,
  movements:
      movements ??
      [
        if (onHand != 0)
          StockMovement(
            id: '$id-1',
            delta: onHand,
            reason: MovementReason.received,
            movedAt: DateTime.utc(2027, 1, 4, 9),
          ),
      ],
);

/// The products of the design.
final designProducts = [
  _product(
    'composite',
    'Composite A2, seringue 4 g',
    ProductCategory.restoration,
    3,
    10,
    'Dental Sud',
    expiresOn: DateTime.utc(2028, 3, 31),
    price: const Money(68500),
    movements: [
      StockMovement(
        id: 'm2',
        delta: -1,
        reason: MovementReason.used,
        movedAt: DateTime.utc(2027, 1, 11, 9),
        note: 'fauteuil 1',
        memberName: 'Karim Jelassi',
      ),
      StockMovement(
        id: 'm1',
        delta: 4,
        reason: MovementReason.received,
        movedAt: DateTime.utc(2027, 1, 4, 9),
        memberName: 'Ines Gharbi',
      ),
    ],
  ),
  _product(
    'articaine',
    'Anesthésique articaïne 4 %',
    ProductCategory.anesthesia,
    24,
    20,
    'Pharmadent',
    expiresOn: DateTime.utc(2027, 11, 30),
  ),
  _product(
    'gloves',
    'Gants nitrile M, boîte de 100',
    ProductCategory.hygiene,
    0,
    8,
    'Hygia',
    expiresOn: DateTime.utc(2029, 6, 30),
  ),
  _product(
    'needles',
    'Aiguilles 30G, boîte de 100',
    ProductCategory.anesthesia,
    5,
    6,
    'Pharmadent',
    expiresOn: DateTime.utc(2027, 2, 28),
  ),
  _product(
    'burs',
    'Fraises diamantées, lot de 5',
    ProductCategory.instruments,
    14,
    5,
    'Dental Sud',
  ),
  _product(
    'impression',
    'Pâte à empreinte, 2 × 300 ml',
    ProductCategory.prosthesis,
    7,
    4,
    'Labo Carthage',
    expiresOn: DateTime.utc(2027, 9, 30),
  ),
];

class FakeInventory implements InventoryRepository {
  FakeInventory([List<Product> all = const []]) : all = [...all];

  List<Product> all;
  Result<void> answer = const Ok(null);
  final _changes = StreamController<void>.broadcast();

  @override
  Stream<List<Product>> watchAll(String practiceId) => Stream.multi((listener) {
    void send() => listener.add(all);
    send();
    final subscription = _changes.stream.listen((_) => send());
    listener.onCancel = () async => unawaited(subscription.cancel());
  });

  Result<void> _write(List<Product> Function() change) {
    if (answer is Ok) {
      all = change();
      _changes.add(null);
    }
    return answer;
  }

  Product _with(Product product, List<StockMovement> movements) => Product(
    id: product.id,
    name: product.name,
    category: product.category,
    threshold: product.threshold,
    supplier: product.supplier,
    expiresOn: product.expiresOn,
    price: product.price,
    movements: movements,
  );

  @override
  Future<Result<void>> save(String practiceId, Product product) async => _write(
    () => [
      for (final known in all)
        known.id == product.id ? _with(product, known.movements) : known,
      if (!all.any((known) => known.id == product.id)) product,
    ],
  );

  @override
  Future<Result<void>> delete(String productId) async =>
      _write(() => [...all.where((product) => product.id != productId)]);

  @override
  Future<Result<void>> move(
    String practiceId,
    String productId,
    StockMovement movement,
  ) async => _write(
    () => [
      for (final product in all)
        product.id == productId
            ? _with(product, [movement, ...product.movements])
            : product,
    ],
  );
}
