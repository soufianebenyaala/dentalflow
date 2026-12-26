import 'dart:async';

import 'package:dentalflow/core/error/result.dart';
import 'package:dentalflow/features/inventory/domain/inventory_repository.dart';
import 'package:dentalflow/features/inventory/domain/product.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum StockFilter { all, toOrder, inStock }

class InventoryState extends Equatable {
  const InventoryState({
    required this.today,
    this.all,
    this.filter = StockFilter.all,
    this.failed = false,
  });

  final DateTime today;

  /// Null while the first reading is running. By name.
  final List<Product>? all;
  final StockFilter filter;
  final bool failed;

  List<Product> get _all => all ?? const [];

  List<Product> get products => [
    for (final product in _all)
      if (switch (filter) {
        StockFilter.all => true,
        StockFilter.toOrder => product.isToOrder,
        StockFilter.inStock => !product.isToOrder,
      })
        product,
  ];

  /// Those that have run out first.
  List<Product> get toOrder => [
    for (final level in [StockLevel.out, StockLevel.low])
      for (final product in _all)
        if (product.level == level) product,
  ];

  Product? find(String? id) =>
      _all.where((product) => product.id == id).firstOrNull;

  InventoryState copyWith({
    DateTime? today,
    List<Product>? all,
    StockFilter? filter,
    bool? failed,
  }) => InventoryState(
    today: today ?? this.today,
    all: all ?? this.all,
    filter: filter ?? this.filter,
    failed: failed ?? this.failed,
  );

  @override
  List<Object?> get props => [today, all, filter, failed];
}

/// The products of the practice and their stock.
class InventoryCubit extends Cubit<InventoryState> {
  InventoryCubit(
    this._inventory, {
    required this._practiceId,
    required this._newId,
    required this._now,
  }) : super(InventoryState(today: _now().toLocal())) {
    _all = _inventory
        .watchAll(_practiceId)
        .listen(
          (all) => emit(state.copyWith(all: all, today: _now().toLocal())),
          onError: (_) => emit(state.copyWith(failed: true)),
        );
  }

  final InventoryRepository _inventory;
  final String _practiceId;
  final String Function() _newId;
  final DateTime Function() _now;
  late final StreamSubscription<List<Product>> _all;

  void show(StockFilter filter) => emit(state.copyWith(filter: filter));

  String newProductId() => _newId();

  Future<bool> move(
    String productId,
    int delta,
    MovementReason reason, {
    String note = '',
  }) => _worked(
    _inventory.move(
      _practiceId,
      productId,
      StockMovement(
        id: _newId(),
        delta: delta,
        reason: reason,
        movedAt: _now(),
        note: note,
      ),
    ),
  );

  Future<bool> save(Product product) =>
      _worked(_inventory.save(_practiceId, product));

  /// Adds a product with what is already on the shelf.
  Future<bool> add(Product product, {required int quantity}) async =>
      await save(product) &&
      (quantity == 0 ||
          await move(product.id, quantity, MovementReason.received));

  Future<bool> delete(Product product) =>
      _worked(_inventory.delete(product.id));

  Future<bool> _worked(Future<Result<void>> action) async =>
      await action is Ok<void>;

  @override
  Future<void> close() {
    unawaited(_all.cancel());
    return super.close();
  }
}
