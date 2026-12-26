import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/inventory/domain/product.dart';

abstract interface class InventoryRepository {
  /// The products of the practice with their movements, by name.
  Stream<List<Product>> watchAll(String practiceId);

  /// Adds or changes a product, without its movements. A supplier that is not
  /// known yet is added.
  Future<Result<void>> save(String practiceId, Product product);

  /// Removes it from the lists. Its movements are kept.
  Future<Result<void>> delete(String productId);

  Future<Result<void>> move(
    String practiceId,
    String productId,
    StockMovement movement,
  );
}
